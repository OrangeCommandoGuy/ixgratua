local PLUGIN = PLUGIN
local PERSISTENCE_VERSION = 1
local MAX_ID_LENGTH = 64

function ix.doorlock.ValidatePersistencePayload(payload)
	if (!istable(payload) or payload.version != PERSISTENCE_VERSION) then
		return nil, "unsupported or missing payload version"
	end

	if (!isstring(payload.id) or #payload.id == 0 or #payload.id > MAX_ID_LENGTH
		or payload.id:find("%c")) then return nil, "invalid stable identity" end

	local config, configError = ix.doorlock.ValidateConfig(payload.config)

	if (!config) then return nil, configError end

	local links, linksError = ix.doorlock.ValidateLinks(payload.links)

	if (!links) then return nil, linksError end

	return {
		version = PERSISTENCE_VERSION,
		id = payload.id,
		config = config,
		links = links
	}
end

function PLUGIN:RegisterSaveEnts()
	ix.saveEnts:RegisterEntity(ix.doorlock.CLASS, false, true, true, {
		ShouldSave = function(entity)
			return entity:CanSaveDoorlock()
		end,
		ShouldRestore = function(data)
			local payload, err = ix.doorlock.ValidatePersistencePayload(istable(data) and data.doorlock)

			if (!payload) then
				ErrorNoHalt("[Doorlock] Retaining invalid saved keypad: "..tostring(err).."\n")

				return false, false
			end

			for _, entity in ipairs(ix.doorlock.GetAll()) do
				if (entity.ixDoorlockID == payload.id) then return false, false end
			end

			return true
		end,
		OnSave = function(entity, data)
			data.doorlock = entity:GetDoorlockPersistencePayload()
			entity:DoorlockPersistenceSubmitted()
		end,
		OnRestorePreSpawn = function(entity, data)
			entity.ixDoorlockRestoring = true
			entity.ixDoorlockRestore = ix.doorlock.ValidatePersistencePayload(data.doorlock)
		end,
		OnRestore = function(entity, data)
			entity:RestoreDoorlockPersistence(ix.doorlock.ValidatePersistencePayload(data.doorlock))
		end
	})
end

function PLUGIN:SaveData()
	if (ix.doorlock.bCleaning) then return end

	for _, entity in pairs(ix.doorlock.GetAll()) do
		if (IsValid(entity)) then
			if (ix.shuttingDown) then
				entity:PrepareDoorlockPersistenceTeardown("shutdown")
			else
				entity:SaveDoorlock()
			end
		end
	end
end

function PLUGIN:PreCleanupMap()
	for _, entity in pairs(ix.doorlock.GetAll()) do
		if (IsValid(entity)) then
			entity:PrepareDoorlockPersistenceTeardown("map cleanup")
		end
	end

	ix.doorlock.bCleaning = true
end

function PLUGIN:PostCleanupMap()
	ix.doorlock.bCleaning = nil

	for _, entity in ipairs(ix.doorlock.GetAll()) do entity:ResumeDoorlockPersistenceAfterCleanup() end

	ix.doorlock.RestoreLinkedStates()
end

function PLUGIN:PostSaveEntsRestore(class)
	if (class and class != ix.doorlock.CLASS) then return end

	ix.doorlock.RestoreLinkedStates()
end
