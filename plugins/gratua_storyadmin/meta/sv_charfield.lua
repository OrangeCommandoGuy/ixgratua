local FIELD = ix.meta.storyField or {}
FIELD.__index = FIELD
FIELD.key = ""
FIELD.kind = "string"

function FIELD:__tostring()
	return "storyField["..self.key.."]"
end

function FIELD:GetKey()
	return self.key
end

function FIELD:GetKind()
	return self.kind
end

function FIELD:Coerce(value)
	if (self.kind == "number") then
		local number = tonumber(value)

		if (!number) then
			return nil, "not a number"
		end

		return math.Clamp(math.floor(number), self.min or 0, self.max or 1000000000)
	end

	if (self.kind == "faction") then
		local faction = ix.faction.teams[tostring(value)] or ix.faction.indices[tonumber(value) or 0]

		if (!faction) then
			return nil, "unknown faction"
		end

		return faction.index
	end

	value = tostring(value or "")

	if (value == "") then
		return nil, "empty"
	end

	return string.sub(value, 1, self.max or 64)
end

function FIELD:ApplyLive(character, value)
	local setter = character[self.setter]

	if (!isfunction(setter)) then
		return false
	end

	setter(character, value)

	return true
end

function FIELD:ApplyStored(charID, value, callback)
	local query = mysql:Update("ix_characters")
	query:Update(self.column, value)
	query:Where("id", charID)
	query:Where("schema", Schema.folder)
	query:Callback(callback)
	query:Execute()

	return true
end

ix.meta.storyField = FIELD
