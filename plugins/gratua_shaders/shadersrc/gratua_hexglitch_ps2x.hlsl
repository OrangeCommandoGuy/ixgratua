// L12 gratua_hexglitch - the view liquifying.
// Datamosh-flavoured corruption of the live frame: a smooth fbm flow field
// drags the image around (multi-tap smear along the flow, so it streaks
// rather than just warps), melt patches drift across the screen, a slow
// wandering seam tears the frame sideways, the split fringes along the local
// flow and the image lags itself the way broken inter-frames do. The hex
// identity survives only as a faint wire shimmer over the melting regions.
// Underneath, a quiet CRT layer: low row static and the occasional band tear.
// Everything continuous - no rerolled masks, no cell slideshow.
//
// PALETTE: the schema is near-black warm greys (ink 6,5,4 .. tx 242,221,214)
// with one signature red (223,62,50). There is no spectrum here - `mono`
// desaturates the corrupted image toward those greys and `ember` decides how
// much red bleeds into what the corruption touches. ember = 0 is pure
// black-and-white.
//
// Coordinates come from VPOS. The material MUST carry $vertextransform 1
// (measured: without it the stock vertex path covers 3/4 of the screen and
// hands TEXCOORD0 as ~0) - ix.shader.GetMaterial sets it for screen units.
//
// Constant map:
//   c0: speed, flowScale, corruption, chroma
//   c1: staticAmount, tearAmount, leak, ember
//   c2: hexAmount, hexCells, smear, seam
//   c3: flux, mono, time, intensity

#define GRATUA_SM30 1

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PSpeed      Constants0.x
#define PFlowScale  Constants0.y
#define PCorruption Constants0.z
#define PChroma     Constants0.w
#define PStatic     Constants1.x
#define PTear       Constants1.y
#define PLeak       Constants1.z
#define PEmber      Constants1.w
#define PHexAmount  Constants2.x
#define PHexCells   Constants2.y
#define PSmear      Constants2.z
#define PSeam       Constants2.w
#define PFlux       Constants3.x
#define PMono       Constants3.y

static const float kTwoPi = 6.28318530718;
static const float2 kHexRatio = float2(1.5, 0.86602540378);

// the schema's own colours, linearised by eye from ix.gratua.colors
static const float3 kLumW     = float3(0.30, 0.59, 0.11);
static const float3 kEmberLow = float3(0.698, 0.165, 0.129); // redMid  178,42,33
static const float3 kEmberMid = float3(0.875, 0.243, 0.196); // red     223,62,50
static const float3 kBone     = float3(0.949, 0.867, 0.839); // tx     242,221,214

float Sqr(float a) { return a * a; }
float Sin01(float a) { return 0.5 * sin(a) + 0.5; }
float CwiseMax3(float3 v) { return max(v.x, max(v.y, v.z)); }
float Luma(float3 c) { return dot(c, kLumW); }

// Accent colour for anything the corruption lights up: a neutral grey ramp
// that `ember` bends toward the schema red. Never a hue wheel.
float3 Accent(float t, float ember)
{
	t = saturate(t);

	float3 grey = lerp(float3(0.30, 0.29, 0.28), kBone, t);
	float3 fire = (t < 0.5)
		? lerp(kEmberLow, kEmberMid, t * 2.0)
		: lerp(kEmberMid, kBone, (t - 0.5) * 2.0);

	return lerp(grey, fire, saturate(ember));
}

// attack-hold-release envelope driving the corruption surge each cycle
float KickDrop(float t, float2 p0, float2 p1, float2 p2, float2 p3)
{
	if (t < p1.x)
	{
		return lerp(p0.y, p1.y, max(0.0, exp(-Sqr((t - p1.x) * 2.14596603 / (p1.x - p0.x))) - 0.01) / 0.99);
	}
	else if (t < p2.x)
	{
		return lerp(p1.y, p2.y, (t - p1.x) / (p2.x - p1.x));
	}

	return lerp(p3.y, p2.y, max(0.0, exp(-Sqr((t - p2.x) * 2.14596603 / (p3.x - p2.x))) - 0.01) / 0.99);
}

