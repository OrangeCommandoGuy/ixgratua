// L4 gratua_shell - energy surface on the library unit sphere.
//
// The deflector dome, fourth design pass. The surface is a NOISE-PERTURBED
// FILM: two extra noise samples build a gradient that perturbs the shading
// normal, and that perturbed normal drives both the Fresnel rim and the
// refraction - so the field reads as a living energy membrane rather than a
// geometric shell, and the rim answers even face-on (which is what makes the
// interior visible without a separate parameter regime). Over the film run
// THIN-FILM INTERFERENCE BANDS: the soap-bubble read. A bubble's colour is
// not a texture but the phase difference between light bouncing off the front
// of the film and off the back, so it is a smooth function of thickness and
// view angle - which is why the bands are continuous curved contours that
// crowd toward the silhouette and swirl as the film drains, and why nothing
// about a bubble reads as cells. A specular GLINT joins them, because a
// bubble is a mirror before it is anything else. Energy pools at the base as
// a pure function of height.
//
// This shader COMPOSITES rather than adds: it samples what is behind the
// dome, bends and tints it, and lays the energy on top. Draw it with
// blend = "alpha" (the shield presets do).
//
// ONE surface per view ray away from the shell; in a band around it the two
// faces CROSSFADE - a binary choice popped the whole far wall in one frame
// after entry - and the film opens around the camera besides.
//
// The refraction offset is driven by the film GRADIENT, not by ddx/ddy of the
// mesh position - derivatives are constant per triangle on the coarse sphere
// mesh, which rendered the warp as visible facets ("blocky").
//
// Constant map (set by ix.shader from named params):
//   c0: rimPower, rimBias, rimInvert, bandScale   (interference orders)
//   c1: bandGain, rippleSpeed, rippleWidth, sweep
//   c2: sweepDir, overload, charge, refract
//   c3: rampEnable, chroma, time, intensity
//
// Matrix constants (Lua writes columns via SetUnpacked, so [k] reads clean):
//   ExtraParams[k] ($viewprojmat)    impact k: model-space unit dir xyz, start time w
//                                    (a NEGATIVE start marks a TOUCH - a body
//                                    crossing - drawn as a contour, no ripple)
//   AuxParams[0]   ($invviewprojmat) eye in model space (radii); w = WORLD radius
//
// $basetexture is _rt_FullFrameFB. The mesh is the library unit sphere, so the
// model-space position arriving on PS_INPUT_V.mpos IS the outward normal.

// VPOS finds this pixel on screen, which is how the pass reads what is behind
// the dome in order to bend it.
#define GRATUA_SM30 1

#include "gratua_common.hlsl"
#include "gratua_lib.hlsl"

#define PRimPower     Constants0.x
#define PRimBias      Constants0.y
#define PRimInvert    Constants0.z
#define PBandScale    Constants0.w
#define PBandGain     Constants1.x

// The fracture network's density is its own constant now. It used to ride the
// band scale, which stopped meaning "cells across the sphere" the moment the
// bands became interference orders.
#define CRACK_SCALE   10.0

// The key the glint reflects. Fixed in MODEL space and pre-normalised: the
// dome carries no light rig, and a highlight that wandered with the world
// would read as a moving lamp rather than as a curved surface.
#define SHELL_KEY     float3(-0.4214, 0.3813, 0.8228)
#define PRippleSpeed  Constants1.y
#define PRippleWidth  Constants1.z
#define PSweep        Constants1.w
#define PSweepDir     Constants2.x
#define POverload     Constants2.y
#define PCharge       Constants2.z
#define PRefract      Constants2.w
#define PRampOn       Constants3.x
#define PChroma       Constants3.y

#define PContactWidth     AuxParams[1].x
#define PContactGlitch    AuxParams[1].y
#define PContactIntensity AuxParams[1].z
#define PDepthReady       AuxParams[1].w
#define SCENE_DEPTH_RANGE 4000.0

