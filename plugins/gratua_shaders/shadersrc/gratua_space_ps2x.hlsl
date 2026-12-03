// L11 gratua_space - procedural scene backdrop.
// Three parallax layers of cell-hashed stars with twinkle, an fbm nebula
// coloured by the ramp, and hyperspace streaks that the streak parameter
// morphs in - generated, so a clientscenes backdrop never tiles or
// pixelates. Parallax arrives from Lua as a uv offset (offsetX/Y, scaled
// per layer), so the scene camera drives the drift.
//
// Constant map:
//   c0: starGain, twinkle, nebulaAmount, nebulaScale
//   c1: streak, streakSpeed, offsetX, offsetY
//   c2: parallax, seed, starSharp, -
//   c3: rampEnable, -, time, intensity

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PStarGain    Constants0.x
#define PTwinkle     Constants0.y
#define PNebulaAmt   Constants0.z
#define PNebulaScale Constants0.w
#define PStreak      Constants1.x
#define PStreakSpeed Constants1.y
#define POffsetX     Constants1.z
#define POffsetY     Constants1.w
#define PParallax    Constants2.x
#define PSeed        Constants2.y
#define PStarSharp   Constants2.z
#define PRampOn      Constants3.x

// one star per grid cell at a hashed offset, sharpened to a point
float StarLayer(float2 g, float sharp, float twinkle)
{
	float2 cell = floor(g);
	float2 f = frac(g);
	float2 off = float2(gHash21(cell + PSeed), gHash21(cell + PSeed + 19.7));

	float d = length(f - off);
	float b = gHash21(cell + PSeed + 7.3);

	float star = saturate(1.0 - d * 12.0);
	star = pow(star, 4.0) * pow(b, sharp);
	star *= 1.0 - twinkle * (0.5 + 0.5 * sin(GTime * (1.5 + b * 5.0) + b * 43.0));

	return star;
}

float4 main(PS_INPUT_V i) : COLOR
{
	float2 uv = i.uv - 0.5;
	float2 drift = float2(POffsetX, POffsetY) * PParallax;

	// three star layers, farther layers drifting less
	float stars = StarLayer((uv + drift) * 14.0, PStarSharp, PTwinkle)
		+ StarLayer((uv + drift * 0.55) * 27.0, PStarSharp + 3.0, PTwinkle) * 0.7
		+ StarLayer((uv + drift * 0.3) * 52.0, PStarSharp + 6.0, PTwinkle) * 0.45;
	stars *= PStarGain;

	// nebula: two fbm reads, ramp-coloured
	float2 np = (uv + drift * 0.4) * PNebulaScale;
	float n = gFbm2(np) * 0.62 + gFbm2(np * 2.73 + 13.1) * 0.38;
	n = saturate((n - 0.35) * 1.6) * PNebulaAmt;

	float4 nebula = gRamp(Tex1, saturate(n));
	float3 nebulaCol = lerp(n.xxx * float3(0.4, 0.5, 0.7), nebula.rgb * n, PRampOn);

	// hyperspace: long thin lines racing outward - cells narrow in angle,
	// stretched far along the radial coordinate
	float r = length(uv);
	float2 pol = float2(atan2(uv.y, uv.x) * 5.093, 6.0 / max(r, 0.03) - GTime * PStreakSpeed * 4.0);
	float streaks = pow(gVnoise(pol * float2(6.0, 0.05)), 8.0) * saturate(r * 5.0);

	float3 col = nebulaCol + stars.xxx * float3(0.92, 0.96, 1.0);
	col = lerp(col, streaks.xxx * float3(0.75, 0.85, 1.0) * 2.2 + stars.xxx * 0.3, PStreak);

	return float4(col * GIntensity * i.color.rgb, i.color.a);
}
