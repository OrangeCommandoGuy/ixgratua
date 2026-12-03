local PLUGIN = PLUGIN
local PERSISTENCE_VERSION = 1
local MAX_IDENTIFIER_LENGTH = 255
local RESTORE_RETRY_INTERVAL = 1
ix.crew.STRUCTURE_QUERY_TIMEOUT = 30
ix.crew.structureImports = ix.crew.structureImports or {}
ix.crew.removedStructureUIDs = ix.crew.removedStructureUIDs or {}

function ix.crew.StructureQueryRows(result, status)
	if (status != true) then return end
	if (istable(result)) then return result end

	if (result == nil and mysql.module == "sqlite") then return {} end
end

local function ParseTransform(text)
	if (!isstring(text)) then return end

	local x, y, z = text:match("^([%+%-%.%deE]+) ([%+%-%.%deE]+) ([%+%-%.%deE]+)$")
	x, y, z = tonumber(x), tonumber(y), tonumber(z)

	if (!ix.crew.IsFiniteBuilderNumber(x) or !ix.crew.IsFiniteBuilderNumber(y)
		or !ix.crew.IsFiniteBuilderNumber(z)) then return end

	return x, y, z
end

function ix.crew.LegacyStructureSnapshot(row)
	for _, value in pairs(row) do
		if (value == "NULL") then return end
	end

	local x, y, z = ParseTransform(row.pos)
	local p, yaw, r = ParseTransform(row.ang)

	if (!x or !p) then return end

	local blueprint = row.blueprint == nil and 0 or tonumber(row.blueprint)

	if (blueprint != 0 and blueprint != 1) then return end

	local data = {
		pos = Vector(x, y, z),
		angles = Angle(p, yaw, r),
		crewStructure = {
			version = PERSISTENCE_VERSION,
			uid = row.uid,
			crewID = row.crewID,
			structureID = row.structureID,
			placedAt = tonumber(row.placedAt),
			blueprint = blueprint == 1,
			constructionProgress = row.constructionProgress == nil and (blueprint == 1 and 0 or 1)
				or tonumber(row.constructionProgress),
			demolitionProgress = row.demolitionProgress == nil and 0 or tonumber(row.demolitionProgress)
		}
	}

	if (ix.crew.ValidateStructureSnapshot(data)) then return data end
end

function ix.crew.StructureSnapshotsMatch(left, right, class)
	local payload = ix.crew.ValidateStructureSnapshot(left, class)
	local other = ix.crew.ValidateStructureSnapshot(right, class)

	if (!payload or !other) then return false end

	for _, key in ipairs({"version", "uid", "crewID", "structureID", "placedAt", "blueprint"}) do
		if (payload[key] != other[key]) then return false end
	end

	local progress = Vector(payload.constructionProgress, payload.demolitionProgress, 0)
	local otherProgress = Vector(other.constructionProgress, other.demolitionProgress, 0)

	if (progress.x != otherProgress.x or progress.y != otherProgress.y) then return false end

	left = util.JSONToTable(util.TableToJSON({pos = left.pos, angles = left.angles}))
	right = util.JSONToTable(util.TableToJSON({pos = right.pos, angles = right.angles}))

	if (!left or !right) then return false end

	return left.pos.x == right.pos.x and left.pos.y == right.pos.y and left.pos.z == right.pos.z
		and left.angles.p == right.angles.p and left.angles.y == right.angles.y
		and left.angles.r == right.angles.r
end

function ix.crew.IsStructureIdentifier(value)
	return isstring(value) and #value > 0 and #value <= MAX_IDENTIFIER_LENGTH
		and !value:find("%c") and !value:find("^%s") and !value:find("%s$")
end

