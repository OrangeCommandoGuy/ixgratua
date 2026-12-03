// L22 gratua_plume - thruster exhaust on a camera-facing ribbon.
//
// The ribbon is a chain of gas parcels the caller integrates on the CPU
// (nozzle position at emission, exhaust velocity, drag, buoyancy) and
// ix.shader.DrawPlume billboards link by link toward the eye, so the strip
// bends into a world-anchored trail behind a moving flier instead of a rod
// bolted to the nozzle. u is the parcel's AGE fraction (0 at the nozzle, 1
// where the trail dies) and the vertex alpha is the throttle the parcel was
// born with, so a cut engine dies from the nozzle outward rather than
// blinking off. Everything else is per pixel: the bell profile, gas-attached
// turbulence, the shock diamonds, a field of sputtering specks and a
// temperature ramp that carries the colour.
//
// The turbulence and the specks are sampled in the frame that travels WITH
// the gas (u - t * scroll, scroll = 1 / trail life), so an eddy rides its
// parcel down the plume instead of sliding through a strip that is itself
// moving - which is what makes the exhaust read as matter leaving the nozzle.
//
// UV contract from DrawPlume: u = age fraction along the chain, v across it
// (centreline 0.5). Vertex colour = tint, vertex alpha = parcel throttle.
//
// Constant map:
//   c0: throat, flare, coreWidth, soft
//   c1: noiseScale, noiseAmount, scroll, aspect
//   c2: cellCount, cellGain, sparks, taper
//   c3: rampEnable, cool, time, intensity

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PThroat    Constants0.x
#define PFlare     Constants0.y
#define PCoreW     Constants0.z
#define PSoft      Constants0.w
#define PNoiseScl  Constants1.x
#define PNoiseAmt  Constants1.y
#define PScroll    Constants1.z
#define PAspect    Constants1.w
#define PCellCount Constants2.x
#define PCellGain  Constants2.y
#define PSparks    Constants2.z
#define PTaper     Constants2.w
#define PRampOn    Constants3.x
#define PCool      Constants3.y

#define PI 3.14159265

float4 main(PS_INPUT_V i) : COLOR
{
	float along = i.uv.x;
	float v = i.uv.y - 0.5;
	float d = abs(v) * 2.0;

	// the bell: a throat at the nozzle opening to the full strip by PFlare,
	// then drawing back in toward the tail so the silhouette is a tongue - a
	// constant-width run reads as a strip however ragged its edges are
	float bell = lerp(PThroat, 1.0, smoothstep(0.0, max(PFlare, 0.0001), along))
		* (1.0 - 0.35 * smoothstep(PFlare, 1.0, along));
	float edge = d / max(bell, 0.0001);

	// gas-attached turbulence: mild at the throat and growing along the run
	// until it tears the body into tongues; the second octave is offset so
	// the field never mirrors itself
	float2 q = float2((along - GTime * PScroll) * PAspect, v) * PNoiseScl;
	float n = (gFbm2(q) - 0.5) + (gFbm2(q * 2.7 + 13.1) - 0.5) * 0.5;
	edge += n * PNoiseAmt * (0.25 + along * 1.25);

	// a round cross-section: optical depth through a column of gas rather
	// than a flat strip. The exponent is the softness - near 1 for a tube of
	// fire, higher for a haze of smoke - and eddies inside the column vary the
	// density so the body reads as a volume instead of a painted band
	float body = pow(saturate(1.0 - edge * edge), max(PSoft, 0.05));
	body *= 0.7 + 0.6 * gFbm2(q * 1.7 + float2(5.3, 2.1));

	// the hot core, thinning and dying as the flame cools
	float coreW = max(PCoreW * (1.0 - along * 0.8), 0.0001);
	float core = pow(saturate(1.0 - edge / coreW), 2.5) * exp2(-along * 4.0);

	// shock diamonds: standing cells just past the throat, dying downstream
	float cells = pow(abs(sin(along * PCellCount * PI)), 6.0)
		* exp2(-along * 8.0) * pow(saturate(1.0 - edge), 2.0)
		* PCellGain * step(0.5, PCellCount);

	// the medium lives, then dies over the third of the run past PTaper - the
	// chain's far end is always zero - and the first sliver hides the strip's
	// square start at the nozzle
	// the taper front rides the same turbulence, so the flame ends in
	// tongues rather than on a straight cut across the strip
	float life = (1.0 - smoothstep(PTaper, min(PTaper + 0.35, 1.0), along + n * 0.15))
		* smoothstep(0.0, 0.03, along);

	float flick = 1.0 - 0.12 * gHash21(float2(floor(GTime * 30.0), 5.0));

	// sputter: specks born in the flow and carried with it, each on its own
	// clock - deterministic in (parcel, t), so it crackles rather than strobes
	float2 sq = float2((along - GTime * PScroll) * PAspect * 3.0, v * 4.0 + 2.0);
	float sparks = gSparks(sq, GTime * 5.0) * PSparks * saturate(1.2 - edge);

	// the body is hottest at the throat and thins out along the run, so the
	// flame reads as leaving the nozzle rather than pooling downstream
	float bodyFade = exp2(-along * 3.5);
	float energy = saturate((body * 0.5 * bodyFade + core * 0.6 + cells) * flick + sparks) * life;

	// temperature indexes the ramp: white-hot at the throat and in the core,
	// cooling downstream and outward
	float temp = saturate((1.0 - saturate(along * PCool)) * (1.0 - saturate(edge) * 0.35) + core * 0.4);
	float4 ramp = gRamp(Tex1, temp);
	float4 tint = lerp(i.color, ramp * i.color, PRampOn);

	return float4(tint.rgb, tint.a * energy * GIntensity);
}
