// L17 gratua_impact - the damage frame.
// A utility pass rather than an artistic one: it tells the player where they
// are being hit and how close to dying they are, without a single HUD widget.
// Up to four recent hits each raise a wedge at the frame edge pointing at
// their source (a compass, so it tracks correctly as the player turns), a
// low-health vignette breathes around the whole border, and a heavy hit can
// punch a brief flash.
//
// PALETTE: the schema's red and bone over the untouched scene. `ember` dials
// the red out toward neutral bone for anyone who wants it colourless; there
// is no hue wheel anywhere in here.
//
// Requires $vertextransform 1 (ix.shader screen units set it); coordinates
// come from VPOS.
//
// Constant map:
//   c0: wedgeWidth, wedgeGain, edgeStart, edgeSoft
//   c1: vignette, pulseRate, desat, flash
//   c2: health, lowAt, grain, ember
//   c3: decay, (spare), time, intensity
//
// Matrix constants (Lua writes COLUMNS via SetUnpacked):
//   ExtraParams[0..3] ($viewprojmat) hit: screen dir x, screen dir y,
//                                    start time, severity
//   The screen direction is a COMPASS in view space - Lua recomputes it every
//   frame from the stored world direction, so the wedge stays pinned to the
//   attacker while the player turns.

#define GRATUA_SM30 1

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PWedgeWidth Constants0.x
#define PWedgeGain  Constants0.y
#define PEdgeStart  Constants0.z
#define PEdgeSoft   Constants0.w
#define PVignette   Constants1.x
#define PPulseRate  Constants1.y
#define PDesat      Constants1.z
#define PFlash      Constants1.w
#define PHealth     Constants2.x
#define PLowAt      Constants2.y
#define PGrain      Constants2.z
#define PEmber      Constants2.w
#define PDecay      Constants3.x

static const float3 kLumW  = float3(0.30, 0.59, 0.11);
static const float3 kRed   = float3(0.875, 0.243, 0.196); // schema red
static const float3 kBone  = float3(0.949, 0.867, 0.839); // schema tx

// One hit's wedge. Empty slots carry a zero start time and cost a multiply.
// Indices stay literal - ps_3_0 cannot index constant registers.
float WedgeTerm(float2 dir, float edge, float4 h)
{
	float age = GTime - h.z;
	float live = step(0.0001, h.z) * step(0.0, age);

	// severity stretches the life, so a heavy hit lingers
	float life = max(PDecay, 0.05) * (0.6 + 0.8 * saturate(h.w));
	float fade = saturate(1.0 - age / life);
	fade = fade * fade;

	// how closely this pixel's bearing matches the hit's
	float align = dot(dir, h.xy);
	float wedge = smoothstep(1.0 - max(PWedgeWidth, 0.001), 1.0, align);

	return wedge * edge * fade * saturate(h.w) * live;
}

float4 main(PS_INPUT i) : COLOR
{
	float2 res = float2(
		TexBaseSize.x > 0.0 ? 1.0 / TexBaseSize.x : 1920.0,
		TexBaseSize.y > 0.0 ? 1.0 / TexBaseSize.y : 1080.0);

	float2 uv = saturate((i.pos + 0.5) / res);
	float3 scene = tex2D(TexBase, uv).rgb;

	// centred, aspect-corrected: -1..1 with the frame edge near r = 1
	float aspect = res.x / res.y;
	float2 p = (uv - 0.5) * 2.0 * float2(aspect, 1.0);
	float r = length(p) / sqrt(aspect * aspect + 1.0) * 1.4142;
	float2 dir = length(p) > 0.001 ? normalize(p) : float2(0.0, -1.0);

	// everything lives at the border; the centre stays clear so the pass
	// never blocks what the player is aiming at
	float edge = smoothstep(PEdgeStart, PEdgeStart + max(PEdgeSoft, 0.001), r);

	float wedges =
		  WedgeTerm(dir, edge, ExtraParams[0]) + WedgeTerm(dir, edge, ExtraParams[1])
		+ WedgeTerm(dir, edge, ExtraParams[2]) + WedgeTerm(dir, edge, ExtraParams[3]);

	wedges = saturate(wedges * PWedgeGain);

	// low health: a slow breathing border that deepens as health falls
	float hurt = 1.0 - smoothstep(0.0, max(PLowAt, 0.001), PHealth);
	float pulse = 0.72 + 0.28 * sin(GTime * PPulseRate);
	float border = edge * hurt * pulse * PVignette;

	float damage = saturate(wedges + border);

	// the scene drains toward monochrome as the player fails
	float lum = dot(scene, kLumW);
	float3 col = lerp(scene, lum.xxx, saturate(PDesat * hurt));

	// paint the damage in ember, brightest where the wedge is strongest
	float3 tint = lerp(kBone, kRed, saturate(PEmber));
	col = lerp(col, col * 0.35 + tint * 0.9, damage * 0.85);
	col += tint * wedges * 0.35;

	// a heavy hit punches the whole frame for an instant
	col = lerp(col, tint * 0.6 + kBone * 0.4, saturate(PFlash) * 0.55);

	// film grain, strongest when hurt, so the edge never bands
	float g = gHash21(i.pos * 0.71 + frac(GTime) * 53.1) - 0.5;
	col += g * PGrain * (0.25 + 0.75 * hurt) * 0.12;

	return float4(lerp(scene, saturate(col), GIntensity), 1.0);
}
