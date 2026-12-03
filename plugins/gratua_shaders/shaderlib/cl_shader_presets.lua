--[[
	Shipped presets for the shader library. A preset is a validated parameter
	table - registration errors on a typo at boot - and any call site may
	override any field inline, so these are starting points, not fixtures.

	Colour convention: field and beam presets tint through the caller's vertex
	colour (weapons already carry their own energy colours), so they mostly
	ship without ramps; cone and grade presets carry ramps because their
	colour IS the effect.
]]

-- L1 field ------------------------------------------------------------------

-- danger ring around a telegraphed grenade: dashed, slightly eroded, hot
ix.shader.Preset("field.telegraph", {
	radius = 0.40,
	width = 0.05,
	softness = 0.03,
	dashCount = 32,
	dashDuty = 0.55,
	noiseAmount = 0.02,
	blend = "add"
})

-- solid confirmation ring at a detonation point
ix.shader.Preset("field.impact", {
	radius = 0.42,
	width = 0.08,
	softness = 0.05,
	blend = "add"
})

-- filled radial falloff: the per-pixel replacement for the stretched sprite
ix.shader.Preset("field.glow", {
	fillMode = 1,
	radius = 0.5,
	falloff = 2.4,
	blend = "add"
})

-- expanding blast ring; drive the pulse parameter 0 -> 1 per frame
ix.shader.Preset("field.shockwave", {
	radius = 0.48,
	width = 0.10,
	softness = 0.06,
	noiseAmount = 0.05,
	noiseScale = 9,
	blend = "add"
})

-- radar wedge; drive rotate per frame for the sweep
ix.shader.Preset("field.scan", {
	fillMode = 1,
	radius = 0.46,
	falloff = 1.2,
	arcSweep = 0.9,
	blend = "add"
})

-- the mouth of a thruster: a white core in a blue halo, facing the eye
ix.shader.Preset("field.nozzle", {
	fillMode = 1,
	radius = 0.5,
	falloff = 2.2,
	ramp = {
		{0, Color(50, 120, 255, 0)},
		{0.5, Color(90, 170, 255, 170)},
		{0.8, Color(210, 235, 255, 255)},
		{1, Color(255, 255, 255, 255)}
	},
	blend = "add"
})

-- repulsor downwash on the ground under a hovering pack: a lit, eroded disc
ix.shader.Preset("field.wash", {
	fillMode = 1,
	radius = 0.5,
	falloff = 2.2,
	noiseAmount = 0.3,
	noiseScale = 4,
	blend = "add"
})

-- the pressure rings the same downwash pushes outward; drive pulse per frame
ix.shader.Preset("field.washring", {
	radius = 0.44,
	width = 0.16,
	softness = 0.1,
	noiseAmount = 0.1,
	noiseScale = 6,
	blend = "add"
})

-- L2 beam -------------------------------------------------------------------

-- the ix.fx.Energy replacement: hot core, wide halo, drifting packets
ix.shader.Preset("beam.energy", {
	coreWidth = 0.22,
	coreSharp = 2.2,
	haloExp = 2.6,
	haloGain = 0.6,
	scroll = 3,
	noiseScale = 6,
	noiseAmount = 0.12,
	blend = "add"
})

-- tight, clean line: cutting lasers, rangefinders
ix.shader.Preset("beam.laser", {
	coreWidth = 0.12,
	coreSharp = 6,
	haloExp = 4,
	haloGain = 0.35,
	blend = "add"
})

-- dashed bolt packets streaming along the flight path
ix.shader.Preset("beam.tracer", {
	coreWidth = 0.3,
	coreSharp = 2,
	haloGain = 0.4,
	dashCount = 6,
	dashDuty = 0.35,
	scroll = 8,
	blend = "add"
})

-- soft, lazy connection: grapples, links, charge tethers
ix.shader.Preset("beam.tether", {
	coreWidth = 0.5,
	coreSharp = 1.2,
	haloGain = 0.2,
	noiseAmount = 0.25,
	noiseScale = 2,
	scroll = 0.8,
	blend = "add"
})

-- L22 plume ----------------------------------------------------------------

-- a jump pack's exhaust: the ramp is a temperature scale, white-hot at the
-- throat through blue to nothing, and the vertex alpha carries the throttle
ix.shader.Preset("plume.thruster", {
	throat = 0.45,
	flare = 0.15,
	coreWidth = 0.5,
	soft = 1,
	noiseScale = 3.2,
	noiseAmount = 0.9,
	cellCount = 7,
	cellGain = 0.7,
	sparks = 0.45,
	taper = 0.22,
	cool = 1.5,
	ramp = {
		{0, Color(40, 90, 200, 70)},
		{0.3, Color(60, 130, 255, 140)},
		{0.6, Color(120, 190, 255, 180)},
		{0.85, Color(210, 235, 255, 215)},
		{1, Color(255, 255, 255, 235)}
	},
	blend = "add"
})

