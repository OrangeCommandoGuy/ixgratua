// L16 gratua_haze - refraction shimmer over the live frame.
// One screen pass serves every heat source in view: callers register emitters
// for the frame (ix.shader.haze.Add) and the library projects them to screen
// and packs up to eight into the matrix constants. Each emitter warps the
// framebuffer around itself with turbulence that DRIFTS UPWARD, so fires,
// engine wash and explosion afterheat all read as rising air rather than a
// wobbling texture. An ambient term shimmers the whole frame for hot rooms.
//
// This is refraction, not colour: the only tint is an optional sub-pixel
// chromatic split, which is physical dispersion rather than a hue effect, so
// the schema's black/grey/red palette is untouched.
//
// Requires $vertextransform 1 (ix.shader screen units set it); coordinates
// come from VPOS.
//
// Constant map:
//   c0: strength, scale, speed, rise
//   c1: ambient, ambientScale, chroma, count
//   c2: falloff, softness, shimmer, (spare)
//   c3: (spare), (spare), time, intensity
//
// Matrix constants (Lua writes COLUMNS via SetUnpacked):
//   ExtraParams[0..3] ($viewprojmat)    emitters 0..3
//   AuxParams[0..3]   ($invviewprojmat) emitters 4..7
//   each column = (screen x px, screen y px, radius px, strength)

#define GRATUA_SM30 1

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PStrength     Constants0.x
#define PScale        Constants0.y
#define PSpeed        Constants0.z
#define PRise         Constants0.w
#define PAmbient      Constants1.x
#define PAmbientScale Constants1.y
#define PChroma       Constants1.z
#define PCount        Constants1.w
#define PFalloff      Constants2.x
#define PSoftness     Constants2.y
#define PShimmer      Constants2.z

// Turbulence sampled at a point, drifting upward over time. Two octaves are
// enough for air; the second is offset so the field never mirrors itself.
float2 Turbulence(float2 px, float scale, float t)
{
	float2 q = px * scale;
	float2 drift = float2(t * PSpeed * 0.15, -t * PRise);

	float a = gFbm2(q + drift);
	float b = gFbm2(q * 1.9 + drift * 1.4 + float2(37.2, 11.7));

	return float2(a - 0.5, b - 0.5) * 2.0;
}

// One emitter's contribution. A zero radius marks an empty slot, so the
// unused columns cost a multiply and nothing else. Indices stay literal:
// ps_3_0 cannot index constant registers.
float EmitterWeight(float2 px, float4 e)
{
	float live = step(0.5, e.z);
	float d = length(px - e.xy) / max(e.z, 1.0);

	// soft core, soft edge - a hard rim would read as a bubble
	float w = 1.0 - smoothstep(1.0 - PSoftness, 1.0, saturate(d));

	return pow(saturate(w), max(PFalloff, 0.01)) * e.w * live;
}

float4 main(PS_INPUT i) : COLOR
{
	float2 res = float2(
		TexBaseSize.x > 0.0 ? 1.0 / TexBaseSize.x : 1920.0,
		TexBaseSize.y > 0.0 ? 1.0 / TexBaseSize.y : 1080.0);

	float2 px = i.pos;
	float3 clean = tex2D(TexBase, saturate((px + 0.5) / res)).rgb;

	// how much shimmer this pixel sits in, summed over the live emitters
	float heat =
		  EmitterWeight(px, ExtraParams[0]) + EmitterWeight(px, ExtraParams[1])
		+ EmitterWeight(px, ExtraParams[2]) + EmitterWeight(px, ExtraParams[3])
		+ EmitterWeight(px, AuxParams[0])   + EmitterWeight(px, AuxParams[1])
		+ EmitterWeight(px, AuxParams[2])   + EmitterWeight(px, AuxParams[3]);

	heat = saturate(heat);

	// the ambient field uses its own, much broader scale so a hot room
	// shimmers without looking like eight overlapping emitters
	float2 warp = Turbulence(px, PScale, GTime) * heat
		+ Turbulence(px + float2(91.3, 17.7), PAmbientScale, GTime) * PAmbient;

	float total = saturate(heat + PAmbient);
	if (total <= 0.001) { return float4(clean, 1.0); }

	// rising air displaces more horizontally than vertically
	float2 offset = warp * PStrength * float2(1.0, 0.65);

	float2 sampleAt = px + offset;
	float3 col;

	// dispersion: the two edges of the bent ray land a fraction apart
	float split = PChroma * total;
	col.r = tex2D(TexBase, saturate((sampleAt + offset * split + 0.5) / res)).r;
	col.g = tex2D(TexBase, saturate((sampleAt + 0.5) / res)).g;
	col.b = tex2D(TexBase, saturate((sampleAt - offset * split + 0.5) / res)).b;

	// a faint luminance ripple sells the density change in the air itself
	col *= 1.0 + (warp.y * 0.5) * PShimmer * total;

	return float4(lerp(clean, saturate(col), GIntensity), 1.0);
}
