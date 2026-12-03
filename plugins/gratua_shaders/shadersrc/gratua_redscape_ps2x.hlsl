// L14 gratua_redscape - the antiforce trip: somewhere else entirely.
// Not a grade, and no longer a flat backdrop. Every pixel builds a real VIEW
// RAY from the camera basis, so the world it paints is anchored in 3D: the
// sun keeps its bearing, the horizon stays level when you look up, and
// turning your head pans across the sea instead of dragging it with you.
//
// What survives of the real scene is only its NEAR geometry, punched out as
// flat black silhouettes with a thin bone rim - the framebuffer's alpha is a
// depth key (measured: 1.0 far, ~0.4 on the near viewmodel).
//
// PALETTE: schema red (223,62,50) and bone (242,221,214) over near-black
// maroon. `heat` decides how hard the horizon burns toward bone.
//
// Constant map:
//   c0: fog, fogBank, sunSize, seaScale
//   c1: cloudAmount, drift, silhouette, silDepth
//   c2: flash, grain, vignette, bands
//   c3: heat, rimGlow, time, intensity
//
// Matrix constants (Lua writes COLUMNS via SetUnpacked):
//   ExtraParams[0] ($viewprojmat) camera forward xyz, tan(halfFovX) in w
//   ExtraParams[1]                camera right   xyz, tan(halfFovY) in w
//   ExtraParams[2]                camera up      xyz
//   ExtraParams[3]                sun direction  xyz (world, unit)
//
// The sun's bearing and elevation are Lua-side specials, not constants: the
// pass folds them into that direction vector, so the shader only ever asks
// "how far is this pixel from the sun", never "where is it on screen".

#define GRATUA_SM30 1

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"
#include "gratua_redscape_landscape.hlsl"

#define PFog        Constants0.x
#define PFogBank    Constants0.y
#define PSunSize    Constants0.z
#define PSeaScale   Constants0.w
#define PCloud      Constants1.x
#define PDrift      Constants1.y
#define PSil        Constants1.z
#define PSilDepth   Constants1.w
#define PFlash      Constants2.x
#define PGrain      Constants2.y
#define PVignette   Constants2.z
#define PBands      Constants2.w
#define PHeat       Constants3.x
#define PRimGlow    Constants3.y

float SilMask(float2 px, float2 res)
{
	float a = tex2D(TexBase, saturate((px + 0.5) / res)).a;
	return 1.0 - smoothstep(PSilDepth, PSilDepth + 0.08, a);
}

float4 main(PS_INPUT i) : COLOR
{
	float2 res = float2(
		TexBaseSize.x > 0.0 ? 1.0 / TexBaseSize.x : 1920.0,
		TexBaseSize.y > 0.0 ? 1.0 / TexBaseSize.y : 1080.0);

	float2 px = i.pos;
	float2 uv = saturate((px + 0.5) / res);
	float3 clean = tex2D(TexBase, uv).rgb;

	// --- the view ray -------------------------------------------------------
	// ndc.y is negated because VPOS grows downward while camera up is up
	float2 ndc = (uv - 0.5) * 2.0;

	float3 fwd = ExtraParams[0].xyz;
	float3 rgt = ExtraParams[1].xyz;
	float3 upv = ExtraParams[2].xyz;
	float3 sunDir = ExtraParams[3].xyz;

	float3 dir = normalize(fwd
		+ rgt * (ndc.x * ExtraParams[0].w)
		- upv * (ndc.y * ExtraParams[1].w));

	float elev = asin(clamp(dir.z, -1.0, 1.0));
	float t = GTime * PDrift;
	float3 col = RedscapeLandscape(dir, sunDir, t,
		float4(PFog, PFogBank, PCloud, PHeat), float3(PSunSize, PSeaScale, PRimGlow));

	// --- what is left of the real world -------------------------------------
	float mask = SilMask(px, res);

	float m1 = SilMask(px + float2(2.0, 0.0), res);
	float m2 = SilMask(px - float2(2.0, 0.0), res);
	float m3 = SilMask(px + float2(0.0, 2.0), res);
	float m4 = SilMask(px - float2(0.0, 2.0), res);
	float rim = saturate(abs(mask * 4.0 - (m1 + m2 + m3 + m4)));

	col = lerp(col, float3(0.0, 0.0, 0.0), mask * PSil);
	col += kBone * rim * PSil * PRimGlow * 0.55;

	// --- the film -----------------------------------------------------------
	// bands ride ELEVATION now, so they stay level with the world horizon
	float bandv = 0.5 + 0.5 * sin(elev * 46.0 + t * 0.6);
	col *= 1.0 - PBands * 0.35 * smoothstep(0.35, 1.0, bandv);

	float flash = step(0.988, gHash21(float2(floor(GTime * 11.0), 5.13))) * PFlash;
	col = lerp(col, kBone, flash * 0.8);

	float g = gHash21(px * 0.913 + frac(GTime) * 71.3) - 0.5;
	col += g * PGrain * 0.14;

	float aspect = res.x / res.y;
	float2 vd = (uv - 0.5) * float2(aspect, 1.0);
	col *= lerp(1.0, saturate(1.0 - pow(length(vd) * 1.25, 3.0)), PVignette);

	return float4(lerp(clean, saturate(col), GIntensity), 1.0);
}