-- the same chain drawn underneath as smoke: wider, slower to die, alpha
-- blended so it occludes, and transparent at the throat where the flame is
ix.shader.Preset("plume.thruster_smoke", {
	throat = 0.45,
	flare = 0.5,
	coreWidth = 0.001,
	soft = 1.8,
	noiseScale = 2.4,
	noiseAmount = 0.7,
	cellCount = 0,
	sparks = 0,
	taper = 0.55,
	cool = 1.2,
	ramp = {
		{0, Color(55, 58, 66, 70)},
		{0.3, Color(70, 74, 86, 85)},
		{0.6, Color(95, 102, 118, 55)},
		{1, Color(130, 138, 155, 0)}
	},
	blend = "alpha"
})

-- L3 cone -------------------------------------------------------------------

-- holo projector volume: cyan at the aperture dying to nothing at the base
ix.shader.Preset("cone.projector", {
	axialFalloff = 2.2,
	densityGain = 1.2,
	noiseAmount = 0.4,
	scanDensity = 46,
	scanStrength = 0.3,
	flickerRate = 16,
	flickerDepth = 0.14,
	ramp = {
		{0, Color(140, 225, 255, 255)},
		{0.55, Color(70, 150, 225, 140)},
		{1, Color(20, 60, 120, 0)}
	},
	blend = "add"
})

-- plain atmospheric shaft: warm, quiet, no carrier artifacts
-- The propagandor dish: the same projector, in the schema's red. Denser scan
-- and a harder flicker than the blue one - it is a loudspeaker, not a console.
--
-- The ramp alphas are LOW on purpose. A cone is a volume under additive
-- blending, so every ramp alpha is paid once per unit of depth the ray crosses:
-- authored at the 255/150 the blue console preset uses, a two-metre shaft
-- blew the whole projection out to flat white and swallowed the figure inside
-- it. The hand-rolled mesh this replaced ran at alpha 22 of 255 per shell for
-- the same reason.
ix.shader.Preset("cone.projector_red", {
	axialFalloff = 1,
	densityGain = 0.75,
	noiseAmount = 0.45,
	core = 0.7,
	scanDensity = 54,
	scanStrength = 0.34,
	flickerRate = 18,
	flickerDepth = 0.18,
	-- The alpha must NOT reach zero at the open end. It is already multiplied
	-- by an exponential axial falloff and by the view-ray chord, so a ramp that
	-- fades out as well is a third fade stacked on two - measured, that left
	-- nothing but a glow on the emitter lens and no shaft at all. Let the
	-- falloff do the fading and keep the ramp carrying colour.
	ramp = {
		{0, Color(255, 170, 150, 210)},
		{0.35, Color(223, 62, 50, 150)},
		{1, Color(150, 26, 20, 45)}
	},
	blend = "add"
})

ix.shader.Preset("cone.lightshaft", {
	axialFalloff = 1.4,
	densityGain = 0.7,
	noiseAmount = 0.15,
	noiseScaleV = 3,
	scroll = 0.15,
	scanStrength = 0,
	flickerDepth = 0.03,
	ramp = {
		{0, Color(255, 240, 200, 190)},
		{1, Color(255, 240, 200, 0)}
	},
	blend = "add"
})

-- L4 shell ------------------------------------------------------------------

-- the deflector's energy profile: deep blue where the surface barely glows,
-- white-cyan where a ripple or the rim concentrates it
local shieldRamp = {
	{0, Color(30, 90, 180, 0)},
	{0.5, Color(80, 160, 255, 160)},
	{1, Color(210, 240, 255, 255)}
}

-- at rest: a thin bright rim over slow interference fringes
ix.shader.Preset("shell.shield_idle", {
	rimPower = 4.2,
	rimBias = 0.03,
	bandScale = 3,
	bandGain = 0.5,
	ramp = shieldRamp,
	blend = "alpha"
})

-- energized: hits light it up (impacts ride the matrix slot), the film boils
ix.shader.Preset("shell.shield_impact", {
	rimPower = 3.0,
	rimBias = 0.08,
	bandScale = 4,
	bandGain = 0.85,
	rippleSpeed = 4.5,
	rippleWidth = 0.45,
	ramp = shieldRamp,
	blend = "alpha"
})

-- failing: drive sweep 0 -> 1 to collapse top-down; overload flares the break
ix.shader.Preset("shell.shield_break", {
	rimPower = 2.0,
	rimBias = 0.18,
	bandScale = 5,
	bandGain = 0.9,
	sweepDir = 1,
	overload = 0.35,
	ramp = shieldRamp,
	blend = "alpha"
})