struct PS_INPUT_SHELL
{
	float2 uv : TEXCOORD0;
	float4 color : TEXCOORD1;
	float3 mpos : TEXCOORD2;
	float viewDepth : TEXCOORD3;
	float2 pos : VPOS;
};

// One impact: a travelling ring plus a hot splash at the hit point itself for
// the first quarter second. Start time zero marks an empty slot. Literal
// ExtraParams indices at the call sites: ps_3_0 cannot index constant registers.
float RippleTerm(float3 N, float4 imp)
{
	float age = GTime - imp.w;
	float live = step(0.0001, imp.w) * step(0.0, age);

	float arc = acos(clamp(dot(N, imp.xyz), -1.0, 1.0));
	float front = age * PRippleSpeed;

	float band = gSoftEdge(abs(arc - front) - PRippleWidth * 0.5, PRippleWidth * 0.35);
	float fade = saturate(1.0 - front / 3.4);

	float young = saturate(1.0 - age * 4.0);
	float splash = gSoftEdge(arc - 0.11, 0.09) * young * 1.6;

	return (band * fade + splash) * live;
}

// A body crossing the field is NOT an impact: no ring, no splash - a soft cap
// of lattice light swells at the crossing point and dies. Touch slots carry a
// NEGATIVE start time; the ripple terms' live-gates already ignore those.
float TouchTerm(float3 N, float4 imp)
{
	float live = step(imp.w, -0.0001);
	float age = GTime + imp.w;

	float arc = acos(clamp(dot(N, imp.xyz), -1.0, 1.0));
	float cap = gSoftEdge(arc - 0.20, 0.14);

	float env = saturate(age / 0.15) * saturate(1.0 - (age - 0.35) / 0.85);

	return cap * env * live * step(0.0, age);
}

// A second, tighter ring behind the first: two fronts at different speeds read
// as energy moving through a medium rather than a drawn circle.
float RippleEcho(float3 N, float4 imp)
{
	float age = GTime - imp.w;
	float live = step(0.0001, imp.w) * step(0.0, age);

	float arc = acos(clamp(dot(N, imp.xyz), -1.0, 1.0));
	float front = age * PRippleSpeed * 0.62;

	float band = gSoftEdge(abs(arc - front) - PRippleWidth * 0.28, PRippleWidth * 0.5);

	return band * saturate(1.0 - front / 2.6) * live * 0.55;
}


// Fracture network: voronoi cell borders, STATIC on the surface - damage
// does not flow, so unlike everything else here the points never move. Each
// cell joins the network at its own damage threshold, so cracks SPREAD
// chunk by chunk as the pool drains instead of fading in uniformly.
float Cracks(float2 p, float damage)
{
	float2 id = floor(p);
	float2 f = p - id;

	float F1 = 8.0;
	float F2 = 8.0;
	float2 win = float2(0.0, 0.0);

	[unroll]
	for (int y = -1; y <= 1; y++)
	{
		[unroll]
		for (int x = -1; x <= 1; x++)
		{
			float2 g = float2(x, y);
			float2 cell = id + g;
			float2 o = g + float2(gHash21(cell), gHash21(cell + 17.31)) - f;
			float d = dot(o, o);

			if (d < F1)
			{
				F2 = F1;
				F1 = d;
				win = cell;
			}
			else
			{
				F2 = min(F2, d);
			}
		}
	}

	float border = pow(saturate(1.0 - (sqrt(F2) - sqrt(F1)) * 9.0), 4.0);
	float gate = gHash21(win + 4.7);

	return border * smoothstep(gate, gate + 0.12, damage);
}

