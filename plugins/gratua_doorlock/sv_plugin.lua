local PLUGIN = PLUGIN
local MAX_CANDIDATES = 16
local MAX_KEYPADS = 256
local SPAWN_OFFSET = 2
local SPAWN_RANGE = 200
local AUTHORIZATION_TIMEOUT = 10
local EDITOR_ACTIONS = {Edit = true, Select = true, Lock = true, Unlock = true, Delete = true}
local DOOR_INPUTS = {
	open = true,
	close = true,
	toggle = true,
	lock = true,
	unlock = true,
	settogglestate = true,
	openawayfrom = true
}

ix.log.AddType("doorlockConfigured", function(client, entity)
	return string.format("%s configured keypad %s.", client:Name(), entity.ixDoorlockID)
end)

function PLUGIN:CanManageDoorlock(client, callback)
	if (!IsValid(client) or !client:IsPlayer() or !client:IsAdmin()) then
		callback(false)

		return
	end

	CAMI.PlayerHasAccess(client, ix.doorlock.PRIVILEGE, function(allowed)
		callback(allowed == true and IsValid(client) and client:IsPlayer() and client:IsAdmin())
	end)
end

function PLUGIN:CheckDoorlockAdmin(client, callback)
	if (!IsValid(client) or !client:IsPlayer() or !client:IsAdmin()) then
		callback(false, "kpNoPermission")

		return
	end

	if ((client.ixNextDoorlockAdmin or 0) > CurTime()) then
		callback(false, "kpThrottled")

		return
	end

	client.ixNextDoorlockAdmin = CurTime() + ix.doorlock.ADMIN_DELAY
	local deadline = CurTime() + AUTHORIZATION_TIMEOUT
	local completed = false

	self:CanManageDoorlock(client, function(allowed)
		if (completed) then return end

		completed = true

		if (CurTime() > deadline) then
			callback(false, "kpAuthorizationTimeout")
		else
			callback(allowed, !allowed and "kpNoPermission" or nil)
		end
	end)
end

local function RequestIsValid(requestID)
	return isstring(requestID) and #requestID > 0 and #requestID <= ix.doorlock.MAX_REQUEST_LENGTH
		and !requestID:find("%c")
end

local function ReplySave(client, entity, id, requestID, payload, errorKey)
	if (!IsValid(client) or !RequestIsValid(requestID)) then return end

	netstream.Start(client, "ixDoorlockEditorSaved", entity, id, requestID, payload or false, errorKey)
end

local function SaveEditorDraft(client, entity, id, revision, config, links, requestID)
	if (!ix.doorlock.IsKeypad(entity)) then
		ReplySave(client, entity, id, requestID, false, "kpNotKeypad")

		return
	end

	if (id != entity.ixDoorlockID or revision != entity.ixDoorlockRevision) then
		ReplySave(client, entity, id, requestID, false, "kpConflict")

		return
	end

	local clean, configError = ix.doorlock.ValidateConfig(config)
	local cleanLinks, linkError = ix.doorlock.ValidateLinks(links)

	if (!clean or !cleanLinks) then
		ReplySave(client, entity, id, requestID, false, configError or linkError)

		return
	end

	local existing = {}

	for _, locator in ipairs(entity:GetDoorlockLinks()) do
		existing[locator.mapID] = locator
	end

	for _, locator in ipairs(cleanLinks) do
		local previous = existing[locator.mapID]
		local retained = previous and previous.class == locator.class and previous.name == locator.name

		if (!retained and !entity:ResolveDoorlockTarget(locator)) then
			ReplySave(client, entity, id, requestID, false, "kpInvalidTarget")

			return
		end
	end

	local previousConfig, previousLinks = entity:GetDoorlockConfig(), entity:GetDoorlockLinks()
	entity:ApplyDoorlockConfiguration(clean, cleanLinks)
	local saved, saveError = entity:SaveDoorlock()

	if (!saved) then
		entity:ApplyDoorlockConfiguration(previousConfig, previousLinks)
		ReplySave(client, entity, id, requestID, false, saveError or "kpPersistenceUnavailable")

		return
	end

	ix.log.Add(client, "doorlockConfigured", entity)
	ReplySave(client, entity, id, requestID, entity:BuildDoorlockPayload())
end

netstream.Hook("ixDoorlockEditorSave", function(client, entity, id, revision, config, links, requestID)
	if (!RequestIsValid(requestID) or !RequestIsValid(id)) then return end

	PLUGIN:CheckDoorlockAdmin(client, function(allowed, err)
		if (!allowed) then
			ReplySave(client, entity, id, requestID, false, err)

			return
		end

		SaveEditorDraft(client, entity, id, revision, config, links, requestID)
	end)
end)

