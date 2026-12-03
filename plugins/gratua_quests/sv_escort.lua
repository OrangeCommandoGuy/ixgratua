local PLUGIN = PLUGIN
local CLASS = "ix_quest_escort"

local TAG_PREFIX = "tag:"
local MAX_TAG_LENGTH = 48
local MAX_ASSET_LENGTH = 192
local MAX_DECORATIONS = 8

local MAX_COMMAND_REACH = 768

local ZERO_OFFSET = Vector(0, 0, 0)

ix.quest.escortPlacements = ix.quest.escortPlacements or {}
ix.quest.escortEntities = ix.quest.escortEntities or {}

local function IsTag(tag)
	return isstring(tag) and #tag <= MAX_TAG_LENGTH and tag:match("^[%w_%-]+$") != nil
end

local function CollectEscortTags(trackedOnly)
	local tags = {}

	for tag, data in pairs(ix.quest.escortPlacements) do
		if (IsTag(tag) and istable(data) and (!trackedOnly or data.track)) then
			tags[#tags + 1] = tag
		end
	end

	table.sort(tags)

	return tags
end

function ix.quest.GetEscortTags()
	return CollectEscortTags(false)
end

function ix.quest.GetTrackedEscortTags()
	return CollectEscortTags(true)
end

function ix.quest.FindTrackedEscortCandidate(tag)
	local placement = IsTag(tag) and ix.quest.escortPlacements[tag]
	if (!istable(placement) or !placement.track) then return end

	return ix.quest.escortEntities[tag]
end

local function IsModel(path)
	return isstring(path) and #path <= MAX_ASSET_LENGTH and path:match("^models/[^\\:%c]+%.mdl$")
		and !path:find("..", 1, true) and util.IsValidModel(path)
end

local function IsParticle(name)
	return isstring(name) and #name <= MAX_ASSET_LENGTH and name:match("^[%w_.%-]+$") != nil
end

local function IsDecoration(data)
	if (!istable(data) or !isvector(data.offset)) then return false end

	if (data.mode == "particle") then return IsParticle(data.asset) end

	return (data.mode == "prop" or data.mode == "merge") and IsModel(data.asset)
end

function ix.quest.BuildEscortEntity(tag, data, strict, replacing)
	local stored = scripted_ents.GetStored(CLASS)
	if (!stored) then return end

	local defaults = stored.t
	local model = data.model or defaults.DefaultModel
	if (!IsModel(model) or !isvector(data.pos) or !isangle(data.ang)) then return end

	local route = data.track and ix.meta.escortTrack:New(data.track)
	if (data.track and !route) then return end

	local previous = ix.quest.escortEntities[tag]
	local entity = ents.Create(CLASS)
	if (!IsValid(entity)) then return end

	entity.ixEscortTag = tag
	entity.ixEscortModel = model
	entity.ixEscortTrack = route
	entity.ixEscortYawOffset = data.yawOffset or 0

	local speed = tonumber(data.speed)
	if (speed and speed == speed) then
		entity.ixEscortSpeed = math.Clamp(speed, defaults.EscortMinSpeed, defaults.EscortMaxSpeed)
	end

	entity:SetPos(data.pos)
	entity:SetAngles(data.ang)
	entity:Spawn()
	if (!IsValid(entity)) then return end

	local placed
	if (route) then
		placed = entity:PlaceOnEscortTrack(previous, replacing)
	else
		placed = entity:PlaceOnEscortGround(data.pos, previous, replacing)
	end

	if (!placed) then
		entity:Remove()

		return
	end

	entity:Activate()

	for index = 1, MAX_DECORATIONS do
		local decoration = istable(data.decorations) and data.decorations[index]
		if (!decoration) then continue end

		local sanitise = ix.quest.SanitizeEscortAttachment
		local clean = sanitise and sanitise(decoration, !strict)
		if (!sanitise and IsDecoration(decoration)) then
			clean = decoration
		end

		if ((!clean or !entity:AddDecoration(clean)) and strict) then
			entity:Remove()

			return
		end
	end

	return entity
end

local function UsesTrackFinish(definition, tag)
	for _, node in pairs(definition.nodes or {}) do
		if ((node.type or "objective") != "objective") then continue end

		for _, sub in ipairs(ix.quest:GetObjectiveList(node)) do
			if (sub.objective != "escortToPoint") then continue end

			local args = ix.quest:NormalizeArgs(sub.objective, sub.args)
			if (args.tag == tag and args.trackFinish == true) then return true end
		end
	end

	return false
end

local function RefreshEscortMarkers(tag)
	local changed = {}
	for questID, definition in pairs(ix.quest.definitions) do
		if (!UsesTrackFinish(definition, tag)) then continue end

		if (ix.quest.clientDefCache) then ix.quest.clientDefCache[questID] = nil end
		changed[#changed + 1] = questID
	end

	if (#changed == 0) then return end

	ix.quest:ForEachPlayerCharacter(function(_, character)
		for _, questID in ipairs(changed) do
			if (character:HasActiveQuest(questID)) then ix.quest:SyncDefinition(character, questID) end
		end
	end)
end

function ix.quest.InstallEscortEntity(tag, entity)
	local previous = ix.quest.escortEntities[tag]
	local changedTrack = (previous and previous.ixEscortTrack) or (entity and entity.ixEscortTrack)
	ix.quest.escortEntities[tag] = entity
	if (IsValid(previous) and previous != entity) then
		previous:Remove()
	end

	if (IsValid(entity)) then
		entity:SetNetVar("ixEscortTag", tag)
	end

	if (changedTrack) then RefreshEscortMarkers(tag) end
end

local function SpawnEscort(tag, data)
	local entity = ix.quest.BuildEscortEntity(tag, data)
	if (IsValid(entity)) then
		ix.quest.InstallEscortEntity(tag, entity)
	end

	return entity
end

local function RestoreEscorts()
	for tag, data in pairs(ix.quest.escortPlacements) do
		if (IsTag(tag) and istable(data) and !IsValid(ix.quest.escortEntities[tag])) then
			SpawnEscort(tag, data)
		end
	end
end

function ix.quest.PackEscorts(replaceTag, definition)
	local packed = {}

	for tag, data in pairs(ix.quest.escortPlacements) do
		if (tag != replaceTag) then
			packed[TAG_PREFIX..tag] = data
		end
	end

	if (replaceTag and definition) then
		packed[TAG_PREFIX..replaceTag] = definition
	end

	return packed
end

function PLUGIN:LoadData()
	local packed, ready = ix.quest.ReadEscortArchive()
	ix.quest.escortArchiveBlocked = !ready
	if (!ready) then
		ErrorNoHalt("[escort] Could not verify saved escort placements. Editing is disabled.\n")
	end

	if (!packed) then return end

	local placements = {}
	if (istable(packed)) then
		for key, data in pairs(packed) do
			if (!isstring(key) or key:sub(1, #TAG_PREFIX) != TAG_PREFIX) then continue end

			local tag = key:sub(#TAG_PREFIX + 1)
			if (IsTag(tag) and istable(data)) then
				placements[tag] = data
			end
		end
	end

	ix.quest.escortPlacements = placements
	RestoreEscorts()
end

function PLUGIN:PostCleanupMap()
	RestoreEscorts()
end

function ix.quest.PlaceEscort(client, tag, model, speed)
	if (!IsValid(client) or !client:IsAdmin()) then return end
	if (ix.quest.escortArchiveBlocked) then return client:NotifyLocalized("questEscortEditorIndeterminate") end
	if (!IsTag(tag)) then return client:NotifyLocalized("questEscortInvalidTag") end
	if (model and !IsModel(model)) then return client:NotifyLocalized("questEscortInvalidModel") end

	local trace = client:GetEyeTrace()
	if (!trace.HitWorld or trace.HitPos:DistToSqr(client:GetPos()) > MAX_COMMAND_REACH * MAX_COMMAND_REACH) then
		return client:NotifyLocalized("questEscortAimAtGround")
	end

	local previous = ix.quest.escortPlacements[tag] or {}
	if (previous.track) then return client:NotifyLocalized("questEscortEditorUseEditor") end
	local current = ix.quest.escortEntities[tag]
	if (IsValid(current) and current.ixEscortClaim) then
		return client:NotifyLocalized("questEscortEditorBusy")
	end

	local data = {
		pos = trace.HitPos,
		ang = Angle(0, client:EyeAngles().y, 0),
		model = model or previous.model,
		speed = speed or previous.speed,
		decorations = previous.decorations
	}

	local candidate = ix.quest.BuildEscortEntity(tag, data)
	if (!IsValid(candidate)) then return client:NotifyLocalized("questEscortCannotPlace") end

	local committed, reason = ix.quest.CommitEscortPlacement(tag, data)
	if (!committed) then
		candidate:Remove()

		return client:NotifyLocalized(reason)
	end

	ix.quest.InstallEscortEntity(tag, candidate)
	client:NotifyLocalized("questEscortPlaced", tag)
end

function ix.quest.DecorateEscort(client, tag, mode, asset)
	if (!IsValid(client) or !client:IsAdmin()) then return end
	if (ix.quest.escortArchiveBlocked) then return client:NotifyLocalized("questEscortEditorIndeterminate") end

	local data = IsTag(tag) and ix.quest.escortPlacements[tag]
	local entity = data and ix.quest.escortEntities[tag]
	if (!IsValid(entity)) then return client:NotifyLocalized("questEscortNotFound") end
	if (data.track) then return client:NotifyLocalized("questEscortEditorUseEditor") end
	if (entity.ixEscortClaim) then return client:NotifyLocalized("questEscortEditorBusy") end

	data = table.Copy(data)

	if (mode == "clear") then
		data.decorations = nil
		local committed, reason = ix.quest.CommitEscortPlacement(tag, data)
		if (!committed) then return client:NotifyLocalized(reason) end

		entity:ClearDecorations()

		return client:NotifyLocalized("questEscortCleared", tag)
	end

	local decoration = {mode = mode, asset = asset, offset = ZERO_OFFSET}
	if (!IsDecoration(decoration)) then return client:NotifyLocalized("questEscortInvalidDecoration") end

	local decorations = data.decorations or {}
	if (#decorations >= MAX_DECORATIONS) then return client:NotifyLocalized("questEscortDecorationLimit") end

	if (mode != "merge") then
		local trace = client:GetEyeTrace()
		if (trace.Entity != entity or trace.HitPos:DistToSqr(client:GetPos()) > MAX_COMMAND_REACH * MAX_COMMAND_REACH) then
			return client:NotifyLocalized("questEscortAimAtLoader")
		end

		decoration.offset = entity:WorldToLocal(trace.HitPos)
	end

	local added, child = entity:AddDecoration(decoration)
	if (!added) then return client:NotifyLocalized("questEscortInvalidDecoration") end

	decorations[#decorations + 1] = decoration
	data.decorations = decorations

	local committed, reason = ix.quest.CommitEscortPlacement(tag, data)
	if (!committed) then
		entity:RemoveDecoration(child)

		return client:NotifyLocalized(reason)
	end

	client:NotifyLocalized("questEscortDecorated", tag)
end

function ix.quest.ManageEscort(client, tag, operation)
	if (!IsValid(client) or !client:IsAdmin()) then return end
	if (ix.quest.escortArchiveBlocked) then return client:NotifyLocalized("questEscortEditorIndeterminate") end

	local data = IsTag(tag) and ix.quest.escortPlacements[tag]
	if (!data) then return client:NotifyLocalized("questEscortNotFound") end
	if (data.track) then return client:NotifyLocalized("questEscortEditorUseEditor") end
	local entity = ix.quest.escortEntities[tag]
	if (IsValid(entity) and entity.ixEscortClaim) then return client:NotifyLocalized("questEscortEditorBusy") end

	if (operation == "reset") then
		if (!IsValid(SpawnEscort(tag, data))) then return client:NotifyLocalized("questEscortCannotPlace") end

		return client:NotifyLocalized("questEscortPlaced", tag)
	end

	if (operation != "remove") then return client:NotifyLocalized("questEscortInvalidOperation") end
	local committed, reason = ix.quest.CommitEscortPlacement(tag, nil)
	if (!committed) then return client:NotifyLocalized(reason) end

	ix.quest.InstallEscortEntity(tag, nil)
	client:NotifyLocalized("questEscortRemoved", tag)
end
