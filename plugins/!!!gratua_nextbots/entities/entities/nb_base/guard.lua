ENT.guard = false
ENT.guardChance = 0
ENT.parryChance = 0.4
ENT.guardArc = 0.3

ENT.guardStaminaMax = 100
ENT.guardStaminaRegen = 14
ENT.guardStaminaRegenDelay = 0.8
ENT.guardStaminaMul = 0.85
ENT.guardDrain = 5
ENT.parryStamina = 12
ENT.parryRestore = 25

ENT.guardHoldTime = 1.1
ENT.guardStep = 0.1
ENT.parryWindow = 0.35
ENT.parryCooldown = 0.5
ENT.guardCooldown = 1.2
ENT.guardBreakTime = 1.4
ENT.guardBreakDamageMul = 0.5
ENT.guardImmunity = 0.5
ENT.guardMoveScale = 0.45

ENT.guardAnim = "r_block"
ENT.parryAnim = "melee_slice"

ENT.guardRaiseSounds = {
	"val/eldenring/malenia/armor_foley3.mp3",
	"val/eldenring/malenia/armor_foley7.mp3"
}

ENT.guardHitSounds = {
	"val/eldenring/malenia/wpn_impact_heavy1.mp3",
	"val/eldenring/malenia/wpn_impact_heavy2.mp3"
}

ENT.guardBreakSounds = {
	"physics/metal/metal_box_break1.wav",
	"physics/metal/metal_box_break2.wav"
}

ENT.parrySound = "val/eldenring/malenia/parry or something.mp3"

function ENT:GuardStamina()
	local now = CurTime()
	local from = math.max(self.guardStaminaRegenAt or 0, self.guardStaminaAt or 0)
	local value = self.guardStaminaCurrent or self.guardStaminaMax

	if (now > from) then
		value = math.min(self.guardStaminaMax, value + self.guardStaminaRegen * (now - from))
	end

	return value
end

function ENT:ConsumeGuardStamina(amount)
	self.guardStaminaCurrent = math.max(0, self:GuardStamina() - amount)
	self.guardStaminaAt = CurTime()
	self.guardStaminaRegenAt = CurTime() + self.guardStaminaRegenDelay
end

function ENT:RestoreGuardStamina(amount)
	self.guardStaminaCurrent = math.min(self.guardStaminaMax, self:GuardStamina() + amount)
	self.guardStaminaAt = CurTime()
	self.guardStaminaRegenAt = 0
end

function ENT:IsParryOpen()
	return (self.parryEndAt or 0) > CurTime()
end

function ENT:IsGuarding()
	return (self.guardUntil or 0) > CurTime()
end

function ENT:IsGuardBroken()
	return (self.guardBreakEnd or 0) > CurTime()
end

function ENT:CanGuard()
	if (!self.guard) then return false end
	if (self.DoingMelee or self:IsGuardBroken()) then return false end
	if (self.IsStunned and self:IsStunned()) then return false end
	if (self.InMobilitySequence and self:InMobilitySequence()) then return false end

	return true
end

function ENT:GuardCovers(attacker)
	if (!IsValid(attacker)) then return false end

	local to = attacker:WorldSpaceCenter() - self:WorldSpaceCenter()
	to.z = 0
	to:Normalize()

	local forward = self:GetForward()
	forward.z = 0
	forward:Normalize()

	return to:Dot(forward) >= self.guardArc
end

function ENT:GuardGesture(name, bAutoStop)
	local id = name and self:LookupSequence(name) or -1
	if (!id or id <= 0) then return false end

	self:RemoveAllGestures()

	local layer = self:AddGestureSequence(id, bAutoStop == true)
	if (!layer or layer < 0) then return false end

	self.randAnimLayerID = nil

	return true
end

