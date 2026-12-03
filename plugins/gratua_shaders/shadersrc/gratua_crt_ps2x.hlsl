// L9 gratua_crt - the diegetic-screen composite.
// Barrel distortion with a matched corner vignette, convergence error,
// bloom bleed on bright content, per-row scanline grille, a rolling refresh
// bar, and the deliberately-limited-display options (palette quantization +
// dither). The phosphor look (amber-on-black, blue terminal) is the ramp:
// luminance indexes the palette.
//
// Applied by ix.shader.Panel, which owns the render-target plumbing and
// feeds the captured panel through $basetexture.
//
// Constant map:
//   c0: grille, scanDensity, barrel, vignette
//   c1: bloomGain, bloomRadius, rollStrength, rollSpeed
//   c2: convergence, quantize, dither, texel (1/rt width, set by the panel)
//   c3: rampEnable, uvInset, time, intensity
//
// uvInset exists because the DRAW SITE decides the uv range, not the shader:
// measured live, a screenspace_general material drawn through the vgui
// surface path (surface.DrawTexturedRect, the final hop onto a panel) gets
// TEXCOORD0 spanning [1/64, 63/64], while render.DrawScreenQuad (every
// RT->RT hop) gets a true [0, 1]. Uncorrected that magnifies the panel's
// content by 64/62 - about 3.2% - so drawn pixels drift away from the
// vgui hit-boxes underneath them and clicks stop matching what is on screen.
// ix.shader.Panel sets 1/64 for the surface hop and 0 for RT hops.

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PGrille      Constants0.x
#define PScanDensity Constants0.y
#define PBarrel      Constants0.z
#define PVignette    Constants0.w
#define PBloomGain   Constants1.x
#define PBloomRadius Constants1.y
#define PRollStr     Constants1.z
#define PRollSpeed   Constants1.w
#define PConvergence Constants2.x
#define PQuantize    Constants2.y
// Additive raster brightness, on a REAL constant register.
//
// Every other term in this shader MULTIPLIES the captured colour - grille,
// vignette, roll - so none of them can do anything to a dark panel. On a menu
// background of about 8/255, a grille of 0.35 modulates by three levels:
// invisible by arithmetic, and identical whether the lines are 3 pixels apart
// or 32. What breaks up on such a panel is the bright text, not the raster.
//
// This took the `dither` slot, which only ever mattered alongside `quantize`
// (limited-display mode) and is hardcoded below at its old default. It is NOT
// on a matrix register: measured, matrix constants never arrive at all on the
// vgui surface path this unit draws through - both a floor written to
// ExtraParams and one written to AuxParams read back as junk, unchanged when
// the Lua value was set to 0.
#define PScanGlow    Constants2.z
#define PTexel       Constants2.w
#define PRampOn      Constants3.x
#define PUvInset     Constants3.y

