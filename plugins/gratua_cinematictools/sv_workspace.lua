local WIRE = ix.cinematic.workspace.wire
local PRIVILEGE = "Helix - Manage Cinematics"
local states = {}
local lastDenied = setmetatable({}, {__mode = "k"})
local MAX_TRANSFERS = 8
local DENIAL_GAP = 0.25
local serial = 0

local function Match(client, generation, phase)
	local state = states[client]
	if (!state or state.serial != generation or state.phase != phase) then return end
	if (state.expires <= RealTime() or state.map != game.GetMap()) then return end

	return state
end

local function Start(client, token, phase)
	if (!IsValid(client) or !client:IsAdmin() or states[client]) then return end
	if (token and !WIRE.ValidToken(token)) then return end
	if (table.Count(states) >= MAX_TRANSFERS) then return end

	local now = RealTime()
	if ((lastDenied[client] or -DENIAL_GAP) + DENIAL_GAP > now) then return end

	serial = serial + 1
	states[client] = {
		serial = serial,
		token = token,
		phase = phase,
		expires = now + WIRE.TIMEOUT,
		map = game.GetMap()
	}
	return serial
end

local function Authorise(client, generation, phase, callback)
	CAMI.PlayerHasAccess(client, PRIVILEGE, function(allowed)
		if (!IsValid(client)) then return end

		local state = Match(client, generation, phase)
		if (!state) then return end

		local granted = allowed == true and client:IsAdmin()
		if (!granted) then lastDenied[client] = RealTime() end
		callback(client, state, granted)
	end)
end

function ix.cinematic.OpenWorkspace(client)
	local generation = Start(client, nil, "launch")
	if (!generation) then return end

	Authorise(client, generation, "launch", function(recipient, _, allowed)
		states[recipient] = nil
		if (allowed) then netstream.Start(recipient, "ixCineWorkspace") end
	end)
end

local function Finish(client, state, message, value)
	states[client] = nil
	netstream.Start(client, message, state.token, value)
end

local function ReadPayload(client, state, allowed)
	local store = ix.cinematic.store
	local data
	if (allowed) then
		if (state.id == false) then
			data = store.Index()
		else
			data = store.Get(state.id)
		end
	end

	local body = data and util.TableToJSON(data)
	if (!isstring(body) or !WIRE.ValidSize(#body)) then
		Finish(client, state, "ixCineWorkspacePayload", false)
		return
	end

	local token = state.token
	state.phase = "sending"
	state.pump = WIRE.Sender(body, function(index, chunk)
		netstream.Start(client, "ixCineWorkspaceData", token, index, chunk)
	end)
	netstream.Start(client, "ixCineWorkspacePayload", token, #body)
end

netstream.Hook("ixCineWorkspaceRead", function(client, token, id)
	if (!WIRE.ValidToken(token) or id != false and (!isstring(id) or #id > 128)) then return end

	local generation = Start(client, token, "reading")
	if (!generation) then return end

	states[client].id = id
	Authorise(client, generation, "reading", ReadPayload)
end)

local function AdmitUpload(client, state, allowed)
	if (!allowed) then
		Finish(client, state, "ixCineWorkspaceSaved", false)
		return
	end

	state.phase, state.next, state.parts = "uploading", 1, {}
	netstream.Start(client, "ixCineWorkspaceUploadReady", state.token)
end

netstream.Hook("ixCineWorkspaceUpload", function(client, token, bytes, createOnly)
	if (!WIRE.ValidToken(token) or !WIRE.ValidSize(bytes) or !isbool(createOnly)) then return end

	local generation = Start(client, token, "authorising")
	if (!generation) then return end

	states[client].bytes = bytes
	states[client].createOnly = createOnly
	Authorise(client, generation, "authorising", AdmitUpload)
end)

local function SaveBody(state)
	local timeline = ix.cinematic.timeline.FromJSON(state.body)
	if (!istable(timeline) or !isstring(timeline.uniqueID) or #timeline.uniqueID > 128) then return false end
	if (timeline.map != state.map and timeline.map != "nomap") then return false end
	if (!state.createOnly and !ix.cinematic.store.Get(timeline.uniqueID)) then return false end

	return ix.cinematic.store.Save(timeline, state.createOnly)
end

local function CommitUpload(client, state, allowed)
	local ok, id
	if (allowed) then ok, id = pcall(SaveBody, state) end

	Finish(client, state, "ixCineWorkspaceSaved", ok and id or false)
end

netstream.Hook("ixCineWorkspaceUploadData", function(client, token, index, chunk)
	local state = states[client]
	if (!state or state.token != token or !Match(client, state.serial, "uploading")) then return end

	local body = WIRE.Receive(state, index, chunk)
	if (body == nil) then return end
	if (body == false) then
		Finish(client, state, "ixCineWorkspaceSaved", false)
		return
	end

	state.phase, state.body = "committing", body
	Authorise(client, state.serial, "committing", CommitUpload)
end)

netstream.Hook("ixCineWorkspaceCancel", function(client, token)
	if (states[client] and states[client].token == token) then states[client] = nil end
end)

hook.Add("PlayerDisconnected", "ixCineWorkspaceTransport", function(client)
	states[client] = nil
	lastDenied[client] = nil
end)

timer.Create("ixCineWorkspaceTransport", WIRE.INTERVAL, 0, function()
	local now = RealTime()
	for client, state in pairs(states) do
		if (!IsValid(client) or state.expires <= now or state.map != game.GetMap()) then
			states[client] = nil
		elseif (state.pump and state.pump()) then
			states[client] = nil
		end
	end
end)
