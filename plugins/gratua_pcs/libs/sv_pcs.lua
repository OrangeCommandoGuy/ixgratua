ix.pcs = ix.pcs or {}

ix.pcs.active = ix.pcs.active or {}
ix.pcs.observers = ix.pcs.observers or {}

local function Protect(label, callback, ...)
	local ok, err = pcall(callback, ...)
	if (!ok) then ErrorNoHalt("[Gra'tua PCS] "..label..": "..tostring(err).."\n") end

	return ok
end

local function OwnsRun(run)
	return ix.pcs.assignmentRun == run and !run.ending
end

local function CanAssign(run, client)
	return OwnsRun(run) and IsValid(client) and (!run.outcome or run.outcome[client] == "pending")
end

local function BeginRun(run, session)
	ix.pcs:AddSessionHooks(session, "sh")
	ix.pcs:AddSessionHooks(session, "sv")

	if (isfunction(session.OnStart)) then session:OnStart(session.characters) end
	if (!OwnsRun(run)) then return end

	if (!run.audience and ix.gmwait and session.gmwaitFaction) then
		run.gmwait = true
		ix.gmwait:Start(session.gmwaitFaction)
	end

	if (!OwnsRun(run)) then return end

	run.announced = true
	netstream.Start(run.audience or false, "ixPCSStart", session.uniqueID)
	ix.pcs:HandleSessionStart(session, run)
end

