ABILITY.nameKey = "abilityLasso"
ABILITY.descriptionKey = "abilityLassoDesc"
ABILITY.useItem = false
ABILITY.cooldown = 12
ABILITY.activateSound = "hfg/items/respawn1.wav"
ABILITY.reloadSound = "everfall/republiccommando/int_gen_hudhlthchrgd_01.wav"
ABILITY.cancelSound = "everfall/republiccommando/int_gen_button_02.wav"
ABILITY.icon = "hfgjvs/kraken/sith power adv prototype/2255714490_770722184.png"

ABILITY.lassoShotGest = "g_point_l"
ABILITY.lassoShotDelay = 0.5
ABILITY.shotGesture = "gesture_shoot_shotgun"
ABILITY.shotSound = "hfg/weapons/melee/kick4.mp3"
ABILITY.shotSound2 = "everfall/republiccommando/int_gen_proxminechirp_01.wav"
ABILITY.pullForce = 175
ABILITY.successSound = "hfg/interface/ammocon_done.mp3"
ABILITY.failSound = "hfg/interface/ammocon_empty.mp3"
ABILITY.maxDist = 1200
ABILITY.pullDuration = 3

function ABILITY:CustomHandle(character, client)
	client:PlayGestureAnimationEx(self.lassoShotGest, true, GESTURE_SLOT_ATTACK_AND_RELOAD)

	coroutine.wait(self.lassoShotDelay)

	client:ViewPunch(Angle(-5, -2, 0))
	client:PlayGestureAnimationEx(self.shotGesture, true, GESTURE_SLOT_GRENADE)
	client:EmitSound(self.shotSound, 130, 100, 1, CHAN_AUTO)
	client:EmitSound(self.shotSound2, 100, 100, 1, CHAN_AUTO)

	local bonePos = client:GetBonePosition(client:LookupBone("ValveBiped.Bip01_L_Hand"))

	local target = client:GetEyeTrace().Entity
	local bLiving = IsValid(target) and (target:IsPlayer() or target:IsNextBot() or target:IsNPC())
	local dist = bLiving and client:GetPos():Distance(target:GetPos()) or 0

	if (!bLiving or dist > self.maxDist) then
		client:EmitSound(self.failSound, 130, 100, 1, CHAN_AUTO)
		return true
	end

	client:RestoreStamina(150)
	client:SetHealth(math.min(client:GetMaxHealth(), client:Health() + 25))
	client:EmitSound(self.successSound, 130, 100, 1, CHAN_AUTO)

	client.ixLasso = constraint.Rope(
		target,
		client,
		0,
		0,
		Vector(0, 0, 40),
		client:WorldToLocal(bonePos),
		dist,
		0,
		0,
		2,
		"",
		true
	)

	coroutine.wait(0.75)

	client:PlayGestureAnimationEx(self.shotGesture, true, GESTURE_SLOT_GRENADE)

	local endTime = CurTime() + self.pullDuration
	local oldSpeed

	while (IsValid(target) and target:GetPos():Distance(client:GetPos()) >= dist * 0.25 and endTime > CurTime()) do
		local dir = (client:GetPos() - target:GetPos()):GetNormalized()
		target:SetVelocity(dir * self.pullForce + (target:GetUp() * 10))

		if (target.loco and target:IsNextBot()) then
			oldSpeed = oldSpeed or target.loco:GetDesiredSpeed()

			target.loco:SetDesiredSpeed(200)
			target.loco:SetVelocity(dir * self.pullForce)
			target.loco:Approach(client:GetPos(), 1)
		end

		coroutine.yield()
	end

	if (IsValid(target)) then
		if (target.loco and target:IsNextBot() and oldSpeed) then
			target.loco:SetDesiredSpeed(oldSpeed)
		end

		target:SetVelocity(-target:GetVelocity())
	end

	return true
end

function ABILITY:CustomPost(character, client)
	if (client.ixLasso and IsValid(client.ixLasso)) then
		client.ixLasso:Remove()
	end

	client.ixLasso = nil
end
