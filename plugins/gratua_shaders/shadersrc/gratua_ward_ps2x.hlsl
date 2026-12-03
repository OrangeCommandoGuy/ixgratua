// L15 gratua_ward - the personal deflector, worn ON the body.
// The shell (L4) is a bubble around an entity; this is the same energy
// language laid over the model itself, so it reads as armour rather than a
// sphere: a LUMINOUS ray-shield skin - thin-film interference fringes and a
// specular glint over a soft energy glow, so the wearer is inside a field
// rather than behind a pane - a charge line that fills the body from the feet
// up, and impacts that BLAZE: a hot core at the hit, an expanding ring across
// the surface, and a brief whole-body energization so a deflection is
// impossible to miss.
//
// The hex lattice this replaced was the one thing that never read as energy.
// A cell border has no relationship to view angle, so it sat on the model like
// printed cloth however it was gated; fringes crowd toward the silhouette on
// their own, which is what wraps a film onto a body.
//
// Drawn as a material-override redraw (ix.shader.DrawWard), which replaces
// the old clientside-model + emptool_glow trick entirely.
//
// Constant map:
//   c0: rimPower, rimBias, bandScale, bandGain
//
// rimBias is the GLOW knob: it opens the skin up face-on, which is why these
// presets carry far more of it than a glass surface would want.
//   c1: rippleSpeed, rippleWidth, flare, charge
//   c2: sweep, overload, flow, dissolve
//   c3: rampEnable, impactBoost, time, intensity
//
// Matrix constants (Lua writes COLUMNS via SetUnpacked):
//   ExtraParams[0] ($viewprojmat)    entity origin xyz, model height in w
//   ExtraParams[1..3]                impact: world unit dir from centre, start w
//   AuxParams[0]   ($invviewprojmat) eye position, world space; w = base
//
// `base` rides that spare w rather than a constant because all sixteen are
// spoken for, and the column is already written and read every frame - the
// same trick, and the same proven slot, as the dome's world radius.
//
// $softwareskin delivers WORLD-space skinned vertices and outward normals
// (gratua_model_vsxx negates the inward ones), so every coordinate here is
// world space made local against ExtraParams[0].

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PRimPower     Constants0.x
#define PRimBias      Constants0.y
#define PBandScale    Constants0.z
#define PBandGain     Constants0.w
#define PRippleSpeed  Constants1.x
#define PRippleWidth  Constants1.y
#define PFlare        Constants1.z
#define PCharge       Constants1.w
#define PSweep        Constants2.x
#define POverload     Constants2.y
#define PFlow         Constants2.z
#define PDissolve     Constants2.w
#define PRampOn       Constants3.x
#define PBoost        Constants3.y
#define PBase         AuxParams[0].w

static const float kTwoPi = 6.28318530718;

// The key the glint reflects, in WORLD space: unlike the dome's, this surface
// is worn by something that walks around, and a highlight that tracked the
// body would read as painted on rather than reflected off it.
#define WARD_KEY float3(-0.4214, 0.3813, 0.8228)

// One impact, returned as (ring, core, freshness). The ring travels out
// across the body in ARC distance from the hit direction; the core is a hot
// point that dies fast; freshness drives the whole-body energization. A start
// time of zero marks an empty slot.
float3 ImpactTerm(float3 d, float4 imp)
{
	float age = GTime - imp.w;
	float live = step(0.0001, imp.w) * step(0.0, age);

	float arc = acos(clamp(dot(d, imp.xyz), -1.0, 1.0));
	float front = age * PRippleSpeed;

	// the travelling ring, fading as it crosses to the far side
	float band = gSoftEdge(abs(arc - front) - PRippleWidth * 0.5, PRippleWidth * 0.45);
	float ring = band * saturate(1.0 - front / 3.2);

	// Hot core at the point of contact. The arc falloff is deliberately WIDE:
	// at 9.0 the flare was a coin-sized glyph on the abdomen that read as a
	// decal rather than a deflection - measured on a police.mdl at 240u.
	float core = exp(-arc * 4.5) * exp(-age * 6.0);

	// the whole ward lights for a moment
	float flash = exp(-age * 11.0);

	return float3(ring, core, flash) * live;
}

