local GUARD_SLOT = GESTURE_SLOT_ATTACK_AND_RELOAD

SWEP.guardKey = KEY_X
SWEP.guardAnim = "r_block"
SWEP.guardIdleAnim = "posebreaker_idle"
SWEP.parryAnim = "melee_slice"
SWEP.guardFadeIn = 0.15
SWEP.guardFadeOut = 0.5
SWEP.guardFadeEase = "inOutQuad"
SWEP.guardWeight = 0.65

SWEP.parryWindow = 0.35
SWEP.parryStamina = 12
SWEP.parryRestore = 25
SWEP.parryCooldown = 0.5
SWEP.guardImmunity = 0.5

SWEP.guardArc = 0.3
SWEP.guardDrain = 5
SWEP.guardStaminaMul = 0.85
SWEP.guardMoveScale = 0.45
SWEP.guardBreakTime = 1.4
SWEP.guardBreakDamageMul = 0.5

SWEP.guardRaiseSounds = {
	"val/eldenring/malenia/armor_foley3.mp3",
	"val/eldenring/malenia/armor_foley7.mp3"
}
SWEP.guardHitSounds = {
	"val/eldenring/malenia/wpn_impact_heavy1.mp3",
	"val/eldenring/malenia/wpn_impact_heavy2.mp3"
}
SWEP.guardBreakSounds = {
	"physics/metal/metal_box_break1.wav",
	"physics/metal/metal_box_break2.wav"
}
SWEP.parrySound = "val/eldenring/malenia/parry or something.mp3"

function SWEP:SetupDataTables()
	self:NetworkVar("Bool", 0, "Guarding")
	self:NetworkVar("Float", 0, "ParryEnd")
	self:NetworkVar("Float", 1, "GuardBreakEnd")
end

function SWEP:IsParryOpen()
	return self:GetParryEnd() > CurTime()
end

function SWEP:IsGuardBroken()
	return self:GetGuardBreakEnd() > CurTime()
end

function SWEP:CanGuard()
	local owner = self:GetOwner()
	if (!IsValid(owner) or !owner:IsPlayer()) then return false end
	if (self:IsAttacking() or self:IsGuardBroken() or owner.ixStaggered) then return false end
	if (hook.Run("CanPlayerMelee", owner) == false) then return false end

	return true
end

function SWEP:GetStamina()
	local owner = self:GetOwner()

	return (IsValid(owner) and owner.GetLocalVar) and owner:GetLocalVar("stm", 0) or 0
end

function SWEP:PlayGuardAnim(anim, bAutoStop, fade)
	if (!SERVER or !anim or anim == "") then return 0 end

	local owner = self:GetOwner()
	if (!IsValid(owner) or !owner.PlayGestureAnimationEx) then return 0 end

	local seqID = owner:LookupSequence(anim)
	if (!seqID or seqID <= 0) then return 0 end

	owner:PlayGestureAnimationEx(anim, bAutoStop, GUARD_SLOT, fade and 0 or self.guardWeight)
	self.guardPosed = true

	if (fade) then
		owner:AddGestureWeightTween(self.guardWeight, GUARD_SLOT, fade, self.guardFadeEase)
	end

	return owner:SequenceDuration(seqID)
end

function SWEP:SettleGuardAnim(delay)
	if (!SERVER or !self.guardPosed) then return end

	self.guardPosed = nil

	local owner = self:GetOwner()
	if (!IsValid(owner) or !owner.AddGestureWeightTween) then return end

	local idle = self.guardIdleAnim

	owner:AddGestureWeightTween(0, GUARD_SLOT, self.guardFadeOut, self.guardFadeEase, function()
		if (!IsValid(owner) or !idle or idle == "") then return end

		owner:PlayGestureAnimationEx(idle, true, GUARD_SLOT, 1)
	end, delay)
end

