VFX.veil = "antiforce_aura"
VFX.order = 80
VFX.bMasked = true
VFX.maskMode = {"outside", "inside"}
VFX.blend = "additive"
VFX.atlas = "sprites/tp_beam001"
VFX.bLocalOnly = true
VFX.bColorModifyOverAtlas = true

VFX.colorModify = {
	["$pp_colour_addr"] = -0.01,
	["$pp_colour_addg"] = 0,
	["$pp_colour_addb"] = -0.1,
	["$pp_colour_brightness"] = -5,
	["$pp_colour_contrast"] = 50,
	["$pp_colour_colour"] = -50,
	["$pp_colour_mulr"] = 30,
	["$pp_colour_mulg"] = 0,
	["$pp_colour_mulb"] = 0
}

VFX.colorModifyScreen = {
	["$pp_colour_addr"] = 0,
	["$pp_colour_addg"] = 0,
	["$pp_colour_addb"] = 0,
	["$pp_colour_brightness"] = -200,
	["$pp_colour_contrast"] = 0,
	["$pp_colour_colour"] = 1,
	["$pp_colour_mulr"] = 0,
	["$pp_colour_mulg"] = 0,
	["$pp_colour_mulb"] = 0
}

local OVERLAY_MATERIAL = "effects/screen_monitor_blank"
local PULSE_COLOR = Color(255, 0, 0, 100)
local CLONE_COUNT = 5
local CLONE_ALPHA = 0.1
local CLONE_SPREAD = 45
local CLONE_FOLLOW = 25

local drawColor = Color(255, 255, 255, 255)

function VFX:OnStart(ent, state)
	self:CreateClones(ent, state, CLONE_COUNT, false)

	if (ent != LocalPlayer()) then
		return
	end

	state.data.ambience = CreateSound(game.GetWorld(), "antiforce/af_shortambience.wav")
	state.data.ambience:SetSoundLevel(0)
	state.data.ambience:SetDSP(0)
	state.data.ambience:Play()

	ent:EmitSound("antiforce/effects/hit_"..math.random(1, 4)..".wav", 100, 100, 0.25)
	ent:ScreenFade(SCREENFADE.IN, Color(255, 0, 0), 0.25, 1)
end

function VFX:DrawMasked(ent, state, maskMode)
	if (maskMode != "inside" or ent != LocalPlayer()) then
		return
	end

	local time = CurTime()
	local scale = self:GetScale(ent)

	ix.vfx.atlas.AddQuad(self.atlas,
		ent:GetPos() + ent:GetRight() * (-25 * math.sin(time * 0.25) * 3 * scale),
		self:GetBillboardNormal(ent),
		math.max(256, 512 * math.sin(time * 4)) * scale, 326 * scale, drawColor, 0)
end

function VFX:DrawMaskedRaw(ent, state, maskMode)
	if (maskMode != "outside") then
		return
	end

	self:DrawClones(ent, state, CLONE_ALPHA, CLONE_SPREAD, CLONE_FOLLOW, true)

	if (ent != LocalPlayer()) then
		return
	end

	render.SetMaterial(ix.util.GetMaterial(OVERLAY_MATERIAL))
	render.DrawScreenQuadEx(0, 0, ScrW(), ScrH())
end

function VFX:DrawScreen(ent, state)
	ent:ScreenFade(SCREENFADE.IN, PULSE_COLOR, FrameTime() * 0.5, 0)
end

function VFX:OnEnd(ent, state)
	self:RemoveClones(state)

	if (state.data.ambience) then
		state.data.ambience:Stop()
		state.data.ambience = nil
	end

	if (ent == LocalPlayer()) then
		ent:ScreenFade(SCREENFADE.IN, Color(8, 8, 8), 1, 1)
	end
end