-- recovering: the front travels back up revealing the shell; dimmer, calmer
ix.shader.Preset("shell.shield_charge", {
	rimPower = 3.8,
	rimBias = 0.04,
	bandScale = 3.5,
	bandGain = 0.6,
	sweepDir = -1,
	ramp = shieldRamp,
	blend = "alpha"
})

-- static zone / door barrier: flatter response, cells always on, runs hot
ix.shader.Preset("shell.barrier", {
	rimPower = 1.4,
	rimBias = 0.30,
	bandScale = 6,
	bandGain = 0.8,
	ramp = {
		{0, Color(180, 60, 30, 40)},
		{0.6, Color(255, 120, 40, 170)},
		{1, Color(255, 220, 170, 255)}
	},
	blend = "alpha"
})

-- suppression companion: inverted rim (bright face-on), darkening blend;
-- tint through the caller's colour like field and beam
ix.shader.Preset("shell.aura", {
	rimInvert = 1,
	rimPower = 2.0,
	rimBias = 0.1,
	bandGain = 0,
	blend = "mul"
})

-- The shell COMPOSITES rather than adds (its output embeds the refracted
-- scene sample), so its dome presets blend alpha; see gratua_shell_ps2x.hlsl.

-- L5 veil -------------------------------------------------------------------
-- Ten statuses, one shader: what differs is the constant table. The three
-- that never had a visual (stun, impact, puncture) cost one preset each.

ix.shader.Preset("veil.fire", {
	scrollDir = 1,
	noiseSpeed = 7,
	distortAmount = 0.75,
	rimPower = 1.9,
	rimBias = 0.12,
	ramp = {
		{0, Color(120, 20, 0, 0)},
		{0.45, Color(255, 96, 10, 170)},
		{0.8, Color(255, 190, 40, 235)},
		{1, Color(255, 245, 170, 255)}
	},
	blend = "add"
})

ix.shader.Preset("veil.electricity", {
	pulseRate = 26,
	noiseSpeed = 14,
	noiseScale = 9,
	distortAmount = 0.85,
	rimPower = 2.6,
	ramp = {
		{0, Color(20, 40, 120, 0)},
		{0.55, Color(90, 160, 255, 190)},
		{1, Color(235, 245, 255, 255)}
	},
	blend = "add"
})

ix.shader.Preset("veil.cold", {
	scrollDir = 0,
	noiseSpeed = 0.6,
	distortAmount = 0.25,
	desat = 0.3,
	rimPower = 3.0,
	rimBias = 0.14,
	ramp = {
		{0, Color(40, 70, 110, 0)},
		{0.6, Color(140, 190, 235, 150)},
		{1, Color(225, 245, 255, 230)}
	},
	blend = "add"
})

ix.shader.Preset("veil.toxin", {
	scrollDir = -1,
	noiseSpeed = 2.2,
	distortAmount = 0.6,
	rimPower = 2.2,
	ramp = {
		{0, Color(10, 60, 15, 0)},
		{0.55, Color(70, 200, 60, 170)},
		{1, Color(200, 255, 150, 240)}
	},
	blend = "add"
})

ix.shader.Preset("veil.gas", {
	scrollDir = 0,
	noiseSpeed = 3.5,
	noiseScale = 2.5,
	distortAmount = 0.9,
	rimPower = 1.6,
	rimBias = 0.2,
	ramp = {
		{0, Color(60, 70, 20, 0)},
		{0.6, Color(180, 190, 70, 130)},
		{1, Color(235, 240, 170, 200)}
	},
	blend = "add"
})

ix.shader.Preset("veil.bleeding", {
	scrollDir = -1,
	noiseSpeed = 1.6,
	distortAmount = 0.55,
	rimPower = 2.8,
	ramp = {
		{0, Color(60, 4, 4, 0)},
		{0.6, Color(150, 16, 16, 170)},
		{1, Color(235, 60, 50, 235)}
	},
	blend = "add"
})

ix.shader.Preset("veil.stun", {
	pulseRate = 9,
	distortAmount = 0.3,
	rimPower = 2.0,
	rimBias = 0.18,
	ramp = {
		{0, Color(110, 90, 20, 0)},
		{0.6, Color(255, 220, 90, 170)},
		{1, Color(255, 250, 210, 255)}
	},
	blend = "add"
})

-- hit-side flash: the consumer feeds flashDirX/Y from the damage direction
ix.shader.Preset("veil.impact", {
	flashStrength = 1.1,
	distortAmount = 0.15,
	rimPower = 3.2,
	ramp = {
		{0, Color(120, 120, 130, 0)},
		{0.6, Color(220, 220, 235, 180)},
		{1, Color(255, 255, 255, 255)}
	},
	blend = "add"
})

