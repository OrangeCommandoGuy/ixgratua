local ABILITY = ABILITY

ABILITY.nameKey = "abilityDeadmanshand"
ABILITY.descriptionKey = "abilityDeadmanshandDesc"
ABILITY.useItem = false
ABILITY.cooldown = 30
ABILITY.gestureSequence = "g_fistshake"
ABILITY.activateSound = "hfg/player/pickupshield.mp3"
ABILITY.reloadSound = "everfall/republiccommando/int_gen_hudhlthchrgd_01.wav"
ABILITY.cancelSound = "everfall/republiccommando/int_gen_button_02.wav"
ABILITY.icon = "hfgjvs/kraken/sith merc arsenal/1826954785_1690078975.png"

ABILITY.duration = 6
ABILITY.damageMultiplier = 1.25
ABILITY.lifesteal = 0.2
ABILITY.hooks = {
	["EntityTakeDamage"] = function(target, dmgInfo)
		local attacker = dmgInfo:GetAttacker()

		if (!IsValid(attacker) or !attacker:IsPlayer() or target == attacker) then return end
		if (!attacker:GetLocalVar(ABILITY.uniqueID.." perform", false)) then return end

		dmgInfo:ScaleDamage(ABILITY.damageMultiplier)

		if (target:IsPlayer() or target:IsNPC() or target:IsNextBot()) then
			local heal = math.ceil(dmgInfo:GetDamage() * ABILITY.lifesteal)
			attacker:SetHealth(math.min(attacker:GetMaxHealth(), attacker:Health() + heal))
		end
	end
}

function ABILITY:CustomHandle(character, client)
	coroutine.wait(self.duration)

	return true
end
