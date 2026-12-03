// L2 gratua_beam - cross-profile beam on a camera-facing strip.
// Hot core, halo falloff, head/tail taper, scrolling packets. One draw
// replaces the four stacked DrawBeam widths and their banding.
//
// UV contract from the mesh builder: u along the beam (0 start, 1 end),
// v across it (0..1, centreline at 0.5).
//
// Constant map:
//   c0: coreWidth, coreSharp, haloExp, haloGain
//   c1: taperHead, taperTail, scroll, noiseScale
//   c2: noiseAmount, dashCount, dashDuty, length
//   c3: rampEnable, (free), time, intensity

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PCoreW     Constants0.x
#define PCoreSharp Constants0.y
#define PHaloExp   Constants0.z
#define PHaloGain  Constants0.w
#define PTaperHead Constants1.x
#define PTaperTail Constants1.y
#define PScroll    Constants1.z
#define PNoiseScl  Constants1.w
#define PNoiseAmt  Constants2.x
#define PDashCount Constants2.y
#define PDashDuty  Constants2.z
#define PLength    Constants2.w
#define PRampOn    Constants3.x

float4 main(PS_INPUT_V i) : COLOR
{
	float along = i.uv.x;
	float d = abs(i.uv.y - 0.5) * 2.0; // 0 centreline, 1 edge

	// noise wobbles the centreline; scaled by real world length so the
	// pattern density survives any beam size
	float aspect = max(PLength, 1.0) / 64.0;
	float n = gVnoise(float2(along * PNoiseScl * aspect - GTime * PScroll, GTime * 0.7)) - 0.5;
	d = saturate(d + n * PNoiseAmt);

	float core = pow(saturate(1.0 - d / max(PCoreW, 0.0001)), max(PCoreSharp, 0.0001));
	float halo = pow(saturate(1.0 - d), max(PHaloExp, 0.0001)) * PHaloGain;

	// head/tail taper as smooth fades from each end
	float taper = smoothstep(0.0, max(PTaperHead, 0.0001), along)
		* smoothstep(0.0, max(PTaperTail, 0.0001), 1.0 - along);

	// energy packets scrolling along the beam; dashCount below 0.5 disables
	float dashPhase = frac(along * PDashCount - GTime * PScroll);
	float dash = lerp(1.0, step(dashPhase, PDashDuty), step(0.5, PDashCount));

	float energy = saturate(core + halo) * taper * dash;

	// ramp indexed across the profile: 0 at the core, 1 at the edge, so one
	// authored strip is white-hot centre -> colour -> transparent rim
	float4 ramp = gRamp(Tex1, d);
	float4 tint = lerp(i.color, ramp * i.color, PRampOn);

	return float4(tint.rgb, tint.a * energy * GIntensity);
}
