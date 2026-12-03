local ENTITY = FindMetaTable("Entity")

function ENTITY:GetStatusEffect(effectID)
	local applied = self.ixAppliedStatusEffects

	return applied and applied[effectID] or nil
end

function ENTITY:HasStatusEffect(effectID)
	return self:GetStatusEffect(effectID) != nil
end

function ENTITY:ApplyStatusEffect(effectID, inflictor)
	if (!IsValid(self)) then
		return
	end

	local eff = ix.statusEffect.Get(effectID)
	if (!eff) then
		return
	end

	if (ix.trait and ix.trait.QueryAny and ix.trait.QueryAny(self, "IsImmuneToStatus", effectID, inflictor)) then
		return
	end

	if (hook.Run("CanApplyStatusEffect", self, effectID, inflictor) == false) then
		return
	end

	self.ixAppliedStatusEffects = self.ixAppliedStatusEffects or {}

	local hasAppliedBefore = self.ixAppliedStatusEffects[eff:GetUniqueID()]
	if (hasAppliedBefore) then
		hasAppliedBefore:AddStack()
		if (SERVER) then
			netstream.Start(nil, "ixStatusEffectSync", self, effectID, ix.statusEffect.scheduler.nextID, inflictor)
		end

		return
	end

	local appliedEffect = eff:NewApplied(self, inflictor)

	local id = ix.statusEffect:AddToScheduler(appliedEffect)
	appliedEffect:SetID(id)
	ix.statusEffect:SchedulerQueue(id)

	self.ixAppliedStatusEffects[appliedEffect:GetUniqueID()] = appliedEffect

	if (SERVER) then
		netstream.Start(nil, "ixStatusEffectSync", self, effectID, ix.statusEffect.scheduler.nextID, inflictor)
	end

	return appliedEffect
end