ix.shader.Preset("veil.puncture", {
	flashStrength = 0.8,
	rimPower = 5.5,
	distortAmount = 0.2,
	ramp = {
		{0, Color(90, 10, 10, 0)},
		{0.7, Color(200, 40, 30, 190)},
		{1, Color(255, 120, 90, 255)}
	},
	blend = "add"
})

-- the antiforce wielder: black core bleeding red at the silhouette, drawn
-- to subtract light rather than add it
ix.shader.Preset("veil.antiforce_aura", {
	rimInvert = 1,
	rimPower = 2.0,
	rimBias = 0.1,
	desat = 0.35,
	noiseSpeed = 1.2,
	distortAmount = 0.4,
	ramp = {
		{0, Color(255, 255, 255, 0)},
		{0.5, Color(150, 90, 90, 120)},
		{1, Color(40, 8, 8, 235)}
	},
	blend = "mul"
})

ix.shader.Preset("veil.cloak", {
	rimPower = 3.4,
	rimBias = 0.03,
	noiseSpeed = 2.4,
	noiseScale = 12,
	distortAmount = 0.9,
	intensity = 0.4,
	ramp = {
		{0, Color(60, 90, 110, 0)},
		{1, Color(170, 210, 235, 160)}
	},
	blend = "add"
})

-- L19 lens ------------------------------------------------------------------
-- Water on the viewport. Drive ix.shader.lens.amount for standing weather and
-- ix.shader.lens.Splash() for anything sudden.

-- steady rain: many small drops, most of them running
ix.shader.Preset("lens.rain", {
	cells = 10,
	speed = 0.6,
	dropSize = 0.11,
	refract = 0.9,
	trail = 0.7,
	wetness = 0.5,
	fog = 0.25
})

-- thrown spray and wake: fewer, fatter drops moving fast, the glass properly
-- soaked between them
ix.shader.Preset("lens.spray", {
	cells = 6,
	speed = 1.3,
	dropSize = 0.19,
	refract = 1.4,
	trail = 1,
	wetness = 0.8,
	streak = 2,
	fog = 0.45,
	grain = 0.6
})

-- blood on the lens: heavy, slow, reluctant to run, stained the schema red
ix.shader.Preset("lens.blood", {
	cells = 5,
	speed = 0.22,
	dropSize = 0.24,
	refract = 1.6,
	trail = 0.4,
	wetness = 0.65,
	streak = 2.5,
	tint = 1,
	fog = 0.3,
	grain = 0.5
})

-- L18 scan ------------------------------------------------------------------
-- Sonar. The ping is driven from Lua (ix.shader.scan.Ping / .Mark); these tune
-- how the front and the brackets read.

-- the standard sweep: a thin hot front, clear brackets, the world sunk a little
ix.shader.Preset("scan.sonar", {
	ringWidth = 6,
	markerRing = 0.06,
	tintScene = 0.35,
	coreGain = 0.25
})

-- threat read: heavier front, filled brackets, the world pushed further down
-- so contacts are the only thing the eye goes to
ix.shader.Preset("scan.threat", {
	ringWidth = 10,
	ringGain = 1.4,
	markerGain = 1.6,
	markerRing = 0.09,
	tintScene = 0.6,
	coreGain = 0.5,
	grain = 0.5
})

-- survey: colourless and quiet, for mapping rather than fighting
ix.shader.Preset("scan.survey", {
	ember = 0,
	ringWidth = 4,
	ringGain = 0.8,
	markerRing = 0.045,
	tintScene = 0.2,
	coreGain = 0.1,
	grain = 0.15
})

-- L17 impact ----------------------------------------------------------------
-- The damage frame. Hits raise wedges at the border pointing at their source;
-- falling health breathes a vignette and drains the colour.

-- the standing read: clear centre, readable wedges, red
ix.shader.Preset("impact.standard", {
	wedgeWidth = 0.28,
	wedgeGain = 1.4,
	vignette = 0.8,
	desat = 0.5,
	grain = 0,
	decay = 1.2
})

-- heavier fights: wider, longer-lived wedges and a border that reaches
-- further in once the player is genuinely in trouble
ix.shader.Preset("impact.brutal", {
	wedgeWidth = 0.5,
	wedgeGain = 2,
	edgeStart = 0.42,
	vignette = 1.2,
	pulseRate = 4.6,
	desat = 0.75,
	lowAt = 0.6,
	decay = 1.8,
	grain = 0.9
})

-- colourless: the same information with the red dialled out entirely, for
-- anyone who wants the frame to stay black and white
ix.shader.Preset("impact.clinical", {
	ember = 0,
	wedgeWidth = 0.3,
	wedgeGain = 1.2,
	vignette = 0.6,
	desat = 0.85,
	grain = 0.3
})

