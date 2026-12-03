ENT.mobility = false
ENT.mobilityStep = 0.015

ENT.hopChance = 0
ENT.hopCooldown = 1.6
ENT.hopSpeed = 420
ENT.hopRise = 300
ENT.hopTime = 0.5
ENT.doubleJumpChance = 0.6
ENT.doubleJumpRise = 280
ENT.doubleJumpSpeed = 480
ENT.doubleJumpDelay = 0.28
ENT.doubleJumpSequence = "wos_bs_shared_b_shuffle_forward"

ENT.dodgeChance = 0
ENT.dodgeCooldown = 5
ENT.dodgeSequence = "evade"
ENT.dodgeTime = 1.5
ENT.dodgeSpeed = 180
ENT.dodgeInvulnTime = 0.6
ENT.dodgeMeleeImmune = true
ENT.dodgeStatusImmune = true
ENT.dodgeDamageScale = 0.5

ENT.slideChance = 0
ENT.slideCooldown = 3
ENT.slideSpeed = 700
ENT.slideSpeedMin = 450
ENT.slideTime = 2
ENT.slideMinRange = 500
ENT.slideSequence = "pb_rifle_fem_run_slide"
ENT.slideSequenceLeft = "pb_rifle_run_slide_l"
ENT.slideSequenceRight = "pb_rifle_run_slide_r"
ENT.slideSound = "bo3iii_movements_sounds_package/slide_00.wav"
ENT.slideSoundBody = "bo3iii_movements_sounds_package/jetpack_slide.wav"
ENT.slideSoundBoost = "bo3iii_movements_sounds_package/djump_boost_first.wav"
ENT.doubleJumpSound = "roach/er/asn/c501004101.mp3"
ENT.landDustParticle = "ixMoveLandDust"
ENT.slideEffectStart = "ixMovementSlideEffect"
ENT.slideEffectStop = "ixMovementSlideStop"
ENT.landSequence = "jump_land"

ENT.dodgeStartSounds = {
	"gratua/bank/warframe/character/TennoRollForwardFoley.wav",
	"gratua/bank/warframe/character/TennoRollForwardFoleyB.wav",
	"gratua/bank/warframe/character/TennoRollForwardFoleyC.wav"
}

ENT.dodgeLandSounds = {
	"gratua/bank/warframe/character/GenericRollA.wav",
	"gratua/bank/warframe/character/GenericRollB.wav",
	"gratua/bank/warframe/character/GenericRollC.wav"
}

ENT.shuffleSounds = {
	"gratua/bank/warframe/character/TennoVaultUpGenericA.wav",
	"gratua/bank/warframe/character/TennoVaultUpGenericB.wav",
	"gratua/bank/warframe/character/TennoVaultUpGenericC.wav",
	"gratua/bank/warframe/character/TennoVaultUpGenericD.wav",
	"gratua/bank/warframe/character/TennoVaultUpGenericE.wav"
}

ENT.shuffleChance = 0
ENT.shuffleCooldown = 3.5
ENT.shuffleSpeed = 430
ENT.shuffleTime = 0.35

local SHUFFLES = {
	forward = "wos_bs_shared_b_shuffle_forward",
	back = "wos_bs_shared_b_shuffle_back",
	left = "wos_bs_shared_b_shuffle_left",
	right = "wos_bs_shared_b_shuffle_right"
}

local ROLLS = {
	forward = "wos_bs_shared_roll_forward",
	back = "wos_bs_shared_roll_back",
	left = "wos_bs_shared_roll_left",
	right = "wos_bs_shared_roll_right"
}

