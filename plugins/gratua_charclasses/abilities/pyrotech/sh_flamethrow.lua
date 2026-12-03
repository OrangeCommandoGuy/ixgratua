ABILITY.nameKey = "abilityFlamethrow"
ABILITY.descriptionKey = "abilityFlamethrowDesc"
ABILITY.useItem = false
ABILITY.cooldown = 12
ABILITY.activateSound = "weapons/star_wars_battlefront/bh/wpn_flamethrower_start.wav"
ABILITY.reloadSound = "everfall/republiccommando/int_gen_hudhlthchrgd_01.wav"
ABILITY.cancelSound = "everfall/republiccommando/int_gen_button_02.wav"
ABILITY.icon = "hfgjvs/kraken/sith power pyrotech/4112510134_486547520.png"

ABILITY.flamethrowerGest = "ability_tech"
ABILITY.flameDamage = 2
ABILITY.flameLoop = "weapons/star_wars_battlefront/bh/wpn_flamethrower_loop.wav"
ABILITY.stopSound = "weapons/star_wars_battlefront/bh/wpn_flamethrower_stop.wav"

function ABILITY:CustomHandle(character, client)
	client:ViewPunch(Angle(-1, 5, 0))
	client:PlayGestureAnimationEx(self.flamethrowerGest, true, GESTURE_SLOT_GRENADE, 1)

	ParticleEffectAttach(
		"astw2_swbf_flamethrower_fx",
		PATTACH_POINT_FOLLOW,
		client,
		client:LookupAttachment("anim_attachment_LH")
	)

	client.ixFlameLoop = CreateSound(client, self.flameLoop)
	client.ixFlameLoop:Play()

	local duration = client:SequenceDuration(client:LookupSequence(self.flamethrowerGest))
	local endTime = CurTime() + duration - 0.1

	while (endTime > CurTime()) do
		for _, target in ipairs(ents.FindInCone(client:GetPos(), client:GetForward(), 256, 0.5)) do
			if (target == client) then continue end

			if (target:IsPlayer() or target:IsNPC() or scripted_ents.IsBasedOn(target:GetClass(), "base_nextbot")) then
				local dmgInfo = DamageInfo()
				dmgInfo:SetDamage(self.flameDamage)
				dmgInfo:SetDamageType(DMG_BURN)
				dmgInfo:SetAttacker(client)
				dmgInfo:SetInflictor(client)

				target:Ignite(5)
				target:TakeDamageInfo(dmgInfo)
			end
		end

		coroutine.wait(0.01)
	end

	return true
end

function ABILITY:CustomPost(character, client)
	if (client.ixFlameLoop) then
		client.ixFlameLoop:Stop()
		client.ixFlameLoop = nil
	end

	client:EmitSound(self.stopSound, 100, 100, 1, CHAN_AUTO)
	client:StopParticles()
end
