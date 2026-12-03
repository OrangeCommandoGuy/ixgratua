local ABILITY = ABILITY

ABILITY.nameKey = "abilityRocket"
ABILITY.descriptionKey = "abilityRocketDesc"
ABILITY.useItem = false
ABILITY.cooldown = 12
ABILITY.activateSound = "everfall/republiccommando/int_gen_selthermdet_01.wav"
ABILITY.reloadSound = "everfall/republiccommando/int_gen_selsonicgrn_01.wav"
ABILITY.cancelSound = "everfall/republiccommando/int_gen_button_02.wav"
ABILITY.icon = "hfgjvs/kraken/sith merc arsenal/1826954785_1690078975.png"

ABILITY.rocketShotGesture = "ability_wrist"
ABILITY.rocketShotDelay = 0.5
ABILITY.shotGesture = "gesture_shoot_shotgun"
ABILITY.shotSound = "everfall/weapons/npc_weapons/wep_gen_dspdcanfire_01.wav"
ABILITY.shotSound2 = "everfall/republiccommando/int_gen_proxminechirp_01.wav"

function ABILITY:CustomHandle(character, client)
	client:PlayGestureAnimationEx(self.rocketShotGesture, true, GESTURE_SLOT_ATTACK_AND_RELOAD, 0.5)

	coroutine.wait(self.rocketShotDelay)

	client:ViewPunch(Angle(-5, -2, 0))
	client:PlayGestureAnimationEx(self.shotGesture, true, GESTURE_SLOT_GRENADE)
	client:EmitSound(self.shotSound, 130, 100, 1, CHAN_AUTO)
	client:EmitSound(self.shotSound2, 100, 100, 1, CHAN_AUTO)

	local bonePos = client:GetBonePosition(client:LookupBone("ValveBiped.Bip01_L_Hand"))

	local rocket = ents.Create("ix_rocket_projectile")
	rocket:SetParent(client)
	rocket:SetPos(bonePos)
	rocket:SetAngles(client:EyeAngles())
	rocket:Spawn()
	rocket:Activate()
	rocket:SetAttacker(client)
	rocket:Enable()

	return true
end
