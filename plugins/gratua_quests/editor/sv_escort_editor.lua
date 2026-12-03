local CLASS = "ix_quest_escort"
local MAX_TAG_LENGTH = 48
local MAX_ASSET_LENGTH = 192
local MAX_ATTACHMENTS = 8
local MAX_CAPTURES = 32
local MAX_ESCORTS = 128
local MAX_WIRE_BYTES = 24000
local MAP_BOUND = 16384
local CAPTURE_RANGE = 768
local MAX_REQUEST = 2147483647
local SESSION_LIFETIME = 1800
local OPEN_INTERVAL = 0.25
local ACTION_INTERVAL = 0.15
local OPEN = "ixEscortEditorOpen"
local RESULT = "ixEscortEditorResult"

ix.quest.escortEditorSerial = ix.quest.escortEditorSerial or 0

local sessions = setmetatable({}, {__mode = "k"})
local offers = setmetatable({}, {__mode = "k"})
local nextIntent = setmetatable({}, {__mode = "k"})
local nextOpen = setmetatable({}, {__mode = "k"})

local function Bounded(value, bound)
	return isnumber(value) and value == value and math.abs(value) <= bound
end

local function Position(pos)
	return isvector(pos) and Bounded(pos.x, MAP_BOUND) and Bounded(pos.y, MAP_BOUND) and Bounded(pos.z, MAP_BOUND)
end

local function Angles(ang)
	return isangle(ang) and Bounded(ang.p, 360) and Bounded(ang.y, 360) and Bounded(ang.r, 360)
end

local function PositiveInteger(value)
	return Bounded(value, MAX_REQUEST) and value > 0 and value % 1 == 0
end

local function AllowedTag(tag)
	return isstring(tag) and #tag <= MAX_TAG_LENGTH and tag:match("^[%w_%-]+$") != nil
end

local function AllowedModel(model)
	return isstring(model) and #model <= MAX_ASSET_LENGTH and model:match("^models/[^\\:%c]+%.mdl$")
		and !model:find("..", 1, true) and util.IsValidModel(model)
end

local function DenseLength(data, limit)
	if (!istable(data)) then return end

	local count = 0
	for key in pairs(data) do
		count = count + 1
		if (count > limit or !PositiveInteger(key) or key > limit) then return end
	end

	for index = 1, count do
		if (data[index] == nil) then return end
	end

	return count
end

local function Canonical(payload, known)
	if (!istable(payload) or !AllowedTag(payload.tag)) then return nil, "questEscortInvalidTag" end
	if (known and payload.tag != known) then return nil, "questEscortEditorStale" end

	local stored = scripted_ents.GetStored(CLASS)
	if (!stored) then return nil, "questEscortCannotPlace" end

	local defaults = stored.t
	local model = payload.model == nil and defaults.DefaultModel or payload.model
	if (!AllowedModel(model)) then return nil, "questEscortInvalidModel" end

	local track, start
	if (payload.track != nil) then
		local route, reason = ix.meta.escortTrack:New(payload.track)
		if (!route) then return nil, reason or "questEscortEditorInvalidTrack" end

		track = {}
		for index, knot in ipairs(payload.track) do
			track[index] = {pos = knot.pos, inOffset = knot.inOffset, outOffset = knot.outOffset}
		end

		start = route:Sample(0)
	end

	local pos, ang = start or payload.pos, payload.ang
	if (!Position(pos) or !Angles(ang)) then return nil, "questEscortCannotPlace" end

	local speed = payload.speed or defaults.DefaultSpeed
	local yaw = payload.yawOffset or 0
	if (!Bounded(speed, defaults.EscortMaxSpeed) or speed < defaults.EscortMinSpeed or !Bounded(yaw, 360)) then
		return nil, "questEscortEditorInvalidMotion"
	end

	local clean = {pos = pos, ang = ang, model = model, speed = speed, yawOffset = yaw, track = track}

	if (payload.decorations != nil) then
		local count = DenseLength(payload.decorations, MAX_ATTACHMENTS)
		if (!count) then return nil, "questEscortInvalidDecoration" end

		clean.decorations = {}
		for index = 1, count do
			local attachment = ix.quest.SanitizeEscortAttachment(payload.decorations[index])
			if (!attachment) then return nil, "questEscortInvalidDecoration" end

			clean.decorations[index] = attachment
		end
	end

	return clean
end

local function CanManage(client)
	return IsValid(client) and client:IsAdmin()
end

local function TagAt(index)
	local entity = Entity(index)
	if (!IsValid(entity) or entity:GetClass() != CLASS) then return end

	local tag = entity.ixEscortTag
	if (AllowedTag(tag) and ix.quest.escortEntities[tag] == entity) then return tag end
