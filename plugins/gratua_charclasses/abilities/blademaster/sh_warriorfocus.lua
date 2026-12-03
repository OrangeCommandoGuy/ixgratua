local ABILITY = ABILITY

ABILITY.nameKey = "abilityWarriorfocus"
ABILITY.descriptionKey = "abilityWarriorfocusDesc"
ABILITY.useItem = false
ABILITY.cooldown = 30
ABILITY.gestureSequence = "g_fistshake"
ABILITY.activateSound = "hfg/items/respawn1.wav"
ABILITY.reloadSound = "everfall/republiccommando/int_gen_hudhlthchrgd_01.wav"
ABILITY.cancelSound = "everfall/republiccommando/int_gen_button_02.wav"
ABILITY.icon = "hfgjvs/kraken/jedi vang plasmatech/3099160832_1788285497.png"
ABILITY.bUltimate = true
ABILITY.baseStamina = 10
ABILITY.baseHealth = 5
ABILITY.maxMultiplier = 3
ABILITY.speedIncrement = 0.5
ABILITY.hooks = {
	["MeleeMiss"] = function(client, wep)
		if (!IsValid(client) or !client:GetLocalVar(ABILITY.uniqueID.." perform", false)) then return end

		client:EmitSound("hfg/weapons/noammo.mp3")
		client.ixFocusFailed = true
	end,
	["MeleeHit"] = function(client, wep, target)
		if (!IsValid(client) or !client:GetLocalVar(ABILITY.uniqueID.." perform", false)) then return end

		client.ixFocusMultiplier = client.ixFocusMultiplier and math.min(ABILITY.maxMultiplier, client.ixFocusMultiplier + 1) or 1
		client.ixFocusWep = client.ixFocusWep or wep

		client.ixFocusWep.durationMul = (1 - (ABILITY.speedIncrement * (client.ixFocusMultiplier / ABILITY.maxMultiplier)))

		client:EmitSound("hfg/player/pickupshield.mp3")

		client:RestoreStamina(ABILITY.baseStamina * client.ixFocusMultiplier)
		client:SetHealth(math.min(client:GetMaxHealth(), client:Health() + (ABILITY.baseHealth * client.ixFocusMultiplier)))
	end
}

function ABILITY:CustomHandle(character, client)
	while (!client.ixFocusFailed) do
		coroutine.wait(1)
	end

	return true
end

function ABILITY:CustomPost(character, client)
	client.ixFocusFailed = nil
	client.ixFocusMultiplier = nil

	if (client.ixFocusWep and IsValid(client.ixFocusWep)) then
		client.ixFocusWep.durationMul = 1
	end

	client.ixFocusWep = nil
end
