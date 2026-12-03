local INPUT_INTERVAL = 0.05
local MINIMUM_GUARD_STAMINA = 0.001
local GUARDING_SLOT = 0
local PARRY_END_SLOT = 0
local GUARD_BREAK_SLOT = 1
local DEFAULT_HIT_START = 0.1
local DEFAULT_HIT_END = 0.9
local ENTITY = FindMetaTable("Entity")
local NativeGetDTBool = ENTITY.GetDTBool
local NativeGetDTFloat = ENTITY.GetDTFloat
local NativeCurTime = CurTime

local function QualifySaberGuard(weapon, epoch)
	return weapon:GetGuarding() and !weapon:IsGuardBroken()
		and (!epoch.source or epoch.source.weapon:IsSaberHitStateCurrent(epoch.source.state))
end

local function IsSaberGuardEpochCurrent(weapon, epoch)
	local now = NativeCurTime()
	if (!NativeGetDTBool(weapon, GUARDING_SLOT)
		or NativeGetDTFloat(weapon, PARRY_END_SLOT) != epoch.parryEnd
		or NativeGetDTFloat(weapon, GUARD_BREAK_SLOT) != epoch.guardBreakEnd
		or epoch.guardBreakEnd > now or epoch.parried != (epoch.parryEnd > now)) then return false end

	local source = epoch.source
	if (!source) then return true end

	return source.attacker.nbSaber == source.operation and source.attacker.nbAction == source.action
		and source.attacker.nbLabRunID == source.state.labRunID
		and source.attacker.nbLabGeneration == source.state.labGeneration
		and source.current(source.weapon, source.state)
end

function SWEP:CanSaberGuard()
	if (!self:CanSaberCombat() or self:IsGuardBroken()) then return false end

	local moveID = self:GetSaberMoveID()
	local move = self:GetSaberMove(moveID)

	return moveID == "LS_READY" or (move and move.Family == "return") or false
end

function SWEP:DropGuard()
	if (self:GetGuarding()) then
		self:SetGuarding(false)
	end

	if (self:GetParryEnd() != 0) then
		self:SetParryEnd(0)
	end

	if (self:GetSaberMoveID() == self.saberGuardMove and self:GetSaberEnd() == 0) then
		self:ResetSaberCombat()
	end
end

function SWEP:ThinkSaberGuard()
	local owner = self:GetOwner()

	if (!self:CanSaberCombat() or self:IsGuardBroken() or !owner:KeyDown(IN_ATTACK2)) then
		self.saberGuardInput = nil
		self:DropGuard()

		return false
	end

	local now = CurTime()

	if (!self.saberGuardInput) then
		self.saberGuardInput = true
		self.saberGuardPressedAt = now
	end

	if (self:GetGuarding()) then
		if (self:GetSaberEnd() > 0 and self:GetSaberEnd() <= now) then
			self:SetSaberCombatMove(self.saberGuardMove, true)
		end

		return true
	end

	if (!self:CanSaberGuard() or !self:HasSaberStamina(MINIMUM_GUARD_STAMINA)) then return false end
	if (!self:SetSaberCombatMove(self.saberGuardMove, true)) then return false end

	self:SetGuarding(true)
	self:SetNextSecondaryFire(now + INPUT_INTERVAL)

	local parryEnd = self.saberGuardPressedAt + self.saberParryWindow

	if (parryEnd > now and (self.saberNextParryAt or 0) <= now
		and self:HasSaberStamina(self.saberParryStamina)
		and ix.stamina.Consume(owner, self.saberParryStamina)) then
		self:SetParryEnd(parryEnd)
		self.saberNextParryAt = parryEnd + self.saberParryCooldown
	end

	return true
end

function SWEP:GetSaberDefenceMove(damageInfo, family)
	local owner = self:GetOwner()
	local offset = damageInfo:GetDamagePosition() - owner:WorldSpaceCenter()
	local side = owner:EyeAngles():Right():Dot(offset)
	local graph = self:GetSaberGraph()

	return graph:GetDefenceMove(graph:SelectDefenceDirection(side, offset.z), family)
end

function SWEP:ReactSaberAttack(family, expected)
	local epoch = self:CaptureSaberCombatMove()
	if (!epoch) then return false end

	local moveID = self:GetSaberGraph():GetReactionMove(epoch.moveID, family)
	if (!moveID) then return false end
	if (expected and (!self:IsSaberHitStateCurrent(expected) or epoch.hitSet != expected.hitSet
		or epoch.owner != expected.owner or epoch.model != expected.model
		or epoch.moveID != expected.moveID or epoch.start != expected.start
		or epoch.deadline != expected.deadline)) then return false end

	return self:SetSaberCombatMove(moveID, false, epoch)
end

function SWEP:ClashSaberAttacker(attacker, parried, weapon, state, operation)
	if (!IsValid(attacker) or !IsValid(weapon) or weapon:GetOwner() != attacker) then return false end

	local active = attacker.GetCurrentWeapon and attacker:GetCurrentWeapon()
		or attacker.GetActiveWeapon and attacker:GetActiveWeapon()
	if (active != weapon) then return false end

	if (weapon.gratuaSaber) then
		if (!state or state.owner != attacker or !weapon:IsSaberHitStateCurrent(state)
			or weapon.saberHitSet != state.hitSet or attacker.nbSaber != operation) then return false end

		local family = parried and "deflect" or "bounce"
		if (operation and attacker.ReactSaberAttack) then
			return attacker:ReactSaberAttack(family, state, operation)
		end

		return weapon:ReactSaberAttack(family, state)
	end

	if (parried and weapon.gratuaMelee) then
		weapon:CancelAttack()
		weapon:SetNextPrimaryFire(CurTime() + self.saberParryWindow)
		weapon:SetNextSecondaryFire(CurTime() + self.saberParryWindow)
	elseif (parried and attacker.CancelMelee) then
		attacker:CancelMelee()
	end

	return true
