// L6 gratua_holo - hologram material for studio models.
//
// This is the PROJECTION LAYER. The consumer draws the model itself as a
// glowing, colour-modulated base (behind a depth prepass, so only its nearest
// surface survives) and this pass lays the projector's own artifacts over it:
// raster, interlace, stacked slabs, silhouette contour, refresh sweep, slice
// dropout, glitch shear and chromatic dispersion. The palette is the ramp;
// holo_blue vs holo_red is data.
//
// Two things shape almost every term here:
//
//   SURFACE COORDINATES, not just height. Every term used to be a function of
//   lz alone, so the figure could only ever be horizontal stripes - a noise
//   field indexed by height cannot produce anything else. The body-local
//   longitude is what lets interference, shear and motes wrap the body.
//
//   REACH. The projector sits at the base, so the crown is the far end of the
//   beam. Signal quality falls with height, which is what stops the effect
//   reading as a flat decal applied evenly to a mesh.
//
// The finer structure - grille, interlace, slabs, sweep, dropout, contour,
// motes - is DERIVED from the existing parameters rather than adding more: a
// projector's grille pitch is a fixed multiple of its scan pitch, and its
// dropout rate is the same instability its glitches come from. Presets that
// predate all of it keep working unchanged.
//
// Constant map (set by ix.shader from named params):
//   c0: rimPower, rimBias, scanDensity, scanStrength
//   c1: noiseScale, noiseAmount, flickerRate, flickerDepth
//   c2: glitchRate, glitchStrength, gradBottom, gradTop
//   c3: rampEnable, fringe, time, intensity
//
// Matrix constants (mpos arrives WORLD-space - measured):
//   AuxParams[0]   = eye position, world space
//   ExtraParams[0] = entity origin, world space (anchors bands + window)

// VPOS is needed to find this pixel's place on screen, which is how the pass
// reads what has already been drawn underneath it.
#define GRATUA_SM30 1

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PRimPower    Constants0.x
#define PRimBias     Constants0.y
#define PScanDensity Constants0.z
#define PScanStr     Constants0.w
#define PNoiseScale  Constants1.x
#define PNoiseAmt    Constants1.y
#define PFlickerRate Constants1.z
#define PFlickerDep  Constants1.w
#define PGlitchRate  Constants2.x
#define PGlitchStr   Constants2.y
#define PLeak        Constants2.z
#define PGradTop     Constants2.w
#define PRampOn      Constants3.x
#define PFringe      Constants3.y

// The bottom of the projection window. This used to be a parameter, and never
// carried anything but "just below the feet" - the entity origin IS the feet -
// so it was spending a constant register to say nothing. Its slot now holds
// `leak`, which had nowhere else to go.
static const float kBottom = -2.0;

// All sixteen constants are spoken for, so the wireframe and the height
// gradient ride the matrix registers instead (ix.shader writes them from
// specials of the same name).
//   ExtraParams[0] entity origin xyz
//   ExtraParams[1] (wireWidth, wireDrift, wireGain, wireCells)
//   ExtraParams[2] (heightTint, ...)
#define PWireWidth  ExtraParams[1].x
#define PWireDrift  ExtraParams[1].y
#define PWireGain   ExtraParams[1].z
#define PWireCells  ExtraParams[1].w
#define PHeightTint ExtraParams[2].x

#define INV_TWO_PI 0.15915494
#define INV_PI     0.31830989

float HSqr(float a) { return a * a; }

