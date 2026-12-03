VFX.order = 60
VFX.blend = "additive"
VFX.atlas = "ace/sw/hologram"

VFX.bDrawsHidden = true

local TUNE = {
	color = Color(241, 93, 83),

	white = Color(255, 224, 212),

	gradient = nil,

	tintColor = nil,
	tintFloor = 0.22,

	heightTint = 0.5,

	baseAlpha = 0.7,
	baseAlphaSpeaking = 0.5,

	intensity = 2.1,
	intensitySpeaking = 2.6,

	scanBands = 34,
	scanStrength = 0.35,

	leak = 0.55,

	rimPower = 2.0,
	rimBias = 0.15,

	noiseScale = 0.5,
	noiseAmount = 0.25,

	flickerRate = 17,
	flickerDepth = 0.12,

	glitchRate = 1.4,
	glitch = 0.55,
	glitchSpeaking = 0.9,

	fringe = 0.6,

	wireCells = 32,
	wireWidth = 0.5,
	wireDrift = 0.5,
	wireGain = 0.4,

	topPadding = 4,

	shaftWidth = 72,
	shaftHeight = 256
}

VFX.TUNE = TUNE

local NOISE = "effects/tvscreen_noise003a"
local PROJ = "ace/sw/holoproj"

local HOLO_TOP = Color(255, 255, 255, 25)
local HOLO_BOTTOM = Color(255, 255, 255, 25)
local PROJCLR = Color(255, 255, 255, 255)
local NOISE_TOP = Color(255, 255, 255, 200)
local NOISE_BOTTOM = Color(255, 255, 255, 20)
local SHEET_DRIFT = 6
local SHEET_SPEED = 0.35

if (ix.vfx and ix.vfx.atlas and ix.vfx.atlas.SetDirect) then
	ix.vfx.atlas.SetDirect(NOISE)
	ix.vfx.atlas.SetDirect(PROJ)
end

local derived = {}

local FALLBACK_COLOR = Color(223, 62, 50)
local FALLBACK_WHITE = Color(255, 224, 212)

local function AsColor(v, fallback)
	if (istable(v)) then
		if (isnumber(v.r) and isnumber(v.g) and isnumber(v.b)) then
			return v
		end

		if (isnumber(v[1]) and isnumber(v[2]) and isnumber(v[3])) then
			local scale = (v[1] <= 1 and v[2] <= 1 and v[3] <= 1) and 255 or 1

			return Color(v[1] * scale, v[2] * scale, v[3] * scale)
		end
	end

	return fallback
end

local function BuildTint(base)
	local c = TUNE.tintColor and AsColor(TUNE.tintColor, base) or base
	local peak = math.max(c.r, c.g, c.b, 1)
	local floor = TUNE.tintFloor or 0

	return {
		math.max(c.r / peak, floor),
		math.max(c.g / peak, floor),
		math.max(c.b / peak, floor)
	}
end

local function BuildGradient(c, w)
	if (istable(TUNE.gradient) and istable(TUNE.gradient[1])) then
		return TUNE.gradient
	end

	return {
		{0, Color(c.r * 0.18, c.g * 0.18, c.b * 0.18, 0)},
		{0.35, Color(c.r * 0.67, c.g * 0.67, c.b * 0.67, 95)},
		{0.7, Color(c.r, c.g, c.b, 190)},
		{0.92, Color(Lerp(0.55, c.r, w.r), Lerp(0.55, c.g, w.g), Lerp(0.55, c.b, w.b), 235)},
		{1, Color(w.r, w.g, w.b, 255)}
	}
end

local function Palette()
	local c = AsColor(TUNE.color, FALLBACK_COLOR)
	local w = AsColor(TUNE.white, FALLBACK_WHITE)

	local sig = string.format("%d,%d,%d|%d,%d,%d|%s|%s",
		c.r, c.g, c.b, w.r, w.g, w.b,
		tostring(TUNE.tintColor), tostring(TUNE.gradient))

	if (derived.sig == sig) then return derived end

	derived.sig = sig
	derived.tint = BuildTint(c)
	derived.gradient = BuildGradient(c, w)

	derived.material = CreateMaterial(
		string.format("ixHoloProjectionTint_%.3f_%.3f_%.3f",
			derived.tint[1], derived.tint[2], derived.tint[3]),
		"UnlitGeneric", {
			["$basetexture"] = "color/white",
			["$color2"] = string.format("[%f %f %f]",
				derived.tint[1], derived.tint[2], derived.tint[3]),
			["$model"] = "1",
			["$nolod"] = "1"
		})

	return derived
