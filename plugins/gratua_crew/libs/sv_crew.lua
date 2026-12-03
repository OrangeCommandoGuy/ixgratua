ix.crew = ix.crew or {}
ix.crew.list = ix.crew.list or {}
ix.crew.depotList = ix.crew.depotList or {}

local translation = {
	["rawMaterials"] = "crewResRaw",
	["materials"] = "crewResMat",
	["hqMaterials"] = "crewResHQ"
}

function ix.crew:Deconstruct(client, entity, quality, richness, mult)
	local crew = client:HasCrew(true)
	if (!crew) then
		if (IsValid(entity)) then
			entity.bDeconstructing = false
		end

		return client:SendGCNotify(L("crewNoDrones"), "alert")
	end

	quality = math.Clamp(tonumber(quality) or 1, 0, 1)
	richness = tonumber(richness) or math.random(entity.resourceMinRange, entity.resourceMaxRange)

	local time = 2

	entity:SetNWFloat("gcDeconstruct", 1)
	entity:EmitSound("hfg/player/use_sentry.mp3")
	entity:DrawShadow(false)

	local fx = EffectData()
	fx:SetOrigin(entity:WorldSpaceCenter())
	fx:SetEntity(entity)
	util.Effect("deconstruction", fx)

	timer.Simple(time + 1, function()
		if (!IsValid(entity)) then return end
		if (!crew or !crew:GetDepot()) then
			entity.bDeconstructing = false

			return
		end

		local materialType = entity.resourceType
		local dropMult = tonumber(mult) or ix.config.Get("crewResourceDropMult", 1) or 1
		local materialAmount = ix.minigame.score.Haul(quality, richness, dropMult, 0.35)

		local added = crew:GetDepot():AddMaterials(materialType, materialAmount) or 0
		client:SendGCNotify(L("crewEvacuated", added, L(translation[materialType])), "loot")

		entity:EmitSound("hfg/player/pickupenergy.mp3")
		entity:Remove()
	end)
end

function ix.crew:CreateDepot(id)
	local depot = ix.meta.depot:New(id)
	ix.crew.depotList[id] = depot

	ix.crew:AddDepotData(id, depot)

	if (ix.crew.depotInventoriesReady) then
		depot:RequestInventory()
	end

	return depot
end

function ix.crew:CreateNew(id, name)
	local crew = ix.meta.crew:New(id)
	ix.crew.list[id] = crew

	ix.crew:AddCrewData(id, crew)
	ix.crew:CreateDepot(id)

	return crew
end

function ix.crew:AddDepotData(id, depot)
	local queryAdd = mysql:Insert("ix_crew_depots")
	queryAdd:Insert("id", id)
	queryAdd:Insert("credits", depot:GetCredits())
	queryAdd:Insert("materials", depot:GetMaterials())
	queryAdd:Insert("hqMaterials", depot:GetHQMaterials())
	queryAdd:Insert("rawMaterials", depot:GetRawMaterials())
	queryAdd:Insert("items", util.TableToJSON(depot:GetSaveItems()))
	queryAdd:Execute()
end

function ix.crew:AddCrewData(id, crew)
	local queryAdd = mysql:Insert("ix_crews")
	queryAdd:Insert("id", id)
	queryAdd:Insert("level", crew:GetLevel())
	queryAdd:Insert("xp", crew:GetXP())
	queryAdd:Insert("activeQuest", crew:GetActiveQuestID() or "")
	queryAdd:Insert("members", util.TableToJSON(crew:GetMembers()))
	queryAdd:Execute()
end

function ix.crew:UpdateCrew(id, crew)
	local queryUpdate = mysql:Update("ix_crews")
	queryUpdate:Where("id", id)
	queryUpdate:Update("level", crew:GetLevel())
	queryUpdate:Update("xp", crew:GetXP())
	queryUpdate:Update("activeQuest", crew:GetActiveQuestID() or "")
	queryUpdate:Update("members", util.TableToJSON(crew:GetMembers()))
	queryUpdate:Update("finishedQuests", util.TableToJSON(istable(crew.finishedQuests) and crew.finishedQuests or {}))
	queryUpdate:Execute()
end

function ix.crew:UpdateCrewDepot(id, depot)
	local queryUpdate = mysql:Update("ix_crew_depots")
	queryUpdate:Where("id", id)
	queryUpdate:Update("credits", depot:GetCredits())
	queryUpdate:Update("materials", depot:GetMaterials())
	queryUpdate:Update("hqMaterials", depot:GetHQMaterials())
	queryUpdate:Update("rawMaterials", depot:GetRawMaterials())
	queryUpdate:Execute()
