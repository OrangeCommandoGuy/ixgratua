// L3 gratua_cone - volumetric projection cone.
// One cone mesh with a real exponential density profile, replacing the
// twelve scaled-and-faded copies the propagandor rebuilds on the CPU.
//
// The mesh is a hollow LATERAL SURFACE, and shading it purely along its axis
// is what made it read as a flat cardboard cone: every pixel of the visible
// half got the same density, so there was no core and no silhouette. The fix
// is to recover the missing dimension analytically - measure how close the
// pixel's own view ray passes to the cone's axis, and treat the resulting
// chord as the depth of medium that ray crossed. Bright down the middle,
// falling away to the edges, which is what a shaft of lit dust actually does.
//
// UV contract from the mesh builder: u around the cone (0..1), v along the
// axis (0 apex, 1 base).
//
// Constant map:
//   c0: axialFalloff, edgeSoft, densityGain, noiseAmount
//   c1: noiseScaleU, noiseScaleV, scroll, scanDensity
//   c2: scanStrength, scanScroll, flickerRate, flickerDepth
//   c3: rampEnable, core, time, intensity
//
// Matrix constants (Lua writes COLUMNS via SetUnpacked):
//   ExtraParams[0] ($viewprojmat)    cone apex xyz, base radius in w
//   ExtraParams[1]                   cone axis xyz (unit), length in w
//   AuxParams[0]   ($invviewprojmat) eye position, world space

#define GRATUA_SM30 1

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PAxialFall  Constants0.x
#define PEdgeSoft   Constants0.y
#define PDensity    Constants0.z
#define PNoiseAmt   Constants0.w
#define PNoiseSclU  Constants1.x
#define PNoiseSclV  Constants1.y
#define PScroll     Constants1.z
#define PScanDens   Constants1.w
#define PScanStr    Constants2.x
#define PScanScroll Constants2.y
#define PFlickRate  Constants2.z
#define PFlickDepth Constants2.w
#define PRampOn     Constants3.x
#define PCore       Constants3.y

float4 main(PS_INPUT_V i) : COLOR
{
	float axial = i.uv.y;

	// light dies exponentially along the cone, and the open end fades out
	// instead of ending on a hard rim
	float density = exp2(-axial * PAxialFall) * PDensity;
	density *= 1.0 - smoothstep(1.0 - max(PEdgeSoft, 0.0001), 1.0, axial);

	// --- the missing dimension ----------------------------------------------
	// Closest approach between this pixel's view ray and the cone's axis. Both
	// are lines, so the separation is the projection of the apex offset onto
	// their common perpendicular; when they are near-parallel that perpendicular
	// collapses and the point-to-axis distance is the honest answer instead.
	float3 apex = ExtraParams[0].xyz;
	float3 axis = ExtraParams[1].xyz;
	float baseRadius = max(ExtraParams[0].w, 0.001);

	float3 W = normalize(i.mpos - AuxParams[0].xyz);
	float3 perp = cross(W, axis);
	float perpLen = length(perp);
	float3 toApex = apex - AuxParams[0].xyz;

	float offAxis = perpLen > 0.0015
		? abs(dot(toApex, perp)) / perpLen
		: length(cross(toApex, axis));

	// the chord that ray cuts through the cone at this radius: 1 dead centre,
	// 0 where it only grazes the surface
	float radius = max(axial * baseRadius, 0.001);
	float chord = sqrt(saturate(1.0 - (offAxis * offAxis) / (radius * radius)));

	density *= lerp(1.0, 0.25 + 1.55 * chord, PCore);

	// The silhouette has to reach ZERO, and this is applied outside the PCore
	// lerp so it does so however the core is weighted. Folded into that lerp
	// the edge kept 47% of full density at PCore 0.7, which drew the mesh's
	// own outline as two hard straight lines - a cardboard cone again, just a
	// brighter one down the middle.
	density *= smoothstep(0.0, 0.26, chord);

	// A cone mesh comes to a geometric POINT, and a projector does not: the
	// beam leaves a lens of some width. Fading the first few percent of the
	// run hides the vertex and lets the emitter's own glow carry the origin.
	density *= smoothstep(0.0, 0.075, axial);

	// carrier interference drifting toward the apex
	float n = gFbm2(float2(i.uv.x * PNoiseSclU, axial * PNoiseSclV - GTime * PScroll));
	density *= lerp(1.0, n, PNoiseAmt);

	// Fine striations rising through the shaft - the dust the beam is picking
	// out. Much higher frequency than the carrier noise and moving faster, so
	// the shaft has motion in it at rest rather than only when it flickers.
	float motes = gFbm2(float2(i.uv.x * PNoiseSclU * 5.0, axial * 26.0 - GTime * (PScroll * 3.5 + 0.6)));
	density *= 1.0 + 0.55 * smoothstep(0.55, 0.95, motes) * PNoiseAmt;

	// projector scanlines marching along the axis, softened off the square
	// wave they used to be so they read as bands of light not painted stripes
	float band = frac(axial * PScanDens - GTime * PScanScroll);
	float scan = 1.0 - PScanStr * smoothstep(0.35, 0.5, abs(band - 0.5));

	// carrier flicker: a new brightness each flicker tick
	float flick = 1.0 - PFlickDepth * gHash21(float2(floor(GTime * PFlickRate), 7.0));

	// The emitter lens: a soft bloom just above the mouth, not a spike ON it.
	// At exp(-axial * 26) this peaked exactly where the mesh is a single point
	// and made the sharp tip brighter than anything around it.
	float lens = exp(-axial * 11.0) * smoothstep(0.0, 0.10, axial) * 1.1;

	float energy = saturate(density * scan * flick + lens * PDensity);

	// ramp indexed along the axis: apex colour -> base colour
	float4 ramp = gRamp(Tex1, axial);
	float4 tint = lerp(i.color, ramp * i.color, PRampOn);

	return float4(tint.rgb, tint.a * energy * GIntensity);
}
