local COLORGRADE = ix.meta.colorgrade or {}
local lutStorage = COLORGRADE._lutStorage or setmetatable({}, {__mode = "k"})
local lutIdentities = COLORGRADE._lutIdentities or setmetatable({}, {__mode = "k"})
COLORGRADE._lutStorage = lutStorage
COLORGRADE._lutIdentities = lutIdentities
COLORGRADE.version = 1
COLORGRADE.enabled = false
COLORGRADE.name = ""

COLORGRADE.__index = function(document, key)
	if (key == "lut") then
		local lut = lutStorage[document]

		if (lut) then return ix.colorgrade.ValidateLUT(lut) end

		return nil
	end

	return COLORGRADE[key]
end

COLORGRADE.__newindex = function(document, key, value)
	if (key != "lut") then
		rawset(document, key, value)

		return
	end

	if (value == nil) then
		lutStorage[document] = nil

		return
	end

	local validated, reason = ix.colorgrade.ValidateLUT(value)

	if (!validated) then
		error(reason, 2)
	end

	lutStorage[document] = validated
end

function COLORGRADE:New(raw)
	local data, reason = ix.colorgrade.Validate(raw)

	if (!data) then return nil, reason end

	local lut = data.lut
	data.lut = nil
	lutStorage[data] = lut

	return setmetatable(data, COLORGRADE)
end

function COLORGRADE:Clone()
	local document, reason = COLORGRADE:New({
		version = self.version,
		enabled = self.enabled,
		name = self.name,
		params = self.params,
		curves = self.curves,
		mixer = self.mixer
	})

	if (!document) then return nil, reason end

	lutStorage[document] = lutStorage[self]

	return document
end

function COLORGRADE:Serialize()
	local document, reason = self:Clone()

	if (!document) then return nil, reason end

	return {
		version = document.version,
		enabled = document.enabled,
		name = document.name,
		params = document.params,
		curves = document.curves,
		mixer = document.mixer,
		lut = document.lut
	}
end

function COLORGRADE:Encode()
	local raw, reason = self:Serialize()

	if (!raw) then return nil, reason end

	local success, text = pcall(util.TableToJSON, raw)

	if (!success or !ix.colorgrade.IsBoundedJSON(text)) then return nil, "gradeDocumentTooLarge" end

	return text
end

function COLORGRADE:SetName(name)
	if (!ix.colorgrade.IsValidName(name)) then return false, "gradeInvalidName" end

	self.name = name

	return true
end

function COLORGRADE:SetParameter(key, value)
	local parameter = type(key) == "string" and ix.colorgrade.PARAMETER_BY_KEY[key]

	if (!parameter or !ix.colorgrade.IsFinite(value)) then return false, "gradeInvalidParameter" end

	self.params[key] = ix.colorgrade.Clamp(value, parameter.min, parameter.max)

	return true
end

function COLORGRADE:SetCurve(channel, points)
	if (channel != "master" and channel != "red" and channel != "green" and channel != "blue") then
		return false, "gradeInvalidCurve"
	end

	local validated, reason = ix.colorgrade.ValidateCurve(points)

	if (!validated) then return false, reason end

	self.curves[channel] = validated

	return true
end

function COLORGRADE:SetMixer(index, values)
	if (!ix.colorgrade.IsFinite(index) or index % 1 != 0 or index < 1 or index > #ix.colorgrade.MIXER_BANDS) then
		return false, "gradeInvalidMixer"
	end

	local validated, reason = ix.colorgrade.ValidateMixer(values, self.mixer[index])

	if (!validated) then return false, reason end

	self.mixer[index] = validated

	return true
end

function COLORGRADE:HasColorChangesFrom(previous)
	if (getmetatable(previous) != COLORGRADE or !self:HasSameLUT(previous)) then return true end

	for key, value in pairs(self.params) do
		if (key != "strength" and !ix.colorgrade.SPATIAL_PARAMETERS[key]
			and value != previous.params[key]) then return true end
	end

	for _, channel in ipairs(ix.colorgrade.CURVE_CHANNELS) do
		local current, prior = self.curves[channel], previous.curves[channel]
		if (current == prior) then continue end
		if (#current != #prior) then return true end

		for index = 1, #current do
			if (current[index][1] != prior[index][1] or current[index][2] != prior[index][2]) then return true end
		end
	end

	for index = 1, #self.mixer do
		local current, prior = self.mixer[index], previous.mixer[index]

		if (current.hue != prior.hue or current.saturation != prior.saturation
			or current.luminance != prior.luminance) then return true end
	end

	return false
end

function COLORGRADE:HasSameLUT(other)
	if (getmetatable(other) != COLORGRADE) then return false end

	return rawequal(lutStorage[self], lutStorage[other])
end

function COLORGRADE:HasLUT()
	return lutStorage[self] != nil
end

function COLORGRADE:GetLUTInfo()
	local lut = lutStorage[self]

	if (!lut) then return nil end

	return {
		title = lut.title,
		size = lut.size,
		domainMin = {lut.domainMin[1], lut.domainMin[2], lut.domainMin[3]},
		domainMax = {lut.domainMax[1], lut.domainMax[2], lut.domainMax[3]}
	}
end

function COLORGRADE:GetLUTSample(index)
	local lut = lutStorage[self]

	if (!lut or !ix.colorgrade.IsInteger(index, 1, lut.size * lut.size * lut.size)) then return nil end

	local offset = (index - 1) * 3

	return lut.values[offset + 1], lut.values[offset + 2], lut.values[offset + 3]
end

function COLORGRADE:GetLUTIdentity()
	local lut = lutStorage[self]

	if (!lut) then return nil end

	local identity = lutIdentities[lut]

	if (!identity) then
		identity = {}
		lutIdentities[lut] = identity
	end

	return identity
end

function COLORGRADE:GetLUTSnapshot()
	local lut = lutStorage[self]

	if (!lut) then return nil end

	return ix.colorgrade.ValidateLUT(lut)
end

function COLORGRADE:SetLUT(text)
	local lut, reason = ix.colorgrade.ParseCube(text)

	if (!lut) then return false, reason end

	lutStorage[self] = lut

	return true
end

function COLORGRADE:ClearLUT()
	lutStorage[self] = nil

	return true
end

function COLORGRADE:Evaluate(red, green, blue)
	return ix.colorgrade.Transform(red, green, blue, self.params, self.curves, self.mixer, lutStorage[self])
end

function COLORGRADE:ExportCube(size)
	if (size == nil) then
		size = ix.colorgrade.DEFAULT_CUBE_SIZE
	end

	if (!ix.colorgrade.IsFinite(size) or size % 1 != 0 or size < 2 or size > ix.colorgrade.MAX_LUT_SIZE) then
		return nil, "gradeInvalidCubeSize"
	end

	local title = self.name:gsub('"', "'")

	if (title == "") then
		title = "Gratua display grade"
	end

	local lines = {
		'TITLE "'..title..'"',
		"LUT_3D_SIZE "..size,
		"DOMAIN_MIN 0 0 0",
		"DOMAIN_MAX 1 1 1"
	}
	local count = #lines
	local denominator = size - 1

	for blue = 0, denominator do
		for green = 0, denominator do
			for red = 0, denominator do
				local r, g, b = self:Evaluate(red / denominator, green / denominator, blue / denominator)
				count = count + 1
				lines[count] = string.format("%.9f %.9f %.9f", r, g, b)
			end
		end
	end

	return table.concat(lines, "\n").."\n"
end

ix.meta.colorgrade = COLORGRADE
