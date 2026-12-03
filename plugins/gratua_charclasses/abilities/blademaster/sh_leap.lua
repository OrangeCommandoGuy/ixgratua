local ABILITY = ABILITY

ABILITY.nameKey = "abilityLeap"
ABILITY.descriptionKey = "abilityLeapDesc"
ABILITY.useItem = false
ABILITY.cooldown = 6
ABILITY.gestureSequence = "hg_headshake"
ABILITY.activateSound = "hfg/items/respawn1.wav"
ABILITY.reloadSound = "everfall/republiccommando/int_gen_hudhlthchrgd_01.wav"
ABILITY.cancelSound = "everfall/republiccommando/int_gen_button_02.wav"
ABILITY.icon = "hfgjvs/kraken/jedi scoun sawbones/1708291493_2666879618.png"
ABILITY.leapForce = 500
ABILITY.hooks = {
	["RollSpeedMultiplier"] = function(client)
		if (!IsValid(client) or !client:GetLocalVar(ABILITY.uniqueID.." perform", false)) then return end

		return 3
	end
}

function ABILITY:CustomHandle(character, client)
	coroutine.wait(engine.TickInterval())

	client:SetPos(client:GetPos() + client:GetUp() * 2)
	client:SetVelocity(client:EyeAngles():Forward() * self.leapForce + (client:GetUp() * (self.leapForce * 0.25)))

	return true
end
