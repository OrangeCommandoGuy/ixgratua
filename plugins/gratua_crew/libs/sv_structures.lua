ix.crew = ix.crew or {}
ix.crew.structureEntities = ix.crew.structureEntities or {}
ix.crew.BUILDER_STEP = 0.1
ix.crew.BUILDER_WORK_TIMEOUT = 0.3
ix.crew.BUILDER_SAVE_INTERVAL = 2
ix.crew.BUILDER_PLACE_COOLDOWN = 0.25

local function MigrateColumns(tableName, columns, callback)
	local bSQLite = mysql.module == "sqlite"
	local query = mysql:Select(bSQLite and "sqlite_master" or "information_schema`.`COLUMNS")

	if (bSQLite) then
		query:Select("sql")
		query:Where("type", "table")
		query:Where("name", tableName)
	else
		query:Select("COLUMN_NAME")
		query:Where("TABLE_SCHEMA", ix.db.config.database)
		query:Where("TABLE_NAME", tableName)
	end

	query:Callback(function(result)
		local present = {}

		for _, row in ipairs(result or {}) do
			if (bSQLite) then
				local definition = string.lower(row.sql or "")

				for _, column in ipairs(columns) do
					present[column[1]] = string.find(
						definition,
						"%f[%w_]"..string.lower(column[1]).."%f[^%w_]"
					) != nil
				end
			else
				present[row.COLUMN_NAME] = true
			end
		end

		local index = 0

		local function NextColumn()
			index = index + 1
			local column = columns[index]

			if (!column) then
				return callback()
			end

			if (present[column[1]]) then
				return NextColumn()
			end

			local alter = mysql:Alter(tableName)
			alter:Add(column[1], column[2])
			alter:Callback(NextColumn)
			alter:Execute()
		end

		NextColumn()
	end)
	query:Execute()
end

function ix.crew:MigrateStructureSchema(callback)
	MigrateColumns("ix_crews", {{"finishedQuests", "LONGTEXT"}}, callback)
end

function ix.crew:CanUseBuilder(client, weapon, bConstruct)
	if (self.structureLoading or self.structureRestoring) then return false, "crewBuilderUnavailable" end

	if (!IsValid(client) or !client:IsPlayer() or !client:Alive()) then
		return false, "crewBuilderUnavailable"
	end

	local character = client:GetCharacter()
	if (!character) then
		return false, "crewNotInCrew"
	end

	weapon = weapon or client:GetActiveWeapon()

	if (!IsValid(weapon) or weapon:GetClass() != "gc_builder_tool"
		or client:GetActiveWeapon() != weapon or weapon:GetOwner() != client) then
		return false, "crewBuilderRequired"
	end

	if (client.ixBuilderMenu or (bConstruct and weapon:GetDeconstructMode())) then
		return false, "crewBuilderConstructMode"
	end

	local crew = client:HasCrew(true)

	if (!crew or !rawequal(ix.crew.list[crew:GetID()], crew)
		or !rawequal(character:HasCrew(true), crew)) then
		return false, "crewNotInCrew"
	end

	return true, nil, crew, character, weapon
end

function ix.crew:AdvanceStructureWork(client, target, bDeconstruct, delta)
	local bAllowed, reason, _, _, weapon = ix.crew:CanUseBuilder(client)
	if (!bAllowed) then
		return false, reason
	end

	if (!isbool(bDeconstruct) or bDeconstruct != weapon:GetDeconstructMode()) then
		return false, "crewBuilderUnavailable"
	end

	if (!IsValid(target) or !isfunction(target.AdvanceBuilderWork)) then
		return false, "crewBuilderInvalidTarget"
	end

	return target:AdvanceBuilderWork(client, weapon, delta)
end

function ix.crew:StopStructureWork(client, target)
	if (!IsValid(target) or !isfunction(target.StopBuilderWork)) then
		return false
	end

	return target:StopBuilderWork(client)
end

ix.log.AddType("crewStructurePlaced", function(client, name, crewID)
	return string.format("%s placed a %s for crew %s.", client:Name(), tostring(name), tostring(crewID))
end)

