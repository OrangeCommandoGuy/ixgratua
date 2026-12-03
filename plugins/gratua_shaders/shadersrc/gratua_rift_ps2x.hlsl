#define GRATUA_SM30 1
#define RIFT_SURFACE_SPACE 1
#define RIFT_SURFACE_FRAME_GEOMETRY 1
#define RIFT_OPEN_SPACE_COVERAGE 1
#define RIFT_TRANSMISSION_DETAIL 1
#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"
#include "gratua_redscape_landscape.hlsl"

#define Distortion Constants0.x
#define Emission Constants0.y
#define PatternScale Constants0.z
#define Speed Constants0.w
#define Feather Constants1.x
#define Density Constants1.y
#define Membrane Constants1.z
#define DeltaTime Constants1.w
#define PatternSeed Constants2.x
#define Displacement Constants2.y
#define HistoryWeight Constants2.w
#define BoundsMin AuxParams[0].xyz
#define BoundsMax AuxParams[1].xyz
#define CameraOrigin ExtraParams[3].xyz
#define SceneDepthScale ExtraParams[3].w

static const float3 RED = float3(1.0, 0.025, 0.055);
static const float3 HOT = float3(1.0, 0.95, 0.92);
static const float3 STATIC_LOW = float3(0.38, 0.41, 0.44);
static const float3 STATIC_HIGH = float3(0.94, 0.97, 1.0);
static const float3 LUMA = float3(0.299, 0.587, 0.114);
static const int VOLUME_STEPS = 16;

