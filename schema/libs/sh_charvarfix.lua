ix.char.RegisterVar("armorModel", {
	field = "armor_model",
	fieldType = ix.type.string,
	default = "",
	isLocal = true,
	bNoDisplay = true
})

local function GenderKey(gender)
	return (gender == "female") and "female" or "male"
end

local function ArmorModels(faction, gender)
	local armor = faction.armorModel

	return armor and armor[GenderKey(gender)]
end

local function GenderModels(faction, gender, client)
	local armor = ArmorModels(faction, gender)

	if (armor) then
		return armor
	end

	if (gender == "male" and faction.GetModelsMale and faction:GetModelsMale(client)) then
		return faction:GetModelsMale(client)
	end

	if (gender == "female" and faction.GetModelsFemale and faction:GetModelsFemale(client)) then
		return faction:GetModelsFemale(client)
	end

	return faction:GetModels(client) or {}
end

local vars = ix.char.vars
local modelVar = vars and vars.model
local dataVar = vars and vars.data

if (!modelVar or !dataVar) then
	ErrorNoHalt("[gratua] core char vars missing - creation fixes not applied\n")
	return
end

modelVar.OnValidate = function(self, value, payload, client)
	local faction = ix.faction.indices[payload.faction]
	if (!faction) then
		return false, "needModel"
	end

	local models = GenderModels(faction, payload.gender, client)
	if (!payload.model or !models[payload.model]) then
		return false, "needModel"
	end
end

modelVar.OnAdjust = function(self, client, data, value, newData)
	newData.data = newData.data or {}

	for key, entry in pairs(istable(data.data) and data.data or {}) do
		newData.data[key] = entry
	end

	local faction = ix.faction.indices[data.faction]
	if (!faction) then return end

	local model = GenderModels(faction, data.gender, client)[value]
	local base = ArmorModels(faction, data.gender) and faction.baseModels
	if (base) then
		newData.armorModel = isstring(model) and model or (istable(model) and model[1]) or ""
		newData.model = base[GenderKey(data.gender)] or newData.model

		return
	end

	if (isstring(model)) then
		newData.model = model
	elseif (istable(model)) then
		newData.model = model[1]

		local bodygroups = {}

		for i = 1, #(model[3] or {}) do
			bodygroups[i - 1] = tonumber(model[3][i]) or 0
		end

		newData.data.skin = model[2] or 0
		newData.data.groups = bodygroups
	end
end

hook.Add("AdjustCreationPayload", "ixGratuaArmorBaseModel", function(client, payload, newPayload)
	local faction = ix.faction.indices[payload.faction]
	if (!faction) then return end

	local base = ArmorModels(faction, payload.gender) and faction.baseModels
	if (!base) then return end

	newPayload.data = newPayload.data or {}

	if (istable(base.bodygroups)) then
		newPayload.data.groups = table.Copy(base.bodygroups)
	end

	if (base.skin) then
		newPayload.data.skin = base.skin
	end
end)

hook.Add("InitializedPlugins", "ixGratuaPrecacheArmorModels", function()
	for _, faction in ipairs(ix.faction.indices or {}) do
		for _, list in pairs(faction.armorModel or {}) do
			for _, model in ipairs(list) do
				util.PrecacheModel(model)
			end
		end

		local base = faction.baseModels
		if (base) then
			if (base.male) then
				util.PrecacheModel(base.male)
			end

			if (base.female) then
				util.PrecacheModel(base.female)
			end
		end
	end
end)

local genderVar = vars.gender

if (genderVar) then
	genderVar.OnValidate = function(self, value, payload, client)
		if (payload.gender == "male" or payload.gender == "female") then
			return
		end

		local faction = ix.faction.indices[payload.faction]
		if (faction and faction.GetNoGender and faction:GetNoGender(client)) then
			return
		end

		return false, "gcNeedGender"
	end
end

local function SanitizeTableVars(character)
	if (!character or !character.vars) then return end

	for key, info in pairs(ix.char.vars) do
		if (type(info.default) == "table" and character.vars[key] != nil and !istable(character.vars[key])) then
			character.vars[key] = table.Copy(info.default)
		end
	end
end

if (SERVER) then
	hook.Add("CharacterLoaded", "ixGratuaVarSanitize", SanitizeTableVars)

	local charMeta = ix.meta.character

	if (charMeta and charMeta.Save and !charMeta.ixGratuaSaveSanitized) then
		charMeta.ixGratuaSaveSanitized = true

		local oldSave = charMeta.Save

		function charMeta:Save(...)
			SanitizeTableVars(self)

			return oldSave(self, ...)
		end
	end
end

dataVar.OnValidate = function(self, value, payload, client)
	if (value == nil) then return end

	if (!istable(value)) then
		return false, "unknownError"
	end

	local clean = {}

	for key, entry in pairs(value) do
		if (isstring(key) and (isstring(entry) or isnumber(entry) or isbool(entry))) then
			clean[key] = entry
		end
	end

	return clean
end
