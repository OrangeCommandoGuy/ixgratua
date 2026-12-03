local CHARACTER = ix.meta.character

function CHARACTER:GetClassTable()
	return ix.charclass.list[self:GetCharClass()]
end

function CHARACTER:GetTraits()
	local traits = {}
	local class = self:GetClassTable()

	if (class) then
		for _, traitID in ipairs(class.innateTraits or {}) do
			traits[traitID] = {src = "class"}
		end
	end

	for traitID, info in pairs(self:GetTraitData() or {}) do
		traits[traitID] = info
	end

	return traits
end

function CHARACTER:HasTrait(traitID)
	return self:GetTraits()[traitID] != nil
end

function CHARACTER:GetMovements()
	local granted = {}
	local class = self:GetClassTable()

	if (class) then
		for _, id in ipairs(class.movement or {}) do
			granted[id] = "class"
		end
	end

	if (ix.trait) then
		for traitID in pairs(self:GetTraits()) do
			local trait = ix.trait.Get(traitID)

			if (trait) then
				for _, id in ipairs(trait.movement or {}) do
					granted[id] = "trait:"..traitID
				end
			end
		end
	end

	return granted
end

function CHARACTER:CanUseMovement(id)
	if (ix.movement and ix.movement.MeetsRequirement
		and !ix.movement.MeetsRequirement(self.GetPlayer and self:GetPlayer(), id)) then
		return false
	end

	if (ix.movement and ix.movement.BASELINE and ix.movement.BASELINE[id]) then
		return true
	end

	return self:GetMovements()[id] != nil
end

function CHARACTER:GetTraitSkillBonus(skillID)
	local bonus = 0
	local class = ix.charclass and self:GetClassTable() or nil

	if (class and class.modifiers and class.modifiers.skills) then
		bonus = bonus + (class.modifiers.skills[skillID] or 0)
	end

	if (ix.trait) then
		for traitID in pairs(self:GetTraits()) do
			local trait = ix.trait.Get(traitID)

			if (trait and trait.modifiers.skills) then
				bonus = bonus + (trait.modifiers.skills[skillID] or 0)
			end
		end
	end

	return bonus
end

function CHARACTER:GetStat(key)
	return (ix.charstat.Resolve(self, key))
end

function CHARACTER:GetStatBreakdown(key)
	local _, breakdown = ix.charstat.Resolve(self, key)
	return breakdown
end

function CHARACTER:GetSkillLevel(skillID)
	local levels = self:GetSkillLevels() or {}
	if (levels[skillID] != nil) then
		return levels[skillID]
	end

	local skill = ix.skill and ix.skill.Get and ix.skill.Get(skillID)
	return skill and skill.startingLevel or 0
end

function CHARACTER:GetSkillModifier(skillID)
	return self:GetSkillLevel(skillID) + self:GetTraitSkillBonus(skillID)
end

function CHARACTER:GetLeadAttribute()
	if (!ix.skill or !ix.skill.ATTR_ORDER) then return "fis" end

	local best, bestSum
	for _, attr in ipairs(ix.skill.ATTR_ORDER) do
		local sum = 0
		for skillID in pairs(ix.skill.GetByAttribute(attr)) do
			sum = sum + self:GetSkillLevel(skillID)
		end

		if (!bestSum or sum > bestSum) then
			best, bestSum = attr, sum
		end
	end

	return best or "fis"
end
