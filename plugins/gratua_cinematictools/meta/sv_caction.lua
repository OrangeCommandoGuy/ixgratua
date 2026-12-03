local CACTION = ix.meta.cinematicAction or {}
CACTION.uniqueID = ""
CACTION.__index = CACTION

function CACTION:__tostring()
	return "cinematicAction["..self.uniqueID.."]"
end

function CACTION:__eq(other)
	return self:GetID() == other:GetID()
end

function CACTION:GetID()
	return self.uniqueID
end

ix.meta.cinematicAction = CACTION