function ix.crew.ValidateStructureSnapshot(data, class)
	local payload = istable(data) and data.crewStructure

	if (!istable(payload) or payload.version != PERSISTENCE_VERSION
		or !ix.crew.IsStructureIdentifier(payload.uid)
		or !ix.crew.IsStructureIdentifier(payload.crewID)
		or !ix.crew.IsStructureIdentifier(payload.structureID)) then return end

	local crew = ix.crew.list[payload.crewID]
	local def = ix.crew:GetStructure(payload.structureID)

	if (!crew or !def or (class and class != def.class)
		or !isstring(def.model) or def.model == "") then return end

	if (!isvector(data.pos) or !isangle(data.angles)) then return end

	for _, value in ipairs({data.pos.x, data.pos.y, data.pos.z, data.angles.p, data.angles.y, data.angles.r}) do
		if (!ix.crew.IsFiniteBuilderNumber(value)) then return end
	end

	if (!ix.crew.IsFiniteBuilderNumber(payload.placedAt) or payload.placedAt < 0
		or payload.placedAt != math.floor(payload.placedAt) or !isbool(payload.blueprint)) then return end

	for _, key in ipairs({"constructionProgress", "demolitionProgress"}) do
		local value = payload[key]
		if (!ix.crew.IsFiniteBuilderNumber(value) or value < 0 or value > 1) then return end
	end

	if ((payload.blueprint and payload.constructionProgress >= 1)
		or (!payload.blueprint and payload.constructionProgress != 1)) then return end

	return payload, crew, def
end

local function ImportLegacyRow(row, targets)
	if (row.map != game.GetMap() or ix.crew.removedStructureUIDs[row.uid]) then return end

	if (ix.crew.structureImports[row.uid]) then
		local state = ix.crew.structureImports[row.uid]
		local entity = ix.crew.structureEntities[row.uid]

		if (IsValid(entity) and !state.conflict and state.loadSerial == ix.crew.loadSerial) then
			entity:QueueStructurePersistence()

			return
		end

		ix.crew.structureImports[row.uid] = nil
	end

	local data = ix.crew.LegacyStructureSnapshot(row)
	local payload, _, def = ix.crew.ValidateStructureSnapshot(data)
	local target = targets[row.uid]
	local entity = ix.crew.structureEntities[row.uid]

	if (!payload or (target and (target.conflict or target.class != def.class
		or !ix.crew.StructureSnapshotsMatch(util.JSONToTable(target.data), data, target.class)))) then
		ErrorNoHalt("[Crew] Retaining unresolved legacy structure "..tostring(row.uid)..".\n")

		if (ix.crew.IsStructureIdentifier(row.uid) and (target or IsValid(entity))) then
			local state = {conflict = true, source = table.Copy(row), snapshot = data}
			ix.crew.structureImports[row.uid] = state

			if (IsValid(entity)) then
				entity.ixStructureImport = state
				entity:CancelStructurePersistenceQueue()
			end
		end

		return
	end

	local state = {
		source = table.Copy(row),
		snapshot = data,
		targetID = target and target.id,
		loadSerial = ix.crew.loadSerial
	}
	ix.crew.structureImports[payload.uid] = state

	if (!IsValid(entity) and !target) then
		entity = ents.Create(def.class)

		if (!IsValid(entity)) then
			ix.crew.structureImports[payload.uid] = nil

			return
		end

		entity.ixStructureRestoring = true
		entity:SetModel(def.model)
		entity:SetPos(data.pos)
		entity:SetAngles(data.angles)
		entity:Spawn()

		if (!IsValid(entity)) then
			ix.crew.structureImports[payload.uid] = nil

			return
		end

		entity:BindCrewStructure(data)
		entity.ixStructureRestoring = nil
	end

	if (IsValid(entity)) then
		entity.ixStructureImport = state
		entity:SaveCrewStructure()
	end
end

function ix.crew:TryFinishStructureRestore()
	local restoring = self.structureRestoring

	if (self.structureLoading or !restoring or restoring.serial != self.loadSerial) then return end

	for uid, row in pairs(restoring.targets) do
		local entity = self.structureEntities[uid]

		if (!IsValid(entity) or entity.ixSaveEntsID != row.id or entity:GetClass() != row.class) then return end
	end

	self.structureRestoring = nil

	for uid, state in pairs(self.structureImports) do
		if (!state.conflict and !IsValid(self.structureEntities[uid])) then return end
	end

	timer.Remove("ixCrewStructuresRestore")
end

