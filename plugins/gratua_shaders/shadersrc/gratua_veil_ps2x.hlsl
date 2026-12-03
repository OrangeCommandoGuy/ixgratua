// L5 gratua_veil - silhouette treatment for studio models.
// The status-effect surface: a Fresnel rim tinted by the ramp, scrolling
// noise that erodes and animates it, a pulse, and a directional flash for
// hit-side impact reads. What differs between burning, frozen and bleeding
// is a constant table; the antiforce wielder aura is the same shader with
// rimInvert and a darkening blend.
//
// Drawn as a material-override redraw of the entity (ix.shader.DrawVeil).
//
// Constant map (set by ix.shader from named params):
//   c0: rimPower, rimBias, rimInvert, scrollDir
//   c1: noiseScale, noiseSpeed, distortAmount, pulseRate
//   c2: desat, flashDirX, flashDirY, flashStrength
//   c3: rampEnable, -, time, intensity
//
// Matrix constants (mpos arrives WORLD-space - measured):
//   AuxParams[0]   = eye position, world space
//   ExtraParams[0] = entity origin, world space (anchors the noise field)

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PRimPower   Constants0.x
#define PRimBias    Constants0.y
#define PRimInvert  Constants0.z
#define PScrollDir  Constants0.w
#define PNoiseScale Constants1.x
#define PNoiseSpeed Constants1.y
#define PDistort    Constants1.z
#define PPulseRate  Constants1.w
#define PDesat      Constants2.x
#define PFlashDirX  Constants2.y
#define PFlashDirY  Constants2.z
#define PFlashStr   Constants2.w
#define PRampOn     Constants3.x

// How much of the effect covers the BODY rather than only the silhouette.
// Without it energy is rim * motion * pulse, and rim is a Fresnel at power
// 2.6 - a hairline at the very edge - which motion then roughly halves. Every
// veil came out as a few near-transparent pixels along the outline and read as
// not working at all. 0 restores the old rim-only behaviour.
#define PBodyFill   Constants3.y

// Per-status SHAPE, on the matrix registers because the sixteen constants are
// full. The Fresnel-plus-fbm body is a smooth gradient and always will be - it
// can make a surface glow, but it cannot make a surface CRACKLE, and spreading
// it over the whole model with bodyFill only made it a flat wash. Ridge noise
// raised to a high power gives thin branching filaments instead, which is what
// electricity actually looks like. Zero leaves the smooth veil untouched.
//   ExtraParams[2] = (heightTint, arcAmount, arcScale, arcSpeed)
#define PArcAmount  ExtraParams[2].y
#define PArcScale   ExtraParams[2].z
#define PArcSpeed   ExtraParams[2].w

float4 main(PS_INPUT_M i) : COLOR
{
	float3 Ng = normalize(i.normal.xyz);
	float3 V = normalize(AuxParams[0].xyz - i.mpos);

	// double-sided: with no depth writes the model's rear and inner faces
	// draw too, and every one of them sits at grazing angle (rim 1) unless
	// the normal is flipped toward the eye - the shell flood, model edition
	float3 N = (dot(Ng, V) < 0.0) ? -Ng : Ng;

	float rim = gFresnel(N, V, PRimPower, PRimBias);
	rim = lerp(rim, 1.0 - rim, PRimInvert);

	// scrolling noise: sampled over the model surface in entity-anchored
	// coordinates (world minus origin, so the pattern travels with the
	// model), drifting along z by scrollDir - up for fire, down for drips
	float3 lpos = i.mpos - ExtraParams[0].xyz;
	float2 np = float2(lpos.x + lpos.y, lpos.z * 0.6 - GTime * PNoiseSpeed * PScrollDir);
	float n = gFbm2(np * PNoiseScale * 0.1);

	float motion = lerp(1.0, n * 1.6, PDistort);

	// pulse: rate 0 disables (sin(0) folds to a constant 1 below)
	float pulse = 1.0 + 0.35 * sin(GTime * PPulseRate) * step(0.001, PPulseRate);

	// hit-side directional flash: bright where the surface faces the hit
	// (geometric normal - the hit side is a world direction)
	float flash = saturate(dot(normalize(float3(PFlashDirX, PFlashDirY, 0.001)), Ng)) * PFlashStr;

	// the rim still leads, but the body carries a floor of it so the effect
	// reads as covering the character instead of tracing their outline
	float shaped = PBodyFill + (1.0 - PBodyFill) * rim;

	float energy = saturate(shaped * motion * pulse + flash);

	// Branching filaments. The ridge of a noise field - 1 - |2n-1| - is a LINE
	// rather than a blob, and a high power thins it to a filament; drifting the
	// field makes those filaments crawl and re-branch instead of shimmering in
	// place. Wrapped in body longitude so they travel around the figure.
	if (PArcAmount > 0.0)
	{
		float lon = atan2(lpos.y, lpos.x) * 0.15915494 + 0.5;
		float2 ap = float2(lon * PArcScale, lpos.z * PArcScale * 0.35 - GTime * PArcSpeed);

		float ridge = 1.0 - abs(gFbm2(ap) * 2.0 - 1.0);
		float arc = pow(saturate(ridge), 13.0);

		energy = saturate(energy + arc * PArcAmount);
	}

	// no vertex colour on the model path: the ramp IS the palette (veil
	// presets always carry one; white is the naked fallback)
	float4 ramp = gRamp(Tex1, energy);
	float4 tint = lerp(float4(1.0, 1.0, 1.0, 1.0), ramp, PRampOn);

	// desat pulls the effect colour toward its own luminance - with the
	// darkening blend this is what makes an aura read as drained light
	float lum = dot(tint.rgb, float3(0.299, 0.587, 0.114));
	tint.rgb = lerp(tint.rgb, lum.xxx, PDesat);

	return float4(tint.rgb, saturate(tint.a * energy * GIntensity));
}
