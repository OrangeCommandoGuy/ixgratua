ABILITY.nameKey = "abilityFasthands"
ABILITY.descriptionKey = "abilityFasthandsDesc"
ABILITY.useItem = false
ABILITY.cooldown = 20
ABILITY.activateSound = "hfg/items/respawn1.wav"
ABILITY.reloadSound = "everfall/republiccommando/int_gen_hudhlthchrgd_01.wav"
ABILITY.cancelSound = "everfall/republiccommando/int_gen_button_02.wav"
ABILITY.icon = "hfgjvs/kraken/sith merc arsenal/1104396288_3314197260.png"

ABILITY.reloadGesture = "ability_wrist"
ABILITY.reloadDelay = 0.4
ABILITY.doneSound = "hfg/interface/ammocon_done.mp3"

function ABILITY:CustomHandle(character, client)
	local weapon = client:GetActiveWeapon()

	if (!IsValid(weapon) or weapon:GetMaxClip1() <= 0 or weapon:Clip1() >= weapon:GetMaxClip1()) then
		client:EmitSound(self.cancelSound)
		return false
	end

	client:PlayGestureAnimationEx(self.reloadGesture, true, GESTURE_SLOT_ATTACK_AND_RELOAD, 1)

	coroutine.wait(self.reloadDelay)

	if (IsValid(weapon)) then
		weapon:SetClip1(weapon:GetMaxClip1())
		client:EmitSound(self.doneSound, 70, 100, 0.8)
	end

	return true
end