function ix.pcs:StartServerSession(session, audience)
	if (ix.pcs.currentSession) then return false end

	local run = {audience = audience and ix.pcs:GetParticipants(audience)}
	if (run.audience and #run.audience == 0) then return false end

	if (run.audience) then
		run.outcome = {}
		for _, client in ipairs(run.audience) do run.outcome[client] = "pending" end
	end

	ix.pcs.currentSession = session
	ix.pcs.assignmentRun = run

	if (!Protect("start", BeginRun, run, session)) then
		if (OwnsRun(run)) then ix.pcs:EndServerSession(true) end
		return false
	end

	return OwnsRun(run)
end

function ix.pcs:EndServerSession(rollback)
	local session = ix.pcs.currentSession
	local run = ix.pcs.assignmentRun
	if (!session or (run and run.ending)) then return end

	if (run) then run.ending = true end

	Protect("ending hook", hook.Run, "GratuaPCSRunEnding", run)
	Protect("remove hooks", ix.pcs.ClearSessionHooks, ix.pcs)
	Protect("unload", ix.pcs.UnloadCharacters, ix.pcs)

	for id, steamID in pairs(run and run.fresh or {}) do
		Protect("retire incomplete character", ix.pcs.DeleteStoredCharacter, ix.pcs, id, steamID)
	end

	for id, character in pairs(run and run.restoring or {}) do
		if (rawequal(ix.char.loaded[id], character)) then ix.char.loaded[id] = nil end
	end

	if (isfunction(session.OnEnd)) then Protect("end callback", session.OnEnd, session, session.characters) end

	local audience = run and run.audience
	if (!run or run.announced) then
		Protect("end message", netstream.Start, audience and ix.pcs:GetParticipants(audience) or false, "ixPCSEnd")
	end

	if (!audience and ix.gmwait and (!rollback or (run and run.gmwait))) then
		Protect("GM wait", ix.gmwait.Start, ix.gmwait)
	end

	ix.pcs.assignmentRun = nil
	ix.pcs.currentSession = false
	Protect("ended hook", hook.Run, "GratuaPCSRunEnded", run)
end

local function Shuffle(tbl)
	for i = #tbl, 2, -1 do
		local j = math.random(i)
		tbl[i], tbl[j] = tbl[j], tbl[i]
	end

	return tbl
end

local function DetachInventory(client, character)
	if (!character) then return end

	for _, v in ipairs(character:GetInventory(true)) do
		if (istable(v)) then
			v:RemoveReceiver(client)
		end
	end
end

local function ApplyCharacter(client, character, previousChar)
	hook.Run("PrePlayerLoadedCharacter", client, character, previousChar)
	character:Setup()
	client:Spawn()
	hook.Run("PlayerLoadedCharacter", client, character, previousChar)
end

function ix.pcs:ForceLoadCharacter(client, character)
	local currentChar = client:GetCharacter()

	if (currentChar) then
		client.ixPCSLastChar = currentChar:GetID()
		currentChar:Save()
		DetachInventory(client, currentChar)
	else
		client.ixPCSLastChar = nil
	end

	ApplyCharacter(client, character, currentChar)
end

function ix.pcs:RestorePreviousCharacter(client)
	local prevID = client.ixPCSLastChar
	client.ixPCSLastChar = nil

	local pcsChar = client:GetCharacter()
	local prevChar = prevID and ix.char.loaded[prevID]

	DetachInventory(client, pcsChar)

	if (prevChar) then
		ApplyCharacter(client, prevChar, pcsChar)
	else
		client:SetNetVar("char", nil)
		client:KillSilent()
		client:StripAmmo()
	end
end

function ix.pcs:GetSessionSchema(session)
	local id = istable(session) and session.uniqueID or session

	return (Schema and Schema.folder or "helix").."@pcs@"..tostring(id)
end

function ix.pcs:DeleteStoredCharacter(charID, steamID)
	charID = tonumber(charID)

	if (!charID) then return end

	ix.char.loaded[charID] = nil

	net.Start("ixCharacterDelete")
		net.WriteUInt(charID, 32)
	net.Broadcast()

	local query = mysql:Delete("ix_characters")
		query:Where("id", charID)
		if (steamID) then
			query:Where("steamid", steamID)
		end
	query:Execute()

	query = mysql:Delete("ix_characters_data")
		query:Where("id", charID)
	query:Execute()

	query = mysql:Select("ix_inventories")
		query:Select("inventory_id")
		query:Where("character_id", charID)
		query:Callback(function(result)
			if (istable(result)) then
				for _, v in ipairs(result) do
					local itemQuery = mysql:Delete("ix_items")
						itemQuery:Where("inventory_id", v.inventory_id)
					itemQuery:Execute()

					ix.item.inventories[tonumber(v.inventory_id)] = nil
				end
			end

			local invQuery = mysql:Delete("ix_inventories")
				invQuery:Where("character_id", charID)
			invQuery:Execute()
		end)
	query:Execute()
end

function ix.pcs:CreateCharacter(client, template, session, callback, run)
	local steamID = client:SteamID64()
	local timeStamp = math.floor(os.time())
	local charData = {
		pcs = {
			session = session.uniqueID,
			template = template.uniqueID,
			owner = steamID,
			reusable = session.bReusable and true or false
		}
	}

	local query = mysql:Insert("ix_characters")
		query:Insert("name", template.name or "")
		query:Insert("description", template.description or "")
		query:Insert("model", template.model or "models/error.mdl")
		query:Insert("schema", ix.pcs:GetSessionSchema(session))
		query:Insert("create_time", timeStamp)
		query:Insert("last_join_time", timeStamp)
		query:Insert("steamid", steamID)
		query:Insert("faction", template.faction or "Unknown")
		query:Insert("money", template.money or ix.config.Get("defaultMoney", 0))
		query:Insert("data", util.TableToJSON(charData))
		query:Callback(function(_, status, charID)
			if (!status or !charID or charID <= 0) then return end
			if (!IsValid(client) or (run and !CanAssign(run, client))) then
				ix.pcs:DeleteStoredCharacter(charID, steamID)
				return
			end

			if (run) then
				run.fresh = run.fresh or {}
				run.fresh[charID] = steamID
			end

			local invQuery = mysql:Insert("ix_inventories")
				invQuery:Insert("character_id", charID)
				invQuery:Callback(function(_, invStatus, invID)
					if (!invStatus or !invID or invID <= 0) then return end
					if (!IsValid(client) or (run and !CanAssign(run, client))) then
						if (run) then run.fresh[charID] = nil end
						ix.pcs:DeleteStoredCharacter(charID, steamID)
						return
					end

					local w, h = ix.config.Get("inventoryWidth"), ix.config.Get("inventoryHeight")
					local payload = {
						name = template.name,
						description = template.description,
						model = template.model,
						faction = template.faction,
						money = template.money or ix.config.Get("defaultMoney", 0),
						steamID = steamID,
						data = charData
					}

					ix.char.RestoreVars(payload, payload)

					local character = ix.char.New(payload, charID, client, steamID)
					local inventory = ix.inventory.Create(w, h, invID)
					character.vars.inv = {inventory}
					inventory:SetOwner(charID)
					ix.char.loaded[charID] = character
					if (run) then run.fresh[charID] = nil end

					if (callback) then
						callback(character)
					end
				end)
			invQuery:Execute()
		end)
	query:Execute()
end

local function ReadRows(result, status)
	if (status != true) then return end
	if (istable(result)) then return result end
	if (result == nil and mysql.module == "sqlite") then return {} end
end

local function GetStoredInventorySpecs(rows)
	local specs = {}
	local width, height = ix.config.Get("inventoryWidth"), ix.config.Get("inventoryHeight")
	local mainID

	for _, row in ipairs(rows) do
		local id = tonumber(row.inventory_id)
		if (!id or id <= 0 or specs[id]) then return end

		local kind = row.inventory_type != "NULL" and row.inventory_type or nil
		local registered = ix.item.inventoryTypes[kind]
		specs[id] = {
			w = registered and registered.w or width,
			h = registered and registered.h or height,
			kind = kind
		}

		if (!kind) then
			if (mainID) then return end
			mainID = id
		end
	end

	return specs, mainID
end

local function PlaceStoredItem(inventories, row)
	local invID = tonumber(row.inventory_id)
	local inventory = inventories[invID]
	local itemID = tonumber(row.item_id)
	local x, y = tonumber(row.x), tonumber(row.y)
	if (!inventory or !itemID or !x or !y or x < 1 or y < 1) then return end
	if (x > inventory.w or y > inventory.h) then return end

	local item = ix.item.New(row.unique_id, itemID)
	if (!item) then return end

	item.data = util.JSONToTable(row.data or "[]") or {}
	item.gridX = x
	item.gridY = y
	item.invID = invID
	item.characterID = tonumber(row.character_id)
	local owner = row.player_id
	item.playerID = owner and owner != "" and owner != "NULL" and tostring(owner) or nil

	for slotX = x, x + item.width - 1 do
		local column = inventory.slots[slotX] or {}
		inventory.slots[slotX] = column

		for slotY = y, y + item.height - 1 do
			column[slotY] = item
		end
	end

	return item
end

local function RestoreStoredInventories(rows, character, charID, canRestore, finish)
	local specs, mainID = GetStoredInventorySpecs(rows)
	if (!mainID) then return end

	local query = mysql:Select("ix_items")
	query:Select("item_id")
	query:Select("inventory_id")
	query:Select("unique_id")
	query:Select("data")
	query:Select("character_id")
	query:Select("player_id")
	query:Select("x")
	query:Select("y")
	query:WhereIn("inventory_id", table.GetKeys(specs))
	query:Callback(function(result, status)
		local items = ReadRows(result, status)
		if (!items or !canRestore()) then return end

		local inventories = {}
		for id, spec in pairs(specs) do
			local inventory = ix.inventory.Create(spec.w, spec.h, id)
			inventory.owner = charID
			inventory.vars.isBag = spec.kind
			inventories[id] = inventory
		end

		local attached = {inventories[mainID]}
		for _, row in ipairs(rows) do
			local id = tonumber(row.inventory_id)
			if (id != mainID) then attached[#attached + 1] = inventories[id] end
		end
		character.vars.inv = attached

		local restored = {}
		for _, row in ipairs(items) do
			local item = PlaceStoredItem(inventories, row)
			if (item and item.OnRestored) then restored[#restored + 1] = item end
		end

		for _, item in ipairs(restored) do
			if (!canRestore()) then return end
			item:OnRestored(item, item.invID)
		end

		if (canRestore()) then finish() end
	end)
	query:Execute()
end

function ix.pcs:InstantiateStoredCharacter(client, row, callback, run)
	local charID = tonumber(row.id)

	if (!charID) then return end

	local steamID = client:SteamID64()
	local data = {}
	ix.char.RestoreVars(data, row)
	data.steamID = steamID

	local character = ix.char.New(data, charID, client, steamID)
	hook.Run("CharacterRestored", character)
	character.vars.inv = {[1] = -1}
	ix.char.loaded[charID] = character

	if (run) then
		run.restoring = run.restoring or {}
		run.restoring[charID] = character
	end

	local pending = true
	local function CanRestore()
		return pending and IsValid(client) and rawequal(ix.char.loaded[charID], character) and (!run or OwnsRun(run))
	end

	local function FinishRestore()
		pending = false
		if (run) then run.restoring[charID] = nil end
		if (callback) then callback(character) end
	end

	local invQuery = mysql:Select("ix_inventories")
		invQuery:Select("inventory_id")
		invQuery:Select("inventory_type")
		invQuery:Where("character_id", charID)
		invQuery:Callback(function(info, status)
			local rows = ReadRows(info, status)
			if (!rows or !CanRestore()) then return end

			if (#rows > 0) then
				RestoreStoredInventories(rows, character, charID, CanRestore, FinishRestore)
			else
				local insertQuery = mysql:Insert("ix_inventories")
					insertQuery:Insert("character_id", charID)
					insertQuery:Callback(function(_, status, lastID)
						if (!status or !lastID or lastID <= 0 or !CanRestore()) then return end

						local w, h = ix.config.Get("inventoryWidth"), ix.config.Get("inventoryHeight")
						local inventory = ix.inventory.Create(w, h, lastID)
						inventory:SetOwner(charID)
						character.vars.inv = {inventory}
						FinishRestore()
					end)
				insertQuery:Execute()
			end
		end)
	invQuery:Execute()
end

function ix.pcs:LoadStoredRows(session, callback)
	local query = mysql:Select("ix_characters")
		query:Select("id")
		ix.char.RestoreVars(query)
		query:Where("schema", ix.pcs:GetSessionSchema(session))
		query:Callback(function(result, status)
			local rows = ReadRows(result, status)
			if (rows) then callback(rows) end
		end)
	query:Execute()
end

function ix.pcs:GetParticipants(audience)
	local participants, included = {}, {}

	for _, client in ipairs(audience or player.GetAll()) do
		if (IsValid(client) and !ix.pcs.active[client] and !included[client]) then
			included[client] = true
			participants[#participants + 1] = client
		end
	end

	return Shuffle(participants)
end

function ix.pcs:OnAssignedCharacter(client, character, template)
	if (template.health) then
		client:SetMaxHealth(template.health)
		client:SetHealth(template.health)
	end

	for _, wep in ipairs(template.weapons or {}) do
		if (ix.wepItems and ix.wepItems.GrantLoadout) then
			ix.wepItems.GrantLoadout(client, wep)
		else
			client:Give(wep)
		end
	end

	if (template.invincible) then
		client.ixPCSInvincible = true
	end

	client:SetNetVar("ixPCSChar", template.uniqueID)

	if (isfunction(template.OnAssign)) then
		template:OnAssign(client, character)
	end
end

function ix.pcs:AssignCharacter(client, character, template, session)
	ix.pcs.active[client] = {
		id = character:GetID(),
		steamID = client:SteamID64(),
		template = template.uniqueID,
		reusable = session.bReusable and true or false
	}

	ix.pcs:ForceLoadCharacter(client, character)
	ix.pcs:OnAssignedCharacter(client, character, template)
end

local function BuildPool(session)
	local limited, unlimited = {}, {}

	for _, template in pairs(session.characters or {}) do
		if (template.limit) then
			limited[#limited + 1] = {template = template, remaining = template.limit}
		else
			unlimited[#unlimited + 1] = template
		end
	end

	return limited, unlimited
end

local function PickTemplate(limited, unlimited)
	if (#limited > 0) then
		local pick = limited[1]
		pick.remaining = pick.remaining - 1

		if (pick.remaining <= 0) then
			table.remove(limited, 1)
		end

		return pick.template
	end

	if (#unlimited > 0) then
		return unlimited[math.random(#unlimited)]
	end
end

local function CompleteAssignment(client, character, template, session, run)
	local ok = Protect("assign character", ix.pcs.AssignCharacter, ix.pcs, client, character, template, session)
	if (OwnsRun(run) and run.outcome) then
		run.outcome[client] = ok and "assigned" or "failed"
	end
end

local function CreateAssignment(client, template, session, run)
	ix.pcs:CreateCharacter(client, template, session, function(character)
		if (!CanAssign(run, client)) then
			ix.pcs:DeleteStoredCharacter(character:GetID(), character:GetSteamID())
			return
		end

		CompleteAssignment(client, character, template, session, run)
	end, run)
end

function ix.pcs:DistributeFresh(session, participants, run)
	local limited, unlimited = BuildPool(session)

	for _, client in ipairs(participants) do
		if (!CanAssign(run, client)) then continue end

		local template = PickTemplate(limited, unlimited)

		if (!template) then
			ix.pcs:StartObservation(client)
			continue
		end

		CreateAssignment(client, template, session, run)
	end
end

function ix.pcs:DistributeBound(session, rows, participants, run)
	local boundByOwner = {}
	local usedByTemplate = {}

	for _, row in ipairs(rows) do
		local pcs = (util.JSONToTable(row.data or "") or {}).pcs or {}

		if (pcs.owner and !boundByOwner[pcs.owner]) then
			boundByOwner[pcs.owner] = {row = row, template = pcs.template}
		end

		if (pcs.template) then
			usedByTemplate[pcs.template] = (usedByTemplate[pcs.template] or 0) + 1
		end
	end

	local limited, unlimited = BuildPool(session)

	for i = #limited, 1, -1 do
		limited[i].remaining = limited[i].remaining - (usedByTemplate[limited[i].template.uniqueID] or 0)

		if (limited[i].remaining <= 0) then
			table.remove(limited, i)
		end
	end

	for _, client in ipairs(participants) do
		if (!CanAssign(run, client)) then continue end

		local bound = boundByOwner[client:SteamID64()]

		if (bound) then
			local template = (bound.template and session.characters[bound.template]) or {}

			ix.pcs:InstantiateStoredCharacter(client, bound.row, function(character)
				if (!CanAssign(run, client)) then
					local id = character:GetID()
					if (rawequal(ix.char.loaded[id], character)) then ix.char.loaded[id] = nil end
					return
				end

				CompleteAssignment(client, character, template, session, run)
			end, run)
		else
			local template = PickTemplate(limited, unlimited)

			if (!template) then
				ix.pcs:StartObservation(client)
				continue
			end

			CreateAssignment(client, template, session, run)
		end
	end
end

function ix.pcs:HandleSessionStart(session, run)
	ix.pcs.active = {}
	ix.pcs.observers = {}

	local participants = run.audience or ix.pcs:GetParticipants()

	if (session.bReusable) then
		ix.pcs:LoadStoredRows(session, function(rows)
			if (!OwnsRun(run)) then return end

			ix.pcs:DistributeBound(session, rows, participants, run)
		end)
	else
		ix.pcs:DistributeFresh(session, participants, run)
	end
end

function ix.pcs:StartObservation(client)
	local run = ix.pcs.assignmentRun
	ix.pcs.observers[client] = run or true

	if (!run or !run.outcome) then ix.pcs:ApplyObservation(client) end

	ix.pcs:UpdateObserverView(client)
end

function ix.pcs:ApplyObservation(client)

	client:SetNoDraw(true)
	client:DrawShadow(false)
	client:SetSolid(SOLID_NONE)
	client:SetNoTarget(true)
end

function ix.pcs:UpdateObserverView(client)
	local ownership = ix.pcs.observers[client]
	if (!IsValid(client) or !ownership) then
		return
	end

	local targets = {}

	for other in pairs(ix.pcs.active) do
		if (IsValid(other) and other != client
			and (ownership == true or !ownership.outcome or ownership.outcome[other] == "assigned")) then
			targets[#targets + 1] = other
		end
	end

	if (#targets > 0) then
		if (ownership != true and ownership.outcome and ownership.outcome[client] == "pending") then
			ix.pcs:ApplyObservation(client)
		end

		client:SetViewEntity(targets[math.random(#targets)])
		if (ownership != true and ownership.outcome) then ownership.outcome[client] = "observing" end
	else
		timer.Simple(1, function()
			if (ix.pcs.observers[client] == ownership) then ix.pcs:UpdateObserverView(client) end
		end)
	end
end

function ix.pcs:StopObservation(client)
	local ownership = ix.pcs.observers[client]
	ix.pcs.observers[client] = nil

	if (!IsValid(client)) then return end
	if (istable(ownership) and ownership.outcome and ownership.outcome[client] == "pending") then return end

	client:SetViewEntity(client)
	client:SetNoDraw(false)
	client:DrawShadow(true)
	client:SetSolid(SOLID_BBOX)
	client:SetNoTarget(false)
end

function ix.pcs:ReleaseCharacter(client, info)
	local character = ix.char.loaded[info.id]

	if (IsValid(client)) then
		client.ixPCSInvincible = nil
		client:SetNetVar("ixPCSStun", nil)
		client:SetNetVar("ixLockCamera", nil)
		client:SetNetVar("ixPCSChar", nil)

		ix.pcs:RestorePreviousCharacter(client)
	end

	if (info.reusable) then
		if (character) then
			character:Save()
		end

		ix.char.loaded[info.id] = nil
	else
		ix.pcs:DeleteStoredCharacter(info.id, info.steamID)
	end
end

function ix.pcs:UnloadCharacters()
	for client, info in pairs(ix.pcs.active) do
		Protect("release character", ix.pcs.ReleaseCharacter, ix.pcs, client, info)
	end

	ix.pcs.active = {}

	for client in pairs(ix.pcs.observers) do
		Protect("release observer", ix.pcs.StopObservation, ix.pcs, client)
	end

	ix.pcs.observers = {}
end
