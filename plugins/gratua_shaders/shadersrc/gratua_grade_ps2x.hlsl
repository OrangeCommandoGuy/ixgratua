// L7 gratua_grade - luminance gradient-map grade.
// Each pixel's luminance looks up a 1-D ramp and the original hue is
// discarded (or partially kept): the whole look lives in the ramp texture,
// so a SIGNALIS trip, a flashback bleach or a scene grade are authored as
// colour stops in Lua, not as code.
//
// Reads the framebuffer: $basetexture _rt_FullFrameFB, ramp in $texture1.
// The Lua binding must honour ix.shadermask and bail on Suppressed().
//
// Constant map:
//   c0: blackPoint, contrast, blend, invert
//   c1: vignetteRadius, vignetteSoft, collapse, hueKeep
//   c3: (free), (free), time, intensity

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PBlack    Constants0.x
#define PContrast Constants0.y
#define PBlend    Constants0.z
#define PInvert   Constants0.w
#define PVigRad   Constants1.x
#define PVigSoft  Constants1.y
#define PCollapse Constants1.z
#define PHueKeep  Constants1.w

float4 main(PS_INPUT i) : COLOR
{
	float3 src = tex2D(TexBase, i.uv).rgb;
	float lum = dot(src, float3(0.299, 0.587, 0.114));

	// crush the blacks first - the darks do most of the work - then the
	// contrast curve, then the negative beat
	float t = saturate((lum - PBlack) / max(1.0 - PBlack, 0.001));
	t = pow(t, max(PContrast, 0.0001));
	t = lerp(t, 1.0 - t, PInvert);

	float3 graded = tex2D(Tex1, float2(t, 0.25)).rgb;

	// hueKeep folds a fraction of the source chroma back in, for grades
	// gentler than a full palette replacement
	float3 chroma = src / max(lum, 0.001);
	graded = lerp(graded, graded * chroma, PHueKeep);

	// vignette that tightens as collapse rises; a radius past ~1 never
	// reaches the frame, which is the disabled state
	float vr = PVigRad * (1.0 - PCollapse);
	float vig = 1.0 - smoothstep(vr, vr + max(PVigSoft, 0.0001), length(i.uv - 0.5));
	graded *= vig;

	return float4(lerp(src, graded, saturate(PBlend * GIntensity)), 1.0);
}
