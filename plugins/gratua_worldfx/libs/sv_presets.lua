local PLUGIN = PLUGIN

ix.ambient = ix.ambient or {}
ix.ambient.dbIDs = ix.ambient.dbIDs or {}

local pairs = pairs
local ipairs = ipairs
local istable = istable
local isstring = isstring

ix.ambient.TABLE = "ix_ambient_presets"
ix.ambient.LEGACY_KEY = "ixAmbientPresets"

local function Register(id, data)
	if (!istable(data)) then return nil end

	data.bStored = true

	return ix.ambient.RegisterPreset(id, data)
end

function ix.ambient.WritePreset(id, data)
	local json = util.TableToJSON(data)

	if (ix.ambient.dbIDs[id]) then
		local query = mysql:Update(ix.ambient.TABLE)
		query:Update("kind", data.kind or "sound")
		query:Update("title", data.title or id)
		query:Update("data", json)
		query:Where("id", id)
		query:Execute()

		return
	end

	ix.ambient.dbIDs[id] = true

	local query = mysql:Insert(ix.ambient.TABLE)
	query:Insert("id", id)
	query:Insert("kind", data.kind or "sound")
	query:Insert("title", data.title or id)
	query:Insert("created", os.time())
	query:Insert("data", json)
	query:Execute()
end

function ix.ambient.DeletePresetRow(id)
	if (!ix.ambient.dbIDs[id]) then return end

	ix.ambient.dbIDs[id] = nil

	local query = mysql:Delete(ix.ambient.TABLE)
	query:Where("id", id)
	query:Execute()
end

function ix.ambient.MigrateLegacy()
	local stored = ix.data.Get(ix.ambient.LEGACY_KEY, nil, true, true)
	if (!istable(stored)) then return 0 end

	local count = 0

	for id, data in pairs(stored) do
		if (isstring(id) and istable(data) and !ix.ambient.dbIDs[id]) then
			local preset = Register(id, data)
			if (preset) then
				ix.ambient.WritePreset(preset.id, preset)
				count = count + 1
			end
		end
	end

	ix.data.Set(ix.ambient.LEGACY_KEY, nil, true, true)

	return count
end

function ix.ambient.LoadPresets()
	local query = mysql:Select(ix.ambient.TABLE)
	query:Callback(function(result)
		ix.ambient.dbIDs = {}

		if (istable(result)) then
			for _, row in ipairs(result) do
				local data = row.data and util.JSONToTable(row.data)
				if (isstring(row.id) and istable(data)) then
					data.kind = data.kind or row.kind

					ix.ambient.dbIDs[row.id] = true
					Register(row.id, data)
				end
			end
		end

		ix.ambient.MigrateLegacy()
		hook.Run("ixAmbientPresetsLoaded")
	end)
	query:Execute()
end

function PLUGIN:DatabaseConnected()
	local query = mysql:Create(ix.ambient.TABLE)
	query:Create("id", "VARCHAR(255) NOT NULL")
	query:Create("kind", "VARCHAR(16)")
	query:Create("title", "VARCHAR(255)")
	query:Create("created", "INT(11)")
	query:Create("data", "LONGTEXT")
	query:PrimaryKey("id")
	query:Callback(function()
		ix.ambient.LoadPresets()
	end)
	query:Execute()
end

function ix.ambient.StorePreset(id, kind, cfg)
	id = ix.ambient.SanitiseName(id)
	if (id == "") then return nil end

	kind = kind == "particle" and "particle" or "sound"

	local data = ix.ambient.Sanitise(kind, cfg)

	data.kind = kind
	data.bStored = true
	data.preset = nil

	local preset = ix.ambient.RegisterPreset(id, data)
	if (!preset) then return nil end

	ix.ambient.WritePreset(preset.id, preset)

	return preset
end

function ix.ambient.DeletePreset(id)
	id = ix.ambient.SanitiseName(id)

	local preset = ix.ambient.presets[id]
	if (!preset or !preset.bStored) then return false end

	ix.ambient.presets[id] = nil
	ix.ambient.DeletePresetRow(id)

	return true
end