// PS_INPUT_V, not PS_INPUT. A panel unit's material runs the LIBRARY vertex
// shader, which puts vertex colour on TEXCOORD1 - the stock-path struct reads
// it from TEXCOORD3, so the value simply never arrived and the pass ignored
// the panel's colour and alpha entirely. That is why a fading panel's CRT
// layer did not fade with it: surface.SetDrawColor had no effect on this
// shader at all.
float4 main(PS_INPUT_V i) : COLOR
{
	// undo the draw site's uv inset before anything reads a coordinate
	float2 baseUv = (i.uv - PUvInset) / max(1.0 - 2.0 * PUvInset, 1e-6);

	// barrel: push pixels outward by r^2; what warps off the edge is bezel
	float2 p = baseUv * 2.0 - 1.0;
	float r2 = dot(p, p);
	p *= 1.0 + PBarrel * r2;
	float2 uv = p * 0.5 + 0.5;

	float inside = step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);

	float4 cur = tex2D(TexBase, uv);

	// convergence error: r and b pulled apart horizontally
	float coff = PConvergence * PTexel;
	cur.r = tex2D(TexBase, uv + float2(coff, 0.0)).r;
	cur.b = tex2D(TexBase, uv - float2(coff, 0.0)).b;

	// bloom bleed: a 4-tap cross, brights only
	float boff = PBloomRadius * PTexel;
	float3 nb = tex2D(TexBase, uv + float2(boff, 0.0)).rgb
		+ tex2D(TexBase, uv - float2(boff, 0.0)).rgb
		+ tex2D(TexBase, uv + float2(0.0, boff)).rgb
		+ tex2D(TexBase, uv - float2(0.0, boff)).rgb;
	cur.rgb += saturate(nb * 0.25 - 0.35) * PBloomGain;

	// limited-display mode: quantized palette with noise dither
	float doQ = step(1.5, PQuantize);
	float d = (gHash21(floor(uv / max(PTexel, 0.0001))) - 0.5) * 0.5;
	float3 quant = floor(cur.rgb * PQuantize + 0.5 + d) / max(PQuantize, 1.0);
	cur.rgb = lerp(cur.rgb, quant, doQ);

	// ONE raster, read by both halves. `band` is 1 in the gap between scan
	// lines and 0 on the line itself, so the grille darkens the gaps and the
	// glow lights the lines - the two reinforce instead of fighting.
	//
	// They used to share this expression in the same phase, which meant the
	// grille darkened a row by exactly as much as the glow brightened it and
	// the pair partially cancelled on any lit content.
	float band = 0.5 + 0.5 * sin(uv.y * PScanDensity * 3.14159);

	// per-row grille and the rolling refresh bar
	float scan = 1.0 - PGrille * band;
	float roll = 1.0 + PRollStr * gSoftEdge(abs(uv.y - frac(GTime * PRollSpeed)) - 0.02, 0.08);

	// corner vignette matched to the same r^2 the barrel used
	float vig = 1.0 - PVignette * r2 * 0.5;

	float3 col = cur.rgb * scan * roll * saturate(vig);

	// The additive half of the raster, on the LINE (1 - band) rather than in
	// the gap. Narrowed with a power so it reads as scanlines and not an
	// overall lift, and riding the same vignette and roll as everything else
	// so the glow does not float free of the tube.
	col += PScanGlow * pow(1.0 - band, 3.0) * roll * saturate(vig);

	// phosphor palette: luminance indexes the ramp
	float lum = dot(col, float3(0.299, 0.587, 0.114));
	float4 ramp = gRamp(Tex1, lum);
	col = lerp(col, ramp.rgb, PRampOn);

	// A wrapped panel composites OPAQUE, and the captured alpha is discarded.
	//
	// It cannot be trusted once anything 3D has been drawn into the capture: a
	// manually painted DModelPanel writes its MATERIAL's alpha, and a
	// VertexLitGeneric model's basetexture alpha is an envmap mask, not
	// coverage. Measured against a background at 235, the model's own pixels
	// came out at 62-70, so the panel composited nearly four times more
	// transparent exactly where the model was and the world showed straight
	// through it - a model-shaped hole with nothing in the colour to explain it.
	//
	// Gating on content does not rescue it either: a model's dark pixels
	// (12,12,12 in the capture) read as barely covered and the figure comes
	// back ghostly. Coverage cannot be inferred from colour.
	//
	// Fading still works, because the panel's own alpha arrives as VERTEX
	// alpha below and multiplies this. What is lost is a panel that wants to
	// be genuinely see-through - such a panel should not be wrapped.
	float outAlpha = inside;

	// Vertex colour and alpha are the panel's own: this is what lets a panel
	// fade in and out with the effect on it, rather than the CRT layer sitting
	// at full strength until the panel vanishes.
	//
	// Guarded, because only the FINAL hop comes through the vgui surface path
	// that carries a colour. Intermediate render-target hops go through
	// render.DrawScreenQuad, which supplies none - and an unguarded multiply
	// would take the whole chain to black on any panel with more than one
	// stage. An all-zero colour means "no colour supplied", not "invisible".
	float4 vcol = i.color;
	float supplied = step(0.0001, vcol.r + vcol.g + vcol.b + vcol.a);

	vcol = lerp(float4(1.0, 1.0, 1.0, 1.0), vcol, supplied);

	return float4(col * inside * GIntensity * vcol.rgb, outAlpha * vcol.a);
}
