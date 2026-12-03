local TRAIT = ix.meta.trait or {}
TRAIT.__index = TRAIT
TRAIT.uniqueID = ""
TRAIT.category = ""
TRAIT.name = ""
TRAIT.description = ""
TRAIT.icon = ""
TRAIT.cost = 1
TRAIT.bCreation = false
TRAIT.requirements = {}
TRAIT.excludes = {}
TRAIT.modifiers = {}

TRAIT.movement = {}

function TRAIT:__tostring()
	return "trait["..self.uniqueID.."]"
end

function TRAIT:__eq(other)
	return self:GetID() == other:GetID()
end

function TRAIT:GetID()
	return self.uniqueID
end

function TRAIT:GetCategory()
	return self.category
end

function TRAIT:GetCost()
	return self.cost
end

function TRAIT:GetName(client)
	if (self.nameKey) then
		return SERVER and L(self.nameKey, client) or L(self.nameKey)
	end

	return self.name
end

function TRAIT:GetDescription(client)
	if (self.descriptionKey) then
		return SERVER and L(self.descriptionKey, client) or L(self.descriptionKey)
	end

	return self.description
end

function TRAIT:OnGained(character)
end

function TRAIT:OnLost(character)
end

ix.meta.trait = TRAIT