end

ix.crew.settingsDBIDs = ix.crew.settingsDBIDs or {}

local CREW_SYNC_CHUNK_INTERVAL = 0.15

function ix.crew:WriteRankPolicy(crew, candidate, isCurrent, onSaved)
	local id = crew:GetID()
	local ranks = util.TableToJSON(candidate)

	local function Execute(query)
		local ran, reason = pcall(query.Execute, query)
		if (!ran) then
			ErrorNoHalt(tostring(reason).."\n")
			onSaved(false)
		end
	end

	local function Update()
		local query = mysql:Update("ix_crew_settings")
		query:Where("id", id)
		query:Update("ranks", ranks)
		query:Callback(function(_, success)
			if (!isCurrent()) then return end
			if (success != true) then return onSaved(false) end

			local readback = mysql:Select("ix_crew_settings")
			readback:Select("ranks")
			readback:Where("id", id)
			readback:Callback(function(rows, confirmed)
				local row = istable(rows) and rows[1]
				onSaved(confirmed == true and istable(row) and row.ranks == ranks)
			end)
			Execute(readback)
		end)
		Execute(query)
	end

	local query = mysql:InsertIgnore("ix_crew_settings")
	query:Insert("id", id)
	query:Insert("name", crew:GetName())
	query:Insert("ranks", util.TableToJSON(crew:GetRanks()))
	query:Callback(function(_, success)
		if (!isCurrent()) then return end
		if (success != true) then return onSaved(false) end

		self.settingsDBIDs[id] = true
		Update()
	end)
	Execute(query)
end

function ix.crew:SaveCrewSettings(crew)
	if (!crew or !crew.id) then
		return
	end

	ix.crew.settingsDBIDs = ix.crew.settingsDBIDs or {}
	local ranks = util.TableToJSON(crew.ranks or {})
	local query

	if (ix.crew.settingsDBIDs[crew.id]) then
		query = mysql:Update("ix_crew_settings")
		query:Where("id", crew.id)
		query:Update("name", crew.name or crew.id)
		query:Update("ranks", ranks)
	else
		query = mysql:Insert("ix_crew_settings")
		query:Insert("id", crew.id)
		query:Insert("name", crew.name or crew.id)
		query:Insert("ranks", ranks)

		ix.crew.settingsDBIDs[crew.id] = true
	end

	query:Execute()
end

function ix.crew:DeleteCrewSettings(id)
	if (!ix.crew.settingsDBIDs or !ix.crew.settingsDBIDs[id]) then
		return
	end

	ix.crew.settingsDBIDs[id] = nil

	local query = mysql:Delete("ix_crew_settings")
	query:Where("id", id)
	query:Execute()
end

local function ApplyCrewSettings(crew, name, ranks)
	if (isstring(name) and name != "") then
		crew.name = name
	end

	if (istable(ranks) and next(ranks)) then
		crew.ranks = ranks
	end

	if (isfunction(crew.GetActiveMembers)) then
		local members = crew:GetActiveMembers()
		ix.crew:SyncCrew(members, crew.id, "name", crew.name, false)
		ix.crew:SyncCrew(members, crew.id, "ranks", crew.ranks, true)
	end
end

function ix.crew:LoadCrewSettings(callback, loadSerial)
	local query = mysql:Select("ix_crew_settings")
	query:Callback(function(result, bSuccess)
		if (loadSerial and loadSerial != ix.crew.loadSerial) then return end
		if (bSuccess != true or (!istable(result) and !(result == nil and mysql.module == "sqlite"))) then
			return
		end

		local main = ix.crew.list[ix.crew.defaultID]
		local bMainReady = true
		ix.crew.settingsDBIDs = {}
		for _, row in ipairs(result or {}) do
			ix.crew.settingsDBIDs[row.id] = true
			local crew = ix.crew.list[row.id]
			if (crew) then
				local ranks = util.JSONToTable(row.ranks or "")
				if (rawequal(crew, main) and !istable(ranks)) then
					bMainReady = false
				end

				ApplyCrewSettings(crew, row.name, ranks)
			end
		end

		if (main) then
			main.ranksReady = bMainReady
			ix.crew:SyncCrew(main:GetActiveMembers(), main.id, "ranksReady", bMainReady, false)
		end

		if (isfunction(callback)) then
			callback()
		end
	end)
	query:Execute()
end

function ix.crew:CountCrews()
	local count = 0

	for id in pairs(ix.crew.list) do
		if (id != ix.crew.defaultID) then
			count = count + 1
		end
	end

	return count