end

local overrides = {}

local function Claim(ent, state)
	if (!ix.shader or !ix.shader.IsReady()) then return false end

	if (!state.shaded) then
		state.wasNoDraw = ent:GetNoDraw()
		state.shaded = true
	end

	if (!ent:GetNoDraw()) then
		ent:SetNoDraw(true)
	end

	return true
end

function VFX:OnEnd(ent, state)
	if (state.shaded and IsValid(ent)) then
		ent:SetNoDraw(state.wasNoDraw == true)
	end

	state.shaded = nil
end

function VFX:DrawWorld(ent, state)
	local palette = Palette()

	if (!Claim(ent, state)) then
		local scale = self:GetScale(ent)
		local normal = self:GetBillboardNormal(ent)
		local origin = ent:GetPos()
		local drift = ent:GetUp() * (math.sin(CurTime() * SHEET_SPEED) * SHEET_DRIFT * scale)
		local w, h = TUNE.shaftWidth * scale, TUNE.shaftHeight * scale

		ix.vfx.atlas.AddQuad(PROJ, origin, normal, w, h, PROJCLR, 0, PROJCLR)

		ix.vfx.atlas.AddQuad(NOISE, origin, normal, w * 0.89, h, NOISE_TOP, 0, NOISE_BOTTOM)

		ix.vfx.atlas.AddQuad(self.atlas, origin + drift, normal, w, h, HOLO_TOP, 0, HOLO_BOTTOM)

		return
	end

	local height = math.max(self:GetModelHeight(ent), 1) + TUNE.topPadding

	ent:SetupBones()

	local emitter = ent:GetParent()
	local speaking = IsValid(emitter) and emitter.GetSpeaking and emitter:GetSpeaking()

	render.OverrideColorWriteEnable(true, false)
	ent:DrawModel()
	render.OverrideColorWriteEnable(false, false)

	render.SuppressEngineLighting(true)
	render.SetBlend(speaking and TUNE.baseAlphaSpeaking or TUNE.baseAlpha)
	ent:DrawModel()
	render.SetBlend(1)
	render.SuppressEngineLighting(false)

	render.UpdateScreenEffectTexture()

	render.OverrideBlend(true, BLEND_DST_COLOR, BLEND_ZERO, BLENDFUNC_ADD)
	render.MaterialOverride(palette.material)
	ent:DrawModel()
	render.MaterialOverride(nil)
	render.OverrideBlend(false)

	overrides.ramp = palette.gradient
	overrides.gradTop = height
	overrides.scanDensity = TUNE.scanBands * 6.28318 / height
	overrides.scanStrength = TUNE.scanStrength
	overrides.leak = TUNE.leak
	overrides.rimPower = TUNE.rimPower
	overrides.rimBias = TUNE.rimBias
	overrides.noiseScale = TUNE.noiseScale
	overrides.noiseAmount = TUNE.noiseAmount
	overrides.flickerRate = TUNE.flickerRate
	overrides.flickerDepth = TUNE.flickerDepth
	overrides.glitchRate = TUNE.glitchRate
	overrides.fringe = TUNE.fringe
	overrides.heightTint = TUNE.heightTint
	overrides.wireCells = TUNE.wireCells
	overrides.wireWidth = TUNE.wireWidth
	overrides.wireDrift = TUNE.wireDrift
	overrides.wireGain = TUNE.wireGain
	overrides.intensity = speaking and TUNE.intensitySpeaking or TUNE.intensity
	overrides.glitchStrength = speaking and TUNE.glitchSpeaking or TUNE.glitch

	ix.shader.DrawHolo(ent, "holo_red", overrides)
end
