// L19 gratua_lens - water on the glass.
// Droplets cling to the viewport, run when they get heavy, and drag a trail
// of smaller beads behind them; each one refracts the frame through its own
// curvature, so the scene bends inside a drop instead of a texture being
// pasted over it. A wetness term softens everything between the drops.
//
// The motion is CONTINUOUS: a drop's slide is an eased phase of GTime, and
// every drop's identity comes from its cell, so nothing is ever rerolled -
// drops never pop into new places, they only run and wrap.
//
// PALETTE: refraction is colourless by nature; `tint` exists so the same unit
// can play blood on the lens in the schema red without becoming a hue effect.
//
// Requires $vertextransform 1 (ix.shader screen units set it); coordinates
// come from VPOS.
//
// Constant map:
//   c0: amount, cells, speed, dropSize
//   c1: refract, trail, wetness, streak
//   c2: tint, fog, grain, aspectLock
//   c3: (spare), (spare), time, intensity

#define GRATUA_SM30 1

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PAmount     Constants0.x
#define PCells      Constants0.y
#define PSpeed      Constants0.z
#define PDropSize   Constants0.w
#define PRefract    Constants1.x
#define PTrail      Constants1.y
#define PWetness    Constants1.z
#define PStreak     Constants1.w
#define PTint       Constants2.x
#define PFog        Constants2.y
#define PGrain      Constants2.z

static const float3 kLumW = float3(0.30, 0.59, 0.11);
static const float3 kRed  = float3(0.875, 0.243, 0.196); // schema red

// One layer of running drops. Each cell owns a drop whose slide is an eased
// sine of time - it hangs, releases, runs, and hangs again, which is what
// water actually does on glass. Returns coverage and writes the surface
// gradient used to bend the frame.
float DropLayer(float2 uv, float scale, float phase, out float2 grad)
{
	float2 st = uv * scale;
	float2 id = floor(st);
	float2 gv = frac(st) - 0.5;

	float n = gHash21(id);
	float t = GTime * PSpeed + n * 6.2831853;

	// eased slide: nested sines hold the drop, then let it drop quickly
	float slide = sin(t + sin(t + sin(t) * 0.5)) * 0.42;

	// horizontal wander is tiny - drops do not drift sideways much
	float wobble = (gHash21(id + 31.7) - 0.5) * 0.28;

	float2 p = gv - float2(wobble, slide);
	float size = PDropSize * (0.55 + 0.75 * gHash21(id + 7.3));

	float d = length(p * float2(1.0, 0.82));
	float drop = smoothstep(size, size * 0.35, d);

	// the trail: smaller beads left along the path the drop has already run
	float2 tp = gv - float2(wobble, 0.0);
	float above = smoothstep(slide, slide + 0.5, gv.y);
	float lane = smoothstep(size * 0.55, 0.0, abs(tp.x));
	float beads = frac(gv.y * 9.0 + n * 10.0);
	float trail = lane * above * smoothstep(0.75, 1.0, beads) * PTrail;

	float cover = saturate(drop + trail * 0.55);

	// gradient points out of the drop; that is the refraction direction
	grad = p * cover;

	return cover * step(0.35, n + phase);
}

float4 main(PS_INPUT i) : COLOR
{
	float2 res = float2(
		TexBaseSize.x > 0.0 ? 1.0 / TexBaseSize.x : 1920.0,
		TexBaseSize.y > 0.0 ? 1.0 / TexBaseSize.y : 1080.0);

	float2 uv = saturate((i.pos + 0.5) / res);
	float3 clean = tex2D(TexBase, uv).rgb;

	float amount = saturate(PAmount);
	if (amount <= 0.002) { return float4(clean, 1.0); }

	// square the working space so drops stay round on a wide screen
	float aspect = res.x / res.y;
	float2 wuv = float2(uv.x * aspect, uv.y);

	float2 gradA, gradB;
	float layerA = DropLayer(wuv, PCells, 0.0, gradA);
	float layerB = DropLayer(wuv + float2(0.37, 0.21), PCells * 1.7, 0.15, gradB);

	float cover = saturate(layerA + layerB * 0.8) * amount;
	float2 grad = (gradA + gradB * 0.7) * amount;

	// bend the frame through the drops, and smear a little along the streaks
	float2 offset = -grad * PRefract * float2(1.0 / aspect, 1.0);
	offset.y -= cover * PStreak * 0.004;

	float3 col = tex2D(TexBase, saturate(uv + offset)).rgb;

	// wetness: everything between the drops loses a touch of definition, as
	// a wet lens does, using a cheap four-tap box
	float wet = PWetness * amount;

	if (wet > 0.001)
	{
		float2 o = float2(1.6, 1.6) / res;
		float3 blur = tex2D(TexBase, saturate(uv + offset + float2(o.x, 0.0))).rgb
			+ tex2D(TexBase, saturate(uv + offset - float2(o.x, 0.0))).rgb
			+ tex2D(TexBase, saturate(uv + offset + float2(0.0, o.y))).rgb
			+ tex2D(TexBase, saturate(uv + offset - float2(0.0, o.y))).rgb;

		col = lerp(col, blur * 0.25, saturate(wet * (0.35 + 0.65 * cover)));
	}

	// a drop concentrates light at its centre and darkens at its rim
	float rim = saturate(length(grad) * 6.0);
	col *= 1.0 + cover * 0.18 - rim * 0.22;

	// fog on the glass: a flat lift that washes contrast, scaled by wetness
	float lum = dot(col, kLumW);
	col = lerp(col, lum.xxx * 0.9 + 0.06, saturate(PFog * amount));

	// tint exists for blood rather than colour: it stains only where water is
	col = lerp(col, col * (kRed * 1.4 + 0.15), saturate(PTint) * cover);

	float g = gHash21(i.pos * 0.77 + frac(GTime) * 41.3) - 0.5;
	col += g * PGrain * amount * 0.08;

	return float4(lerp(clean, saturate(col), GIntensity), 1.0);
}