function ENT:MobilitySound(sound, level, volume, channel)
	if (istable(sound)) then
		if (#sound == 0) then return end

		sound = sound[math.random(#sound)]
	end

	if (!sound) then return end

	self:EmitSound(sound, level or 75, math.random(90, 110), volume or 0.75, channel)
end

function ENT:MobilityLandDust()
	if (!self.landDustParticle) then return end

	local trace = util.TraceLine({
		start = self:GetPos() + Vector(0, 0, 8),
		endpos = self:GetPos() - Vector(0, 0, 48),
		filter = self,
		mask = MASK_SOLID_BRUSHONLY
	})

	netstream.Start(self:GetPos(), self.landDustParticle, trace.Hit and trace.HitPos or self:GetPos())
end

function ENT:MobilityImpulse(dir, speed, rise, time)
	if (!self.loco) then return false end

	local restore = self.loco:GetDesiredSpeed()

	self.loco:SetDesiredSpeed(speed)
	self.loco:SetAcceleration(speed * 4)
	self.loco:SetDeceleration(0)

	if (rise and rise > 0) then
		self.noFallRecoverUntil = CurTime() + time + 0.5
		self.loco:Jump()
	end

	self.loco:SetVelocity(dir * speed + Vector(0, 0, rise or 0))
	self.mobilityHoldUntil = CurTime() + time

	local steps = math.max(2, math.ceil(time / self.mobilityStep))

	self:TimerCreate("MobilitySustain", self.mobilityStep, steps, function(this)
		if (!IsValid(this) or !this.loco) then return end

		if (rise and rise > 0 and !this.loco:IsOnGround()) then
			local current = this.loco:GetVelocity()

			this.loco:SetVelocity(Vector(dir.x * speed, dir.y * speed, current.z))

			return
		end

		this.loco:Approach(this:GetPos() + dir * 200, 1)
	end)

	self:TimerCreate("MobilityRestore", time, 1, function(this)
		if (!IsValid(this) or !this.loco) then return end

		this.loco:SetDesiredSpeed(restore)
		this.loco:SetAcceleration(this.moveAcceleration)
		this.loco:SetDeceleration(this.moveDeceleration)
		this.noFallRecoverUntil = nil
	end)

	return true
end

function ENT:MobilityDirection(target, mode)
	local position = isvector(target) and target or nil
	if (IsValid(target) and !position) then
		local observation = self:GetCombatObservation(target)
		if (!observation) then return end

		position = observation.position
	end

	local delta = (position or self:GetPos() + self:GetForward() * 64) - self:GetPos()
	delta.z = 0

	if (delta:LengthSqr() < 1) then
		delta = self:GetForward() * 64
	end

	delta:Normalize()

	if (mode == "away") then return -delta end
	if (mode != "side") then return delta end

	local side = delta:Cross(vector_up)

	return (math.random() < 0.5) and side or -side
end

function ENT:DirectionalSequence(dir, set)
	local forward = self:GetForward()
	local right = forward:Cross(vector_up)
	local f, r = dir:Dot(forward), dir:Dot(right)

	if (math.abs(f) >= math.abs(r)) then
		return set[f >= 0 and "forward" or "back"]
	end

	return set[r >= 0 and "right" or "left"]
end

function ENT:ShuffleNameFor(dir)
	return self:DirectionalSequence(dir, SHUFFLES)
end

function ENT:RollNameFor(dir)
	local name = self:DirectionalSequence(dir, ROLLS)

	if (name and self:LookupSequence(name) > 0) then return name end

	return self.dodgeSequence
end

function ENT:InMobilitySequence()
	return (self.mobilitySequenceUntil or 0) > CurTime()
end

function ENT:MobilitySequence(name, duration, bDriveCycle)
	local id = name and self:LookupSequence(name) or -1
	if (!id or id <= 0) then return false end

	local length = self:SequenceDuration(id)
	local span = (length > 0) and length or duration

	if (self.ClearGestures) then
		self:ClearGestures()
	end

	self:ResetSequence(id)
	self:SetCycle(0)

	if (!bDriveCycle) then
		self:SetPlaybackRate(1)

		duration = span
		self.mobilitySequenceUntil = CurTime() + duration
	else
		self:SetPlaybackRate(0)

		self.mobilitySequenceUntil = CurTime() + duration

		local started = CurTime()
		local steps = math.max(2, math.ceil(duration / self.mobilityStep))

		self:TimerCreate("MobilitySequenceCycle", self.mobilityStep, steps, function(this)
			if (!IsValid(this)) then return end

			this:SetCycle(math.Clamp((CurTime() - started) / span, 0, 0.99))
		end)
	end

	self:TimerCreate("MobilitySequenceEnd", duration, 1, function(this)
		if (!IsValid(this)) then return end

		this:EndMobilitySequence()
	end)

	return true
end

function ENT:EndMobilitySequence()
	self.mobilitySequenceUntil = nil
	self.playingLoco = nil

	self:SetPlaybackRate(1)
	self:SetLocoActivity(self.currentLocoActivity or "run")
end

function ENT:IsDodging()
	return !self.meleeOnly and (self.dodgeInvulnUntil or 0) > CurTime()
end

function ENT:CanHop(enemy)
	if (self.meleeOnly or !self.mobility or (self.hopChance or 0) <= 0) then return false end
	if ((self.nextHop or 0) > CurTime()) then return false end
	if (self.DoingMelee or !self.loco:IsOnGround()) then return false end

	return math.random() < self.hopChance
end

function ENT:DoHop(enemy)
	if (self.meleeOnly) then return false end

	local dir = self:MobilityDirection(enemy, "toward")
	if (!dir) then return false end
	self.nextHop = CurTime() + self.hopCooldown

	self:MobilityImpulse(dir, self.hopSpeed, self.hopRise, self.hopTime)
	self:MobilityWatchLanding(self.hopTime + 1.5)

	if (math.random() >= (self.doubleJumpChance or 0)) then return end

	self:TimerCreate("MobilityDoubleJump", self.doubleJumpDelay, 1, function(this)
		if (!IsValid(this) or !this.loco or this.loco:IsOnGround()) then return end

		this.loco:SetVelocity(dir * this.doubleJumpSpeed + Vector(0, 0, this.doubleJumpRise))
		this.noFallRecoverUntil = CurTime() + this.hopTime + 0.5

		this:MobilitySound(this.doubleJumpSound, 80, 1)

		if (this.doubleJumpSequence) then
			this:DoGesture(this.doubleJumpSequence, true, 1, 0, 0.5)
		end
	end)
end

function ENT:MobilityWatchLanding(timeout)
	local steps = math.max(2, math.ceil((timeout or 2) / self.mobilityStep))
	local started = CurTime()

	self:TimerCreate("MobilityLanding", self.mobilityStep, steps, function(this)
		if (!IsValid(this) or !this.loco) then return end
		if (CurTime() - started < 0.15) then return end
		if (!this.loco:IsOnGround()) then return end

		this:TimerRemove("MobilityLanding")
		this:MobilityLandDust()

		if (this.landSequence and this:LookupSequence(this.landSequence) > 0) then
			this:DoGesture(this.landSequence, true)
		end
	end)
end

function ENT:CanDodge()
	if (self.meleeOnly or !self.mobility or (self.dodgeChance or 0) <= 0) then return false end
	if (self.IsStunned and self:IsStunned()) then return false end
	if ((self.nextDodge or 0) > CurTime()) then return false end
	if (self.DoingMelee or !self.loco:IsOnGround()) then return false end

	return math.random() < self.dodgeChance
end

function ENT:DoDodge(threat)
	if (self.meleeOnly) then return false end

	local dir = self:MobilityDirection(threat, "side")
	if (!dir) then return false end

	self.nextDodge = CurTime() + self.dodgeCooldown
	self.nextMeleeDodge = CurTime() + self.meleeDodgeCooldown
	self.dodgeInvulnUntil = CurTime() + self.dodgeInvulnTime

	if (self.dodgeStatusImmune) then
		self.ixGuardImmuneUntil = math.max(self.ixGuardImmuneUntil or 0, self.dodgeInvulnUntil)
	end

	if (self.CancelMelee) then
		self:CancelMelee()
	end

	self:MobilitySequence(self:RollNameFor(dir), self.dodgeTime)
	self:MobilitySound(self.dodgeStartSounds, 75, 0.5)
	self:MobilityImpulse(dir, self.dodgeSpeed, 0, self.dodgeTime)

	self:TimerCreate("MobilityDodgeLand", self.dodgeTime, 1, function(this)
		if (!IsValid(this)) then return end

		this:MobilitySound(this.dodgeLandSounds, 75, 0.75)
	end)
end

function ENT:SlideSequenceFor(dir)
	local diff = math.NormalizeAngle(dir:Angle().y - self:GetAngles().y)

	if (diff > 25) then return self.slideSequenceLeft end
	if (diff < -25) then return self.slideSequenceRight end

	return self.slideSequence
end

function ENT:CanSlide(enemy)
	if (self.meleeOnly or !self.mobility or (self.slideChance or 0) <= 0) then return false end
	if ((self.nextSlide or 0) > CurTime()) then return false end
	if (self.DoingMelee or !self.loco:IsOnGround()) then return false end
	local observation = IsValid(enemy) and self:GetCombatObservation(enemy)
	if (!observation or self:GetPos():DistToSqr(observation.position) < self.slideMinRange * self.slideMinRange) then return false end

	return math.random() < self.slideChance
end

function ENT:DoSlide(enemy)
	if (self.meleeOnly) then return false end

	local dir = self:MobilityDirection(enemy, "toward")
	if (!dir) then return false end
	self.nextSlide = CurTime() + self.slideCooldown

	self:MobilitySound(self.slideSound, 80, 1)
	self:MobilitySound(self.slideSoundBody, 80, 1, CHAN_BODY)
	self:MobilitySound(self.slideSoundBoost, 80, 1, CHAN_AUTO)

	local speed = self.slideSpeed

	local observation = IsValid(enemy) and self:GetCombatObservation(enemy)
	if (observation) then
		speed = math.Clamp(self:GetPos():Distance(observation.position) / self.slideTime, self.slideSpeedMin, self.slideSpeed)
	end

	self:MobilitySequence(self:SlideSequenceFor(dir), self.slideTime, true)
	self:MobilityImpulse(dir, speed, 0, self.slideTime)

	if (self.slideEffectStart) then
		netstream.Start(self:GetPos(), self.slideEffectStart, self)
	end

	self:TimerCreate("MobilitySlideStop", self.slideTime, 1, function(this)
		if (!IsValid(this) or !this.slideEffectStop) then return end

		netstream.Start(nil, this.slideEffectStop, this)
	end)
end

function ENT:CanShuffle()
	if (self.meleeOnly or !self.mobility or (self.shuffleChance or 0) <= 0) then return false end
	if ((self.nextShuffle or 0) > CurTime()) then return false end
	if (self.DoingMelee or !self.loco:IsOnGround()) then return false end

	return math.random() < self.shuffleChance
end

function ENT:DoShuffle(threat)
	if (self.meleeOnly) then return false end

	local dir = self:MobilityDirection(threat, "away")
	if (!dir) then return false end

	self.nextShuffle = CurTime() + self.shuffleCooldown

	local sequence = self:ShuffleNameFor(dir)

	if (sequence and self:LookupSequence(sequence) > 0) then
		self:DoGesture(sequence, true)
	end

	self:MobilitySound(self.shuffleSounds, 100, 0.5)
	self:MobilityImpulse(dir, self.shuffleSpeed, 0, self.shuffleTime)
end

ENT.meleeDodgeChance = 0.5
ENT.meleeDodgeCooldown = 1

function ENT:ReactToMeleeWindup(attacker, windup)
	if (self.meleeOnly or !self.mobility or (self.meleeDodgeChance or 0) <= 0) then return false end
	if (self.IsStunned and self:IsStunned()) then return false end
	if (self:InMobilitySequence() or !self.loco:IsOnGround()) then return false end
	if ((self.nextMeleeDodge or 0) > CurTime()) then return false end
	if (math.random() >= self.meleeDodgeChance) then return false end

	self:DoDodge(attacker)

	return true
end

function ENT:MobilityReact(threat)
	if (self.meleeOnly or !self.mobility or self.DoingMelee or self:InMobilitySequence()) then return false end

	local enemy = self:GetEnemy()

	if (IsValid(enemy) and self:GetRangeTo(enemy) <= (self.meleeReach or 0)) then return false end

	if (self:CanDodge()) then
		self:DoDodge(threat)

		return true
	end

	if (self:CanShuffle()) then
		self:DoShuffle(threat)

		return true
	end

	return false
end
