local PLUGIN = PLUGIN

ix.actor = ix.actor or {}
ix.actor.dbIDs = ix.actor.dbIDs or {}

local pairs = pairs
local ipairs = ipairs
local istable = istable
local isstring = isstring

ix.actor.TABLE = "ix_actor_presets"
ix.actor.LEGACY_KEY = "ixActorPresets"

local function Register(id, data)
	if (!istable(data)) then return nil end

	if (data.items != nil) then
		data.items = ix.actor.SanitiseItems(data.items)
	end

	data.bStored = true

	return ix.actor.RegisterPreset(id, data)
end

function ix.actor.WritePreset(id, data)
	local json = util.TableToJSON(data)

	if (ix.actor.dbIDs[id]) then
		local query = mysql:Update(ix.actor.TABLE)
		query:Update("title", data.title or id)
		query:Update("data", json)
		query:Where("id", id)
		query:Execute()

		return
	end

	ix.actor.dbIDs[id] = true

	local query = mysql:Insert(ix.actor.TABLE)
	query:Insert("id", id)
	query:Insert("title", data.title or id)
	query:Insert("created", os.time())
	query:Insert("data", json)
	query:Execute()
end

function ix.actor.DeletePresetRow(id)
	if (!ix.actor.dbIDs[id]) then return end

	ix.actor.dbIDs[id] = nil

	local query = mysql:Delete(ix.actor.TABLE)
	query:Where("id", id)
	query:Execute()
end

function ix.actor.MigrateLegacy()
	local stored = ix.data.Get(ix.actor.LEGACY_KEY, nil, true, true)
	if (!istable(stored)) then return 0 end

	local count = 0

	for id, data in pairs(stored) do
		if (isstring(id) and istable(data) and !ix.actor.dbIDs[id]) then
			local preset = Register(id, data)
			if (preset) then
				ix.actor.WritePreset(preset.id, preset)
				count = count + 1
			end
		end
	end

	ix.data.Set(ix.actor.LEGACY_KEY, nil, true, true)

	return count
end

function ix.actor.LoadPresets()
	local query = mysql:Select(ix.actor.TABLE)
	query:Callback(function(result)
		ix.actor.dbIDs = {}

		if (istable(result)) then
			for _, row in ipairs(result) do
				local data = row.data and util.JSONToTable(row.data)
				if (isstring(row.id) and istable(data)) then
					ix.actor.dbIDs[row.id] = true
					Register(row.id, data)
				end
			end
		end

		ix.actor.MigrateLegacy()
		hook.Run("ixActorPresetsLoaded")
	end)
	query:Execute()
end

function PLUGIN:DatabaseConnected()
	local query = mysql:Create(ix.actor.TABLE)
	query:Create("id", "VARCHAR(255) NOT NULL")
	query:Create("title", "VARCHAR(255)")
	query:Create("created", "INT(11)")
	query:Create("data", "LONGTEXT")
	query:PrimaryKey("id")
	query:Callback(function()
		ix.actor.LoadPresets()
	end)
	query:Execute()
end

function ix.actor.StorePreset(id, cfg)
	id = ix.actor.SanitiseName(id)
	if (id == "") then return nil end

	local _, bRejected = ix.actor.SanitiseItems(istable(cfg) and cfg.items, util.IsValidModel)
	if (bRejected) then return nil end

	local data = ix.actor.Sanitise(cfg)

	data.bStored = true
	data.name = nil
	data.label = nil
	data.tags = nil
	data.preset = nil
	data.dialogueID = nil

	local preset = ix.actor.RegisterPreset(id, data)
	if (!preset) then return nil end

	ix.actor.WritePreset(preset.id, preset)

	return preset
end

function ix.actor.DeletePreset(id)
	id = ix.actor.SanitiseName(id)

	local preset = ix.actor.presets[id]
	if (!preset or !preset.bStored) then return false end

	ix.actor.presets[id] = nil
	ix.actor.DeletePresetRow(id)

	return true
end
