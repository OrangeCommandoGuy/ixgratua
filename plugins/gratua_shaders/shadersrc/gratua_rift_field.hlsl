#ifndef GRATUA_RIFT_FIELD_HLSL
#define GRATUA_RIFT_FIELD_HLSL

static const float RIFT_ENVELOPE_CORE = 0.74;
static const float RIFT_ENVELOPE_EDGE = 0.84;
static const float RIFT_ENVELOPE_WARP = 0.26;
static const float RIFT_DEFAULT_FEATHER = 24.0;
static const float RIFT_POCKET_CLEAR = -0.235;
static const float RIFT_POCKET_SOLID = -0.195;
static const float3 RIFT_POCKET_CYCLES = float3(2.7, 2.9, 2.5);

float3 RiftFieldSeed()
{
	return frac(PatternSeed * float3(0.1031, 0.11369, 0.13787) + float3(0.17, 0.53, 0.89));
}

float3 RiftFieldWave(float3 p)
{
	float3 wave = abs(frac(p) * 2.0 - 1.0);
	return wave * wave * (3.0 - 2.0 * wave) * 2.0 - 1.0;
}

float AnomalyEnvelope(float3 world, float t)
{
	if (any(world <= BoundsMin) || any(world >= BoundsMax))
	{
		return 0.0;
	}

	float3 span = max(BoundsMax - BoundsMin, 0.001);
	float3 p = (world - BoundsMin) / span * 2.0 - 1.0;
	float3 seed = RiftFieldSeed();
	float3 warp = RiftFieldWave(p.yzx * 0.61 + p.zxy * 0.17 + seed);
	float3 branch = p + warp * RIFT_ENVELOPE_WARP * (1.0 - p * p);
	float3 square = branch * branch;
	float3 width = 2.3 + seed * 1.4;
	float x = dot(square, float3(1.0, width.y, width.z));
	float y = dot(square, float3(width.x, 1.0, width.z));
	float z = dot(square, float3(width.x, width.y, 1.0));
	float distance = min(x, min(y, z));

	float feather = RIFT_ENVELOPE_EDGE - RIFT_ENVELOPE_CORE;

#ifdef Feather
	feather *= clamp(Feather / RIFT_DEFAULT_FEATHER, 0.02, 3.0);
#endif

	return 1.0 - smoothstep(RIFT_ENVELOPE_EDGE - feather, RIFT_ENVELOPE_EDGE, distance);
}

float PocketMask(float3 world, float t)
{
	if (any(world <= BoundsMin) || any(world >= BoundsMax))
	{
		return 0.0;
	}

	float3 span = max(BoundsMax - BoundsMin, 0.001);
	float3 p = (world - BoundsMin) / span * 2.0 - 1.0;
	float3 seed = RiftFieldSeed().zxy;
	float scale = clamp(PatternScale, 0.75, 2.0);
	float3 phase = seed + float3(0.31, 0.73, 0.19);
	p *= RIFT_POCKET_CYCLES * scale;
	p += RiftFieldWave(p.yzx * 0.23 + p.zxy * 0.17 + phase) * 0.55;
	float3 wave = RiftFieldWave(p + phase);
	float field = dot(wave, float3(0.42, 0.33, 0.25));

	return smoothstep(RIFT_POCKET_CLEAR, RIFT_POCKET_SOLID, field);
}

float AnomalyMask(float3 world, float t)
{
	float envelope = AnomalyEnvelope(world, t);

	if (envelope <= 0.0)
	{
		return 0.0;
	}

	return envelope * PocketMask(world, t);
}

#endif