function PLUGIN:RunDoorlockAction(client, action, entity)
	if (action == "Spawn") then
		if (!ix.saveEnts or !ix.saveEnts.storedTypes[ix.doorlock.CLASS]) then
			return false, "kpPersistenceUnavailable"
		end

		if (#ents.FindByClass(ix.doorlock.CLASS) >= MAX_KEYPADS) then return false, "kpTooManyKeypads" end

		local trace = client:GetEyeTraceNoCursor()

		if (!trace.Hit or trace.HitSky or client:EyePos():DistToSqr(trace.HitPos) > SPAWN_RANGE ^ 2) then
			return false, "kpSpawnFailed"
		end

		entity = ents.Create(ix.doorlock.CLASS)
		if (!IsValid(entity)) then return false, "kpSpawnFailed" end

		entity:SetPos(trace.HitPos + trace.HitNormal * SPAWN_OFFSET)
		entity:SetAngles(trace.HitNormal:Angle())
		entity:Spawn()
		entity:Activate()
		client.ixDoorlockSelected = entity
		netstream.Start(client, "ixDoorlockEditorOpen", entity, entity:BuildDoorlockPayload())

		return true, "kpSpawned"
	end

	if (action == "Link" or action == "Unlink") then
		local selected = client.ixDoorlockSelected
		if (!ix.doorlock.IsKeypad(selected)) then return false, "kpNotSelected" end

		local success, err

		if (action == "Link") then
			success, err = selected:LinkEntity(entity)
		else
			success, err = selected:UnlinkEntity(entity)
		end

		return success, err or (action == "Link" and "kpLinked" or "kpUnlinked")
	end

	if (!ix.doorlock.IsKeypad(entity)) then return false, "kpNotKeypad" end

	if (action == "Edit") then
		netstream.Start(client, "ixDoorlockEditorOpen", entity, entity:BuildDoorlockPayload())
	elseif (action == "Select") then
		client.ixDoorlockSelected = entity

		return true, "kpSelected"
	elseif (action == "Lock") then
		entity:Lock()

		return true, "kpLocked"
	elseif (action == "Unlock") then
		entity:Unlock()

		return true, "kpUnlocked"
	elseif (action == "Delete") then
		entity:RemoveDoorlockPersistence()
		entity.ixDoorlockDeleted = true
		entity:Remove()

		return true, "kpDeleted"
	else
		return false, "kpInvalidConfig"
	end

	return true
end

function PLUGIN:RunDoorlockCommand(client, action)
	local entity

	if (IsValid(client) and client:IsPlayer()) then
		entity = client:GetEyeTraceNoCursor().Entity
	end

	if ((action == "Lock" or action == "Unlock" or action == "Delete") and !ix.doorlock.IsKeypad(entity)) then
		entity = IsValid(client) and client.ixDoorlockSelected or nil
	end

	local synchronous = true
	local result
	self:CheckDoorlockAdmin(client, function(allowed, err)
		local phrase = err

		if (allowed) then
			local _
			_, phrase = self:RunDoorlockAction(client, action, entity)
		end

		if (!phrase) then return end

		if (synchronous) then
			result = "@"..phrase
		elseif (IsValid(client)) then
			client:NotifyLocalized(phrase)
		end
	end)
	synchronous = false

	return result
end

netstream.Hook("ixDoorlockAdminAction", function(client, entity, action)
	if (!isstring(action) or !EDITOR_ACTIONS[action]) then return end

	PLUGIN:CheckDoorlockAdmin(client, function(allowed, err)
		if (!IsValid(client)) then return end

		if (!allowed) then
			client:NotifyLocalized(err)

			return
		end

		local _, phrase = PLUGIN:RunDoorlockAction(client, action, entity)

		if (phrase) then
			client:NotifyLocalized(phrase)
		end
	end)
end)

function PLUGIN:AcceptInput(entity, input, activator, caller)
	local controllers = entity.ixDoorlockControllers
	if (!controllers or !isstring(input) or !DOOR_INPUTS[input:lower()]) then return end
	if (controllers[caller] and ix.doorlock.IsKeypad(caller)) then return end

	for controller in pairs(controllers) do
		if (ix.doorlock.IsKeypad(controller) and controller.ixDoorlockConfig.exclusive) then return true end
	end
end

function PLUGIN:PlayerUse(client, entity)
	for controller in pairs(entity.ixDoorlockControllers or {}) do
		if (ix.doorlock.IsKeypad(controller) and controller:GetLocked()) then return false end
	end
end

function ix.doorlock.RestoreLinkedStates()
	local controllers = ents.FindByClass(ix.doorlock.CLASS)
	local visited = {}

	for _, controller in ipairs(controllers) do controller:BindDoorlockLinks() end

	for _, controller in ipairs(controllers) do
		if (visited[controller]) then continue end

		local bLocked = false

		for _, connected in ipairs(controller:GetConnectedKeypads()) do
			visited[connected] = true
			bLocked = bLocked or connected.ixDoorlockConfig.startLocked
		end

		controller:SetDoorlockState(bLocked, true)
	end
end

ix.doorlock.MAX_CANDIDATES = MAX_CANDIDATES
