local SKILL = ix.meta.skill or {}
SKILL.__index = SKILL
SKILL.uniqueID = ""
SKILL.attribute = ""
SKILL.name = ""
SKILL.aur = ""
SKILL.description = ""
SKILL.startingLevel = 0
SKILL.maxLevel = 20
SKILL.icon = ""

function SKILL:__tostring()
	return "skill["..self.uniqueID.."]"
end

function SKILL:__eq(other)
	return self:GetID() == other:GetID()
end

function SKILL:GetID()
	return self.uniqueID
end

function SKILL:GetAttribute()
	return self.attribute
end

function SKILL:GetName(client)
	if (self.nameKey) then
		return SERVER and L(self.nameKey, client) or L(self.nameKey)
	end

	return self.name
end

function SKILL:GetDescription(client)
	if (self.descriptionKey) then
		return SERVER and L(self.descriptionKey, client) or L(self.descriptionKey)
	end

	return self.description
end

function SKILL:GetColor()
	local attr = ix.skill and ix.skill.ATTRIBUTES and ix.skill.ATTRIBUTES[self.attribute]
	return attr and attr.color or "red"
end

ix.meta.skill = SKILL