end

function ix.crew:CreateCrew(character, client, name)
	local bValid, clean = ix.crew:ValidateCrewName(name)
	if (!bValid) then
		return false, clean
	end

	if (ix.crew:CountCrews() >= ix.config.Get("crewMaxCrews", 16)) then
		return false, "crewTooManyCrews"
	end

	local oldCrew = character:HasCrew(true)

	local id = ix.crew:GenerateCrewID(clean, ix.crew.list)
	local crew = ix.crew:CreateNew(id, clean)
	crew.name = clean
	crew.ranks = ix.crew:DefaultRanks()
	ix.crew:SaveCrewSettings(crew)

	character:SetCrew(id)

	if (oldCrew and oldCrew:GetID() != id) then
		ix.crew:CleanupIfEmpty(oldCrew)
	end

	return crew
end

function ix.crew:DisbandCrew(crew)
	if (!crew or crew:IsDefault()) then
		return false
	end

	local id = crew:GetID()

	for _, member in ipairs(crew:GetActiveMembers()) do
		local memberChar = member:GetCharacter()
		if (memberChar) then
			memberChar:SetCrew(ix.crew.defaultID)
		end
	end

	ix.crew.list[id] = nil
	ix.crew.depotList[id] = nil
	ix.crew:DeleteDepotInventory(id)
	ix.crew:DeleteCrewSettings(id)

	local queryCrew = mysql:Delete("ix_crews")
	queryCrew:Where("id", id)
	queryCrew:Execute()

	local queryDepot = mysql:Delete("ix_crew_depots")
	queryDepot:Where("id", id)
	queryDepot:Execute()

	hook.Run("OnCrewDisbanded", id)

	return true
end

