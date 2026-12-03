// L13 gratua_hexleak - an entity liquifying.
// A material-override redraw (ix.shader.DrawHexLeak) that renders the target
// as flowing glitch: a smooth fbm flow field drags the scene through the
// body (multi-tap smear, so it streaks like broken inter-frames), soft bands
// of stronger melt drift up the model, the surface erodes into liquid holes
// that open and close, the split fringes along the flow, and a fresnel rim
// keeps the silhouette readable. Hexes are an accent only: a faint wire
// shimmer where the melt is strong. The Lua half adds ghost echoes that
// orbit smoothly and sways the body through the vertex shader's static
// deformation field, so the geometry shears as it drifts.
//
// PALETTE: schema greys plus one red. `mono` desaturates the refracted
// scene toward those greys, `ember` decides how much red bleeds into the
// rim, the fringe and the wire. ember = 0 is pure black-and-white.
//
// Studio contract (measured): $softwareskin hands the VS world-space skinned
// vertices; mpos is world, normals arrive outward from gratua_leak_vsxx,
// eye rides AuxParams[0], entity origin rides ExtraParams[0]. VPOS supplies
// the framebuffer coordinate.
//
// Constant map:
//   c0: flowScale, bands, leak, drift
//   c1: fringe, ember, rimPower, rimBias
//   c2: hexAmount, dissolve, mono, energy
//   c3: vglitch (VS-consumed), ghost (Lua-consumed), time, intensity

#define GRATUA_SM30 1

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PFlowScale  Constants0.x
#define PBands      Constants0.y
#define PLeak       Constants0.z
#define PDrift      Constants0.w
#define PFringe     Constants1.x
#define PEmber      Constants1.y
#define PRimPower   Constants1.z
#define PRimBias    Constants1.w
#define PHexAmount  Constants2.x
#define PDissolve   Constants2.y
#define PMono       Constants2.z
#define PEnergy     Constants2.w

static const float kTwoPi = 6.28318530718;
static const float2 kHexRatio = float2(1.5, 0.86602540378);
static const float kHexCells = 0.08; // surface hex density per world unit

static const float3 kLumW     = float3(0.30, 0.59, 0.11);
static const float3 kEmberLow = float3(0.698, 0.165, 0.129); // redMid  178,42,33
static const float3 kEmberMid = float3(0.875, 0.243, 0.196); // red     223,62,50
static const float3 kBone     = float3(0.949, 0.867, 0.839); // tx     242,221,214

float Sqr(float a) { return a * a; }
float CwiseMax3(float3 v) { return max(v.x, max(v.y, v.z)); }
float Luma(float3 c) { return dot(c, kLumW); }

float3 Accent(float t, float ember)
{
	t = saturate(t);

	float3 grey = lerp(float3(0.30, 0.29, 0.28), kBone, t);
	float3 fire = (t < 0.5)
		? lerp(kEmberLow, kEmberMid, t * 2.0)
		: lerp(kEmberMid, kBone, (t - 0.5) * 2.0);

	return lerp(grey, fire, saturate(ember));
}

float3 Cart2Bary(float2 p)
{
	return float3(p.y * 1.15470054, p.x + p.y * 0.57735027, -p.x + p.y * 0.57735027);
}

void HexTile(float2 uv, out float3 bary, out float2 ij)
{
	float2 span = 2.0 * kHexRatio;
	float2 q = (uv + kHexRatio) / span;
	float2 uvClip = (q - floor(q)) * span - kHexRatio;

	ij = floor(q) * 2.0;
	bary = Cart2Bary(uvClip);

	if (bary.x > 0.0)
	{
		if (bary.z > 1.0) { bary += float3(-1.0, 1.0, -2.0); ij += float2(-1.0, 1.0); }
		else if (bary.y > 1.0) { bary += float3(-1.0, -2.0, 1.0); ij += float2(1.0, 1.0); }
	}
	else
	{
		if (bary.y < -1.0) { bary += float3(1.0, 2.0, -1.0); ij += float2(-1.0, -1.0); }
		else if (bary.z < -1.0) { bary += float3(1.0, -1.0, 2.0); ij += float2(1.0, -1.0); }
	}
}