ix.log.AddType("crewStructureRemoved", function(client, name, crewID)
	return string.format("%s demolished a %s for crew %s.", client:Name(), tostring(name), tostring(crewID))
end)

local function StructureUID(crewID, structureID)
	ix.crew.structureSeq = (ix.crew.structureSeq or 0) + 1

	return crewID.."|"..structureID.."|"..os.time().."|"..ix.crew.structureSeq
end

function ix.crew:SyncStructures(crew)
	if (!crew) then
		return
	end

	ix.crew:SyncCrew(crew:GetActiveMembers(), crew:GetID(), "structures", crew.structures or {}, true)
end

function ix.crew:SpawnStructure(crew, uid, placed)
	local def = ix.crew:GetStructure(placed.id)
	if (!def) then
		return
	end

	local entity = ents.Create(def.class)
	if (!IsValid(entity)) then
		return
	end

	entity:SetModel(def.model)
	entity:SetPos(placed.pos)
	entity:SetAngles(placed.ang)
	entity:Spawn()

	if (!IsValid(entity)) then
		return
	end

	entity.ixCrewID = crew:GetID()
	entity.ixStructureUID = uid
	entity.ixStructureID = placed.id
	entity.ixStructurePlacedAt = placed.placedAt

	if (isfunction(entity.SetStructure)) then
		entity:SetStructure(placed.id)
	end

	if (isfunction(entity.SetOwnerCrew)) then
		entity:SetOwnerCrew(crew:GetID())
	end

	placed.constructionProgress = ix.crew.SanitizeStructureProgress(
		placed.constructionProgress,
		placed.blueprint and 0 or 1
	)
	placed.demolitionProgress = ix.crew.SanitizeStructureProgress(placed.demolitionProgress, 0)
	placed.blueprint = placed.blueprint == true and placed.constructionProgress < 1

	if (!placed.blueprint) then
		placed.constructionProgress = 1
	end

	entity:SetBlueprint(placed.blueprint)
	entity:SetConstructionProgress(placed.constructionProgress)
	entity:SetDemolitionProgress(placed.demolitionProgress)

	ix.crew.structureEntities[uid] = entity

	hook.Run("OnCrewStructureSpawned", crew, entity, def)

	return entity
end

function ix.crew:RemoveStructure(crew, uid, bKeepRow, client)
	if (!crew or !uid) then
		return
	end

	local placed = crew.structures and crew.structures[uid]
	if (!placed) then
		return
	end

	local def = ix.crew:GetStructure(placed.id)
	local entity = ix.crew.structureEntities[uid]
	if (IsValid(entity)) then
		if (entity.ixStructureImport) then return false end

		entity.ixStructureKeepRow = bKeepRow == true
		entity:RemoveStructurePersistence()
		entity.ixStructureRemoving = true
		entity:Remove()
	end

	ix.crew.structureEntities[uid] = nil

	crew.structures = istable(crew.structures) and crew.structures or {}
	crew.structures[uid] = nil

	ix.crew:SyncStructures(crew)

	if (IsValid(client)) then
		ix.log.Add(client, "crewStructureRemoved", (def and def.name) or placed.id, crew:GetID())
	end

	hook.Run("OnCrewStructureRemoved", crew, entity, def, client, uid)
end

function ix.crew:StoreStructure(crew, uid, placed)
	local entity = ix.crew.structureEntities[uid]

	if (IsValid(entity) and entity:SaveCrewStructure()) then
		entity.ixBuilderSavedAt = CurTime()
	end
end

