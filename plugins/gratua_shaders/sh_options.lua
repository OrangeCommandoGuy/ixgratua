local PLUGIN = PLUGIN

PLUGIN.optionDefs = PLUGIN.optionDefs or {}

function PLUGIN:RegisterOption(key, data)
	assert(isstring(key), "option key must be a string")
	assert(istable(data), "option data must be a table")

	data.type = data.type or "float"

	if (data.synced == nil) then
		data.synced = true
	end

	if (data.client == nil) then
		data.client = true
	end

	self.optionDefs[key] = data

	return data
end

function PLUGIN:RegisterOptions(tbl)
	for key, data in pairs(tbl) do
		self:RegisterOption(key, data)
	end
end

function PLUGIN:GetOptionDefinition(key)
	return self.optionDefs[key]
end

function PLUGIN:GetOptionDefinitions()
	return self.optionDefs
end

function PLUGIN:GetOptionDefault(key, fallback)
	local def = self.optionDefs[key]

	if (!def or def.default == nil) then
		return fallback
	end

	return def.default
end

function PLUGIN:ResolveEffective(universal, mapOverrides)
	local out = {}

	for key, def in pairs(self.optionDefs) do
		local value = mapOverrides and mapOverrides[key]

		if (value == nil and universal) then
			value = universal[key]
		end

		if (value == nil) then
			value = def.default
		end

		out[key] = value
	end

	return out
end

function PLUGIN:CoerceOptionValue(key, value)
	local def = self.optionDefs[key]

	if (!def) then
		return value
	end

	local t = def.type

	if (t == "bool") then
		if (isstring(value)) then
			value = (value == "1" or value == "true")
		elseif (isnumber(value)) then
			value = (value != 0)
		end

		return value and true or false
	elseif (t == "int" or t == "float" or t == "number") then
		value = tonumber(value)

		if (value == nil) then
			value = def.default or 0
		end

		if (t == "int") then
			value = math.Round(value)
		end

		if (def.min) then
			value = math.max(value, def.min)
		end

		if (def.max) then
			value = math.min(value, def.max)
		end

		return value
	elseif (t == "string") then
		return tostring(value)
	end

	return value
end