float4 main(PS_INPUT_M i) : COLOR
{
	float2 res = float2(
		TexBaseSize.x > 0.0 ? 1.0 / TexBaseSize.x : 1920.0,
		TexBaseSize.y > 0.0 ? 1.0 / TexBaseSize.y : 1080.0);

	float3 Ng = normalize(i.normal.xyz);
	float3 V = normalize(AuxParams[0].xyz - i.mpos);

	// double-sided rim: rear faces otherwise flood at grazing angle
	float3 N = (dot(Ng, V) < 0.0) ? -Ng : Ng;
	float rim = gFresnel(N, V, PRimPower, PRimBias);

	// entity-anchored coordinates so the flow sticks while it moves
	float lz = i.mpos.z - ExtraParams[0].z;
	float2 lxy = i.mpos.xy - ExtraParams[0].xy;

	float td = GTime * PDrift;
	float2 np = float2(lxy.x + lxy.y, lz) * PFlowScale;

	// smooth flow over the surface, plus soft bands of stronger melt
	// drifting up the body
	float2 flow = float2(
		gFbm2(np + float2(0.0, td * 0.5)) - 0.5,
		gFbm2(np + float2(19.3, td * 0.37)) - 0.5);

	float band = 0.5 + 0.5 * sin(lz * PBands * kTwoPi + td * 1.7
		+ (gVnoise(float2(lz * 0.2, td * 0.4)) - 0.5) * 4.0);
	float melt = saturate(0.35 + 0.65 * band);

	// dragged refraction: the scene streaks through the body along the flow
	float2 disp = float2(flow.x * 2.0, flow.y) * PLeak * melt;

	float3 scene = float3(0.0, 0.0, 0.0);

	[unroll]
	for (int k = 0; k < 4; k++)
	{
		float2 px = i.pos + disp * (0.25 + 0.75 * float(k) / 3.0);
		scene += tex2D(TexBase, saturate((px + 0.5) / res)).rgb;
	}

	scene *= 0.25;

	// to the schema greys before anything tints it
	scene = lerp(scene, Luma(scene).xxx, PMono);

	// separation along the flow, painted in ember rather than as an RGB
	// split - a red-and-black tearing edge instead of a rainbow fringe
	float fl = length(disp);
	float2 fd = (fl > 0.25) ? (disp / fl) : float2(1.0, 0.0);
	float2 pxc = i.pos + disp;

	float lumA = Luma(tex2D(TexBase, saturate((pxc + fd * PFringe + 0.5) / res)).rgb);
	float lumB = Luma(tex2D(TexBase, saturate((pxc - fd * PFringe + 0.5) / res)).rgb);

	scene += lerp(float3(1.0, 1.0, 1.0), kEmberMid * 1.6, saturate(PEmber)) * (lumA - lumB) * 0.5;

	// liquid erosion: holes open and close as the noise drifts; dissolve 0
	// keeps the body whole
	float er = gFbm2(np * 2.3 + float2(td * 0.29, 7.1));
	float present = smoothstep(0.0, 0.4, er + 0.45 - PDissolve);

	// rim and melt sheen, both on the ash/ember ramp
	float3 sheen = Accent(saturate(Luma(scene) * 1.3), PEmber);

	float3 rgb = scene * (0.9 + 0.4 * rim);
	rgb = lerp(rgb, rgb * (sheen * 1.35 + 0.12), melt * 0.45);
	rgb += Accent(0.75, PEmber) * rim * PEnergy;

	// minimal hex: wire shimmer only where the melt is strong
	float3 bary;
	float2 ij;
	HexTile(float2(lxy.x + lxy.y, lz) * kHexCells, bary, ij);

	float wire = smoothstep(0.88, 0.985, CwiseMax3(abs(bary)));
	rgb += Accent(frac(dot(ij, float2(0.131, 0.293)) + td * 0.02), PEmber)
		* wire * PHexAmount * melt * melt;

	return float4(saturate(rgb), saturate(present * GIntensity));
}
