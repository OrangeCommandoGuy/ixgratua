#define GRATUA_SM30
#include "gratua_common.hlsl"

#define PMode Constants0.x
#define PSize Constants0.y
#define PStrength Constants0.z
#define PSplit Constants0.w
#define PClarity Constants1.x
#define PSharpen Constants1.y
#define PVignette Constants1.z
#define PVignetteMidpoint Constants1.w
#define PVignetteFeather Constants2.x
#define PGrain Constants2.y
#define PGrainSize Constants2.z
#define PTime Constants2.w
#define PAspect Constants3.x
#define PSourceWidth Constants3.y
#define PSourceHeight Constants3.z

static const float ATLAS_SIZE = 512.0;
static const float TILE_SIZE = 64.0;
static const float TILES_PER_ROW = 8.0;

float3 gradeLookup(float3 value)
{
	float3 p = saturate(value) * (PSize - 1.0);
	float z0 = floor(p.b);
	float z1 = min(z0 + 1.0, PSize - 1.0);
	float2 tile0 = float2(fmod(z0, TILES_PER_ROW), floor(z0 / TILES_PER_ROW));
	float2 tile1 = float2(fmod(z1, TILES_PER_ROW), floor(z1 / TILES_PER_ROW));
	float2 xy = p.rg + 0.5;
	float3 a = tex2D(Tex1, (tile0 * TILE_SIZE + xy) / ATLAS_SIZE).rgb;
	float3 b = tex2D(Tex1, (tile1 * TILE_SIZE + xy) / ATLAS_SIZE).rgb;
	return lerp(a, b, frac(p.b));
}

float gradeNoise(float2 p)
{
	float3 q = frac(float3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return frac((q.x + q.y) * q.z);
}

float4 main(PS_INPUT_V i) : COLOR
{
	float2 uv = saturate(i.uv);
	float4 source = tex2D(TexBase, uv);
	if (PMode < 0.5 || PStrength <= 0.0)
		return source;
	if (PMode > 1.5 && uv.x < PSplit)
		return source;

	float3 color = source.rgb;
	float2 pixel = 1.0 / max(float2(PSourceWidth, PSourceHeight), 1.0);
	if (abs(PClarity) + PSharpen > 0.0001)
	{
		float3 nearBlur = tex2D(TexBase, saturate(uv + float2(pixel.x, 0.0))).rgb;
		nearBlur += tex2D(TexBase, saturate(uv - float2(pixel.x, 0.0))).rgb;
		nearBlur += tex2D(TexBase, saturate(uv + float2(0.0, pixel.y))).rgb;
		nearBlur += tex2D(TexBase, saturate(uv - float2(0.0, pixel.y))).rgb;
		nearBlur *= 0.25;
		color += (source.rgb - nearBlur) * PSharpen * 1.5;
		float2 broad = pixel * 8.0;
		float3 broadBlur = tex2D(TexBase, saturate(uv + broad)).rgb;
		broadBlur += tex2D(TexBase, saturate(uv - broad)).rgb;
		broadBlur += tex2D(TexBase, saturate(uv + float2(broad.x, -broad.y))).rgb;
		broadBlur += tex2D(TexBase, saturate(uv + float2(-broad.x, broad.y))).rgb;
		broadBlur *= 0.25;
		float lum = dot(source.rgb, float3(0.2126, 0.7152, 0.0722));
		color += (source.rgb - broadBlur) * PClarity * (4.0 * lum * (1.0 - saturate(lum)));
	}
	color = gradeLookup(color);
	float2 centered = (uv - 0.5) * float2(PAspect, 1.0);
	float radius = length(centered) / max(length(float2(PAspect, 1.0)) * 0.5, 0.001);
	float vignette = smoothstep(PVignetteMidpoint * (1.0 - PVignetteFeather),
		min(1.5, PVignetteMidpoint + PVignetteFeather * 0.5), radius);
	color += PVignette > 0.0 ? -color * PVignette * vignette : (1.0 - color) * (-PVignette) * vignette;
	if (PGrain > 0.0)
	{
		float2 cell = floor(uv * float2(PSourceWidth, PSourceHeight) / max(PGrainSize, 0.5));
		float noise = gradeNoise(cell + floor(PTime * 24.0) * float2(13.0, 37.0)) - 0.5;
		color += noise * PGrain * 0.12;
	}
	return float4(lerp(source.rgb, color, PStrength), source.a);
}
