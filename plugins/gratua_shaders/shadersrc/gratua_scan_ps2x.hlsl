// L18 gratua_scan - the sweep and what it finds.
// A utility pass: a ping expands from a point in the world and everything it
// crosses is bracketed on screen, through walls, because this draws over the
// finished frame rather than into the scene. Two parts, one draw:
//   - the sweep front, a ring expanding from the ping's screen position
//   - up to eight target brackets, hexagons in the schema's own language,
//     which brighten as the front passes their distance and then fade
//
// Lua owns the world maths (how far the front has travelled, which targets it
// has reached) and hands this pass pure screen coordinates, so the shader
// stays a compositor and nothing here needs a depth buffer.
//
// PALETTE: schema red and bone. `ember` dials the red out to neutral; no hue
// wheel. `tintScene` optionally sinks the world a little so brackets read.
//
// Requires $vertextransform 1 (ix.shader screen units set it); coordinates
// come from VPOS.
//
// Constant map:
//   c0: ringWidth, ringGain, markerGain, markerRing
//   c1: ember, grain, tintScene, count
//   c2: ringX, ringY, ringRadius, ringFade
//   c3: coreGain, (spare), time, intensity
//
// Matrix constants (Lua writes COLUMNS via SetUnpacked):
//   ExtraParams[0..3] ($viewprojmat)    targets 0..3
//   AuxParams[0..3]   ($invviewprojmat) targets 4..7
//   each column = (screen x px, screen y px, bracket radius px, strength)

#define GRATUA_SM30 1

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PRingWidth  Constants0.x
#define PRingGain   Constants0.y
#define PMarkerGain Constants0.z
#define PMarkerRing Constants0.w
#define PEmber      Constants1.x
#define PGrain      Constants1.y
#define PTintScene  Constants1.z
#define PCount      Constants1.w
#define PRingX      Constants2.x
#define PRingY      Constants2.y
#define PRingRadius Constants2.z
#define PRingFade   Constants2.w
#define PCoreGain   Constants3.x

static const float3 kLumW = float3(0.30, 0.59, 0.11);
static const float3 kRed  = float3(0.875, 0.243, 0.196); // schema red
static const float3 kBone = float3(0.949, 0.867, 0.839); // schema tx

// Distance from a pointy-top hexagon's centre; 0.5 at the edge midpoints.
float HexDist(float2 p)
{
	p = abs(p);
	return max(dot(p, float2(0.5, 0.8660254)), p.x);
}

// One target bracket: a hexagon outline with a soft core. A zero radius marks
// an empty slot. Indices stay literal - ps_3_0 cannot index constant registers.
float MarkerTerm(float2 px, float4 m)
{
	float live = step(0.5, m.z);
	float2 q = (px - m.xy) / max(m.z, 1.0);

	float hd = HexDist(q);
	float ring = smoothstep(max(PMarkerRing, 0.001), 0.0, abs(hd - 0.5));
	float core = exp(-dot(q, q) * 3.2) * PCoreGain;

	return (ring + core) * m.w * live;
}

float4 main(PS_INPUT i) : COLOR
{
	float2 res = float2(
		TexBaseSize.x > 0.0 ? 1.0 / TexBaseSize.x : 1920.0,
		TexBaseSize.y > 0.0 ? 1.0 / TexBaseSize.y : 1080.0);

	float2 px = i.pos;
	float3 scene = tex2D(TexBase, saturate((px + 0.5) / res)).rgb;

	// the sweep front: a ring expanding from the ping's screen position
	float d = abs(length(px - float2(PRingX, PRingY)) - PRingRadius);
	float front = smoothstep(max(PRingWidth, 0.001), 0.0, d) * PRingFade * PRingGain;

	// target brackets, drawn over everything so walls do not hide them
	float marks =
		  MarkerTerm(px, ExtraParams[0]) + MarkerTerm(px, ExtraParams[1])
		+ MarkerTerm(px, ExtraParams[2]) + MarkerTerm(px, ExtraParams[3])
		+ MarkerTerm(px, AuxParams[0])   + MarkerTerm(px, AuxParams[1])
		+ MarkerTerm(px, AuxParams[2])   + MarkerTerm(px, AuxParams[3]);

	marks = saturate(marks * PMarkerGain);

	float total = saturate(front + marks);
	if (total <= 0.002 && PTintScene <= 0.001) { return float4(scene, 1.0); }

	// sink the world a little while a scan is up, so the read is unambiguous
	float lum = dot(scene, kLumW);
	float3 col = lerp(scene, lum.xxx * 0.55, saturate(PTintScene) * saturate(PRingFade + marks));

	float3 tint = lerp(kBone, kRed, saturate(PEmber));

	// the front is a thin hot line; brackets are the same colour but steadier
	col += tint * front * 0.85;
	col = lerp(col, tint, marks * 0.55);
	col += tint * marks * 0.35;

	float g = gHash21(px * 0.83 + frac(GTime) * 29.7) - 0.5;
	col += g * PGrain * total * 0.1;

	return float4(lerp(scene, saturate(col), GIntensity), 1.0);
}