function SWEP:OnGuardKey()
	if (!SERVER) then return end

	self.guardKeyDown = true

	if (self:IsParryOpen() or self:GetGuarding()) then return end
	if ((self.nextParryAt or 0) > CurTime() or !self:CanGuard()) then return end
	if (self:GetStamina() < self.parryStamina) then return end

	local owner = self:GetOwner()
	owner:ConsumeStamina(self.parryStamina)

	self:SetParryEnd(CurTime() + self.parryWindow)
	self.nextParryAt = CurTime() + self.parryWindow + self.parryCooldown

	self:PlayGuardAnim(self.guardAnim, false, self.guardFadeIn)
	self:PlayMoveSound(self.guardRaiseSounds)
end

function SWEP:ReleaseGuardKey()
	if (!SERVER) then return end

	self.guardKeyDown = nil
	self:LowerGuard()
end

function SWEP:RaiseGuard()
	if (!SERVER) then return end

	self:SetGuarding(true)
	self.guardDrainAt = CurTime()

	if (!self.guardPosed) then
		self:PlayGuardAnim(self.guardAnim, false, self.guardFadeIn)
	end
end

function SWEP:LowerGuard()
	if (!SERVER or !self:GetGuarding()) then return end

	self:SetGuarding(false)
	self.guardDrainAt = nil

	self:SettleGuardAnim()
end

function SWEP:DropGuard()
	if (!SERVER) then return end

	self:SetParryEnd(0)
	self:LowerGuard()
	self:SettleGuardAnim()
end

function SWEP:ThinkGuard()
	if (!SERVER) then return end

	local owner = self:GetOwner()
	if (!IsValid(owner)) then return end

	if (self:GetGuarding()) then
		if (!self.guardKeyDown or !self:CanGuard()) then
			return self:LowerGuard()
		end

		local now = CurTime()
		local cost = self.guardDrain * (now - (self.guardDrainAt or now))
		self.guardDrainAt = now

		if (self:GetStamina() <= cost) then
			return self:LowerGuard()
		end

		return owner:ConsumeStamina(cost)
	end

	if (self.guardKeyDown and !self:IsParryOpen() and (self.guardHoldUntil or 0) <= CurTime()
		and self:GetStamina() > 0 and self:CanGuard()) then
		return self:RaiseGuard()
	end

	if (!self:IsParryOpen()) then
		self:SettleGuardAnim()
	end
end

function SWEP:GrantStatusImmunity()
	local owner = self:GetOwner()

	owner.ixGuardImmuneUntil = CurTime() + self.guardImmunity
end

function SWEP:GuardCovers(attacker)
	local owner = self:GetOwner()
	if (!IsValid(owner) or !IsValid(attacker)) then return false end

	local to = attacker:WorldSpaceCenter() - owner:WorldSpaceCenter()
	to.z = 0
	to:Normalize()

	local forward = owner:EyeAngles():Forward()
	forward.z = 0
	forward:Normalize()

	return to:Dot(forward) >= self.guardArc
end

function SWEP:GuardClashPos(dmginfo)
	local pos = dmginfo:GetDamagePosition()
	if (isvector(pos) and pos != vector_origin) then return pos end

	local owner = self:GetOwner()

	return owner:EyePos() + owner:EyeAngles():Forward() * 24
end

local function CanStagger(target)
	return IsValid(target) and (target:IsPlayer() or target:IsNPC() or target:IsNextBot())
end

function SWEP:TryParry(attacker, dmginfo)
	local owner = self:GetOwner()
	local pos = self:GuardClashPos(dmginfo)

	self:SetParryEnd(0)
	self.nextParryAt = CurTime() + self.parryCooldown

	self:GrantStatusImmunity()
	owner:RestoreStamina(self.parryRestore)

	local answer = self:PlayGuardAnim(self.parryAnim, true)

	self.guardHoldUntil = CurTime() + answer
	self:SettleGuardAnim(answer)
	self:PlayMoveSound(self.parrySound)
	self:DoHitFX(pos, (owner:WorldSpaceCenter() - pos):GetNormalized(), nil, true)

	if (CanStagger(attacker)) then
		self:BreakPosture(attacker, owner)

		local weapon = attacker.GetActiveWeapon and attacker:GetActiveWeapon()
		if (IsValid(weapon) and weapon.gratuaMelee) then
			weapon:CancelAttack()
		end
	end

	hook.Run("MeleeParry", owner, attacker, self)