-- L16 haze ------------------------------------------------------------------
-- One screen pass serves every registered emitter, so these tune the SHARED
-- look; per-source variation comes from the radius and strength passed to
-- ix.shader.haze.Add. Set ix.shader.haze.preset to pick one.

-- a burning barrel or a body on fire: tight, fast, strongly rising
ix.shader.Preset("haze.fire", {
	strength = 7,
	scale = 0.016,
	speed = 1.4,
	rise = 0.6,
	falloff = 1.8,
	shimmer = 0.3
})

-- engine wash and thruster bloom: broader, faster, flatter
ix.shader.Preset("haze.engine", {
	strength = 11,
	scale = 0.009,
	speed = 2.4,
	rise = 0.25,
	falloff = 1.2,
	softness = 0.9,
	chroma = 0.35
})

-- the pressure wave right after a blast: huge, violent, barely rising
ix.shader.Preset("haze.blast", {
	strength = 26,
	scale = 0.006,
	speed = 3.2,
	rise = 0.1,
	falloff = 0.8,
	softness = 0.95,
	chroma = 0.6,
	shimmer = 0.5
})

-- a hot room with no single source: drive ix.shader.haze.ambient instead
ix.shader.Preset("haze.room", {
	strength = 4,
	ambientScale = 0.003,
	speed = 0.6,
	rise = 0.2,
	chroma = 0.15,
	shimmer = 0.15
})

-- L15 ward ------------------------------------------------------------------
-- The personal deflector, laid over the body instead of bubbled around it.
-- Impacts are the point of this unit, so every preset keeps the resting sheen
-- low and the hit terms loud.

local wardRamp = {
	{0, Color(12, 48, 74, 0)},
	{0.4, Color(47, 195, 214, 150)},		-- schema cyan
	{0.75, Color(150, 235, 245, 225)},
	{1, Color(242, 251, 255, 255)}
}

-- standing deflector: a soft energy skin carrying slow fringes until
-- something hits it
ix.shader.Preset("ward.shield", {
	rimPower = 2.6,
	rimBias = 0.16,
	base = 0.22,
	bandScale = 3.2,
	bandGain = 0.7,
	flare = 1.2,
	impactBoost = 1.2,
	ramp = wardRamp,
	blend = "add"
})

-- re-forming: drive charge 0 -> 1 and the body fills from the feet, the fill
-- line reading as a bright seam
ix.shader.Preset("ward.shield_charge", {
	rimPower = 3,
	rimBias = 0.14,
	base = 0.20,
	bandScale = 3.6,
	bandGain = 0.85,
	flow = 1.4,
	flare = 1,
	ramp = wardRamp,
	blend = "add"
})

-- failing: drive sweep 0 -> 1 to collapse from the crown, dissolve eats holes
ix.shader.Preset("ward.shield_break", {
	rimPower = 1.7,
	rimBias = 0.28,
	base = 0.28,
	bandScale = 4.5,
	bandGain = 0.95,
	overload = 0.4,
	dissolve = 0.35,
	flare = 1.6,
	impactBoost = 1.4,
	ramp = wardRamp,
	blend = "add"
})

-- the schema-red variant, for antiforce wards and hostile shields
ix.shader.Preset("ward.aegis_red", {
	rimPower = 2.2,
	rimBias = 0.18,
	base = 0.22,
	bandScale = 3.4,
	bandGain = 0.8,
	flare = 1.4,
	impactBoost = 1.3,
	ramp = {
		{0, Color(60, 8, 6, 0)},
		{0.4, Color(223, 62, 50, 160)},		-- schema red
		{0.78, Color(255, 125, 46, 230)},	-- schema hot
		{1, Color(255, 240, 230, 255)}
	},
	blend = "add"
})

-- L6 holo -------------------------------------------------------------------

-- top stop kept far from white: additive flare eats pale colours, so the
-- blue has to survive saturation (measured - a 93%-white top reads grey)
ix.shader.Preset("holo.holo_blue", {
	ramp = {
		{0, Color(10, 40, 85, 45)},
		{0.5, Color(40, 140, 255, 215)},
		{1, Color(110, 200, 255, 255)}
	},
	blend = "add"
})

-- Red owns the MIDRANGE here. The ramp index is the shader's `body`, which on
-- a character model sits high across most of the silhouette, so a ramp that
-- only turned red below 0.5 delivered a bone-white figure and nothing else -
-- measured on the propagandor's Darver. Bone is reserved for the rim, the
-- refresh sweep and glitch slices, which is exactly where it should read.
ix.shader.Preset("holo.holo_red", {
	ramp = {
		{0, Color(40, 6, 5, 0)},
		{0.35, Color(150, 24, 18, 95)},
		{0.7, Color(223, 62, 50, 190)},
		{0.92, Color(255, 120, 96, 235)},
		{1, Color(255, 214, 200, 255)}
	},
	blend = "add"
})

