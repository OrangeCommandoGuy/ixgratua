VFX.veil = "antiforce_aura"
VFX.order = 70
VFX.bMasked = true
VFX.maskMode = {"outside", "inside"}
VFX.blend = "additive"
VFX.bColorModifyOverAtlas = true

VFX.colorModify = {
	["$pp_colour_addr"] = 0.25,
	["$pp_colour_addg"] = 0,
	["$pp_colour_addb"] = 0,
	["$pp_colour_brightness"] = -1,
	["$pp_colour_contrast"] = 3,
	["$pp_colour_colour"] = 0,
	["$pp_colour_mulr"] = 0,
	["$pp_colour_mulg"] = 0,
	["$pp_colour_mulb"] = 0
}

local BEAM_MATERIAL = "sprites/tp_beam001"
local SHIELD_MATERIAL = "effects/combineshield/comshieldwall"
local CLONE_COUNT = 5
local CLONE_ALPHA = 0.5
local CLONE_SPREAD = 15
local CLONE_FOLLOW = 25
local SHAKE_RADIUS = 256
local SHAKE_MAX = 32
local SHAKE_REFRESH = 0.15

local drawColor = Color(255, 255, 255, 255)

function VFX:OnStart(ent, state)
	self:CreateClones(ent, state, CLONE_COUNT, false)
end

local function GetShakeTargets(ent, state, scale)
	local now = CurTime()

	if (state.data.shakeTime and now - state.data.shakeTime < SHAKE_REFRESH) then
		return state.data.shakeTargets
	end

	local targets = {}

	for _, found in ipairs(ents.FindInSphere(ent:GetPos(), SHAKE_RADIUS * scale)) do
		if (found == ent or found:IsWorld() or found.bClone or found:IsWeapon()) then
			continue
		end

		local class = found:GetClass()

		if (class == "viewmodel" or class == "gmod_hands" or found:GetNoDraw()) then
			continue
		end

		targets[#targets + 1] = found

		if (#targets >= SHAKE_MAX) then
			break
		end
	end

	state.data.shakeTargets = targets
	state.data.shakeTime = now

	return targets
end

function VFX:DrawMasked(ent, state, maskMode)
	if (maskMode != "inside") then
		return
	end

	local origin = ent:GetPos()
	local time = CurTime()
	local scale = self:GetScale(ent)

	render.SetMaterial(ix.util.GetMaterial(BEAM_MATERIAL))
	render.DrawSprite(origin + ent:GetRight() * (-5 * math.sin(time * 0.25) * 3 * scale),
		math.max(256, 512 * math.sin(time * 4)) * scale, 326 * scale, drawColor)

	render.SetMaterial(ix.util.GetMaterial(SHIELD_MATERIAL))
	render.DrawSprite(origin, 64 * scale, 256 * scale, drawColor)
end

function VFX:DrawMaskedRaw(ent, state, maskMode)
	if (maskMode != "outside") then
		return
	end

	local scale = self:GetScale(ent)

	self:DrawClones(ent, state, CLONE_ALPHA, CLONE_SPREAD, CLONE_FOLLOW, true)

	for _, shaker in ipairs(GetShakeTargets(ent, state, scale)) do
		if (IsValid(shaker)) then
			shaker:SetRenderOrigin(shaker:GetPos() + VectorRand() * 0.5 * scale)
			shaker:DrawModel()
			shaker:SetRenderOrigin(nil)
		end
	end
end

function VFX:OnEnd(ent, state)
	self:RemoveClones(state)

	state.data.shakeTargets = nil
	state.data.shakeTime = nil
end
