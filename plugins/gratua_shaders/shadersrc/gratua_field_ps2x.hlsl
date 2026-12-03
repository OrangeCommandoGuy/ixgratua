// L1 gratua_field - radial distance field on a quad.
// Ring band or filled falloff, arc sector, rotation, dashes, noise erosion,
// expansion pulse. Replaces the stencil-sphere WorldRing and the stretched
// glow sprite: one quad, everything per-pixel.
//
// Constant map (set by ix.shader from named params):
//   c0: radius, width, softness, falloff
//   c1: arcStart, arcSweep, rotate, dashCount
//   c2: dashDuty, noiseAmount, noiseScale, pulse
//   c3: fillMode, rampEnable, time, intensity

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PRadius    Constants0.x
#define PWidth     Constants0.y
#define PSoft      Constants0.z
#define PFalloff   Constants0.w
#define PArcStart  Constants1.x
#define PArcSweep  Constants1.y
#define PRotate    Constants1.z
#define PDashCount Constants1.w
#define PDashDuty  Constants2.x
#define PNoiseAmt  Constants2.y
#define PNoiseScl  Constants2.z
#define PPulse     Constants2.w
#define PFillMode  Constants3.x
#define PRampOn    Constants3.y

#define TWO_PI 6.2831853

float4 main(PS_INPUT_V i) : COLOR
{
	float2 p = i.uv - 0.5;
	float dist = length(p);
	float angle = atan2(p.y, p.x) + PRotate;

	// pulse: 0 = inert; (0..1] scales the radius outward and fades the tail,
	// which is the whole shockwave animation as one constant
	float hasPulse = step(0.001, PPulse);
	float radius = PRadius * lerp(1.0, PPulse, hasPulse);
	float pulseFade = lerp(1.0, 1.0 - PPulse, hasPulse);

	// noise erodes the radial distance; sampled in cartesian space so the
	// polar seam never shows
	float n = gVnoise(p * PNoiseScl + GTime * 0.4);
	float distN = dist + (n - 0.5) * PNoiseAmt;

	// ring band vs filled falloff
	float band = gSoftEdge(abs(distN - radius) - PWidth * 0.5, PSoft);
	float fill = pow(saturate(1.0 - distN / max(radius, 0.0001)), max(PFalloff, 0.0001));
	float shape = lerp(band, fill, PFillMode);

	// arc mask; a sweep of 2*pi or more means full circle (the engine-side
	// 360-degree trap is clamped here, not in Lua)
	float rel = frac((angle - PArcStart) / TWO_PI);
	float arc = max(step(rel, PArcSweep / TWO_PI), step(TWO_PI - 0.01, PArcSweep));

	// angular dashes; dashCount below 0.5 disables
	float dashPhase = frac(angle / TWO_PI * PDashCount);
	float dash = lerp(1.0, step(dashPhase, PDashDuty), step(0.5, PDashCount));

	float energy = shape * arc * dash * pulseFade;

	// ramp indexed by radial fraction: 1 at the centre, 0 past the band edge
	float4 ramp = gRamp(Tex1, 1.0 - saturate(distN / max(radius + PWidth * 0.5, 0.0001)));
	float4 tint = lerp(i.color, ramp * i.color, PRampOn);

	return float4(tint.rgb, tint.a * energy * GIntensity);
}