function ix.crew:LoadStructures()
	local saveEnts = ix.saveEnts

	if (self.bShuttingDown or ix.shuttingDown or self.bStructureCleanup) then
		timer.Remove("ixCrewStructuresRestore")

		return
	end

	if (!self.persistenceReady or !self.mobInventoriesReady or !saveEnts or !saveEnts.dbLoaded) then
		timer.Create("ixCrewStructuresRestore", RESTORE_RETRY_INTERVAL, 0, function()
			ix.crew:LoadStructures()
		end)

		return
	end

	local current = self.structureLoading

	if (current and current.serial == self.loadSerial
		and CurTime() - current.started < self.STRUCTURE_QUERY_TIMEOUT) then return end

	local restoring = self.structureRestoring

	if (restoring and restoring.serial == self.loadSerial
		and CurTime() - restoring.started < self.STRUCTURE_QUERY_TIMEOUT) then
		self:TryFinishStructureRestore()

		return
	end

	for uid, entity in pairs(self.structureEntities) do
		local crew = IsValid(entity) and self.list[entity.ixCrewID]

		if (crew and (!crew.structures or !crew.structures[uid])) then
			entity:BindCrewStructure({
				crewStructure = entity:GetCrewStructurePayload(),
				pos = entity:GetPos(),
				angles = entity:GetAngles()
			})
		end
	end

	local loading = {serial = self.loadSerial, started = CurTime()}
	self.structureLoading = loading
	timer.Create("ixCrewStructuresRestore", RESTORE_RETRY_INTERVAL, 0, function()
		ix.crew:LoadStructures()
	end)

	local function IsCurrent()
		return ix.crew.structureLoading == loading and ix.crew.loadSerial == loading.serial
			and ix.crew.persistenceReady and ix.crew.mobInventoriesReady
			and !ix.crew.bShuttingDown and !ix.shuttingDown and !ix.crew.bStructureCleanup
	end

	local function Finish(rows)
		if (ix.crew.structureLoading != loading) then return end

		local sources = {}

		for _, row in ipairs(rows or {}) do
			if (ix.crew.IsStructureIdentifier(row.uid)) then
				sources[row.uid] = true
			end
		end

		for uid, state in pairs(ix.crew.structureImports) do
			if (!sources[uid] and !state.conflict) then
				state.loadSerial = loading.serial
				state.verifying, state.verifyToken = nil, nil
				local entity = ix.crew.structureEntities[uid]

				if (IsValid(entity)) then
					entity.ixStructureImport = state
					entity:QueueStructurePersistence()
				end
			end
		end

		local restoring = {serial = loading.serial, started = CurTime(), targets = {}}
		local classes = {}

		for uid, row in pairs(loading.targets) do
			local state = ix.crew.structureImports[uid]

			if (!ix.crew.removedStructureUIDs[uid] and !row.conflict and (!state or !state.conflict)
				and ix.crew.ValidateStructureSnapshot(util.JSONToTable(row.data), row.class)) then
				restoring.targets[uid] = row
			end
		end

		ix.crew.structureRestoring = restoring
		ix.crew.structureLoading = nil

		for _, def in pairs(ix.crew.structures) do
			classes[def.class] = true
		end

		for class in pairs(classes) do
			saveEnts:RestoreAll(class)
		end

		ix.crew:TryFinishStructureRestore()
	end

	local query = mysql:Select("ix_saveents")
	query:Where("map", game.GetMap())
	query:Where("deleted", 0)
	query:Callback(function(result, status)
		result = ix.crew.StructureQueryRows(result, status)

		if (!IsCurrent() or !result) then return end

		local targets = {}

		for _, row in ipairs(result or {}) do
			local data = util.JSONToTable(row.data)
			local payload = istable(data) and data.crewStructure

			if (istable(payload) and ix.crew.IsStructureIdentifier(payload.uid)) then
				if (targets[payload.uid]) then
					targets[payload.uid].conflict = true
				else
					targets[payload.uid] = row
				end
			end
		end

		loading.targets = targets
		local bSQLite = mysql.module == "sqlite"
		local catalogue = mysql:Select(bSQLite and "sqlite_master" or "information_schema`.`COLUMNS")

		if (bSQLite) then
			catalogue:Select("sql")
			catalogue:Where("type", "table")
			catalogue:Where("name", "ix_crew_structures")
		else
			catalogue:Select("COLUMN_NAME")
			catalogue:Where("TABLE_SCHEMA", ix.db.config.database)
			catalogue:Where("TABLE_NAME", "ix_crew_structures")
		end

		catalogue:Callback(function(found, status)
			found = ix.crew.StructureQueryRows(found, status)

			if (!IsCurrent() or !found) then return end

			if (#found == 0) then
				Finish()

				return
			end

			local legacy = mysql:Select("ix_crew_structures")
			legacy:Where("map", game.GetMap())
			legacy:Callback(function(rows, status)
				rows = ix.crew.StructureQueryRows(rows, status)

				if (!IsCurrent() or !rows) then return end

				for _, row in ipairs(rows) do
					ImportLegacyRow(row, targets)
				end

				Finish(rows)
			end)
			legacy:Execute()
		end)
		catalogue:Execute()
	end)
	query:Execute()
end

function PLUGIN:PostSaveEntsRestore()
	for uid, state in pairs(ix.crew.structureImports) do
		local entity = ix.crew.structureEntities[uid]

		if (IsValid(entity) and !entity.ixStructureImport) then
			entity.ixStructureImport = state
			entity:QueueStructurePersistence()
		end
	end

	ix.crew:TryFinishStructureRestore()
end

function PLUGIN:PreCleanupMap()
	for _, entity in pairs(ix.crew.structureEntities) do
		if (IsValid(entity)) then
			entity:PrepareStructurePersistenceCleanup()
		end
	end

	ix.crew.bStructureCleanup = true
end

function PLUGIN:PostCleanupMap()
	ix.crew.bStructureCleanup = nil

	for _, entity in pairs(ix.crew.structureEntities) do
		if (IsValid(entity)) then
			entity:ResumeStructurePersistenceCleanup()
		end
	end

	ix.crew:LoadStructures()
end

function PLUGIN:RegisterSaveEnts()
	local classes = {}

	for _, def in pairs(ix.crew.structures) do
		classes[def.class] = true
	end

	for class in pairs(classes) do
		ix.saveEnts:RegisterEntity(class, false, true, true, {
			ShouldSave = function(entity)
				return entity:CanSaveCrewStructure()
			end,
			OnSave = function(entity, data)
				data.crewStructure = entity:GetCrewStructurePayload()
				entity:StructurePersistenceSubmitted()
			end,
			ShouldRestore = function(data)
				if (!ix.crew.persistenceReady or !ix.crew.mobInventoriesReady or ix.crew.bStructureCleanup
					or ix.crew.bShuttingDown or ix.shuttingDown) then return false, false end

				local payload = ix.crew.ValidateStructureSnapshot(data, class)

				if (!payload or ix.crew.removedStructureUIDs[payload.uid]
					or IsValid(ix.crew.structureEntities[payload.uid])) then return false, false end

				local state = ix.crew.structureImports[payload.uid]

				if (ix.crew.structureLoading or (state and (state.conflict or !state.targetID
					or state.loadSerial != ix.crew.loadSerial
					or !ix.crew.StructureSnapshotsMatch(data, state.snapshot, class)))) then return false, false end

				local restoring = ix.crew.structureRestoring
				local target = restoring and restoring.targets[payload.uid]

				if (restoring and (restoring.serial != ix.crew.loadSerial or !target
					or !ix.crew.StructureSnapshotsMatch(data, util.JSONToTable(target.data), class))) then
					return false, false
				end

				return true
			end,
			OnRestorePreSpawn = function(entity, data)
				local payload, _, def = ix.crew.ValidateStructureSnapshot(data, class)
				entity.ixStructureRestoring = true
				entity:SetModel(def.model)
				entity.ixStructureUID = payload.uid
				entity.ixCrewID = payload.crewID
				entity.ixStructureID = payload.structureID
				entity.ixStructureImport = ix.crew.structureImports[payload.uid]
			end,
			OnRestore = function(entity, data)
				entity:BindCrewStructure(data)
				entity.ixStructureRestoring = nil

				if (entity.ixStructureImport) then
					entity:QueueStructurePersistence()
				end
			end
		})
	end
end