function ENT:GuardSound(sound)
	if (istable(sound)) then
		if (#sound == 0) then return end

		sound = sound[math.random(#sound)]
	end

	if (!sound) then return end

	self:EmitSound(sound, 80, math.random(95, 105), 1)
end

function ENT:GuardClashPos(dmginfo)
	local pos = dmginfo:GetDamagePosition()
	if (isvector(pos) and pos != vector_origin) then return pos end

	return self:WorldSpaceCenter() + self:GetForward() * 24
end

function ENT:GuardFX(pos, bHeavy)
	if (!ix.nbMeleeFX) then return end

	ix.nbMeleeFX.Hit(self, pos, (self:WorldSpaceCenter() - pos):GetNormalized(), {}, bHeavy == true)
end

function ENT:GrantGuardImmunity()
	self.ixGuardImmuneUntil = CurTime() + self.guardImmunity
end

function ENT:OpenParry()
	if (self.UsesSaberMelee and self:UsesSaberMelee()) then return self:CommitSaberGuard(true) end

	if (self:GuardStamina() < self.parryStamina) then return false end

	self:ConsumeGuardStamina(self.parryStamina)

	self.parryEndAt = CurTime() + self.parryWindow
	self.gestureLockUntil = CurTime() + self.parryWindow

	self:GuardGesture(self.guardAnim, false)
	self:GuardSound(self.guardRaiseSounds)

	self:TimerCreate("GuardParryClose", self.parryWindow, 1, function(this)
		if (!IsValid(this) or this:IsGuarding()) then return end

		this:ClearGuardPose()
	end)

	return true
end

function ENT:RaiseGuard(duration)
	if (self.UsesSaberMelee and self:UsesSaberMelee()) then return self:CommitSaberGuard(false) end

	duration = duration or self.guardHoldTime

	self.guardUntil = CurTime() + duration
	self.gestureLockUntil = CurTime() + duration

	if (!self.guardSpeedRestore and self.loco) then
		self.guardSpeedRestore = self.loco:GetDesiredSpeed()
		self.loco:SetDesiredSpeed(self.guardSpeedRestore * self.guardMoveScale)
	end

	self:GuardGesture(self.guardAnim, false)
	self:GuardSound(self.guardRaiseSounds)

	local steps = math.max(2, math.ceil(duration / self.guardStep))

	self:TimerCreate("GuardDrain", self.guardStep, steps, function(this)
		if (!IsValid(this)) then return end

		if (!this:IsGuarding() or !this:CanGuard()) then
			return this:LowerGuard()
		end

		this:ConsumeGuardStamina(this.guardDrain * this.guardStep)

		if (this:GuardStamina() <= 0) then
			this:LowerGuard()
		end
	end)
end

function ENT:ClearGuardPose()
	if (self.nbSaberGuard or (self.UsesSaberMelee and self:UsesSaberMelee())) then
		self:CancelSaberGuard()

		return
	end

	self.gestureLockUntil = nil
	self:RemoveAllGestures()
	self.playingLoco = nil
	self:SetLocoActivity(self.currentLocoActivity or "idle")
end

function ENT:LowerGuard()
	self.guardUntil = nil
	self.parryEndAt = nil

	self:TimerRemove("GuardDrain")

	if (self.guardSpeedRestore and self.loco) then
		self.loco:SetDesiredSpeed(self.guardSpeedRestore)
		self.guardSpeedRestore = nil
	end

	self:ClearGuardPose()
end

function ENT:GuardStagger(victim)
	if (!IsValid(victim)) then return end

	local weapon = victim.GetActiveWeapon and victim:GetActiveWeapon()
	if (IsValid(weapon) and weapon.gratuaSaber and weapon.ReactSaberAttack) then
		weapon:ReactSaberAttack("deflect")

		return
	end

	if (IsValid(weapon) and weapon.BreakPosture) then
		weapon:BreakPosture(victim, self)

		return
	end

	if (victim.CancelMelee) then
		victim:CancelMelee()
	end

	if (victim.ApplyStatusEffect) then
		victim:ApplyStatusEffect("stun", self)
	end
end

function ENT:TryParry(attacker, dmginfo)
	local pos = self:GuardClashPos(dmginfo)
	self.ixGuardResult = "parry"

	self.parryEndAt = nil
	self.nextGuardAt = CurTime() + self.parryCooldown

	self:GrantGuardImmunity()
	self:RestoreGuardStamina(self.parryRestore)

	self:GuardGesture(self.parryAnim, true)
	self:GuardSound(self.parrySound)
	self:GuardFX(pos, true)

	self.gestureLockUntil = CurTime() + 0.4

	self:TimerCreate("GuardParryRecover", 0.4, 1, function(this)
		if (!IsValid(this) or this:IsGuarding()) then return end

		this:ClearGuardPose()
	end)

	self:GuardStagger(attacker)

	hook.Run("MeleeParry", self, attacker, nil)

	return true
end

function ENT:AbsorbBlock(attacker, dmginfo)
	local damage = dmginfo:GetDamage()
	local cost = damage * self.guardStaminaMul
	local stamina = self:GuardStamina()
	local pos = self:GuardClashPos(dmginfo)

	self:GuardSound(self.guardHitSounds)
	self:GuardFX(pos, false)

	if (stamina < cost) then
		self:ConsumeGuardStamina(stamina)
		self:BreakGuard(attacker, dmginfo)

		return false
	end

	self:ConsumeGuardStamina(cost)
	self:GrantGuardImmunity()
	self.ixGuardResult = "block"

	hook.Run("MeleeBlocked", self, attacker, damage)

	return true
end

function ENT:BreakGuard(attacker, dmginfo)
	self.guardBreakEnd = CurTime() + self.guardBreakTime

	self:LowerGuard()

	dmginfo:ScaleDamage(self.guardBreakDamageMul)

	self:GuardSound(self.guardBreakSounds)
	util.ScreenShake(self:GetPos(), 5, 5, 0.5, 280)

	self.meleeCooldownUntil = math.max(self.meleeCooldownUntil or 0, self.guardBreakEnd)

	if (self.CancelMelee) then
		self:CancelMelee()
	end

	if (self.ApplyStatusEffect) then
		self:ApplyStatusEffect("stun", IsValid(attacker) and attacker or nil)
	end

	hook.Run("MeleeGuardBreak", self, attacker)
end

function ENT:ResolveGuard(dmginfo)
	if (self.nbSaberGuard or (self.UsesSaberMelee and self:UsesSaberMelee())) then
		return self:ResolveSaberGuard(dmginfo)
	end

	if (!self.guard) then return false end
	if (!self:IsParryOpen() and !self:IsGuarding()) then return false end

	local attacker = dmginfo:GetAttacker()
	if (!IsValid(attacker) or attacker == self) then return false end
	if (!self:GuardCovers(attacker)) then return false end

	if (self:IsParryOpen()) then
		return self:TryParry(attacker, dmginfo)
	end

	return self:AbsorbBlock(attacker, dmginfo)
end

function ENT:ReactToMeleeGuard(attacker, windup, weapon)
	if (self.UsesSaberMelee and self:UsesSaberMelee()) then
		return self:ReactToSaberWindup(attacker, windup, weapon)
	end

	if (!self.guard or (self.guardChance or 0) <= 0) then return false end
	if ((self.nextGuardAt or 0) > CurTime()) then return false end
	if (!self:CanGuard() or self:IsGuarding() or self:IsParryOpen()) then return false end
	if (math.random() >= self.guardChance) then return false end

	self.nextGuardAt = CurTime() + self.guardCooldown

	if (math.random() >= (self.parryChance or 0)) then
		self:RaiseGuard(self.guardHoldTime)

		return true
	end

	local delay = math.max(0, (windup or 0) - self.parryWindow * 0.5)

	if (delay <= 0) then return self:OpenParry() end

	self:TimerCreate("GuardParryOpen", delay, 1, function(this)
		if (!IsValid(this) or !this:CanGuard()) then return end

		this:OpenParry()
	end)

	return true
end