end

function SWEP:AbsorbBlock(attacker, dmginfo)
	local owner = self:GetOwner()
	local damage = dmginfo:GetDamage()
	local cost = damage * self.guardStaminaMul
	local stamina = self:GetStamina()
	local pos = self:GuardClashPos(dmginfo)

	self:PlayMoveSound(self.guardHitSounds)
	self:DoHitFX(pos, (owner:WorldSpaceCenter() - pos):GetNormalized(), nil, false)

	if (stamina < cost) then
		owner:ConsumeStamina(stamina)
		self:BreakGuard(attacker, dmginfo)

		return false
	end

	owner:ConsumeStamina(cost)
	self:GrantStatusImmunity()
	owner:ViewPunch(Angle(math.Rand(-2, -1), math.Rand(-1.5, 1.5), 0))

	hook.Run("MeleeBlocked", owner, attacker, damage)

	return true
end

function SWEP:BreakGuard(attacker, dmginfo)
	local owner = self:GetOwner()
	local breakEnd = CurTime() + self.guardBreakTime

	self:SetGuardBreakEnd(breakEnd)
	self:DropGuard()
	owner.ixGuardImmuneUntil = nil

	dmginfo:SetDamage(dmginfo:GetDamage() * self.guardBreakDamageMul)

	self:PlayMoveSound(self.guardBreakSounds)
	owner:ViewPunch(Angle(math.Rand(-12, -8), math.Rand(-8, 8), math.Rand(-4, 4)))
	util.ScreenShake(owner:GetPos(), 5, 5, 0.5, 280)

	self:SetNextPrimaryFire(breakEnd)
	self:SetNextSecondaryFire(breakEnd)
	self:BreakPosture(owner, attacker)

	hook.Run("MeleeGuardBreak", owner, attacker)
end

ix.melee = ix.melee or {}

function ix.melee.IsArmed(client)
	local weapon = IsValid(client) and client.GetActiveWeapon and client:GetActiveWeapon()

	return IsValid(weapon) and (weapon.gratuaMelee == true or weapon.Melee == true)
end

function ix.melee.GuardKey(client, button, bDown)
	local weapon = client:GetActiveWeapon()
	if (!IsValid(weapon) or !weapon.gratuaMelee or button != weapon.guardKey) then return end

	if (bDown) then
		weapon:OnGuardKey()
	else
		weapon:ReleaseGuardKey()
	end
end

function ix.melee.ResolveGuard(victim, dmginfo)
	if (!victim:IsPlayer() or dmginfo:IsFallDamage()) then return end
	if (ix.statusEffect and ix.statusEffect.IsStatusDamage and ix.statusEffect.IsStatusDamage(victim)) then return end

	local weapon = victim:GetActiveWeapon()
	if (!IsValid(weapon) or !weapon.gratuaMelee or !weapon.GuardCovers) then return end

	local attacker = dmginfo:GetAttacker()
	if (!IsValid(attacker) or attacker == victim or !weapon:GuardCovers(attacker)) then return end

	if (weapon:IsParryOpen()) then
		weapon:TryParry(attacker, dmginfo)
		victim.ixGuardResult = "parry"

		return true
	end

	if (weapon:GetGuarding()) then
		victim.ixGuardResult = "block"

		return weapon:AbsorbBlock(attacker, dmginfo)
	end
end

function ix.melee.IsGuardImmune(client)
	return (client.ixGuardImmuneUntil or 0) > CurTime()
end

function ix.melee.GuardMove(client, mv)
	local weapon = client:GetActiveWeapon()
	if (!IsValid(weapon) or !weapon.gratuaMelee or !weapon.GetGuarding) then return end
	if (!weapon:GetGuarding()) then return end

	local scale = weapon.guardMoveScale or 0.45

	mv:SetMaxClientSpeed(mv:GetMaxClientSpeed() * scale)
	mv:SetMaxSpeed(mv:GetMaxSpeed() * scale)
end
