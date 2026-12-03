// L20 gratua_ghost - the placement ghost: a SOLID blueprint of the model you
// are about to put down, drawn where the real thing will stand.
//
// A placement preview has one job - tell the player exactly where the thing
// is - so unlike the holo unit this surface is nearly opaque (opacity ~0.9)
// and every term serves position rather than spectacle:
//   - a lit, ramp-tinted body: a key light shipped from Lua (view-relative,
//     so the form reads from any angle) plus a world top light, over a floor
//     fill so no face ever goes black
//   - a Fresnel contour just inside the silhouette; the hard outline itself
//     is drawn by ix.shader.DrawGhost as a stencil-dilated ring, because a
//     model pass can never paint outside its own geometry
//   - a hairline grid in the MODEL's own frame, so it turns with the ghost
//     and reads as the object's blueprint rather than the world's
//   - the CONTACT SEAM: the framebuffer's depth key (alpha, ~192u of range)
//     against this fragment's own eye distance lights a line wherever the
//     ghost surface meets world geometry - the footprint where it rests, the
//     cut where it clips a wall. Same technique as the shell's ground ring;
//     no per-frame transport at all.
//   - a slow refresh sweep along the model's up axis, so it reads as a
//     projection and not as a prop with a tint
//
// Three modes, one shader, selected per pass by `mode` (DrawGhost pokes the
// constant directly between draws):
//   0 body    - the lit blueprint above; alpha = opacity
//   1 xray    - a flat, screen-hatched fill drawn on top of everything but
//               ONLY where the body pass did not land (stencil), so the part
//               of the ghost the world hides still shows, and shows as hidden
//   2 outline - flat, fully covered colour for the ring passes
//
// Constant map (set by ix.shader from named params):
//   c0: rimPower, rimBias, lambert, opacity
//   c1: grid, gridCells, seam, seamWidth
//   c2: sweep, xray, fill, mode
//   c3: rampEnable, flash, time, intensity
//
// Matrix constants (Lua writes COLUMNS via SetUnpacked):
//   ExtraParams[0] entity origin xyz, model height in w
//   ExtraParams[1] model up xyz, OBB mins.z in w
//   ExtraParams[2] model forward xyz
//   ExtraParams[3] key light direction xyz, world space
//   AuxParams[0]   eye position, world space
//
// $softwareskin delivers WORLD-space skinned vertices and outward normals
// (gratua_model_vsxx negates the inward ones); $basetexture is _rt_FullFrameFB.

#define GRATUA_SM30 1

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PRimPower  Constants0.x
#define PRimBias   Constants0.y
#define PLambert   Constants0.z
#define POpacity   Constants0.w
#define PGrid      Constants1.x
#define PGridCells Constants1.y
#define PSeam      Constants1.z
#define PSeamWidth Constants1.w
#define PSweep     Constants2.x
#define PXray      Constants2.y
#define PFill      Constants2.z
#define PMode      Constants2.w
#define PRampOn    Constants3.x
#define PFlash     Constants3.y

// Source's dest-alpha depth key saturates here (measured: ~1.0 on far
// geometry, 0.62-0.85 on a floor a few metres out)
static const float kDepthRange = 192.0;

// x-ray hatch pitch in screen pixels: fixed, so the "behind something" read
// looks the same on a crate and on a walker
static const float kHatchPitch = 6.0;

float HSqr(float a) { return a * a; }

