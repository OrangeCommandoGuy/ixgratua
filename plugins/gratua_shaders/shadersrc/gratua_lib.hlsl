// Gra'tua shader library - shared primitives. Include after gratua_common.hlsl.
// Everything here must unroll clean under ps_2_b: no gradients (fwidth/ddx),
// no dynamic loops, literal octave counts.

// Rim term: 0 facing the eye, 1 at grazing angles. bias lifts facing surfaces
// so the result reads as a sheen instead of an outline. Invert at the call
// site (1 - gFresnel) for suppression surfaces.
float gFresnel(float3 N, float3 V, float power, float bias)
{
	return saturate(bias + (1.0 - bias) * pow(1.0 - saturate(dot(N, V)), power));
}

float gHash21(float2 p)
{
	return frac(sin(dot(p, float2(12.9898, 78.233))) * 43758.5453);
}

// Smoothed value noise over an integer lattice.
float gVnoise(float2 p)
{
	float2 i = floor(p);
	float2 f = frac(p);
	f = f * f * (3.0 - 2.0 * f);

	float a = gHash21(i);
	float b = gHash21(i + float2(1.0, 0.0));
	float c = gHash21(i + float2(0.0, 1.0));
	float d = gHash21(i + float2(1.0, 1.0));

	return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
}

// Two fixed octaves.
float gFbm2(float2 p)
{
	return gVnoise(p) * 0.667 + gVnoise(p * 2.03) * 0.333;
}

// A field of short-lived bright specks: one per cell, each on its own clock,
// popping in and dying out. Deterministic in (p, t) - nothing rerolls, so it
// sputters rather than flickers. Returns the speck brightness at p.
float gSparks(float2 p, float t)
{
	float2 id = floor(p);
	float2 f = p - id;

	float h = gHash21(id);
	float life = frac(t * (0.5 + 0.9 * h) + h * 7.13);

	float2 sp = float2(0.15, 0.1) + 0.7 * float2(gHash21(id + 3.1), gHash21(id + 9.7));
	sp.y += life * 0.25 * (0.5 + h);

	float speck = pow(saturate(1.0 - length(f - sp) * 2.6), 8.0);
	float env = saturate(life * 6.0) * (1.0 - life) * (1.0 - life);

	return speck * env * 2.2;
}

// Signed distance to a ring band centred on radius r.
float gRingSDF(float2 fromCenter, float r, float halfWidth)
{
	return abs(length(fromCenter) - r) - halfWidth;
}

// Coverage for a signed distance with parametric softness. ps_2_b has no
// fwidth, so softness arrives from Lua instead of a derivative.
float gSoftEdge(float d, float softness)
{
	softness = max(softness, 0.0001);
	return 1.0 - smoothstep(-softness, softness, d);
}

// Three octaves, for a surface seen close up where two read flat. gFbm2 stays
// the two-octave version other units built their look on.
float gFbm3(float2 p)
{
	return gVnoise(p) * 0.50 + gVnoise(p * 2.03) * 0.30 + gVnoise(p * 4.07) * 0.20;
}

// --- thin-film optics: the soap-bubble primitives --------------------------

// Film thickness in interference orders, before the view angle is applied.
// The domain WARPS rather than scrolls: a soap film drains and folds into
// itself, so its pattern stretches and curls in place instead of sliding
// past, and that motion is most of what separates a bubble from a texture.
// The warp is single-octave on purpose - it only has to bend the domain, and
// three octaves there cost as much again as the field being warped.
float gFilmOrder(float2 p, float t)
{
	float2 warp = float2(
		gVnoise(p * 0.5 + float2(t * 0.035, t * 0.011)),
		gVnoise(p * 0.5 + float2(3.7, 1.9) - float2(t * 0.014, t * 0.030)));

	return gFbm3(p + (warp - 0.5) * 1.7);
}

// Interference fringes for a film of that thickness seen at that angle.
//
// Path length through the film goes as 1/cos(theta), and that single term is
// why the fringes crowd toward a silhouette and stretch across a face - why
// the pattern belongs to a curved SURFACE instead of sitting painted on one.
// A cell lattice has no such relationship to view angle, which is why no
// amount of tuning ever made one read as a bubble.
//
// Three details are load-bearing, all measured: cos is clamped because at the
// true silhouette the order count runs away; the power is hard because a
// raised cosine is bright across half its period and saturates a surface into
// white; and dense fringes fade out because past a few orders per pixel the
// pattern is aliasing rather than iridescence.
float gFringe(float thickness, float cosT, float scale)
{
	float t = max(cosT, 0.16);
	float order = thickness * scale / t;

	float bands = pow(0.5 - 0.5 * cos(order * 6.2831853), 3.2);
	bands *= 0.15 + 0.85 * smoothstep(0.10, 0.34, t);

	return bands * saturate(1.0 - (order - 5.0) * 0.06);
}

// The highlight: a broad sheen with a small hard spot inside it. A bubble is
// a mirror before it is anything else, and this is what says the surface is
// curved, thin and wet. Feed it a PERTURBED normal where there is one, so the
// highlight swims with the film instead of sitting on the geometry. Measured:
// an exponent of 220 puts the hot spot inside a couple of pixels at any
// honest range, which is a highlight nobody can see.
float gGlint(float3 N, float3 V, float3 key)
{
	float3 H = normalize(key + V);
	float NdH = saturate(dot(N, H));

	return pow(NdH, 70.0) * 1.15 + pow(NdH, 8.0) * 0.25;
}

// 256x2 ramp LUT, the MGFX layout: rgb on the top row, alpha (stored in the
// red channel) on the bottom row so gamma-on-write never touches it.
float4 gRamp(sampler s, float t)
{
	float u = saturate(t);
	float3 rgb = tex2D(s, float2(u, 0.25)).rgb;
	float a = tex2D(s, float2(u, 0.75)).r;

	return float4(rgb, a);
}
