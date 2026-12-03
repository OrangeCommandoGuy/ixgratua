SWEP.sprintFireDelay = 0.25

function SWEP:CalculateNextAttack()
	local rpm = self.Primary.RPM * self:GetMods().rpmMul * (self:IsAiming() and self.adsFireRateMul or 1)

	return 60 / math.max(1, rpm)
end

function SWEP:CanPrimaryAttack()
	if (self.raiseUntil and CurTime() < self.raiseUntil) then return false end

	if (self.chargePending or self:GetCharging()) then return false end

	if (self:Clip1() <= 0) then
		self:EmitSound(self.soundEmpty, 75, 100, 1, CHAN_WEAPON)
		self:SetNextPrimaryFire(CurTime() + self:CalculateNextAttack())
		return false
	end

	return true
end

SWEP.boltAction = false
SWEP.animBolt = "shotgun_pump"
SWEP.boltTime = 0.75
SWEP.boltTweenDelay = 0.4
SWEP.boltTweenEnabled = true
SWEP.boltTweenTime = false

SWEP.burst = false
SWEP.burstInterval = 0.06
SWEP.burstCooldown = 0.15

function SWEP:FireShot()
	local owner = self:GetOwner()
	if (!IsValid(owner)) then return end
	if (ix.movement and ix.movement.AreActionsRestricted(owner)) then return end
	if (self:Clip1() == 0) then return end

	local gun, gunIndex = self:ResolveGun()
	self.activeGun, self.activeGunIndex = gun, gunIndex

	self:EmitShot(
		self:PickShotSound((gun and gun.sound) or self.sound, gunIndex),
		(gun and gun.level) or self.soundLevel,
		self:PickShotPitch(gun, gunIndex),
		self:ShotVolume(gun),
		(gun and gun.channel) or self.soundChannel
	)

	if (SERVER and self.ixMag) then
		self.ixPoppedKind = ix.magcomp.Pop(self.ixMag)
	end

	if (self:Clip1() > 0) then
		self:SetClip1(self:Clip1() - 1)
	end

	if (SERVER) then
		owner:PlayGestureAnimationEx(self.animShoot, true, GESTURE_SLOT_ATTACK_AND_RELOAD,
			self:GetGestureWeight(self.gestureWeightShoot), 0,
			self:GetGestureRate(self.animShoot, self.gestureRateShoot))

		if (ix.nbHints) then
			ix.nbHints.Emit("gunshot", owner:GetPos(), owner)
		end
	end

	if (self.projectile or self.beam) then
		self:ShootProjectile()
	else
		self:ShootBullets()
	end

	self:DoRecoil()

	if (IsFirstTimePredicted()) then
		self.bloom = math.min(self.bloomMax, (self.bloom or 0) + self.bloomPerShot)
	end

	self.activeGun, self.activeGunIndex = nil, nil
end

function SWEP:PrimaryAttack()
	if (!self:CanPrimaryAttack()) then return end

	if (self.charge and !self.Primary.Automatic) then
		self:ArmChargePress()

		return
	end

	self:FireNormal()
end

function SWEP:FireNormal()
	self:FireShot()

	local nextShot = self:CalculateNextAttack()

	if (self.burst and self.burst > 1) then
		if (IsFirstTimePredicted()) then
			for i = 1, self.burst - 1 do
				timer.Simple(i * (self.burstInterval or 0.06), function()
					if (IsValid(self) and IsValid(self:GetOwner()) and self:Clip1() > 0) then
						self:FireShot()
					end
				end)
			end
		end

		nextShot = nextShot + (self.burst - 1) * (self.burstInterval or 0.06) + (self.burstCooldown or 0.15)
	end

	self:SetNextPrimaryFire(CurTime() + nextShot)

	if (self.boltAction) then
		self:SetNextPrimaryFire(CurTime() + nextShot + self.boltTime)

		if (SERVER) then
			timer.Create("gc_bolt"..self.EID, nextShot, 1, function()
				if (!IsValid(self)) then return end

				local boltOwner = self:GetOwner()
				if (!IsValid(boltOwner)) then return end

				local seqID = boltOwner:LookupSequence(self.animBolt)
				local tweenLead = self.boltTweenEnabled and self.boltTweenDelay or 0
				local duration = boltOwner:SequenceDuration(seqID) - 0.1 - tweenLead or 0.2

				if (self.boltTweenEnabled) then
					timer.Create("gc_bolttween"..self.EID, self.boltTweenDelay, 1, function()
						if (!IsValid(self)) then return end

						local tweenOwner = self:GetOwner()
						if (!IsValid(tweenOwner)) then return end

						tweenOwner:AddGestureWeightTween(0, GESTURE_SLOT_FLINCH,
							self.boltTweenTime or duration, "inOutSine")
					end)
				end

				boltOwner:PlayGestureAnimationEx(self.animBolt, true, GESTURE_SLOT_FLINCH,
					self:GetGestureWeight(self.gestureWeightBolt), 0,
					self:GetGestureRate(self.animBolt, self.gestureRateBolt, self.boltTime))
				self:EmitSound(self.soundBoltpull, 50, 100, 0.3, CHAN_ITEM)
			end)
		end
	end
end

function SWEP:SecondaryAttack()
	return false
end