float4 main(PS_INPUT_M i) : COLOR
{
	// --- outline: flat and fully covered. The ring gets its EDGE from the
	// stencil test in DrawGhost, so all this pass has to say is the colour.
	// Sampled well below the ramp's top: measured live, a ring at 0.82 (and
	// 1.0 on a flash peak) bloomed into a white blob under the map's bloom
	// and the hue was gone. The flash nudges it, never whitens it.
	if (PMode > 1.5)
	{
		float4 ring = gRamp(Tex1, 0.70 + 0.10 * PFlash);
		float4 ringTint = lerp(float4(1.0, 1.0, 1.0, 1.0), ring, PRampOn);

		return float4(ringTint.rgb, GIntensity);
	}

	// --- x-ray: a screen-space diagonal hatch. Flat on purpose: this pass is
	// drawn with depth ignored, so whichever triangle rasterizes first owns
	// the pixel, and any normal-dependent shading would come out as a
	// patchwork of triangle order.
	if (PMode > 0.5)
	{
		float hatch = step(0.5, frac((i.pos.x + i.pos.y) / kHatchPitch));
		float4 flat = gRamp(Tex1, 0.50 + 0.15 * PFlash);
		float4 flatTint = lerp(float4(1.0, 1.0, 1.0, 1.0), flat, PRampOn);

		return float4(flatTint.rgb, PXray * GIntensity * (0.35 + 0.65 * hatch));
	}

	// --- body ------------------------------------------------------------------
	float3 origin = ExtraParams[0].xyz;
	float height = max(ExtraParams[0].w, 1.0);
	float3 up = ExtraParams[1].xyz;
	float minsZ = ExtraParams[1].w;
	float3 fwd = ExtraParams[2].xyz;
	float3 eye = AuxParams[0].xyz;

	float3 Ng = normalize(i.normal.xyz);
	float3 V = normalize(eye - i.mpos);

	// double-sided as every studio unit: a rear face at grazing angle would
	// otherwise flood the rim. The depth prepass rejects those faces anyway,
	// but a model with holes still shows its inside.
	float3 N = (dot(Ng, V) < 0.0) ? -Ng : Ng;
	float ndv = saturate(dot(N, V));

	// the model's own frame: the grid turns with the ghost
	float3 right = normalize(cross(up, fwd));
	float3 d = i.mpos - origin;
	float3 lp = float3(dot(d, fwd), dot(d, right), dot(d, up));
	float h01 = saturate((lp.z - minsZ) / height);

	// lighting: a key light from the view side and a top light, over a floor.
	// The key is what makes a box read as a box; the floor is what keeps the
	// far side from vanishing into the ramp's black end.
	float3 L = normalize(ExtraParams[3].xyz);
	float key = saturate(dot(N, L));
	float top = saturate(dot(N, float3(0.0, 0.0, 1.0)));
	float shade = PFill + PLambert * (0.70 * key + 0.30 * top);

	float rim = gFresnel(N, V, PRimPower, PRimBias);

	// a THIN hot line at the silhouette, inside it: the stencil ring outside
	// is the hard edge, this is the highlight that makes the edge look lit
	float contour = pow(1.0 - ndv, 8.0);

	// hairline grid: three sets of planes through the body in ITS frame, lit
	// where the surface crosses one. fwidth pitches the line in screen space,
	// so it stays a hairline at any distance (the holo wire, without drift).
	float cell = max(height / max(PGridCells, 0.5), 0.5);
	float3 gp = lp / cell;
	float3 gEdge = abs(frac(gp + 0.5) - 0.5);
	float3 gWidth = max(fwidth(gp), 1e-5) * 0.9;
	float3 gLine = 1.0 - smoothstep(float3(0.0, 0.0, 0.0), gWidth, gEdge);
	float grid = saturate(max(max(gLine.x, gLine.y), gLine.z));

	// contact seam: the scene's depth key under this pixel against the
	// fragment's own eye distance. Both keys saturate at the far end of the
	// range, so trust fades to nothing before saturation can fake a seam.
	float2 uvScreen = saturate((i.pos + 0.5) * TexBaseSize);
	float sceneKey = tex2D(TexBase, uvScreen).a;
	float fragKey = saturate(distance(i.mpos, eye) / kDepthRange);
	float gap = (sceneKey - fragKey) * kDepthRange;
	float trust = 1.0 - smoothstep(0.70, 0.92, fragKey);
	float seam = gSoftEdge(abs(gap) - PSeamWidth * 0.5, PSeamWidth * 0.6) * trust * PSeam;

	// the refresh line, climbing the model's up axis
	float sweepPos = frac(GTime * 0.35);
	float sweep = exp(-HSqr((h01 - sweepPos) / 0.018)) * PSweep;

	// Everything idle is CAPPED at the ramp's pure-colour stop; only the seam,
	// the sweep and a flash may climb past it. Measured live on an oil drum:
	// from a standing camera the whole flat cap sits near grazing incidence,
	// so rim and contour lit the entire face and the sum rode into the pale
	// top of the ramp - under the map's bloom, a white cap on a cyan ghost.
	float idle = min(shade
		+ 0.18 * rim
		+ 0.40 * contour
		+ PGrid * grid, 0.70);

	float energy = saturate(idle + seam + sweep + 0.12 * PFlash);

	float4 ramp = gRamp(Tex1, energy);
	float4 tint = lerp(float4(1.0, 1.0, 1.0, 1.0), ramp, PRampOn);

	// alpha is COVERAGE, flat across the body: a ghost that thins anywhere is
	// a ghost whose position you have to guess at
	return float4(tint.rgb, POpacity * GIntensity);
}
