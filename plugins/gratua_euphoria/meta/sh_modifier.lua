local MODIFIER = ix.meta.euphoriaModifier or {}
MODIFIER.__index = MODIFIER
MODIFIER.id = ""
MODIFIER.priority = 0
MODIFIER.phase = "offset"
MODIFIER.maxLOD = 0
MODIFIER.ShouldRun = false
MODIFIER.Setup = false
MODIFIER.Think = false
MODIFIER.Apply = false

function MODIFIER:__tostring()
	return "EUPHORIA_MODIFIER["..self.id.."]"
end

function MODIFIER:__eq(other)
	return self:GetID() == other:GetID()
end

function MODIFIER:GetID()
	return self.id
end

ix.meta.euphoriaModifier = MODIFIER
