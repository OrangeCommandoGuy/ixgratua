local ABILITY = ABILITY

ABILITY.nameKey = "abilityCamouflage"
ABILITY.descriptionKey = "abilityCamouflageDesc"
ABILITY.useItem = false
ABILITY.cooldown = 5
ABILITY.gestureSequence = "flinch_shoulder_r"
ABILITY.activateSound = "camo/camo_on.wav"
ABILITY.reloadSound = "everfall/republiccommando/int_gen_hudhlthchrgd_01.wav"
ABILITY.cancelSound = "everfall/republiccommando/int_gen_button_02.wav"
ABILITY.icon = "hfgjvs/kraken/sith oper concealment/4132421714_1831132198.png"
ABILITY.camoDuration = 30
ABILITY.hooks = {
	["EntityEmitSound"] = function(data)
		local client = data.Entity

		if (!IsValid(client) or !client:IsPlayer()) then return end
		if (!client:GetLocalVar(ABILITY.uniqueID.." perform", false)) then return end

		return false
	end
}

local camoColor = Color(255, 255, 255, 15)

function ABILITY:CustomInit(character, client)
	client:SetMaterial("camo/camo_shade")
	client:SetColor(camoColor)
	client:DrawShadow(false)
	client:SetNoTarget(true)

	for _, weapon in ipairs(client:GetWeapons()) do
		if (IsValid(weapon)) then
			weapon:SetRenderMode(RENDERMODE_TRANSCOLOR)
			weapon:SetMaterial("camo/camo_shade")
			weapon:SetColor(camoColor)
		end
	end
end

function ABILITY:CustomHandle(character, client)
	coroutine.wait(self.camoDuration)

	return true
end

function ABILITY:CustomPost(character, client)
	client:SetMaterial("")
	client:SetColor(color_white)
	client:DrawShadow(true)
	client:SetNoTarget(false)
	client:EmitSound("camo/camo_off.wav")

	for _, weapon in ipairs(client:GetWeapons()) do
		if (IsValid(weapon)) then
			weapon:SetRenderMode(RENDERMODE_NORMAL)
			weapon:SetMaterial("")
			weapon:SetColor(color_white)
		end
	end
end

local cloakColorModify = {
	["$pp_colour_addr"] = 0,
	["$pp_colour_addg"] = 0.01,
	["$pp_colour_addb"] = 0.03,
	["$pp_colour_brightness"] = -0.02,
	["$pp_colour_contrast"] = 1.05,
	["$pp_colour_colour"] = 0.45,
	["$pp_colour_mulr"] = 0,
	["$pp_colour_mulg"] = 0,
	["$pp_colour_mulb"] = 0
}

function ABILITY:CustomRenderScreenspaceEffects()
	DrawColorModify(cloakColorModify)
end