float3 Cart2Bary(float2 p)
{
	return float3(p.y * 1.15470054, p.x + p.y * 0.57735027, -p.x + p.y * 0.57735027);
}

// hex tiling, kept only for the wire accent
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

// quiet CRT layer: low-amplitude row static plus the occasional band tear.
// Clocks quantize GTime; the fmod keeps the sin hash in precision.
bool Interfere(inout float2 xy, float2 res)
{
	float t = fmod(GTime, 1024.0);
	float frameHash = gHash21(float2(floor(t * 6.0), 3.71));
	bool displaced = false;

	float interP = 0.01;
	float displacement = res.x * 0.01 * PStatic;

	if (frameHash < 0.1)
	{
		interP = 0.5;
		displacement = res.x * 0.02 * PStatic;
	}

	float rowClock = floor(t * 24.0);
	float row = floor(xy.y * 0.5);
	float rowA = gHash21(float2(row, rowClock));
	float rowB = gHash21(float2(row + 61.7, rowClock));

	if (rowA < interP)
	{
		float mag = lerp(-1.0, 1.0, rowB);
		xy.x -= displacement * sign(mag) * Sqr(abs(mag));
	}

	float vGate = 1.0 - 0.07 * PTear;
	float hGate = vGate - 0.25 * PTear;

	if (frameHash > vGate)
	{
		float dispX = gHash21(float2(floor(t * 6.0), 8.783));
		float dispY = gHash21(float2(floor(t * 5.0), 36.47));

		if (xy.y > (1.0 - dispX) * res.y)
		{
			xy.y -= lerp(-1.0, 1.0, dispY) * res.y * 0.2;
			displaced = true;
		}
	}
	else if (frameHash > hGate)
	{
		float dispX = gHash21(float2(floor(t * 6.7), 14.72));
		float dispY = gHash21(float2(floor(t * 5.45), 28.75));
		float dispZ = gHash21(float2(floor(t * 8.57), 87.56));

		if (xy.y > dispX * res.y && xy.y < (dispX + 0.1 * dispZ) * res.y)
		{
			xy.x -= lerp(-1.0, 1.0, dispY) * res.x * 0.5;
			displaced = true;
		}
	}

	return displaced;
}

float3 SampleFB(float2 px, float2 res)
{
	return tex2D(TexBase, saturate((px + 0.5) / res)).rgb;
}

