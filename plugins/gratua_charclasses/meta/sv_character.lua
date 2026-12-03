local CHARACTER = ix.meta.character

function CHARACTER:SetAbilitySlot(slot, abilityID)
	if (!table.HasValue(ix.charclass.slots, slot)) then
		return false, "@invalidAbilitySlot"
	end

	local ability = ix.charclass.GetAbility(self:GetCharClass(), abilityID)

	if (!ability) then
		return false, "@invalidClassAbility"
	end

	if (slot == "ultimate" and !ability.bUltimate) then
		return false, "@abilityNotUltimate"
	end

	local slots = self:GetAbilitySlots() or {}

	for otherSlot, otherAbility in pairs(slots) do
		if (otherAbility == abilityID) then
			slots[otherSlot] = nil
		end
	end

	slots[slot] = abilityID

	self:SetAbilitySlots(slots)

	return true
end

function CHARACTER:ClearAbilitySlot(slot)
	if (!table.HasValue(ix.charclass.slots, slot)) then
		return false, "@invalidAbilitySlot"
	end

	local slots = self:GetAbilitySlots() or {}

	if (!slots[slot]) then
		return false, "@abilitySlotEmpty"
	end

	slots[slot] = nil

	self:SetAbilitySlots(slots)

	return true
end

function CHARACTER:GrantTrait(traitID, source, bForce)
	local trait = ix.trait.Get(traitID)

	if (!trait) then
		return false, "traitUnknown"
	end

	if (!bForce) then
		local ok, errKey, errArg = ix.trait.CanGrant(self, traitID)

		if (!ok) then
			return false, errKey, errArg
		end
	elseif (self:HasTrait(traitID)) then
		return false, "traitAlreadyOwned"
	end

	local stored = self:GetTraitData() or {}
	stored[traitID] = {src = source or "granted", at = os.time()}
	self:SetTraitData(stored)
	ix.charstat.Invalidate(self)

	trait:OnGained(self)

	local client = self:GetPlayer()

	if (IsValid(client) and ix.charstat.ApplyPassives) then
		ix.charstat.ApplyPassives(client)
	end

	return true
end

function CHARACTER:RemoveTrait(traitID)
	local stored = self:GetTraitData() or {}

	if (!stored[traitID]) then
		return false, "traitNotOwned"
	end

	stored[traitID] = nil
	self:SetTraitData(stored)
	ix.charstat.Invalidate(self)

	local trait = ix.trait.Get(traitID)

	if (trait) then
		trait:OnLost(self)
	end

	local client = self:GetPlayer()

	if (IsValid(client) and ix.charstat.ApplyPassives) then
		ix.charstat.ApplyPassives(client)
	end

	return true
end

function CHARACTER:SetSkillLevel(skillID, level)
	local skill = ix.skill and ix.skill.Get and ix.skill.Get(skillID)
	if (!skill) then
		return false, "@invalidSkill"
	end

	level = math.Clamp(math.floor(tonumber(level) or 0), 0, skill.maxLevel or 6)

	local levels = self:GetSkillLevels() or {}
	levels[skillID] = level
	self:SetSkillLevels(levels)

	return true
end

function CHARACTER:AddSkillLevel(skillID, delta)
	return self:SetSkillLevel(skillID, self:GetSkillLevel(skillID) + (tonumber(delta) or 0))
end
