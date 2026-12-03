ABILITY.nameKey = "abilitySpecialcase"
ABILITY.descriptionKey = "abilitySpecialcaseDesc"
ABILITY.useItem = false
ABILITY.cooldown = 5
ABILITY.activateSound = "everfall/republiccommando/int_gen_selthermdet_01.wav"
ABILITY.reloadSound = "everfall/republiccommando/int_gen_selsonicgrn_01.wav"
ABILITY.cancelSound = "everfall/republiccommando/int_gen_button_02.wav"
ABILITY.icon = "hfgjvs/kraken/sith power adv prototype/309911060_2246076134.png"
ABILITY.bUltimate = true

ABILITY.chargeParticle = "[5]black_hole_mmicro_b"
ABILITY.rocketShotGesture = "ability_wrist"
ABILITY.rocketShotDelay = 0.5
ABILITY.shotGesture = "gesture_shoot_shotgun"
ABILITY.shotSound = "everfall/weapons/npc_weapons/wep_gen_dspdcanfire_01.wav"
ABILITY.shotSound2 = "everfall/republiccommando/int_gen_proxminechirp_01.wav"

function ABILITY:CustomHandle(character, client)
	client:PlayGestureAnimationEx(self.rocketShotGesture, true, GESTURE_SLOT_ATTACK_AND_RELOAD)
	ParticleEffectAttach(
		self.chargeParticle,
		PATTACH_POINT_FOLLOW,
		client,
		client:LookupAttachment("anim_attachment_LH")
	)

	coroutine.wait(self.rocketShotDelay)

	client:ViewPunch(Angle(-5, -2, 0))
	client:PlayGestureAnimationEx(self.shotGesture, true, GESTURE_SLOT_GRENADE)
	client:EmitSound(self.shotSound, 130, 100, 1, CHAN_AUTO)
	client:EmitSound(self.shotSound2, 100, 100, 1, CHAN_AUTO)

	local bonePos = client:GetBonePosition(client:LookupBone("ValveBiped.Bip01_L_Hand"))

	local rocket = ents.Create("ix_specialcase_projectile")
	rocket:SetParent(client)
	rocket:SetPos(bonePos)
	rocket:SetAngles(client:EyeAngles())
	rocket:Spawn()
	rocket:Activate()
	rocket:SetAttacker(client)
	rocket:Enable()

	return true
end

function ABILITY:CustomPost(character, client)
	client:StopParticles()
end