function ix.crew:PruneDeletedMembers(callback, loadSerial)
	local query = mysql:Select("ix_characters")
	query:Select("id")
	query:Callback(function(result)
		if (loadSerial and loadSerial != ix.crew.loadSerial) then return end

		local alive = {}

		if (istable(result)) then
			for _, row in ipairs(result) do
				local id = tonumber(row.id)
				if (id) then
					alive[id] = true
				end
			end
		end

		if (!next(alive)) then
			if (isfunction(callback)) then
				callback(0)
			end

			return
		end

		local removed = 0

		for _, crew in pairs(ix.crew.list) do
			local stale = ix.crew:FindStaleMembers(crew.members, alive)

			for i = 1, #stale do
				crew.members[ stale[i] ] = nil
			end

			removed = removed + #stale

			if (#stale > 0) then
				if (isfunction(crew.GetLeaderID) and !crew:GetLeaderID()) then
					crew:PromoteNextLeader()
				end

				crew:UpdateDB()
				ix.crew:SyncCrew(crew:GetActiveMembers(), crew:GetID(), "members", crew.members, true)
				ix.crew:CleanupIfEmpty(crew)
			end
		end

		if (removed > 0) then
			ErrorNoHalt("[gratua] crew roster self-repair dropped "..removed.." deleted character(s)\n")
		end

		if (isfunction(callback)) then
			callback(removed)
		end
	end)
	query:Execute()
end

function ix.crew:CleanupIfEmpty(crew)
	if (crew and !crew:IsDefault() and crew:GetMemberCount() == 0) then
		ix.crew:DisbandCrew(crew)
	end
end

function ix.crew:ResetAllResourceUsage()
	for _, crew in pairs(ix.crew.list) do
		if (isfunction(crew.ResetResourceUsage)) then
			crew:ResetResourceUsage()
		end
	end
end

function ix.crew:ScheduleQuotaReset()
	local interval = math.max(1, ix.config.Get("crewResourceQuotaInterval", 86400))

	timer.Create("ixCrewQuotaReset", interval, 0, function()
		ix.crew:ResetAllResourceUsage()
	end)
end

function ix.crew:LoadQuery()
	local queryLoad = mysql:Select("ix_crews")
	queryLoad:Callback(function(dataSelectResult)
		return ix.crew:LoadData(dataSelectResult)
	end)
	queryLoad:Execute()
end

function ix.crew:LoadCrew(data)
	local crew = ix.meta.crew:FromRow(data)
	ix.crew.list[data.id] = crew

	return crew
end

function ix.crew:LoadDepot(data)
	local depot = ix.meta.depot:FromRow(data)
	ix.crew.depotList[data.id] = depot

	if (ix.crew.depotInventoriesReady) then
		depot:RequestInventory()
	end

	return depot
end

function ix.crew:LoadDepots(data)
	for _, depot in pairs(data) do
		ix.crew:LoadDepot(depot)
	end
end

function ix.crew:EnsureMembership(character, client)
	if (!character) then
		return
	end

	local crewID = character:GetCrew()
	local bAssigned = false

	local bBlank = (crewID == nil or crewID == "" or crewID == "none")
	local bStale = (!bBlank and ix.crew.dataLoaded and !ix.crew.list[crewID])

	if (ix.crew.autoAssign and (bBlank or bStale)) then
		character:SetCrew(ix.crew.defaultID)
		bAssigned = true
	end

	local crew = character:HasCrew(true)
	if (crew and isfunction(crew.GetMember) and !crew:GetMember(character:GetID())) then
		crew:AddMember(character, client)
	elseif (crew and isfunction(crew.RefreshMemberName)) then
		crew:RefreshMemberName(character)
	end

	if (bAssigned and isfunction(character.Save)) then
		character:Save()
	end
end

function ix.crew:BackfillMemberQuest(character)
	if (!character or !isfunction(character.HasCrew) or !isfunction(character.HasActiveQuest)) then
		return
	end

	local crew = character:HasCrew(true)
	if (!crew or !isfunction(crew.GetActiveQuestID)) then
		return
	end

	local questID = crew:GetActiveQuestID()
	if (!questID or questID == "" or !ix.quest) then
		return
	end

	local def = ix.quest:Get(questID)
	if (!def or def.bBounty == true) then
		return
	end

	if (character:HasActiveQuest(questID)
		or (isfunction(character.HasFinishedQuest) and character:HasFinishedQuest(questID))
		or (isfunction(character.HasAbandonedQuest) and character:HasAbandonedQuest(questID))) then
		return
	end

	character:SetActiveQuest(questID)
end

function ix.crew:LoadData(data)
	ix.crew.persistenceReady = false
	ix.crew.loadSerial = (ix.crew.loadSerial or 0) + 1
	local loadSerial = ix.crew.loadSerial
	local settingsLoaded = false
	local depotsLoaded = false
	local completed = false

	local function FinishLoad()
		if (!settingsLoaded or !depotsLoaded or completed or loadSerial != ix.crew.loadSerial) then return end

		completed = true
		ix.crew.persistenceReady = true

		if (isfunction(ix.crew.LoadStructures)) then
			ix.crew:LoadStructures()
		end
	end

	if (data and istable(data)) then
		for _, crew in ipairs(data) do
			ix.crew:LoadCrew(crew)
		end
	end

	if (!ix.crew.list[ix.crew.defaultID]) then
		ix.crew:CreateNew(ix.crew.defaultID, "Gra'tua Cuun")
	end
	local main = ix.crew.list[ix.crew.defaultID]
	main.ranksReady = false
	ix.crew:SyncCrew(main:GetActiveMembers(), main.id, "ranksReady", false, false)

	ix.crew.dataLoaded = true

	for _, client in player.Iterator() do
		local character = client:GetCharacter()
		ix.crew:EnsureMembership(character, client)
		ix.crew:BackfillMemberQuest(character)
	end

	ix.crew:LoadCrewSettings(function()
		ix.crew:PruneDeletedMembers(function()
			settingsLoaded = true
			FinishLoad()
		end, loadSerial)
	end, loadSerial)

	local queryLoad = mysql:Select("ix_crew_depots")
	queryLoad:Callback(function(dataSelectResult)
		if (loadSerial != ix.crew.loadSerial) then return end

		if (istable(dataSelectResult) and #dataSelectResult > 0) then
			ix.crew:LoadDepots(dataSelectResult)
		end

		for _, client in player.Iterator() do
			ix.crew:InitialSyncCrew(client)
		end

		ix.crew:ScheduleDecay()
		ix.crew:ScheduleQuotaReset()

		depotsLoaded = true
		FinishLoad()
	end)
	queryLoad:Execute()
end

function ix.crew:RunDecay()
	local rate = ix.config.Get("crewDecayRate", 0.05) or 0
	if (rate <= 0) then
		return
	end

	for _, depot in pairs(ix.crew.depotList) do
		if (isfunction(depot.ApplyDecay)) then
			depot:ApplyDecay(rate)
		end
	end
end

function ix.crew:ScheduleDecay()
	local interval = math.max(1, ix.config.Get("crewDecayInterval", 3600))

	timer.Create("ixCrewDecay", interval, 1, function()
		ix.crew:RunDecay()
		ix.crew:ScheduleDecay()
	end)
end

function ix.crew:InitialSyncCrew(client)
	local crewID = client:HasCrew()
	if (!crewID) then return end

	if (client.ixSendingCrewData) then
		client.ixCrewSnapshotQueued = true

		return
	end

	local crewData = ix.crew.list[crewID]
	local depotData = ix.crew.depotList[crewID]
	if (!crewData or !depotData) then return end

	local dataToSend = netstream.Split(util.TableToJSON({
		crewData = crewData,
		depotData = depotData:GetSyncData()
	}))

	local chunkCount = #dataToSend
	if (chunkCount == 0) then return end

	client.ixSendingCrewData = chunkCount > 1
	netstream.Start(client, "ixCrewInitialSync", dataToSend[1], chunkCount == 1, true)

	for i = 2, chunkCount do
		timer.Simple(CREW_SYNC_CHUNK_INTERVAL * i, function()
			if (!IsValid(client)) then return end

			netstream.Start(client, "ixCrewInitialSync", dataToSend[i], i == chunkCount, false)

			if (i == chunkCount) then
				client.ixSendingCrewData = false

				if (client.ixCrewSnapshotQueued) then
					client.ixCrewSnapshotQueued = nil
					ix.crew:InitialSyncCrew(client)
				end
			end
		end)
	end
end

function ix.crew:SyncCrew(clients, id, key, data, bJSON)
	local crew = ix.crew.list[id]
	if (!crew) then return end

	local crewData = data

	if (crewData == nil) then
		crewData = crew[key]
	end

	netstream.Start(clients, "ixCrewSync", id, key, bJSON and util.TableToJSON(crewData) or crewData, bJSON)
end

function ix.crew:SyncCrewDepot(clients, id, key, data, bJSON)
	if (!ix.crew.depotList[id]) then return end

	local depotData = data

	if (depotData == nil) then
		depotData = ix.crew.depotList[id][key]
	end

	netstream.Start(
		clients,
		"ixCrewDepotSync",
		id,
		key,
		bJSON and util.TableToJSON(depotData) or depotData,
		bJSON
	)
end

function ix.crew:ThrowSignalNade(client, wrapVerify, wrapSuccess)
	if (!IsValid(client) or !client:IsPlayer()) then return end
	if (client.ixThrowingNade) then return end

	local sequence = "range_grenade"
	local seqID = client:LookupSequence(sequence)
	local duration = client:SequenceDuration(seqID)

	client.ixThrowingNade = true
	client:PlayGestureAnimationEx(sequence, true, GESTURE_SLOT_GRENADE, 1)

	timer.Simple(duration * 0.25, function()
		if (!IsValid(client)) then return end
		client.ixThrowingNade = nil

		local att = client:GetAttachment(client:LookupAttachment("anim_attachment_LH"))
		local spawnPos, spawnAng = att.Pos, att.Ang

		local nade = ents.Create("ix_signalnade")
		nade:SetPos(spawnPos)
		nade:SetAngles(spawnAng)
		nade:SetOwner(client)
		nade.wrappedVerify = wrapVerify
		nade.wrappedFunction = wrapSuccess
		nade:Spawn()
		nade:Activate()

		local phys = nade:GetPhysicsObject()
		if (IsValid(phys)) then
			local throwVelocity = client:GetAimVector() * 400 + Vector(0, 0, 250) + client:GetVelocity()
			phys:ApplyForceCenter(throwVelocity * phys:GetMass())
		end

		return nade
	end)
end

function ix.crew:CallDropPod(client, depot, pos, angles, items)
	if (!IsValid(client) or !client:IsPlayer()) then return false end

	local character = client:GetCharacter()
	local crew = character and character:HasCrew(true)
	if (!crew or !depot) then return false end

	local valid, _, ids = depot:ValidateDeliveryCart(items)
	if (!valid or !depot:CanDeliverTo(client, character, crew, #ids)) then return false end

	local cart = table.Copy(items)

	local function ValidateDelivery()
		local allowed, _, currentIDs = depot:ValidateDeliveryCart(cart)

		return allowed and depot:CanDeliverTo(client, character, crew, #currentIDs) == true
	end

	ix.crew:ThrowSignalNade(client, function(nade)
		return ValidateDelivery()
	end,
	function(nade)
		if (!ValidateDelivery()) then return end

		local droppod = ents.Create("ix_droppod_crate")
		if (!IsValid(droppod)) then return end

		droppod:SetPos(nade:GetPos())
		droppod:SetAngles(angles)
		droppod:SetDepotDelivery(depot, client, character, crew, cart)
		droppod:Spawn()
		droppod:Activate()
	end)

	return true
end
