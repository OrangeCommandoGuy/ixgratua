// L8 gratua_signal - signal degradation.
// One quality scalar from 1.0 (clean) to 0.0 (dead) staging five broadcast
// artifacts in the order a dying carrier dies: chroma bleed first, then
// static, tear lines, dropout blocks, sync roll, and a terminal flicker.
// Each artifact keeps its own strength parameter so "jammed" and "dying
// power" read differently at the same quality.
//
// Reads the framebuffer: $basetexture _rt_FullFrameFB. The Lua binding must
// honour ix.shadermask and bail on Suppressed(), like every screen pass.
//
// Constant map:
//   c0: quality, static, tear, chroma
//   c1: dropout, roll, blockScale, tearDensity
//   c3: (free), (free), time, intensity

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PQuality     Constants0.x
#define PStatic      Constants0.y
#define PTear        Constants0.z
#define PChroma      Constants0.w
#define PDropout     Constants1.x
#define PRoll        Constants1.y
#define PBlockScale  Constants1.z
#define PTearDensity Constants1.w

// How strongly an artifact shows once quality drops below its threshold.
float Gate(float quality, float threshold)
{
	return saturate((threshold - quality) / threshold);
}

float4 main(PS_INPUT i) : COLOR
{
	float degrade = 1.0 - PQuality;
	float2 uv = i.uv;

	// sync roll: the whole frame scrolls vertically, only near the bottom of
	// the quality range, faster the worse it gets
	float rollGate = Gate(PQuality, 0.35) * PRoll;
	uv.y = frac(uv.y + frac(GTime * (0.4 + degrade * 1.2)) * rollGate);

	// tear lines: horizontal bands displace sideways, re-seeded 8x a second;
	// more bands tear as the gate rises
	float band = floor(uv.y * PTearDensity);
	float reroll = floor(GTime * 8.0);
	float tearGate = Gate(PQuality, 0.7) * PTear;
	float tears = step(1.0 - 0.4 * tearGate, gHash21(float2(band, reroll)));
	uv.x += (gHash21(float2(band, reroll + 77.7)) - 0.5) * 0.2 * tearGate * tears;

	// chroma bleed: the first thing a weak carrier loses is convergence
	float sep = 0.012 * Gate(PQuality, 0.9) * PChroma;

	float3 col;
	col.r = tex2D(TexBase, uv + float2(sep, 0.0)).r;
	col.g = tex2D(TexBase, uv).g;
	col.b = tex2D(TexBase, uv - float2(sep, 0.0)).b;

	// static: white noise mixed over the image
	float n = gHash21(floor(uv * 719.0) + frac(GTime) * 313.0);
	col = lerp(col, n.xxx, degrade * PStatic * 0.55);

	// dropout blocks: square-ish cells go dark, rerolled out of sync with
	// the tears; TexBaseSize corrects the aspect when the engine provides it
	float aspect = TexBaseSize.x > 0.0 ? TexBaseSize.y / TexBaseSize.x : 1.778;
	float2 cell = floor(uv * float2(PBlockScale * aspect, PBlockScale));
	float drop = step(gHash21(cell + floor(GTime * 6.0) * 0.37), Gate(PQuality, 0.5) * PDropout * 0.5);
	col *= 1.0 - drop * 0.85;

	// terminal flicker: the frame gutters before it dies
	float dead = Gate(PQuality, 0.15);
	col *= 1.0 - dead * (0.5 + 0.5 * gHash21(float2(floor(GTime * 24.0), 3.3)));

	return float4(lerp(tex2D(TexBase, i.uv).rgb, col, GIntensity), 1.0);
}