float4 main(PS_INPUT_M i) : COLOR
{
	float3 Ng = normalize(i.normal.xyz);
	float3 V = normalize(AuxParams[0].xyz - i.mpos);

	// double-sided: rear/inner faces otherwise sit at rim 1 and the additive
	// layers wash the projection out to white (the shell flood, model edition)
	float3 N = (dot(Ng, V) < 0.0) ? -Ng : Ng;

	float ndv = saturate(dot(N, V));
	float rim = gFresnel(N, V, PRimPower, PRimBias);

	// --- body-local surface frame -------------------------------------------
	float3 d = i.mpos - ExtraParams[0].xyz;

	float lz = d.z;
	float span = max(PGradTop - kBottom, 1.0);
	float h01 = saturate((lz - kBottom) / span);
	float lon = atan2(d.y, d.x) * INV_TWO_PI + 0.5;

	// the emitter is at the feet, so the crown is the far end of the beam
	float reach = lerp(1.0, 0.60, h01);

	// --- the raster ----------------------------------------------------------
	float scan = 1.0 - PScanStr * (0.5 + 0.5 * sin(lz * PScanDensity - GTime * 1.6));

	// the fine pitch inside the scan pitch: what stops a close-up reading as a
	// handful of fat stripes
	float grille = 1.0 - PScanStr * 0.40 * (0.5 + 0.5 * sin(lz * PScanDensity * 7.0 + GTime * 0.9));

	// Interlace. Alternate line fields dim on alternate ticks, the way a real
	// raster paints odd and even lines in separate passes - it is a small term
	// but it is most of what makes the surface feel SCANNED rather than
	// textured, because it moves without anything else moving.
	float lineId = floor(lz * PScanDensity * INV_PI);
	float parity = frac((lineId + floor(GTime * 26.0)) * 0.5);
	float interlace = 1.0 - 0.24 * PScanStr * step(0.25, parity);

	// --- procedural wireframe ------------------------------------------------
	// A model carries no edge data, so the wire is generated instead of read:
	// three sets of parallel planes through the body, lit where the surface
	// crosses one. That gives a mesh that genuinely wraps the geometry -
	// following every fold of the coat and every curve of the helmet - which a
	// projected screen-space grid cannot do.
	//
	// The cell is a fraction of the SUBJECT, not a world constant, so the wire
	// reads the same on any size of projection; and fwidth sets the line width
	// in SCREEN space, so it stays a hairline at any distance instead of
	// dissolving far away and turning into fat bands up close.
	float cell = max(span / max(PWireCells, 1.0), 0.5);

	// drift slides the whole lattice through the body, so the mesh crawls
	// rather than sitting welded to the geometry
	float3 gp = d / cell + PWireDrift * GTime;
	float3 gEdge = abs(frac(gp + 0.5) - 0.5);
	float3 gWidth = max(fwidth(gp), 1e-5) * max(PWireWidth, 0.01);

	float3 gLine = 1.0 - smoothstep(float3(0.0, 0.0, 0.0), gWidth, gEdge);
	float wire = saturate(max(max(gLine.x, gLine.y), gLine.z));

	// --- volumetric slabs ----------------------------------------------------
	// A projector builds a solid out of stacked planes, and the seams between
	// them catch the light. Anchored to h01 so the stack keeps its spacing on
	// any size of subject, and drifting slowly so it never looks printed on.
	float slabPhase = frac(h01 * 11.0 - GTime * 0.07);
	float slab = smoothstep(0.93, 1.0, slabPhase) + smoothstep(0.07, 0.0, slabPhase);

	// --- interference --------------------------------------------------------
	float slice = floor(GTime * PGlitchRate);
	float glitchZ = lerp(kBottom, PGradTop, gHash21(float2(slice, 11.3)));
	float inBand = smoothstep(3.4, 0.0, abs(lz - glitchZ)) * step(0.6, gHash21(float2(slice, 27.9)));

	float shear = inBand * PGlitchStr * 0.22 * (gHash21(float2(slice, 5.1)) - 0.5);

	float nUp = gVnoise(float2(lz * PNoiseScale, GTime * 2.4));
	float nAround = gFbm2(float2((lon + shear) * 9.0, lz * PNoiseScale * 0.55 - GTime * 0.7));

	// noise bites harder at the far end of the beam - gently, because this
	// term multiplies into everything else
	float interference = 1.0 - PNoiseAmt * (0.5 * nUp + 0.8 * nAround) * (1.3 - 0.3 * reach);

	// --- instability ---------------------------------------------------------
	float flicker = 1.0 - PFlickerDep * gHash21(float2(floor(GTime * PFlickerRate), 3.7));

	// whole horizontal slices miss a refresh and drop out for a frame
	float dropRow = floor(lz * 0.55 + 13.0);
	float dropout = 1.0 - step(gHash21(float2(dropRow, floor(GTime * (PGlitchRate * 4.0 + 6.0)))),
		0.035 * PGlitchStr);

	float glitch = 1.0 + inBand * PGlitchStr * 2.0;

	// --- the projector writing ----------------------------------------------
	// the line it is currently drawing runs hot; a hologram that never resolves
	// anywhere is just a tinted model
	// A WRITING LINE, not a searchlight: at 0.045 of the span this was a
	// fourteen-unit slab that blew out to white and was the only thing on the
	// figure you could see.
	float sweepZ = kBottom + frac(GTime * 0.21) * span;
	float sweep = exp(-HSqr((lz - sweepZ) / (span * 0.016)));

	float window = smoothstep(kBottom, kBottom + 6.0, lz)
		* (1.0 - smoothstep(PGradTop - 6.0, PGradTop, lz));

	// --- assemble ------------------------------------------------------------
	// This fill carries the PALETTE, not just the highlights. The consumer
	// draws the model underneath for its detail, but that draw cannot be
	// tinted - colour modulation is ignored by ported materials (measured: a
	// pure green control came back grey) - so every bit of colour the
	// projection has comes from this additive layer.
	//
	// It is deliberately HIGH and only lightly shaped by rim. Everything below
	// multiplies it down - scan, grille, interlace, interference, flicker,
	// dropout, window - and those compound fast: at a rim-weighted 0.34 base
	// the body landed near 0.16, which is the black end of the ramp, and the
	// figure vanished except for the sweep. The target is the mid range where
	// the ramp is actually red.
	float emissive = (0.72 + 0.28 * rim) * reach;

	float body = emissive * scan * grille * interlace
		* interference * flicker * glitch * dropout * window;

	// Contour: a THIN hot line exactly at the silhouette, separate from the
	// broad Fresnel fill. A hologram is read by its outline more than by its
	// interior, and a wide rim term alone gives a soft glow with no edge.
	float contour = pow(1.0 - ndv, 10.0);

	// And a softer, wider bleed just inside it. A model pass cannot paint
	// outside its own geometry, so glow that appears to escape the silhouette
	// has to be earned by driving the edge bright enough for the engine's own
	// bloom to carry it past - which is what this band is for.
	float edgeGlow = pow(1.0 - ndv, 3.0);

	// these ADD rather than modulate, so a dip in any factor above cannot
	// scrub the edge, the sweep or the slabs out of the frame
	body += contour * window * 0.55;
	body += edgeGlow * window * 0.34 * reach;
	body += sweep * window * 0.40;
	body += slab * window * 0.18 * reach;

	// The wire burns brighter where the projector is currently writing, so the
	// mesh reads as being DRAWN rather than printed on - and it fades with
	// reach like everything else, so the far end of the figure is sketchier.
	body += wire * window * PWireGain * reach * (0.62 + 0.38 * sweep);

	// data motes crawling along the silhouette
	float mote = step(0.986, gHash21(float2(floor(lon * 220.0), floor(lz * 3.0 + GTime * 5.0))));
	body += mote * contour * 1.4;

	body = saturate(body);

	// --- palette -------------------------------------------------------------
	// `body` indexes the ramp directly. It was briefly compressed here on the
	// theory that it rode near 1 and was landing on the ramp's bone-white top
	// - it does not; measured in isolation, the figure was almost black and
	// only the sweep was visible. The white was a dead sampler, fixed by
	// building the material AROUND the ramp, and compressing a body that was
	// already too dark only buried it further.
	float shade = body;

	float4 ramp = gRamp(Tex1, shade);
	float fr = PFringe * 0.18 * (1.0 + inBand * 2.5 + rim * 1.2);

	ramp.r = lerp(ramp.r, gRamp(Tex1, saturate(shade + fr)).r, step(0.001, PFringe));
	ramp.b = lerp(ramp.b, gRamp(Tex1, saturate(shade - fr)).b, step(0.001, PFringe));

	float4 tint = lerp(float4(1.0, 1.0, 1.0, 1.0), ramp, PRampOn);

	// A LITTLE of the subject's own colour, read back from what has already
	// been drawn beneath this pass. The projection otherwise knows nothing
	// about what it is projecting - every colour it has comes from the ramp -
	// so the artwork, the emblem and the trims never reach it. Squared and
	// additive, so it lifts the model's bright marks and can never darken.
	float2 res = float2(
		TexBaseSize.x > 0.0 ? 1.0 / TexBaseSize.x : 1920.0,
		TexBaseSize.y > 0.0 ? 1.0 / TexBaseSize.y : 1080.0);

	float3 behind = tex2D(TexBase, saturate((i.pos + 0.5) / res)).rgb;

	// Softened rather than SQUARED. The body underneath is drawn at well under
	// full opacity over a dark room, so everything in that buffer is dim -
	// squaring it drove the whole term to nothing and the leak did not read at
	// all. This keeps bright marks nearly linear while still ignoring black.
	tint.rgb += behind * (0.45 + 0.55 * behind) * PLeak * saturate(body);

	// The white-to-red gradient ALONG the figure, on top of whatever gradient
	// the ramp already gives across intensity. Signed, so one field covers
	// both directions: positive whitens toward the crown, negative toward the
	// feet, zero leaves the ramp alone.
	float hDir = PHeightTint >= 0.0 ? h01 : (1.0 - h01);
	tint.rgb = lerp(tint.rgb, float3(1.0, 0.95, 0.92),
		saturate(hDir * abs(PHeightTint)));

	// bone is EARNED: the line the projector is writing, the motes crawling the
	// silhouette, a slice mid-glitch, and the very edge. Nothing else goes white.
	float hot = saturate(sweep * 0.95 + mote * 1.2 + inBand * PGlitchStr * 0.5
		+ contour * 0.35);
	tint.rgb = lerp(tint.rgb, float3(1.0, 0.93, 0.88), hot);

	return float4(tint.rgb, saturate(tint.a * body * GIntensity));
}