float4 main(PS_INPUT i) : COLOR
{
	float2 res = float2(
		TexBaseSize.x > 0.0 ? 1.0 / TexBaseSize.x : 1920.0,
		TexBaseSize.y > 0.0 ? 1.0 / TexBaseSize.y : 1080.0);

	float2 xy = i.pos;
	float3 clean = SampleFB(xy, res);

	float2 xyI = xy;
	bool isDisplaced = Interfere(xyI, res);

	// choreography: the melt breathes and surges, always smoothly
	float t = GTime * PSpeed;
	float phase = frac(t);
	float surge = 0.0;

	if (phase > 0.85)
	{
		surge = max(0.0, KickDrop((phase - 0.85) / 0.15,
			float2(0.0, 0.0), float2(0.2, 0.9), float2(0.45, 0.7), float2(1.0, 0.0)));
	}

	float breathe = lerp(1.0, 0.35 + 0.65 * Sin01(kTwoPi * phase), PFlux);
	float C = saturate(PCorruption * breathe + surge * 0.5 + (isDisplaced ? 0.25 : 0.0));

	// the flow field: two drifting fbm channels give a smooth vector per
	// pixel, and a slower, larger fbm decides which patches melt
	float td = GTime * PSpeed * 2.5;
	float2 p = xyI / res.y * PFlowScale;

	float2 flow = float2(
		gFbm2(p + float2(0.0, td * 0.31)) - 0.5,
		gFbm2(p + float2(37.7, td * 0.23)) - 0.5);

	float melt = smoothstep(0.32, 0.78, gFbm2(p * 0.37 + float2(td * 0.05, -td * 0.04)));
	melt = saturate(melt + 0.15) * C;

	// wandering seam: one horizontal line where the frame shears sideways,
	// drifting and easing rather than snapping
	float seamY = res.y * (0.5 + 0.42 * (gVnoise(float2(td * 0.13, 7.7)) * 2.0 - 1.0));
	float seamG = exp(-Sqr((xyI.y - seamY) / (0.04 * res.y)));
	float seamOff = (gVnoise(float2(td * 0.21, 33.1)) - 0.5) * 2.0;

	float2 base = xyI;
	base.x += seamG * seamOff * PSeam * 0.2 * res.x * C;

	// displacement plus a directional smear along it: the drag is what
	// makes it read as moshing instead of warping
	float2 disp = flow * 2.0 * PLeak * res.y * melt;
	float2 px = base + disp;

	float3 smear = float3(0.0, 0.0, 0.0);

	[unroll]
	for (int k = 0; k < 5; k++)
	{
		smear += SampleFB(base + disp * (float(k) * 0.25), res);
	}

	smear *= 0.2;

	float3 body = lerp(SampleFB(px, res), smear, PSmear * saturate(melt * 1.6));

	// drop to the schema's greys before anything tints it
	body = lerp(body, Luma(body).xxx, PMono);

	// separation along the local flow. Instead of an RGB split (which reads
	// as red/cyan rainbow), the two offset taps are compared in LUMA and the
	// difference is painted in ember - a red-and-black tearing edge.
	float fl = length(disp);
	float2 fd = (fl > 0.5) ? (disp / fl) : float2(1.0, 0.0);
	float split = PChroma * (0.4 + 2.2 * melt) * C;

	float lumA = Luma(SampleFB(px + fd * split, res));
	float lumB = Luma(SampleFB(px - fd * split, res));
	float edge = lumA - lumB;

	body += lerp(float3(1.0, 1.0, 1.0), kEmberMid * 1.6, saturate(PEmber)) * edge * 0.55;

	// frame-drag: luma from near the true position, body from the smear - the
	// image keeps moving while its brightness lags behind
	float lumN = Luma(SampleFB(base + disp * 0.15, res));
	float lumBody = Luma(body);
	body = lerp(body, body * (lumN / max(lumBody, 0.02)), 0.35 * saturate(melt));

	// ember sheen over the melt: darks sink toward maroon, highs toward bone
	float3 sheen = Accent(saturate(Luma(body) * 1.3), PEmber);
	body = lerp(body, body * (sheen * 1.35 + 0.1), saturate(melt) * 0.55);

	// minimal hex: a faint wire, and only where the frame is melting hard,
	// only in drifting patches, and never floating over darkness - the wire
	// lights the image, it is not its own layer
	float3 bary;
	float2 ij;
	HexTile((xyI - res * 0.5) / res.y * PHexCells, bary, ij);

	float wire = smoothstep(0.88, 0.985, CwiseMax3(abs(bary)));
	wire *= melt * melt * smoothstep(0.45, 0.8, gFbm2(p * 0.9 + float2(td * 0.09, 51.7)));
	wire *= 0.2 + 0.8 * saturate(Luma(body) * 2.0);

	body += Accent(frac(dot(ij, float2(0.131, 0.293)) + td * 0.03), PEmber)
		* wire * PHexAmount * (0.5 + 0.5 * surge);

	// gentle contrast crush where the corruption bites, so the greys read as
	// the schema's black-and-bone rather than flat television grey
	float3 crushed = body * body * (3.0 - 2.0 * body);
	body = lerp(body, crushed, C * 0.35);

	return float4(lerp(clean, saturate(body), GIntensity), 1.0);
}