-- scenes: a quiet apparition, barely a projection at all
ix.shader.Preset("holo.ghost", {
	scanStrength = 0.15,
	noiseAmount = 0.1,
	flickerDepth = 0.05,
	glitchStrength = 0,
	fringe = 0.1,
	intensity = 0.7,
	ramp = {
		{0, Color(30, 40, 50, 0)},
		{0.6, Color(150, 170, 190, 120)},
		{1, Color(230, 240, 250, 200)}
	},
	blend = "add"
})

-- pairs with L8: drive intensity/noise from a signal quality scalar
ix.shader.Preset("holo.weak_signal", {
	noiseAmount = 0.6,
	flickerRate = 23,
	flickerDepth = 0.4,
	glitchRate = 3,
	glitchStrength = 1.2,
	fringe = 0.8,
	ramp = {
		{0, Color(8, 30, 60, 0)},
		{0.5, Color(60, 160, 230, 170)},
		{1, Color(190, 240, 255, 255)}
	},
	blend = "add"
})

-- L8 signal -----------------------------------------------------------------

-- a carrier fading with distance or interference: everything degrades in
-- concert; drive quality per frame for a feed that waxes and wanes
ix.shader.Preset("signal.carrier_loss", {
	quality = 0.55
})

-- deliberate jamming: hard tears and chroma violence, but the image stays lit
ix.shader.Preset("signal.jam", {
	quality = 0.45,
	tear = 1,
	chroma = 1,
	static = 0.8,
	dropout = 0.35,
	roll = 0.2,
	tearDensity = 36
})

-- dying power: the image collapses - heavy dropout and roll, little chroma
ix.shader.Preset("signal.powerfail", {
	quality = 0.3,
	chroma = 0.25,
	tear = 0.5,
	static = 0.6,
	dropout = 1,
	roll = 1
})

-- L11 space -----------------------------------------------------------------

-- quiet deep field: stars carry it, the nebula only breathes underneath
ix.shader.Preset("space.starfield", {
	starGain = 1.1,
	nebulaAmount = 0.25,
	ramp = {
		{0, Color(8, 10, 26)},
		{0.6, Color(30, 40, 90)},
		{1, Color(90, 120, 190)}
	}
})

-- painted gas: the ramp is the artwork
ix.shader.Preset("space.nebula", {
	starGain = 0.8,
	nebulaAmount = 1.1,
	nebulaScale = 1.6,
	ramp = {
		{0, Color(10, 6, 24)},
		{0.4, Color(70, 25, 110)},
		{0.75, Color(200, 60, 130)},
		{1, Color(120, 220, 255)}
	}
})

-- the jump: radial streaks, stars mostly swallowed
ix.shader.Preset("space.hyperspace", {
	streak = 1,
	streakSpeed = 2.2,
	starGain = 0.5,
	nebulaAmount = 0
})

-- L9 crt --------------------------------------------------------------------

-- amber-on-black hardware: quantized, hot phosphor ramp, heavy grille
ix.shader.Preset("crt.terminal_amber", {
	grille = 0.45,
	barrel = 0.08,
	bloomGain = 0.8,
	quantize = 6,
	ramp = {
		{0, Color(8, 3, 0)},
		{0.55, Color(190, 110, 10)},
		{1, Color(255, 210, 120)}
	}
})

ix.shader.Preset("crt.terminal_blue", {
	grille = 0.4,
	barrel = 0.07,
	bloomGain = 0.7,
	quantize = 8,
	ramp = {
		{0, Color(0, 4, 10)},
		{0.55, Color(30, 130, 200)},
		{1, Color(170, 230, 255)}
	}
})

-- tiny readouts: coarse rows, hard palette, strong curvature
ix.shader.Preset("crt.keypad", {
	grille = 0.5,
	scanDensity = 90,
	barrel = 0.12,
	quantize = 4,
	ramp = {
		{0, Color(6, 2, 0)},
		{0.6, Color(220, 120, 20)},
		{1, Color(255, 230, 150)}
	}
})

-- long-form reading surface: the treatment stays out of the way
ix.shader.Preset("crt.codex", {
	grille = 0.2,
	barrel = 0.03,
	vignette = 0.2,
	bloomGain = 0.3,
	rollStrength = 0.04
})

