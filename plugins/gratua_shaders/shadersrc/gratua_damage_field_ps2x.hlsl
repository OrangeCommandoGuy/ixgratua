#define GRATUA_SM30 1
#include "gratua_common.hlsl"

static const float DAMAGE_EMPTY_DISTANCE = 8.0;
static const float DAMAGE_FIELD_SUPPORT = 6.0;

float damageHash(float2 p)
{
	return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453);
}

float damageNoise(float2 p)
{
	float2 cell = floor(p);
	float2 f = frac(p);
	f = f * f * (3.0 - 2.0 * f);

	return lerp(lerp(damageHash(cell), damageHash(cell + float2(1.0, 0.0)), f.x),
		lerp(damageHash(cell + float2(0.0, 1.0)), damageHash(cell + 1.0), f.x), f.y);
}

float4 main(PS_INPUT_V i) : COLOR
{
	float2 p = (i.uv - 0.5) * Constants1.w;
	float2 a = Constants0.xy;
	float2 delta = Constants0.zw - a;
	float t = saturate(dot(p - a, delta) / max(dot(delta, delta), 0.000001));
	float radius = max(Constants1.z, 0.05);
	float2 seeded = p / radius + Constants2.y * float2(0.731, 0.193);
	float noise = damageNoise(seeded * 2.7) * 0.65 + damageNoise(seeded * 7.3) * 0.35;
	float q = length(p - a - delta * t) / (radius * (1.0 + (noise - 0.5) * Constants2.x));
	float deposited = lerp(Constants1.x, Constants1.y, t);
	float2 sourceUV = Constants3.xy + i.uv * Constants3.zw;
	float4 old = tex2Dlod(TexBase, float4(sourceUV, 0.0, 0.0));

	if (Constants2.z > 0.5)
	{
		old = float4(DAMAGE_EMPTY_DISTANCE, -32.0, 0.0, 0.0);
	}

	float nearest = min(old.r, min(q, DAMAGE_EMPTY_DISTANCE));
	float newTime = old.g;
	float newNoise = old.b;
	float valid = old.a;

	if (q < DAMAGE_FIELD_SUPPORT && (old.a < 0.5 || q < old.r))
	{
		newTime = deposited;
		newNoise = noise;
		valid = 1.0;
	}

	if (q < 1.35)
	{
		newTime = max(newTime, deposited);
	}

	return float4(nearest, newTime, newNoise, valid);
}