float4 main(PS_INPUT_M i) : COLOR
{
	float3 origin = ExtraParams[0].xyz;
	float height = max(ExtraParams[0].w, 1.0);

	float3 Ng = normalize(i.normal.xyz);
	float3 V = normalize(AuxParams[0].xyz - i.mpos);

	// double-sided: a model redraw writes no depth, so rear faces would sit at
	// grazing angle (rim 1) and flood the silhouette under additive blending
	float3 N = (dot(Ng, V) < 0.0) ? -Ng : Ng;

	float rim = gFresnel(N, V, PRimPower, PRimBias);

	// body-local frame: lz runs 0 at the feet to 1 at the crown, lon wraps
	float3 centre = origin + float3(0.0, 0.0, height * 0.5);
	float lz = saturate((i.mpos.z - origin.z) / height);

	float3 d = i.mpos - centre;
	float dl = length(d);
	d = dl > 0.001 ? d / dl : float3(0.0, 0.0, 1.0);

	float lon = atan2(d.y, d.x) / kTwoPi + 0.5;

	// impacts: three matrix columns, literal indices (ps_3_0 cannot index
	// constant registers, so a loop over ExtraParams[k] must not be emitted)
	float3 h1 = ImpactTerm(d, ExtraParams[1]);
	float3 h2 = ImpactTerm(d, ExtraParams[2]);
	float3 h3 = ImpactTerm(d, ExtraParams[3]);

	float ring = saturate(h1.x + h2.x + h3.x);
	float core = saturate(h1.y + h2.y + h3.y);
	float flash = saturate(h1.z + h2.z + h3.z);

	// charge fills the body from the feet; sweep collapses it from the crown
	float charged = 1.0 - smoothstep(PCharge, PCharge + 0.09, lz);
	float chargeEdge = gSoftEdge(abs(lz - PCharge) - 0.012, 0.03) * step(0.01, PCharge) * step(PCharge, 0.99);

	float collapse = smoothstep(1.0 - PSweep, 1.0 - PSweep + 0.09, lz);
	float present = saturate(charged * (1.0 - collapse));
	float collapseEdge = gSoftEdge(abs(lz - (1.0 - PSweep)) - 0.012, 0.03) * step(0.01, PSweep);

	// a slow energy drift so the resting ward is never static
	float flow = gFbm2(float2(lon * 6.0, lz * 5.0 - GTime * PFlow));

	// The hit terms are the whole point, so they are kept SEPARATE from the
	// resting sheen: a ward at rest is a faint grazing-angle film over the
	// character, and a deflection is a bright event on top of it.
	float hit = ring * 2.0 * PBoost
		+ core * 2.6 * PFlare
		+ flash * 0.4 * PBoost;

	// The film, sampled in the body-local DIRECTION rather than in (lon, lz):
	// longitude wraps at the meridian and a sheet laid on it tears there,
	// which on a character is a seam straight down the spine.
	float2 fBase = float2(d.x + 0.33 * d.z, d.y - 0.29 * d.z) * 2.4;
	float thickness = gFilmOrder(fBase, GTime) * (0.70 + 0.35 * (1.0 - lz));

	// abs(dot(Ng, V)) not N: the fringes answer to the geometry's own facing,
	// so they crowd along the true silhouette of the arms, head and shoulders
	float bands = gFringe(thickness, abs(dot(Ng, V)), PBandScale);
	float glint = gGlint(N, V, WARD_KEY);

	// A deflection FLOODS the film - the fringes pile up and brighten where
	// the energy went in. That is this surface's version of the hex cells
	// lighting where they were struck, on the same signal, without a lattice.
	float film = bands * PBandGain * (1.0 + 2.2 * saturate(hit));

	// The glow the fringes sit in. A ray shield is luminous, and a powered
	// field is never perfectly steady, so the skin breathes.
	float pulse = 0.92 + 0.08 * sin(GTime * 2.1);
	float skin = rim * (0.55 + 0.45 * flow) * pulse;

	// A ray shield covers the WHOLE body, not just its outline. Fresnel alone
	// - however much bias it carries - still falls away face-on, which left
	// the wearer as a bright contour around a dark middle: a rim light, not a
	// field. The base is a flat floor under everything else, so the body is
	// washed in translucent field colour from any angle and the skin, the
	// fringes and the glint all ride on top of it. It breathes with the skin,
	// or the steady floor would kill the pulse it sits under.
	float body = PBase * (0.80 + 0.20 * pulse)
		+ skin * 0.85
		+ film * (0.35 + 0.65 * rim)
		+ glint * PBandGain * 0.5;

	float energy = saturate(body * 0.7
		+ hit
		+ chargeEdge + collapseEdge
		+ POverload);

	// breaking: the surface erodes into holes before it goes
	float holes = step(gFbm2(float2(lon * 9.0, lz * 9.0 + GTime * 0.4)) + 0.35, PDissolve);
	present *= 1.0 - holes;

	float4 ramp = gRamp(Tex1, saturate(energy));
	float4 tint = lerp(float4(1.0, 1.0, 1.0, 1.0), ramp, PRampOn);

	// a hit and an overload both push toward white-hot
	tint.rgb = lerp(tint.rgb, float3(1.0, 1.0, 1.0), saturate(core * PFlare + POverload * 0.6));

	float alpha = saturate(energy) * present * GIntensity;

	return float4(tint.rgb, saturate(tint.a * alpha));
}