-- INTERACTIVE UI (ixMenu and friends). Three rules make a CRT usable on a
-- panel people click:
--   barrel 0      - vgui hit-testing is NOT warped, so any curvature slides
--                   the pixels away from the thing the mouse is actually over
--   no ramp       - the ramp indexes a palette by LUMINANCE and throws the
--                   panel's own colour scheme away; leaving it off keeps it
--   scanPitch     - spacing in pixels, so the grille stays a fine texture at
--                   any panel size instead of thick stripes on a big menu
-- Everything else is dialled to "texture you notice only when it stops".
ix.shader.Preset("crt.ui", {
	grille = 0.10,
	scanPitch = 3,
	barrel = 0,
	vignette = 0.12,
	bloomGain = 0.25,
	bloomRadius = 1.2,
	rollStrength = 0.02,
	rollSpeed = 0.12,
	convergence = 0.3,
	quantize = 0,

	-- The additive half of the raster, and the only part of this shader that
	-- shows on a dark menu: grille, vignette and roll all MULTIPLY the
	-- captured colour, so on a background of about 8/255 they modulate by a
	-- couple of levels and scanPitch makes no visible difference at any value.
	scanGlow = 0.012
})

-- the same contract, pushed to where it reads as hardware rather than sheen;
-- still safe for clicking
ix.shader.Preset("crt.ui_hard", {
	grille = 0.22,
	scanPitch = 3,
	barrel = 0,
	vignette = 0.3,
	bloomGain = 0.5,
	bloomRadius = 1.6,
	rollStrength = 0.05,
	rollSpeed = 0.18,
	convergence = 0.7,
	quantize = 0
})

-- 3D2D cockpit/HUD panels: flat, subtle, no curvature
ix.shader.Preset("crt.hud_3d2d", {
	grille = 0.12,
	barrel = 0,
	vignette = 0.1,
	rollStrength = 0.03,
	convergence = 0.4,
	bloomGain = 0.2
})

-- L10 persist ---------------------------------------------------------------

-- old-display ghosting under a crt stage
ix.shader.Preset("persist.phosphor", {
	decay = 0.86
})

-- long luminous trails for anything drawn to a target
ix.shader.Preset("persist.trail", {
	decay = 0.94,
	boost = 1.15
})

-- L12 hexglitch --------------------------------------------------------------

-- ambient liquify: the world holds but drifts - melt patches breathe across
-- it, the seam wanders, colour lags a little
ix.shader.Preset("hexglitch.holonet", {
	corruption = 0.35,
	leak = 0.04,
	smear = 0.7,
	hexAmount = 0.2,
	ember = 0.3,
	mono = 0.92,
	flux = 0.7
})

-- the view coming apart: heavy constant melt, long drags, hard seam, wide
-- chroma - the frame runs like wet paint
ix.shader.Preset("hexglitch.meltdown", {
	corruption = 0.9,
	leak = 0.11,
	smear = 1,
	seam = 1.6,
	chroma = 4,
	tearAmount = 1.2,
	staticAmount = 1,
	ember = 0.55,
	mono = 0.88,
	flux = 0.15
})

-- vision beat: slow wide flow, no tears, the hex shimmer allowed up a little
-- and the ember pushed - the one preset that reads red rather than grey
ix.shader.Preset("hexglitch.reverie", {
	speed = 0.1,
	flowScale = 1,
	corruption = 0.3,
	leak = 0.05,
	tearAmount = 0,
	staticAmount = 0.1,
	chroma = 3,
	hexAmount = 0.45,
	ember = 0.8,
	mono = 0.95,
	flux = 1
})

-- the cold read: no red at all, pure black-and-white datamosh
ix.shader.Preset("hexglitch.ash", {
	corruption = 0.5,
	leak = 0.06,
	smear = 0.9,
	chroma = 2.5,
	hexAmount = 0.1,
	ember = 0,
	mono = 1,
	flux = 0.4
})

-- L13 hexleak ----------------------------------------------------------------

-- the standard haunting: the body streaks and drips, geometry breathing
-- just off true, echoes orbiting close
ix.shader.Preset("hexleak.leak", {
	leak = 16,
	dissolve = 0.2,
	vglitch = 1,
	ghost = 6
})

-- phasing spectre: half-liquid, holes opening wide, geometry only swaying,
-- far slow echoes, the rim burning ember
ix.shader.Preset("hexleak.phase", {
	leak = 12,
	drift = 0.6,
	dissolve = 0.5,
	ember = 0.8,
	hexAmount = 0.5,
	energy = 0.8,
	vglitch = 0.5,
	ghost = 14
})

-- torn apart: fast churn, long drags, the body shearing off itself in slabs
ix.shader.Preset("hexleak.shred", {
	leak = 34,
	drift = 2.5,
	bands = 0.6,
	dissolve = 0.35,
	fringe = 5,
	vglitch = 2.4,
	ghost = 9
})

