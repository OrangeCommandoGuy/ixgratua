local PLAYER = FindMetaTable("Player")

function PLAYER:GetCharStat(key, fallback)
	return ix.charstat.PlayerStat(self, key, fallback)
end

function PLAYER:GetSkillOdds(modifier)
	return ix.skill.Odds(self, modifier)
end

function PLAYER:GetSkillDifficulty()
	return ix.skill.Difficulty(self)
end

function PLAYER:PerformAbility(abilityID)
	local character = self:GetCharacter()
	if (!character) then return false end

	if (self:InVehicle() or self:GetMoveType() == MOVETYPE_NOCLIP) then
		return false
	end

	if (SERVER) then
		self.ixAbilityRequests = self.ixAbilityRequests or {}

		if ((self.ixAbilityRequests[abilityID] or 0) > CurTime()) then
			return false
		end

		self.ixAbilityRequests[abilityID] = CurTime() + 0.1
	end

	local bSlotted = false

	for _, slotted in pairs(character:GetAbilitySlots() or {}) do
		if (slotted == abilityID) then
			bSlotted = true
			break
		end
	end

	if (!bSlotted) then return false end

	local ability = ix.charclass.GetAbility(character:GetCharClass(), abilityID)
	if (!ability) then return false end

	return ability:Init(character, self)
end
