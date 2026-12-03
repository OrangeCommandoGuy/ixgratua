// L16 gratua_slice - the field's cross-section drawn ON a body crossing it.
//
// A model redraw that lights only the geometry lying against a sphere
// surface: energy lines along the cut, a hot core at the exact intersection,
// nothing anywhere else. The consumer redraws any entity straddling a field
// with this unit and the field reads as cutting through them.
//
// Constant map:
//   c0: bandWidth (world units), lineScale, flow, rimGain
//   c3: rampEnable, -, time, intensity
//
// Matrix constants (Lua writes COLUMNS via SetUnpacked):
//   ExtraParams[0] ($viewprojmat)    entity origin xyz (convention)
//   ExtraParams[1]                   the field: centre xyz, radius w
//   AuxParams[0]   ($invviewprojmat) eye position, world space
//
// $softwareskin delivers WORLD-space skinned vertices on PS_INPUT_M.mpos.

#define GRATUA_SM30 1

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PBandWidth Constants0.x
#define PLineScale Constants0.y
#define PFlow      Constants0.z
#define PRimGain   Constants0.w
#define PRampOn    Constants3.x

float4 main(PS_INPUT_M i) : COLOR
{
	float3 wpos = i.mpos;
	float3 centre = ExtraParams[1].xyz;
	float radius = max(ExtraParams[1].w, 1.0);

	// signed distance from this piece of the body to the field surface
	float d = length(wpos - centre) - radius;

	// field-anchored parameterization: the pattern belongs to the FIELD, not
	// the body - a moving body slides through a stationary weave
	float3 dir = normalize(wpos - centre);
	float2 luv = float2(dir.x + 0.33 * dir.z, dir.y - 0.29 * dir.z)
		* (radius * PLineScale);

	// the outline is RAGGED: the cut edge wobbles with the field's own noise
	float wob = gVnoise(luv * 3.4 + float2(GTime * 0.8, 0.0));
	float dW = abs(d) + (wob - 0.5) * PBandWidth * 0.9;

	float band = gSoftEdge(dW - PBandWidth * 0.4, PBandWidth * 0.6);

	// little sparks sputtering off the cut, painted specks on the body's own
	// pixels - shader particles, no engine effect
	float spark = gSparks(luv * 6.0 + float2(0.0, GTime * 0.3), GTime)
		* gSoftEdge(abs(d) - PBandWidth * 0.7, PBandWidth * 1.8);

	clip(max(band, spark) - 0.004);

	float n = gFbm2(luv + float2(GTime * PFlow * 0.10, -GTime * PFlow * 0.07));
	float lines = pow(saturate(1.0 - abs(n - 0.5) * 4.0), 3.0);

	// hot core at the exact surface, softer glow toward the band edges
	float core = gSoftEdge(abs(d) - PBandWidth * 0.14, PBandWidth * 0.30);

	// a little fresnel so the cut wraps the silhouette
	float3 V = normalize(AuxParams[0].xyz - wpos);
	float rim = pow(1.0 - saturate(dot(normalize(i.normal.xyz), V)), 2.0) * PRimGain;

	float energy = saturate(band * (0.30 + 0.70 * lines) + core * 0.55 + rim * band + spark);

	float4 tint = gRamp(Tex1, energy);
	tint = lerp(float4(energy.xxx, energy), tint, PRampOn);

	float3 rgb = tint.rgb * tint.a * energy * GIntensity;

	return float4(rgb, saturate(band + core + spark) * GIntensity);
}