-- L20 ghost ------------------------------------------------------------------
-- The placement preview. Both presets are SOLID (opacity 0.9): a ghost you
-- can see through is a ghost whose position you have to guess at. Colour is
-- the whole validity read - schema cyan for a spot that will take the thing,
-- schema red for one that will not - so the two ramps mirror each other stop
-- for stop and nothing but the hue changes when a placement goes bad.
--
-- The top stops stay well short of white and the pure colour owns the band
-- up to 0.9: measured live, a pale stop at 0.85 bloomed the cap and the ring
-- of a plain oil drum into a white blob on this schema's maps, and even
-- (120, 226, 240) at 0.9 still read white through the bloom.

ix.shader.Preset("ghost.valid", {
	ramp = {
		{0, Color(8, 34, 44)},
		{0.35, Color(24, 110, 130)},
		{0.62, Color(47, 195, 214)},
		{0.9, Color(84, 212, 230)},
		{1, Color(160, 236, 246)}
	},
	outline = 2.5,
	blend = "alpha"
})

ix.shader.Preset("ghost.invalid", {
	ramp = {
		{0, Color(44, 8, 6)},
		{0.35, Color(140, 28, 20)},
		{0.62, Color(223, 62, 50)},
		{0.9, Color(245, 100, 76)},
		{1, Color(255, 172, 150)}
	},
	outline = 2.5,
	blend = "alpha"
})

-- L7 grade ------------------------------------------------------------------

-- L14 redscape ---------------------------------------------------------------
-- The antiforce trip does not grade the world, it replaces it: a still red
-- sea under a burning sky, the near world left behind as black cut-outs.

-- sunAz/sunElev are DEGREES in the world, not screen coordinates: the sun sits
-- at a bearing and stays there while the player turns. sunSize is its angular
-- radius in radians, so 0.1 is a sun about 11 degrees across.

-- the trip itself: sun sitting on the waterline, heavy halo, the world gone
ix.shader.Preset("redscape.antiforce_trip", {
	sunAz = 215,
	sunElev = 1.5,
	sunSize = 0.10,
	heat = 0.7,
	fog = 0.55,
	fogBank = 0.5,
	cloudAmount = 0.6,
	rimGlow = 0.6,
	flash = 0.5
})

-- the far end of it: a colossal sun, the horizon white-hot, no cloud left,
-- the frame cutting to bone every few seconds
ix.shader.Preset("redscape.terminal", {
	sunAz = 200,
	sunElev = 4,
	sunSize = 0.30,
	heat = 1,
	fog = 0.3,
	fogBank = 0.15,
	cloudAmount = 0.15,
	seaScale = 0.7,
	rimGlow = 0.9,
	flash = 1,
	bands = 0.4,
	vignette = 0.65
})

-- the quiet end of it: a small low sun, cool by comparison, almost still
ix.shader.Preset("redscape.dusk", {
	sunAz = 250,
	sunElev = -1,
	sunSize = 0.05,
	heat = 0.3,
	fog = 0.85,
	fogBank = 0.9,
	cloudAmount = 0.85,
	drift = 0.5,
	seaScale = 1.6,
	flash = 0.1,
	rimGlow = 0.3,
	grain = 0.5
})

-- L7 grade, continued --------------------------------------------------------

-- the SIGNALIS treatment: black through two-thirds of the ramp, dried blood
-- in the midtones, bone - never white - at the very top. Kept as a plain
-- grade companion to the trip (the trip itself is L14 redscape).
ix.shader.Preset("grade.bloodwash", {
	blackPoint = 0.18,
	contrast = 1.35,
	ramp = {
		{0, Color(0, 0, 0)},
		{0.62, Color(10, 3, 4)},
		{0.8, Color(118, 18, 22)},
		{0.93, Color(158, 62, 44)},
		{1, Color(226, 214, 190)}
	}
})

-- bleached memory: lifted blacks, most of the original hue kept
ix.shader.Preset("grade.flashback", {
	blackPoint = 0.04,
	contrast = 0.9,
	hueKeep = 0.35,
	ramp = {
		{0, Color(12, 14, 18)},
		{0.5, Color(122, 130, 140)},
		{1, Color(240, 244, 250)}
	}
})

-- the interlude's cold teal-on-black
ix.shader.Preset("grade.maldoror", {
	blackPoint = 0.12,
	contrast = 1.2,
	ramp = {
		{0, Color(0, 0, 0)},
		{0.55, Color(8, 20, 24)},
		{0.85, Color(60, 130, 140)},
		{1, Color(200, 230, 235)}
	}
})

-- soft violet unreality, half the source hue surviving
ix.shader.Preset("grade.dream", {
	blackPoint = 0,
	contrast = 0.8,
	hueKeep = 0.5,
	ramp = {
		{0, Color(20, 10, 40)},
		{0.6, Color(110, 80, 160)},
		{1, Color(250, 240, 255)}
	}
})