function ix.crew:PlaceStructure(client, pos, ang, structureID)
	local bAllowed, reason = ix.crew:ValidateStructurePlacement(client, structureID, pos)
	if (!bAllowed) then
		return nil, reason
	end

	if (!isvector(pos) or !isangle(ang)) then
		return nil, "placementFailed"
	end

	local placement = ix.placement.Get("crewStructure:"..structureID)
	if (!placement) then
		return nil, "placementUnknown"
	end

	local bGrounded, groundReason = placement:ValidateGround(pos, ang, 1, nil, client)
	if (!bGrounded) then
		return nil, groundReason
	end

	local crew = client:HasCrew(true)
	local depot = crew:GetDepot()
	local def = ix.crew:GetStructure(structureID)
	local uid = StructureUID(crew:GetID(), structureID)
	local placed = {
		id = structureID,
		pos = pos,
		ang = ang,
		placedAt = os.time(),
		blueprint = true,
		constructionProgress = 0,
		demolitionProgress = 0
	}

	crew.structures = istable(crew.structures) and crew.structures or {}
	crew.structures[uid] = placed

	local entity = ix.crew:SpawnStructure(crew, uid, placed)
	if (!IsValid(entity)) then
		crew.structures[uid] = nil

		return nil, "placementFailed"
	end

	for key, amount in pairs(def.cost or {}) do
		if (amount > 0) then
			if (key == "credits") then
				depot:TakeCredits(amount)
			else
				depot:TakeMaterials(key, amount)
			end
		end
	end

	client.ixCrewBuilderPlaceAt = CurTime() + ix.crew.BUILDER_PLACE_COOLDOWN

	ix.crew:StoreStructure(crew, uid, placed)
	ix.crew:SyncStructures(crew)

	ix.log.Add(client, "crewStructurePlaced", def.name or structureID, crew:GetID())
	hook.Run("OnCrewStructurePlaced", crew, entity, def, client)

	return entity
end

function ix.crew:ClearCrewStructures(crew)
	for uid in pairs(ix.crew:GetPlacedStructures(crew)) do
		ix.crew:RemoveStructure(crew, uid)
	end
end

function ix.crew:ValidateStructurePlacement(client, structureID, pos)
	local bBuilder, why, crew, character = ix.crew:CanUseBuilder(client, nil, true)
	if (!bBuilder) then
		return false, why
	end

	if (CurTime() < (client.ixCrewBuilderPlaceAt or 0)) then
		return false, "crewBuilderCooldown"
	end

	local bAllowed, reason = ix.crew:CanPlaceStructure(
		crew,
		crew and crew:GetDepot(),
		character:GetID(),
		structureID
	)

	if (!bAllowed) then
		return false, reason
	end

	local bInside, boundaryReason = crew:CanPlaceStructureAt(structureID, pos)
	if (!bInside) then
		return false, boundaryReason
	end

	local def = ix.crew:GetStructure(structureID)
	if (ix.crew:CountStructures(crew, structureID) >= def.limit) then
		return false, "crewBuilderLimit"
	end

	return true
end

hook.Add("ShutDown", "ixCrewStructures", function()
	ix.crew.bShuttingDown = true

	for _, entity in pairs(ix.crew.structureEntities) do
		if (IsValid(entity)) then
			entity:StopBuilderWork()
		end
	end
end)

timer.Create("ixCrewBuilderWorkers", ix.crew.BUILDER_STEP, 0, function()
	for _, entity in pairs(ix.crew.structureEntities) do
		if (IsValid(entity) and (entity.ixBuilderWeapon or IsValid(entity:GetBuilderWorker()))) then
			local worker = entity:GetBuilderWorker()

			if (!IsValid(worker)
				or CurTime() - (entity.ixBuilderLastWork or 0) > ix.crew.BUILDER_WORK_TIMEOUT
				or !entity:CanBuilderWork(worker, entity.ixBuilderWeapon)) then
				entity:StopBuilderWork()
			end
		end
	end
end)

netstream.Hook("ixCrewStructureBegin", function(client, structureID)
	if (!isstring(structureID) or !ix.crew:GetStructure(structureID)) then
		return
	end

	local bAllowed, why = ix.crew:ValidateStructurePlacement(client, structureID)
	if (!bAllowed) then
		return client:NotifyLocalized(why)
	end

	if (CurTime() < (client.ixCrewBuilderBeginAt or 0)) then
		return client:NotifyLocalized("crewBuilderCooldown")
	end

	client.ixCrewBuilderBeginAt = CurTime() + ix.crew.BUILDER_PLACE_COOLDOWN

	local bOk, reason = ix.placement:Begin(client, "crewStructure:"..structureID)

	if (!bOk and reason) then
		client:NotifyLocalized(reason)
	end
end)