end

local function GetTags()
	local tags = {}
	for tag in pairs(ix.quest.escortPlacements) do
		tags[#tags + 1] = tag
	end

	table.sort(tags)

	return tags
end

function ix.quest.OpenEscortEditor(client)
	if (!CanManage(client)) then return end
	local now = CurTime()
	if ((nextIntent[client] or 0) > now) then return end

	nextIntent[client] = now + OPEN_INTERVAL
	netstream.Start(client, "ixEscortEditorIntent")
end

local function RejectOpen(client, request, reason)
	netstream.Start(client, OPEN, false, reason, false, false, request)
end

local function OpenEditor(client, target, request)
	if (!CanManage(client) or !PositiveInteger(request)) then return end
	local now = CurTime()
	if ((nextOpen[client] or 0) > now) then return RejectOpen(client, request, "questEscortEditorWait") end

	nextOpen[client] = now + OPEN_INTERVAL
	if (PositiveInteger(target)) then
		target = TagAt(target)
		if (!target) then return RejectOpen(client, request, "questEscortNotFound") end
	end

	local tag = target != "" and target
	local definition = AllowedTag(tag) and ix.quest.escortPlacements[tag] or nil
	if (target != "" and !definition) then return RejectOpen(client, request, "questEscortNotFound") end

	ix.quest.escortEditorSerial = ix.quest.escortEditorSerial + 1
	local session = {
		token = ix.quest.escortEditorSerial,
		openRequest = request,
		map = game.GetMap(),
		tag = definition and tag or nil,
		definition = definition,
		entity = definition and ix.quest.escortEntities[tag] or nil,
		captures = {},
		captureOrder = {},
		expires = now + SESSION_LIFETIME,
		lastRequest = 0,
		nextRequest = 0
	}
	local tags = ix.quest.GetEscortTags()
	local reply = {session.token, session.tag or "", tags, definition or false, request}
	if (#pon.encode(reply) > MAX_WIRE_BYTES) then
		return RejectOpen(client, request, "questEscortEditorTooLarge")
	end

	offers[client] = session
	netstream.Start(client, OPEN, unpack(reply))
end

local function AcceptOpen(client, token, request, now)
	local offer = offers[client]
	if (!offer or offer.token != token or offer.openRequest != request) then return end

	offers[client] = nil
	if (offer.expires < now or offer.map != game.GetMap()) then return end

	offer.openRequest = nil
	sessions[client] = offer
end

local function MatchesCapture(client, capture)
	if (!capture or !IsValid(capture.source)) then return false end

	local current = ix.quest.CaptureEscortProp(client, capture.source, capture.pos, capture.ang)

	return current and ix.quest.EscortDataEqual(capture.data, current)
end

local function ReplacementSources(client, session, pending, clean)
	local sources, captures, seen = {}, {}, {}
	for index, attachment in ipairs(pending or {}) do
		if (attachment.removeSource != true) then continue end

		local ticket = attachment.captureTicket
		local capture = PositiveInteger(ticket) and session.captures[ticket]
		if (!MatchesCapture(client, capture) or seen[capture.source]) then return end

		local child = clean[index]
		if (child.mode != "prop" or child.asset != capture.data.asset) then return end

		seen[capture.source] = true
		sources[#sources + 1] = capture.source
		captures[#captures + 1] = capture
	end

	return sources, captures
end

local function Save(client, session, payload)
	local clean, reason = Canonical(payload, session.tag)
	if (!clean) then return false, reason end

	local tag = payload.tag
	if (!session.tag and ix.quest.escortPlacements[tag]) then return false, "questEscortEditorStale" end
	if (!session.tag and #ix.quest.GetEscortTags() >= MAX_ESCORTS) then return false, "questEscortEditorTooLarge" end
	if (#pon.encode({clean}) > MAX_WIRE_BYTES) then return false, "questEscortEditorTooLarge" end

	local sources, captures = ReplacementSources(client, session, payload.decorations, clean.decorations)
	if (!sources) then return false, "questEscortEditorSourceChanged" end

	local entity = ix.quest.BuildEscortEntity(tag, clean, true, sources)
	if (!IsValid(entity)) then return false, "questEscortCannotPlace" end

	for _, capture in ipairs(captures) do
		if (MatchesCapture(client, capture)) then continue end

		entity:Remove()

		return false, "questEscortEditorSourceChanged"
	end

	if (ix.quest.escortPlacements[tag] != session.definition or ix.quest.escortEntities[tag] != session.entity) then
		entity:Remove()

		return false, "questEscortEditorStale"
	end

	if (IsValid(session.entity) and session.entity.ixEscortClaim) then
		entity:Remove()

		return false, "questEscortEditorBusy"
	end

	local committed, failure = ix.quest.CommitEscortPlacement(tag, clean)
	if (!committed) then
		entity:Remove()

		return false, failure
	end

	ix.quest.InstallEscortEntity(tag, entity)
	session.tag, session.definition, session.entity = tag, clean, entity
	local retained = false
	for _, capture in ipairs(captures) do
		if (MatchesCapture(client, capture)) then
			capture.source:Remove()
		else
			retained = true
		end
	end

	if (retained) then client:NotifyLocalized("questEscortEditorSourceRetained") end

	ix.log.Add(client, "escortEdit", tag)

	return true, clean
end

local function Capture(client, session, payload)
	if (!istable(payload) or !PositiveInteger(payload.entity) or !Position(payload.pos) or !Angles(payload.ang)) then
		return false, "questEscortInvalidDecoration"
	end

	if (client:GetPos():DistToSqr(payload.pos) > CAPTURE_RANGE * CAPTURE_RANGE) then
		return false, "questEscortInvalidDecoration"
	end

	local source = Entity(payload.entity)
	local decoration = ix.quest.CaptureEscortProp(client, source, payload.pos, payload.ang)
	if (!decoration) then
		local effect = ix.quest.CaptureEscortEffect(client, source, payload.pos, payload.ang)
		if (!effect) then return false, "questEscortInvalidDecoration" end

		return true, effect
	end

	local ticket = session.lastRequest
	local order = session.captureOrder
	if (#order >= MAX_CAPTURES) then session.captures[ table.remove(order, 1) ] = nil end
	order[#order + 1] = ticket
	session.captures[ticket] = {source = source, pos = payload.pos, ang = payload.ang, data = decoration}
	decoration = table.Copy(decoration)
	decoration.captureTicket = ticket

	return true, decoration
end

local function Edit(client, session, operation, payload)
	local tag = session.tag
	local entity = tag and ix.quest.escortEntities[tag]
	if (tag and (ix.quest.escortPlacements[tag] != session.definition or entity != session.entity)) then
		return false, "questEscortEditorStale"
	end

	if (operation == "capture") then return Capture(client, session, payload) end
	if (ix.quest.escortArchiveBlocked) then return false, "questEscortEditorIndeterminate" end
	if (IsValid(entity) and entity.ixEscortClaim) then return false, "questEscortEditorBusy" end
	if (operation == "save") then return Save(client, session, payload) end
	if (!tag) then return false, "questEscortNotFound" end

	if (operation == "reset") then
		local replacement = ix.quest.BuildEscortEntity(tag, session.definition)
		if (!IsValid(replacement)) then return false, "questEscortCannotPlace" end

		ix.quest.InstallEscortEntity(tag, replacement)
		session.entity = replacement

		return true, session.definition
	end

	if (operation == "delete") then
		local committed, reason = ix.quest.CommitEscortPlacement(tag, nil)
		if (!committed) then return false, reason end

		ix.quest.InstallEscortEntity(tag, nil)
		session.tag, session.definition, session.entity = nil, nil, nil
		ix.log.Add(client, "escortEdit", tag)

		return true, ix.quest.GetEscortTags()
	end

	return false, "questEscortEditorInvalidOperation"
end

netstream.Hook(OPEN, OpenEditor)

netstream.Hook("ixEscortEditorAction", function(client, token, request, operation, payload)
	if (!CanManage(client)) then
		if (client) then
			sessions[client] = nil
			offers[client] = nil
		end

		return
	end

	local now = CurTime()
	if (operation == "accept") then return AcceptOpen(client, token, request, now) end

	local session = sessions[client]
	if (!session or session.token != token or !PositiveInteger(request) or request <= session.lastRequest) then
		return
	end

	if (operation == "close") then
		sessions[client] = nil

		return
	end

	if (!isstring(operation) or #operation > MAX_TAG_LENGTH) then return end
	if (session.expires < now or session.map != game.GetMap()) then
		sessions[client] = nil
		netstream.Start(client, RESULT, token, request, operation, false, "questEscortEditorStale")

		return
	end

	session.lastRequest = request
	if (session.nextRequest > now) then
		netstream.Start(client, RESULT, token, request, operation, false, "questEscortEditorWait")

		return
	end

	session.nextRequest = now + ACTION_INTERVAL
	session.expires = now + SESSION_LIFETIME
	local ok, data = Edit(client, session, operation, payload)
	netstream.Start(client, RESULT, token, request, operation, ok, data)
end)

ix.log.AddType("escortEdit", function(client, tag)
	return string.format("%s edited quest escort '%s'.", client:Name(), tag)
end)