float4 main(PS_INPUT_SHELL i) : COLOR
{
	float3 Ng = normalize(i.mpos);
	float3 eyeM = AuxParams[0].xyz;
	float3 V = normalize(eyeM - i.mpos);
	float facing = dot(Ng, V);

	// One surface per view ray - but the CHOICE crossfades in a band around
	// the shell instead of switching the frame the eye crosses it. The binary
	// keep meant the far wall (clipped as a back face while outside) POPPED
	// in at full strength one frame after entry - "the texture just changed
	// instantly". In the band both faces draw at partial presence; the
	// near-camera fade has already emptied the region the eye is actually
	// crossing, so the brief overlap is faint and the interior eases in.
	float eyeShell = smoothstep(0.82, 1.18, length(eyeM));
	float keep = lerp(step(facing, 0.0), step(0.0, facing), eyeShell);
	clip(keep - 0.002);

	// the film opens around the camera; wide, so the surface being crossed is
	// long gone before the face blend starts to matter
	float nearFade = saturate((distance(i.mpos, eyeM) - 0.08) / 0.42);

	float3 N = (facing < 0.0) ? -Ng : Ng;

	// ---- tearing: in the last QUARTER of the pool the surface RIPS in
	// sectors and re-knits.
	// The vertex stage is parameter-blind (measured: no material constant
	// reaches a custom VS), so the tear lives in the pixel stage: inside a
	// torn sector the film SHEARS sideways, the refraction kicks hard and
	// the pane thins - geometry-tear language without touching vertices.
	// Burst clocks are deterministic; damage raises frequency and violence.
	float damage = saturate(1.0 - PCharge);
	// the whole glitch stack - slips, tears, brown-outs - is reserved for a
	// field in real trouble: it arms below a quarter pool, full at zero
	float glitchAmt = saturate((damage - 0.75) * 4.0);
	float tearAmt = glitchAmt;
	float2 tearVec = float2(0.0, 0.0);
	float tearGlow = 0.0;

	if (tearAmt > 0.001)
	{
		float azm = atan2(Ng.y, Ng.x);

		[unroll]
		for (int j = 0; j < 4; j++)
		{
			float speed = 1.1 + 0.6 * j;
			float cellT = floor(GTime * speed + j * 17.7);
			float ph = frac(GTime * speed + j * 17.7);

			float r1 = gHash21(float2(cellT, 31.7 + j * 7.3));
			float r2 = gHash21(float2(cellT, 73.1 + j * 3.1));

			// only some intervals tear, more often the worse the damage;
			// each rip snaps open fast and heals out slowly
			float active = step(r1, 0.30 + 0.50 * tearAmt);
			float env = saturate(ph * 9.0) * saturate((1.0 - ph) * 2.2) * active;

			float a0 = r1 * 6.2832;
			float dAz = abs(frac((azm - a0) / 6.2832 + 0.5) - 0.5) * 6.2832;
			float sector = gSoftEdge(dAz - (0.45 + 0.6 * r2), 0.3)
				* gSoftEdge(abs(Ng.z - (r2 * 0.8 - 0.1)) - 0.28, 0.22);

			float tj = env * sector;
			tearVec += tj * float2(r2 - 0.5, 0.35 - r2) * 2.0;
			tearGlow = max(tearGlow, tj);
		}

		tearVec *= tearAmt;
		tearGlow *= tearAmt;
	}

	// row slips: thin latitude slices skip sideways - the small, frequent
	// glitch under the big tears, and the FIRST sign of wear. Rows are
	// stable; each slips on its own coin flips, more often with damage.
	if (glitchAmt > 0.001)
	{
		float rowId = floor((Ng.z + 1.0) * 22.0);
		float rowCell = floor(GTime * 9.0 + gHash21(float2(rowId, 5.1)) * 4.0);
		float coin = gHash21(float2(rowId * 1.7, rowCell));
		float on = step(coin, glitchAmt * 0.35);
		float slip = on * (gHash21(float2(rowCell, rowId + 9.2)) - 0.5) * 2.0;

		tearVec.x += slip * 0.5;
		tearGlow = max(tearGlow, abs(slip) * 0.45);
	}

	// brown-outs: the deep end of the glitch window - the whole pane
	// stutters out for a blink, the field's power visibly failing
	float blackout = 0.0;

	if (glitchAmt > 0.45)
	{
		float bCell = floor(GTime * 13.0);
		float bCoin = gHash21(float2(bCell, 3.3));

		blackout = step(bCoin, (glitchAmt - 0.45) * 1.4)
			* (0.35 + 0.40 * gHash21(float2(bCell, 8.8)));
	}

	// ---- the film: a noise field and its gradient -------------------------
	//
	// Sampled in MODEL SPACE through a sheared projection, never in UV: the
	// sphere's uv wraps at a meridian, and non-tiling noise across that wrap
	// tore the surface into two subtly different halves with a visible seam.
	// A continuous function of position has no seam anywhere, and the shear
	// keeps the projection's front/back double-cover from reading as a mirror
	// (invisible anyway - the single-surface rule means both are never seen
	// at once).
	float2 fBase = float2(Ng.x + 0.33 * Ng.z, Ng.y - 0.29 * Ng.z);
	float2 fUV = fBase * 2.6 + float2(GTime * 0.045, -GTime * 0.028)
		+ tearVec * 0.9;

	float h0 = gFbm3(fUV);
	float hx = gFbm3(fUV + float2(0.11, 0.0));
	float hy = gFbm3(fUV + float2(0.0, 0.11));
	float2 grad = float2(hx - h0, hy - h0) * 9.0;

	// a second sheet drifting AGAINST the first: their slow interference is
	// what reads as depth inside the film rather than paint on top of it
	float h1 = gFbm2(fUV * 1.7 - float2(GTime * 0.031, GTime * 0.022));
	float film = 0.30 + 0.70 * saturate(h0 * 0.65 + h1 * 0.35 + 0.25 * h0 * h1);

	// perturb the shading normal along the sphere's tangent frame: the rim and
	// the warp then belong to the ENERGY, not to the geometry - and a perturbed
	// normal keeps the rim alive even face-on, which is what makes the interior
	// readable without a separate parameter regime
	float3 upA = abs(Ng.z) < 0.9 ? float3(0.0, 0.0, 1.0) : float3(1.0, 0.0, 0.0);
	float3 tU = normalize(cross(upA, Ng));
	float3 tV = cross(Ng, tU);
	float3 Np = normalize(N + (tU * grad.x + tV * grad.y) * 0.28);

	float rim = gFresnel(Np, V, PRimPower, PRimBias);
	rim = lerp(rim, 1.0 - rim, PRimInvert);

	// the grazing-angle flood at the BOTTOM silhouette merged with the floor
	// into a pale fog skirt that swallowed the ground ring; the upper rim is
	// the shield's edge light and stays. Contrast is what makes the contour.
	rim *= lerp(0.5, 1.0, saturate(Ng.z * 6.0));

	// ---- interference bands: the bubble ----------------------------------
	// Same seamless projection as the film, sheared differently so the two
	// decorrelate, and warped by the film gradient so the bands belong to the
	// energy rather than lying flat on the sphere.
	float2 cBase = float2(Ng.x - 0.27 * Ng.z, Ng.y + 0.31 * Ng.z) + grad * 0.05;
	float2 rise = float2(0.27, -0.31) * (GTime * 0.06);

	// a film DRAINS: thinnest at the crown, pooling toward the base, which is
	// where a real bubble's colours run out first
	float thickness = gFilmOrder((cBase + rise + tearVec * 0.35) * 2.2, GTime)
		* (0.70 + 0.35 * (1.0 - Ng.z));

	float bands = gFringe(thickness, abs(facing), PBandScale);

	// a coarser second set slides with the VIEW direction - a film has
	// structure at more than one scale, and the parallax puts the two layers
	// at different depths inside the surface
	float2 vProj = float2(V.x - 0.27 * V.z, V.y + 0.31 * V.z);
	float thick2 = gFilmOrder(cBase * 0.75 - vProj * 0.5, GTime * 0.6);
	bands = saturate(bands + gFringe(thick2, abs(facing), PBandScale * 0.55) * 0.45);

	float glint = gGlint(Np, V, SHELL_KEY) * (0.35 + 0.65 * PBandGain);

	// fracture, held back until the field is in real trouble: gated on the
	// whole pool a healthy dome wore a voronoi network at 90% charge, which is
	// exactly the cell look the bands replace. Its own shear, so the cracks
	// cut ACROSS the fringes rather than tracing them.
	float2 kBase = float2(Ng.x + 0.24 * Ng.z, Ng.y + 0.35 * Ng.z);
	float crack = Cracks(kBase * CRACK_SCALE, saturate((damage - 0.45) / 0.55));

	// impact ripples, one term per matrix column, indices literal
	float ripple = RippleTerm(Ng, ExtraParams[0]) + RippleEcho(Ng, ExtraParams[0])
		+ RippleTerm(Ng, ExtraParams[1]) + RippleEcho(Ng, ExtraParams[1])
		+ RippleTerm(Ng, ExtraParams[2]) + RippleEcho(Ng, ExtraParams[2])
		+ RippleTerm(Ng, ExtraParams[3]) + RippleEcho(Ng, ExtraParams[3]);
	ripple = saturate(ripple);

	float touch = saturate(TouchTerm(Ng, ExtraParams[0]) + TouchTerm(Ng, ExtraParams[1])
		+ TouchTerm(Ng, ExtraParams[2]) + TouchTerm(Ng, ExtraParams[3]));

	// sweep front along model z: +dir collapses, -dir recharges, 0 = whole shell
	float hasSweep = step(0.001, abs(PSweepDir));
	float frontZ = 1.15 - 2.3 * PSweep;
	float frontBand = gSoftEdge(abs(Ng.z - frontZ) - 0.03, 0.08) * hasSweep;
	float swept = step(frontZ, Ng.z);
	float present = lerp(1.0, lerp(1.0 - swept, swept, step(PSweepDir, 0.0)), hasSweep);
	present *= nearFade * keep;

	// the crosser must SEE their own crossing: the touch cap is centred where
	// their camera is - inside the near-fade hole - so a touch lifts presence
	// locally and the energy washes the view as you pass through the surface
	present = max(present, touch * keep * 0.22);

	// a torn sector THINS - the field visibly opening before it re-knits -
	// and a brown-out drops the whole pane for a blink
	present *= (1.0 - tearGlow * 0.35) * (1.0 - blackout);

	// energy pools at the base - a pure function of height, so it cannot
	// flicker and cannot read as a drawn circle
	float baseGlow = exp2(-max(Ng.z + 0.02, 0.0) * 7.5);

	float2 uvScreen = saturate((i.pos + 0.5) * TexBaseSize);
	float4 straight = tex2D(TexBase, uvScreen);

	float sceneKey = tex2D(Tex2, saturate((i.pos + 0.5) * Tex2Size)).r;
	float depthValid = step(0.0001, sceneKey) * step(0.0001, abs(sceneKey - 1.0)) * PDepthReady;
	float gap = abs(sceneKey * SCENE_DEPTH_RANGE - i.viewDepth);
	float contactWidth = PContactWidth + min(fwidth(i.viewDepth) * 0.5, PContactWidth * 0.5);

	float cutWob = gVnoise(fBase * 16.0 + float2(GTime * 0.7, 0.0));
	float cut = gSoftEdge(gap - contactWidth * (0.6 + (cutWob - 0.5) * 0.25), contactWidth * 0.4)
		* depthValid * PContactIntensity;
	float contactHalo = gSoftEdge(gap - contactWidth * 1.8, contactWidth * 0.8)
		* depthValid * saturate(PContactIntensity);
	float contour = saturate(cut);

	float2 blockPos = fBase * AuxParams[0].w * float2(0.28, 0.42);
	float2 blockId = floor(blockPos);
	float2 blockUV = frac(blockPos);
	float2 blockEdge = smoothstep(0.0, 0.18, blockUV) * smoothstep(0.0, 0.18, 1.0 - blockUV);
	float blockSoft = blockEdge.x * blockEdge.y;
	float blockTime = GTime * 4.0;
	float blockTick = floor(blockTime);
	float blockBlend = smoothstep(0.0, 1.0, frac(blockTime));
	float nextTick = blockTick + 1.0;
	float blockCoin = lerp(
		gHash21(blockId + float2(blockTick * 3.7, blockTick * 1.3)),
		gHash21(blockId + float2(nextTick * 3.7, nextTick * 1.3)),
		blockBlend
	);
	float contactFX = saturate(contactHalo + touch * 0.6) * PContactGlitch;
	float contactMosh = contactFX * smoothstep(0.3, 0.8, blockCoin) * blockSoft;
	float2 slipNow = float2(
		gHash21(float2(blockId.y, blockTick)),
		gHash21(blockId + blockTick + 19.7)
	);
	float2 slipNext = float2(
		gHash21(float2(blockId.y, nextTick)),
		gHash21(blockId + nextTick + 19.7)
	);
	float2 contactSlip = (lerp(slipNow, slipNext, blockBlend) - 0.5)
		* float2(20.0, 6.0) * contactMosh;
	float contactPulse = contactHalo * (0.65 + 0.2 * blockCoin * blockSoft);

	float reveal = saturate(0.30 + 0.85 * rim + 0.45 * baseGlow + ripple
		+ 0.9 * contour + touch + 0.8 * crack + tearGlow + contactPulse * 0.35);

	// Idle light lives in the ramp's COLOURED band: the idle sum is capped at
	// the pure-colour stop (0.72), and only EVENTS - impacts, the sweep front,
	// overload - push past it into the white-hot top. Uncapped, the stacked
	// idle terms saturated the ramp everywhere and the surface read as
	// colourless white noise.
	// The bands are only lightly gated by reveal: on a bubble the fringes ARE
	// the face, so gating them the way the old filaments were gated left the
	// middle of the dome empty and put every detail on the rim.
	float idle = saturate(rim * 1.30 * (0.60 + 0.40 * film)
		+ bands * PBandGain * (0.35 + 0.65 * reveal) * (1.0 + 0.35 * damage)
		+ baseGlow * 0.16);
	// POverload is NOT a flat energy floor any more - that floor was the old
	// whole-surface white-out (now it would be a red-out). It caps in as an
	// event kick instead: the expiry warn barely registers, the break flare
	// still slams the surface hot.
	float energy = saturate(idle * 0.72 * (1.0 - contour * 0.7) + ripple + frontBand);
	energy = max(energy, POverload * 0.6);

	// the highlight is white by nature, so it pins to the top of the ramp
	// rather than adding into the coloured band
	energy = max(energy, saturate(glint));
	energy = max(energy, contour * 0.84);
	energy = max(energy, contactPulse * 0.65);
	energy = max(energy, touch * 0.80);
	energy = max(energy, crack * 0.88);
	energy = max(energy, tearGlow * 0.75);

	float sparkGate = saturate(cut + touch + contactHalo * 0.4);
	float sparks = gSparks(fBase * 40.0 + rise * 3.0, GTime) * sparkGate;
	energy = saturate(energy + sparks);

	// ---- refraction: the film gradient IS the warp ------------------------
	float bend = PRefract * (0.35 + 0.85 * rim) * (0.70 + 0.30 * film)
		+ PRefract * (ripple * 1.3 + crack * 0.6) + tearGlow * 1.4;
	bend = min(bend, 1.3 + tearGlow * 1.2);

	float2 offset = grad * bend * 26.0 * TexBaseSize;
	float2 blockPixels = float2(8.0, 4.0);
	float2 pixelBlock = uvScreen / (TexBaseSize * blockPixels);
	float2 pixelUV = frac(pixelBlock);
	float2 pixelEdge = smoothstep(0.0, 0.2, pixelUV) * smoothstep(0.0, 0.2, 1.0 - pixelUV);
	float2 heldUV = (floor(pixelBlock) + 0.5) * TexBaseSize * blockPixels;
	float2 sampleUV = lerp(uvScreen, heldUV, saturate(contactMosh) * pixelEdge.x * pixelEdge.y * 0.35)
		+ offset + contactSlip * TexBaseSize;

	// chromatic fringing lives at grazing angles, where dispersion belongs
	// glitched regions fringe HARD - the dispersion of a medium losing grip
	float2 spread = offset * PChroma * (0.25 + 0.55 * rim) * (1.0 + tearGlow * 2.5);
	spread += float2(2.0 + 8.0 * blockCoin, 0.0) * contactMosh * TexBaseSize;
	float3 bent;
	bent.r = tex2D(TexBase, saturate(sampleUV + spread)).r;
	bent.g = tex2D(TexBase, saturate(sampleUV)).g;
	bent.b = tex2D(TexBase, saturate(sampleUV - spread)).b;

	// a view ray near the silhouette crosses more field than one through the
	// middle - the volumetric read without drawing the far wall
	float thick = saturate(0.30 / max(saturate(abs(facing)), 0.12));
	float3 bodyTint = lerp(float3(1.0, 1.0, 1.0), i.color.rgb,
		saturate((0.22 + 0.48 * PCharge) * thick));

	// GIntensity is the fade envelope: at zero the pane hands back the scene
	float fade = saturate(GIntensity);
	float3 body = lerp(straight.rgb, bent * bodyTint, fade);

	float4 ramp = gRamp(Tex1, energy);
	float4 tint = lerp(i.color, ramp * i.color, PRampOn);

	// A damaged field BLEEDS RED rather than washing out: the hue walks to
	// alarm red with damage taken, and the fracture network - revealed by the
	// same damage - inherits the shifted colour. Overload (the break flare and
	// the expiry warn) pushes toward hot PALE red, never white.
	// the red target SCALES WITH ENERGY - lerping toward one flat red
	// collapsed the ramp's tonal range and flattened every detail; a red
	// ramp that mirrors the blue one keeps darks dark and filaments bright
	float3 redRamp = float3(1.15, 0.18, 0.10) * (0.45 + 1.1 * energy);
	tint.rgb = lerp(tint.rgb, redRamp, pow(damage, 1.5) * 0.95);
	tint.rgb = lerp(tint.rgb, float3(1.0, 0.28, 0.20), POverload * 0.5);

	// glow has a FLOOR: the ramp's own rgb and alpha already fade with low
	// energy, so multiplying by raw energy as well made the response cubic -
	// the quiet face computed to ~6% of the field colour and the pane read as
	// plain glass. The ramp is the single authority on the low-end fade; glow
	// only stretches the top.
	// damage no longer DIMS the field - fading the detail said "broken
	// shader", not "breaking shield". The red walk and the cracks carry it.
	float glow = (0.30 + 0.70 * energy) * lerp(0.85, 1.0, PCharge) * GIntensity;

	// Hue-preserving knee on the field's own light. A straight add clipped
	// per-channel, which bleaches every bright pixel toward white - and made
	// the additive core beam invisible on top (additive light over white IS
	// invisible). Normalising by the peak channel compresses overbright while
	// keeping the colour ratio, so a hot rim stays the field's colour.
	float3 add = tint.rgb * tint.a * glow * 1.35;
	add /= 1.0 + max(add.r, max(add.g, add.b)) * 0.55;

	float3 rgb = body + add;

	// alpha is COVERAGE: the pane replaces the scene wherever it exists (its
	// rgb already contains that scene); the sweep and the near-fade remove it
	return float4(rgb, present);
}