end

function SWEP:BreakSaberGuard(attacker, damageInfo, epoch)
	epoch = epoch or self:CaptureSaberCombatMove()
	if (!epoch) then return false end

	local owner = epoch.owner
	local moveID = self:GetSaberDefenceMove(damageInfo, "broken_parry")
	local stamina = ix.stamina.Get(owner)
	if (!self:SetSaberCombatMove(moveID, false, epoch)) then return false end

	self:DropGuard()
	ix.stamina.Consume(owner, stamina)
	owner.ixGuardImmuneUntil = nil
	damageInfo:SetDamage(damageInfo:GetDamage() * self.guardBreakDamageMul)

	local deadline = math.max(self:GetSaberEnd(), CurTime() + self.guardBreakTime)
	self:SetGuardBreakEnd(deadline)
	self:SetNextPrimaryFire(deadline)
	self:SetNextSecondaryFire(deadline)
	hook.Run("MeleeGuardBreak", owner, attacker)

	return false
end

function SWEP:ResolveSaberGuard(damageInfo)
	local epoch = self:CaptureSaberCombatMove()
	if (!epoch or !self:CanSaberCombat() or !self:GetGuarding() or self:IsGuardBroken()) then return end

	epoch.parryEnd = NativeGetDTFloat(self, PARRY_END_SLOT)
	epoch.guardBreakEnd = NativeGetDTFloat(self, GUARD_BREAK_SLOT)
	epoch.parried = epoch.parryEnd > NativeCurTime()
	epoch.qualify = QualifySaberGuard
	epoch.current = IsSaberGuardEpochCurrent
	if (damageInfo:GetDamage() <= 0 or damageInfo:IsFallDamage()) then return end
	if (!damageInfo:IsDamageType(DMG_SLASH) and !damageInfo:IsDamageType(DMG_CLUB)) then return end

	local owner = self:GetOwner()

	if (ix.statusEffect and ix.statusEffect.IsStatusDamage(owner)) then return end

	local attacker = damageInfo:GetAttacker()
	if (!IsValid(attacker) or attacker == owner or !self:GuardCovers(attacker)) then return end

	local sourceWeapon = damageInfo:GetInflictor()
	local sourceOperation = attacker.nbSaber
	local sourceState = IsValid(sourceWeapon) and sourceWeapon.gratuaSaber and sourceWeapon:GetSaberHitState()
	if (IsValid(sourceWeapon) and sourceWeapon.gratuaSaber) then
		if (!sourceState or sourceState.owner != attacker or !sourceWeapon.IsSaberClashEpochCurrent) then return false end

		local duration = sourceWeapon:GetSaberDuration(sourceState.moveID)
		if (!isnumber(duration) or !(duration > 0 and duration < math.huge)) then return false end

		sourceState.operation = sourceOperation
		sourceState.labRunID, sourceState.labGeneration = attacker.nbLabRunID, attacker.nbLabGeneration
		sourceState.activeFrom = sourceState.start + duration * (sourceWeapon.saberHitStart or DEFAULT_HIT_START)
		sourceState.activeUntil = math.min(sourceState.deadline,
			sourceState.start + duration * (sourceWeapon.saberHitEnd or DEFAULT_HIT_END))
		epoch.source = {
			attacker = attacker,
			weapon = sourceWeapon,
			operation = sourceOperation,
			action = attacker.nbAction,
			state = sourceState,
			current = sourceWeapon.IsSaberClashEpochCurrent
		}
	end

	local parried = epoch.parried
	local cost = damageInfo:GetDamage() * self.guardStaminaMul
	if (!parried and ix.config.Get("staminaEnabled", true) and ix.stamina.Get(owner) < cost) then
		return self:BreakSaberGuard(attacker, damageInfo, epoch)
	end

	local moveID = self:GetSaberDefenceMove(damageInfo, parried and "knockaway" or "parry")
	if (!self:SetSaberCombatMove(moveID, false, epoch)) then return false end

	local effectsEpoch = self:CaptureSaberCombatMove()
	if (!parried and !ix.stamina.Consume(owner, cost)) then return false end

	if (parried) then
		self:SetParryEnd(0)
		self.saberNextParryAt = CurTime() + self.saberParryCooldown
		ix.stamina.Restore(owner, self.saberParryRestore)
	end

	self:GrantStatusImmunity()
	self:ClashSaberAttacker(attacker, parried, sourceWeapon, sourceState, sourceOperation)
	owner.ixGuardResult = parried and "parry" or "block"

	local position = self:GuardClashPos(damageInfo)
	local normal = (owner:WorldSpaceCenter() - position):GetNormalized()

	if (effectsEpoch and self:IsSaberCombatMoveCurrent(effectsEpoch)) then
		self:DoHitFX(position, normal, nil, parried, owner)
	end

	if (parried) then
		hook.Run("MeleeParry", owner, attacker, self, true)
	else
		hook.Run("MeleeBlocked", owner, attacker, damageInfo:GetDamage(), true)
	end

	return true
end
