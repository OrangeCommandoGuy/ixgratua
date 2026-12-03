local CHARCLASS = ix.meta.charClass or {}
CHARCLASS.__index = CHARCLASS
CHARCLASS.uniqueID = ""
CHARCLASS.name = ""
CHARCLASS.description = ""
CHARCLASS.icon = ""
CHARCLASS.firstAbility = false
CHARCLASS.secondAbility = false
CHARCLASS.ultimateAbility = false
CHARCLASS.modifiers = {}
CHARCLASS.innateTraits = {}

CHARCLASS.movement = {}

function CHARCLASS:__tostring()
	return "class["..self.uniqueID.."]"
end

function CHARCLASS:__eq(other)
	return self:GetID() == other:GetID()
end

function CHARCLASS:GetID()
	return self.uniqueID
end

function CHARCLASS:GetName(client)
	if (self.nameKey) then
		return SERVER and L(self.nameKey, client) or L(self.nameKey)
	end

	return self.name
end

function CHARCLASS:GetDescription(client)
	if (self.descriptionKey) then
		return SERVER and L(self.descriptionKey, client) or L(self.descriptionKey)
	end

	return self.description
end

function CHARCLASS:GetAbilities()
	return ix.charclass.GetAbilityTable(self.uniqueID)
end

ix.meta.charClass = CHARCLASS