float Hash(float3 p)
{
	p = frac(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return frac((p.x + p.y) * p.z);
}

float3 Flow(float3 world, float t)
{
	float3 p = (world - BoundsMin) * PatternScale * 0.018;
	return float3(
		sin(p.y * 0.8 + p.z * 0.4 - t * 2.1),
		cos(p.x * 0.7 - p.z * 0.3 + t * 1.7),
		sin(p.x * 0.4 + p.y * 0.5 - t * 2.8)
	);
}

#include "gratua_rift_field.hlsl"

float3 StaticColor(float2 pixel, float3 world, float t)
{
	float grain = Hash(float3(floor(pixel * 0.75), floor(t * 24.0)));
	float coarse = Hash(float3(floor((pixel + float2(t * 170.0, -t * 95.0)) / float2(7.0, 3.0)), floor(t * 9.0)));
	float scan = sin(pixel.y * 1.7 + t * 35.0) * 0.06;
	float sheets = sin(world.z * PatternScale * 0.08 - t * 6.0) * 0.1;
	float value = saturate(0.42 + grain * 0.44 + (coarse - 0.5) * 0.28 + scan + sheets);
	return lerp(STATIC_LOW, STATIC_HIGH, value);
}

float3 ViewRay(float2 uv)
{
	float2 ndc = uv * 2.0 - 1.0;
	return ExtraParams[0].xyz + ExtraParams[1].xyz * (ndc.x * ExtraParams[0].w)
		- ExtraParams[2].xyz * (ndc.y * ExtraParams[1].w);
}

float EdgeDistance(float3 p)
{
	float3 edge = min(p - BoundsMin, BoundsMax - p);
	return min(edge.x, min(edge.y, edge.z));
}

float SurfaceEnvelope(float2 p, float3 seed)
{
	float3 warp = RiftFieldWave(float3(p.y, p.x, p.x + p.y) * 0.71 + seed);
	p += warp.xy * 0.08 * (1.0 - saturate(p * p));
	float2 square = p * p;
	float distance = dot(square * square, 1.0 + seed.xy * 0.08);
	return 1.0 - smoothstep(0.96, 1.08, distance);
}

float SurfaceContactMask(float3 world, float3 normal, float t)
{
	float edge = EdgeDistance(world);
	if (edge <= 0.0)
	{
		return 0.0;
	}
	float3 p = (world - BoundsMin) / max(BoundsMax - BoundsMin, 0.001) * 2.0 - 1.0;
	float3 weights = pow(abs(normal), 6.0);
	weights /= max(dot(weights, 1.0), 0.0001);
	float3 seed = RiftFieldSeed();
	float contact = dot(weights, float3(SurfaceEnvelope(p.yz, seed),
		SurfaceEnvelope(p.xz, seed.yzx), SurfaceEnvelope(p.xy, seed.zxy)));
	contact *= smoothstep(0.0, max(1.0, min(Feather * 0.25, 8.0)), edge);
	return max(AnomalyEnvelope(world, t), contact) * PocketMask(world, t);
}

float SurfaceCoverage(float surface, float gap, float intensity)
{
	float opening = smoothstep(0.08, 0.28, surface) * gap;
	return saturate(max(surface, opening) * intensity);
}

float2 IntersectBox(float3 ray)
{
	float3 inverseRay = (step(0.0, ray) * 2.0 - 1.0) / max(abs(ray), 0.00001);
	float3 a = (BoundsMin - CameraOrigin) * inverseRay;
	float3 b = (BoundsMax - CameraOrigin) * inverseRay;
	float3 front = min(a, b);
	float3 back = max(a, b);
	return float2(max(front.x, max(front.y, front.z)), min(back.x, min(back.y, back.z)));
}

float SceneDepth(float2 uv)
{
	return tex2D(Tex1, uv).r * SceneDepthScale;
}

float3 ScenePosition(float2 uv)
{
	return CameraOrigin + ViewRay(uv) * SceneDepth(uv);
}

float2 ProjectPosition(float3 world)
{
	float3 delta = world - CameraOrigin;
	float depth = max(dot(delta, ExtraParams[0].xyz), 0.01);
	float2 projected = float2(dot(delta, ExtraParams[1].xyz), -dot(delta, ExtraParams[2].xyz));
	return projected / (depth * float2(ExtraParams[0].w, ExtraParams[1].w)) * 0.5 + 0.5;
}

float FractureCell(float3 world, out float3 pivot, out float key)
{
	float unit = 96.0 / PatternScale;
	float3 p = (world - BoundsMin) / unit;
	float3 base = floor(p);
	float first = 100.0;
	float second = 100.0;
	pivot = world;
	key = 0.0;

	[loop]
	for (int index = 0; index < 27; index++)
	{
		float3 cell = base + float3(fmod(index, 3), fmod(floor(index / 3.0), 3), floor(index / 9.0)) - 1.0;
		float3 random = float3(Hash(cell + PatternSeed * 0.013), Hash(cell.yzx + 43.7 + PatternSeed * 0.017),
			Hash(cell.zxy + 97.3 + PatternSeed * 0.019));
		float3 site = cell + 0.15 + random * 0.7;
		float distance = dot(site - p, site - p);

		if (distance < first)
		{
			second = first;
			first = distance;
			pivot = BoundsMin + site * unit;
			key = random.x;
		}
		else
		{
			second = min(second, distance);
		}
	}

	return (sqrt(second) - sqrt(first)) * unit;
}

void SurfaceFrame(float3 normal, out float3 tangent, out float3 vertical)
{
	float3 reference = abs(normal.z) < 0.85 ? float3(0.0, 0.0, 1.0) : float3(0.0, 1.0, 0.0);
	tangent = normalize(cross(reference, normal));
	vertical = cross(normal, tangent);
}

float3 DisplaceGeometry(float3 world, float3 pivot, float3 normal, float key, float t)
{
	float amount = max(Displacement, 0.0);
	float phase = key * 6.28318;
	float unit = 96.0 / PatternScale;
	float3 tangent, vertical;
	SurfaceFrame(normal, tangent, vertical);
	pivot -= normal * dot(pivot - world, normal);
	float3 local = world - pivot;
	float2 plane = float2(dot(local, tangent), dot(local, vertical));
	float hinge = sin(t * 1.17 + phase) * amount * 0.32;
	float2 turn = float2(sin(hinge), cos(hinge));
	float2 folded = float2(plane.x * turn.y - plane.y * turn.x, plane.x * turn.x + plane.y * turn.y);
	folded.x += sin(plane.y / unit * 2.6 + t * 1.9 + phase) * amount * unit * 0.16;
	folded.y *= 1.0 + sin(t * 1.41 + phase) * amount * 0.12;
	folded += Flow(world, t * 0.65).xy * amount * unit * (0.12 + key * 0.12);
	float peel = (sin(t * 1.63 + phase) * 0.14 + sin(plane.y / unit * 2.6 + t * 1.9 + phase) * 0.07) * amount * unit;
	return pivot + tangent * folded.x + vertical * folded.y + normal * peel;
}

float2 DisplacementUV(float2 uv, float3 world, float3 pivot, float3 normal, float key, float t, out float sourceWeight)
{
	float amount = max(Displacement, 0.0);
	float3 shifted = DisplaceGeometry(world, pivot, normal, key, t);
	float2 offset = (ProjectPosition(shifted) - ProjectPosition(world)) / TexBaseSize;
	float magnitude = length(offset);
	float phase = key * 6.28318 + t * 0.67;
	float2 direction = magnitude > 0.001 ? offset / max(magnitude, 0.001) : float2(cos(phase), sin(phase));
	float minimum = amount * 2.5;
	float maximum = amount * 76.0;
	offset = direction * clamp(magnitude, minimum, maximum);
	float2 candidate = clamp(uv + offset * TexBaseSize, TexBaseSize * 0.5, 1.0 - TexBaseSize * 0.5);
	float2 clipped = (candidate - uv) / TexBaseSize;
	if (length(clipped) < minimum * 0.5)
	{
		candidate = clamp(uv - offset * TexBaseSize, TexBaseSize * 0.5, 1.0 - TexBaseSize * 0.5);
	}
	float sampledDepth = SceneDepth(candidate);
	float3 source = CameraOrigin + ViewRay(candidate) * sampledDepth;
	float worldDepth = dot(world - CameraOrigin, ExtraParams[0].xyz);
	float tolerance = max(24.0, length(shifted - world) * 0.65);
	sourceWeight = step(0.0, EdgeDistance(source)) * smoothstep(worldDepth - tolerance, worldDepth - tolerance * 0.4, sampledDepth);
	float unit = 96.0 / PatternScale;
	float planeError = abs(dot(source - world, normal));
	sourceWeight *= 1.0 - smoothstep(max(4.0, unit * 0.08), max(8.0, unit * 0.2), planeError);
	return candidate;
}

float3 DuskBackdrop(float3 world, float3 ray, float t)
{
	float3 sunDirection = float3(-0.81887137, -0.57337988, 0.02617695);
	return saturate(RedscapeLandscape(ray, sunDirection, t,
		float4(0.55, 0.5, 0.6, 0.7), float3(0.10, 1.0, 0.6)));
}

float3 TransmissionDetail(float3 world, float3 normal, float key, float t, float footprint)
{
	float3 tangent, vertical;
	SurfaceFrame(normal, tangent, vertical);
	float3 delta = world - BoundsMin;
	float2 p = float2(dot(delta, tangent), dot(delta, vertical)) * PatternScale;
	float2 block = floor(p / float2(64.0, 32.0));
	float2 local = frac(p / float2(64.0, 32.0)) * float2(64.0, 32.0);
	float signal = Hash(float3(block, PatternSeed * 0.019));
	float aa = clamp(footprint * PatternScale * 0.4, 0.35, 1.8);
	float corner = min(abs(local.x - 12.0), abs(local.y - 20.0));
	float wire = (1.0 - smoothstep(0.45, 0.45 + aa, corner))
		* step(8.0, local.x) * step(local.x, 51.0) * step(6.0, local.y) * step(local.y, 25.0);
	float notch = abs(frac(local.x / 6.0) - 0.5) * 6.0;
	float glyph = (1.0 - smoothstep(0.4, 0.4 + aa, abs(local.y - 27.0)))
		* step(0.9, notch) * step(20.0, local.x) * step(local.x, 43.0);
	float pulse = 0.25 + 0.75 * pow(saturate(0.5 + 0.5 * sin(p.y * 0.11 - t * 5.0 + signal * 9.0)), 3.0);
	float tape = (1.0 - smoothstep(1.0, 2.5 + aa, abs(local.y - 9.0)))
		* step(0.73, signal) * smoothstep(0.1, 0.5, frac(t * 0.8 + signal * 4.0));
	float chase = exp2(-abs(frac(p.x / 96.0 - t * 0.65 + key) - 0.5) * 36.0);
	return float3(tape, max(wire, glyph) * step(0.36, signal) * pulse, wire * chase);
}

float4 TearRebar(float3 world, float3 ray, float3 normal, float t)
{
	float3 direction = normalize(ray);
	float facing = max(-dot(direction, normal), 0.04);
	float3 tangent, vertical;
	SurfaceFrame(normal, tangent, vertical);
	float3 delta = world - BoundsMin;
	float2 origin = float2(dot(delta, tangent), dot(delta, vertical));
	float2 slope = float2(dot(direction, tangent), dot(direction, vertical)) / facing;
	float coverage = 0.0;
	[unroll]
	for (int layer = 0; layer < 3; layer++)
	{
		float2 p = (origin + slope * (18.0 + layer * 32.0)) * PatternScale;
		p.x += sin(t * 0.7 + layer * 1.8) * 2.0;
		float2 cell = floor(p / float2(72.0, 96.0));
		float2 local = (frac(p / float2(72.0, 96.0)) - 0.5) * float2(72.0, 96.0);
		float seed = Hash(float3(cell, PatternSeed * 0.013 + layer * 17.0));
		float aa = clamp(max(length(ddx(p)), length(ddy(p))) * 0.6, 0.4, 2.4);
		float upright = (1.0 - smoothstep(0.6, 0.6 + aa, abs(local.x)))
			* step(0.62, seed) * (1.0 - smoothstep(19.0, 29.0, abs(local.y)));
		float crossbar = (1.0 - smoothstep(0.6, 0.6 + aa, abs(local.y + 15.0)))
			* step(0.84, seed) * (1.0 - smoothstep(17.0, 27.0, abs(local.x)));
		coverage = max(coverage, max(upright, crossbar) * (0.88 - layer * 0.17));
	}
	return float4(HOT * (0.68 + 0.12 * sin(world.z * 0.045 - t * 2.0)), coverage);
}

float3 CrackEnvironment(float3 world, float3 ray, float3 normal, float t)
{
	float3 landscape = DuskBackdrop(world, ray, t);
	float4 rebar = TearRebar(world, ray, normal, t);
	return lerp(landscape, rebar.rgb, rebar.a);
}

float4 MarchAnomaly(float3 ray, float entry, float exit, float t)
{
	float stride = (exit - entry) / VOLUME_STEPS;
	float mass = 0.0;
	float traces = 0.0;
	float first = exit;
	float peak = 0.0;

	[loop]
	for (int index = 0; index < VOLUME_STEPS; index++)
	{
		float travel = entry + (index + 0.5) * stride;
		float3 p = CameraOrigin + ray * travel;
		float weight = AnomalyMask(p, t);
		float3 q = (p - BoundsMin) * PatternScale * 0.045 + Flow(p, t) * 0.7;
		float branch = abs(sin(q.x + q.y * 0.63) + sin(q.z - q.y * 0.41) * 0.65);
		float chase = pow(saturate(0.5 + 0.5 * sin(q.z * 1.7 - t * 7.0 + PatternSeed)), 4.0);
		traces = max(traces, exp2(-branch * 45.0) * weight * (0.25 + chase * 0.75));
		mass += weight;
		peak = max(peak, weight);
		first = weight > 0.05 ? min(first, travel) : first;
	}

	return float4(mass * stride * length(ray), traces, first, peak);
}

float2 SceneMotion(float2 center, float2 stride, out float3 residual)
{
	float3 current = tex2D(TexBase, center).rgb;
	float3 previous = tex2D(Tex3, center).rgb;
	float left = dot(tex2D(Tex3, saturate(center - float2(stride.x, 0.0))).rgb, LUMA);
	float right = dot(tex2D(Tex3, saturate(center + float2(stride.x, 0.0))).rgb, LUMA);
	float top = dot(tex2D(Tex3, saturate(center - float2(0.0, stride.y))).rgb, LUMA);
	float bottom = dot(tex2D(Tex3, saturate(center + float2(0.0, stride.y))).rgb, LUMA);
	float2 gradient = float2(right - left, bottom - top) * 0.5;
	residual = current - previous;
	return clamp(gradient * dot(residual, LUMA) / (dot(gradient, gradient) + 0.002), -3.0, 3.0) * stride;
}

float3 Datamosh(float2 uv, float2 displacedUV, float3 world, float3 fresh, float3 snow, float t)
{
	if (HistoryWeight <= 0.0)
	{
		return fresh;
	}

	float2 blockSize = float2(48.0, 24.0);
	float2 block = floor(uv / (TexBaseSize * blockSize));
	float2 center = clamp((block + 0.5) * blockSize * TexBaseSize, TexBaseSize, 1.0 - TexBaseSize);
	float key = Hash(float3(block, 17.0));
	float clock = t * 0.72 + key * 3.0;
	float epoch = floor(clock);
	float hold = smoothstep(0.035, 0.11, frac(clock));
	float3 residual;
	float2 motion = SceneMotion(center, TexBaseSize * 12.0, residual);
	float2 drift = float2(Hash(float3(block, epoch)) - 0.5, Hash(float3(block.yx, epoch + 91.0)) - 0.5);
	float2 wind = Flow(world, t).xy;
	float frameScale = clamp(DeltaTime * 60.0, 0.0, 8.0);
	float2 advection = (drift * 11.0 + wind * 3.5) * TexBaseSize * frameScale * Speed * Distortion;
	float2 fracture = clamp(displacedUV - uv, -TexBaseSize * 24.0, TexBaseSize * 24.0);
	float2 historyUV = clamp(uv + motion + advection + fracture * 0.35, TexBaseSize, 1.0 - TexBaseSize);
	float rowKey = Hash(float3(floor(block.y * 0.25), epoch, 51.0));
	float tear = smoothstep(0.73, 0.82, rowKey);
	float2 stripUV = clamp(historyUV + float2((rowKey - 0.5) * 90.0 * TexBaseSize.x * Distortion, 0.0), TexBaseSize, 1.0 - TexBaseSize);
	float3 memory = tex2D(Tex2, historyUV).rgb;
	float3 strip = tex2D(Tex2, stripUV).rgb;
	memory = lerp(memory, float3(strip.r, memory.g, strip.b), tear * 0.8);
	memory = floor(saturate(memory + residual * 0.35) * 31.0 + 0.5) / 31.0;
	float memoryLuma = dot(memory, LUMA);
	memory = lerp(memoryLuma.xxx, memory, 0.15);
	memory = max(memory, snow * 0.28);
	float retention = HistoryWeight * hold * saturate(0.6 + Distortion * 0.6);
	float3 result = lerp(fresh, memory, retention);
	float refreshGrain = Hash(float3(floor(uv / TexBaseSize), floor(t * 24.0))) - 0.5;
	return result + refreshGrain * 0.065 * retention;
}

float4 main(PS_INPUT input) : COLOR
{
	float2 uv = (input.pos + 0.5) * TexBaseSize;
	float4 clean = tex2D(TexBase, uv);
	float3 ray = ViewRay(uv);
	float depth = SceneDepth(uv);
	float2 interval = IntersectBox(ray);
	float entry = max(interval.x, 0.0);
	float exit = min(interval.y, depth);
	float thickness = max(exit - entry, 0.0);
	float3 world = CameraOrigin + ray * depth;
	float footprint = max(length(ddx(world)), length(ddy(world)));
	float3 normal = cross(ddx(world), ddy(world));
	normal *= rsqrt(max(dot(normal, normal), 0.0001));
	normal *= dot(normal, ray) > 0.0 ? -1.0 : 1.0;

	if (thickness <= 0.0 || GIntensity <= 0.0)
	{
		return clean;
	}

	float t = fmod(GTime * Speed, 4096.0);
	float surface = SurfaceContactMask(world, normal, t);
	bool inside = EdgeDistance(world) >= 0.0;

	if (inside && surface <= 0.001)
	{
		return clean;
	}

	float4 volume = MarchAnomaly(ray, entry, exit, t);

	if (max(surface, volume.w) <= 0.001)
	{
		return clean;
	}

	float3 boundary = CameraOrigin + ray * volume.z;
	float3 hitPosition = inside ? world : boundary;
	float3 pivot;
	float key;
	float fracture = FractureCell(hitPosition, pivot, key);
	float cycle = sin(t * 2.3 + key * 6.28318);
	float sourceWeight;
	float2 sampleUV = DisplacementUV(uv, hitPosition, pivot, normal, key, t, sourceWeight);
	float3 snow = StaticColor(input.pos, hitPosition, t);
	float3 environment = DuskBackdrop(hitPosition, ray, t);
	float opening = (1.1 + Displacement * (3.0 + key * 5.0) * (0.7 + cycle * 0.3)) / PatternScale;
	float aa = clamp(footprint * 0.22, 0.3, 1.6);
	float split = 1.0 - smoothstep(opening, opening + aa * 2.0, fracture);
	float gap = max(split, 1.0 - sourceWeight);
	if (inside && gap > 0.01)
	{
		environment = CrackEnvironment(hitPosition, ray, normal, t);
	}
	float3 warped = lerp(environment, tex2D(TexBase, sampleUV).rgb, sourceWeight);
	float scar = abs(fracture - opening);
	float core = exp2(-scar / max(aa, 0.5));
	float halo = exp2(-scar * PatternScale * 0.14);
	float pulse = 0.65 + 0.35 * sin(hitPosition.z * 0.055 - t * 8.0 + key * 6.0);
	float3 detail = TransmissionDetail(hitPosition, normal, key, t, footprint);
	float3 interior = lerp(environment, snow, 0.035);
	float3 fresh = lerp(warped, interior, split * 0.96);
	fresh = lerp(fresh, snow, (0.09 + detail.x * 0.36) * (1.0 - split * 0.65));
	float3 body = Datamosh(uv, sampleUV, hitPosition, fresh, snow, t);
	body = lerp(body, fresh, 0.48 + split * 0.42);
	body = lerp(body, interior, gap * 0.95);
	body += (HOT * core * 0.72 + RED * halo * 0.10) * Emission * pulse;
	body += HOT * (detail.y * 0.48 + detail.z * 0.38) * Emission * (1.0 - gap);
	body += HOT * volume.y * Emission * 0.56;
	float air = saturate(Density * volume.w * 0.018 + Membrane * volume.y * 0.28);
	float coverage = inside ? SurfaceCoverage(surface, gap, GIntensity) : saturate(air * GIntensity);
	return float4(lerp(clean.rgb, saturate(body), coverage), clean.a);
}
