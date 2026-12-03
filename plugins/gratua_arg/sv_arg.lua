local PLUGIN = PLUGIN
local TIMER = "ixArgAdvance"
local STEP_INTERVAL = 0.25
local ACTION_INTERVAL = 0.4
local SYNC_INTERVAL = 1
local GATE_PRIORITY = 2000
local DEFAULT_REQUIRED = 2
local ASSIGNMENT_TIMEOUT = 30
local STEAM_ID64_LENGTH = 17

ix.arg.players = ix.arg.players or {}
ix.arg.previews = ix.arg.previews or {}
ix.arg.nextSync = ix.arg.nextSync or {}
ix.arg.monitors = ix.arg.monitors or {}
ix.arg.monitorRevision = ix.arg.monitorRevision or 0
ix.arg.roomRevision = ix.arg.roomRevision or 0

local function Enabled()
	return ix.config.Get("argEnabled", false) == true
end

local function IsParticipant(client)
	return IsValid(client) and client:IsPlayer() and !client:IsBot() and client.ixLoaded == true
end

function ix.arg.HasPreviewAccess(client)
	return IsParticipant(client) and client:IsAdmin()
end

local function IsInLaunch(client)
	local launch = ix.arg.launch
	return launch and launch.run.outcome[client] != nil
end

local function CanPreview(client)
	return ix.arg.HasPreviewAccess(client) and client:GetCharacter() != nil and !IsInLaunch(client)
end

local function Required()
	local count = ix.config.Get("argReadyRequired", DEFAULT_REQUIRED)
	if (type(count) != "number" or count != count) then count = DEFAULT_REQUIRED end

	return math.Clamp(math.floor(count), 1, game.MaxPlayers())
end

local function BuildRoom(excluded)
	local roster, ready = {}, {}

	for _, client in ipairs(player.GetHumans()) do
		if (client == excluded or !IsValid(client)) then continue end

		local state = ix.arg.players[client]
		local staff = client:IsAdmin() and !IsInLaunch(client)
		local phase = staff and "staff" or (state and state.phase or "intro")
		local isReady = phase == "lobby" and state.ready and IsParticipant(client)
		if (phase == "boot" or phase == "quiz" or phase == "ending" or phase == "exit") then phase = "testing" end

		roster[#roster + 1] = {
			name = client:SteamName(),
			status = isReady and "ready" or phase
		}

		if (isReady) then ready[#ready + 1] = client end
	end

	return roster, ready
end

local function FindLaunch()
	local pcs = ix.pcs
	if (pcs and pcs.currentSession) then return "argLaunchInProgress" end

	local sessionID = string.Trim(ix.config.Get("argPCSSession", ""))
	local episode = pcs and pcs.sessions and pcs.sessions[sessionID]
	if (!episode or !pcs.StartSession) then return "argLaunchMissingSession" end

	local sceneID = string.Trim(ix.config.Get("argOpeningScene", ""))
	if (sceneID == "") then return nil, episode end

	local cine = ix.cinematic
	local scene = cine and cine.store and cine.store.Get(sceneID)
	if (!scene or !cine.session or cine.session.Duration(scene) <= 0) then return "argLaunchMissingScene" end
	if (cine.session.active[sceneID]) then return "argLaunchSceneBusy" end

	return nil, episode, scene
end

local function SendState(client, roster, count, roomStatus)
	local state = ix.arg.players[client]
	local snapshot = state and state:Snapshot(true) or {phase = "disabled"}

	if (!state) then
		local launch = ix.arg.launch
		local inPCS = launch and launch.run.outcome[client]
		snapshot.waitForPCS = inPCS != nil
		snapshot.restoreMenu = !inPCS and !client:GetCharacter()
	end

	if (state and state.phase == "lobby") then
		snapshot.roster = roster
		snapshot.ready = count
		snapshot.required = Required()
		snapshot.roomStatus = roomStatus
	end

	netstream.Start(client, "ixArgState", snapshot)
end

local function SendPreview(client, state)
	local snapshot = state:Snapshot(true)
	snapshot.preview = true
	snapshot.previewID = state.previewID

	if (state.phase == "lobby") then
		snapshot.ready = state.ready and 1 or 0
		snapshot.required = Required()
		snapshot.roomStatus = "argPreviewRoom"
		snapshot.roster = {{name = client:SteamName(), status = state.ready and "ready" or "lobby"}}
	end

	netstream.Start(client, "ixArgState", snapshot)
end

local function SendCurrent(client)
	local state = ix.arg.players[client]
	if (!state or state.phase != "lobby") then
		SendState(client)
		return
	end

	local roster, ready = BuildRoom()
	SendState(client, roster, #ready, ix.arg.roomStatus)
end

local function PublishRoom(roster, count)
	ix.arg.roomRevision = ix.arg.roomRevision + 1
	for client, state in pairs(ix.arg.players) do
		if (IsParticipant(client) and !client:IsAdmin() and state.phase == "lobby") then
			SendState(client, roster, count, ix.arg.roomStatus)
		end
	end
end

local function CanMonitor(client)
	return ix.arg.HasPreviewAccess(client) and Enabled() and !ix.arg.previews[client] and !IsInLaunch(client)
end

local function CanWatch(target)
	return IsParticipant(target) and ix.arg.players[target] and (!target:IsAdmin() or IsInLaunch(target))
end

local function CloseMonitor(client)
	local watch = ix.arg.monitors[client]
	if (!watch) then return end

	ix.arg.monitors[client] = nil
	if (!IsParticipant(client)) then return end

	netstream.Start(client, "ixArgMonitor", {
		phase = "disabled",
		monitorID = watch.id
	})
end

local function SendMonitor(client, watch)
	local target = watch.target
	if (!CanMonitor(client) or (target and !CanWatch(target))) then
		CloseMonitor(client)
		return
	end

	local state = target and ix.arg.players[target]
	local room = !state or state.phase == "lobby"
	local token = state and state.token or 0
	local roomRevision = room and ix.arg.roomRevision or nil

	if (watch.token == token and watch.roomRevision == roomRevision) then return end

	local snapshot = state and state:Snapshot() or {phase = "lobby", token = token}
	snapshot.monitorID = watch.id
	if (state) then
		snapshot.subject = target:SteamName()
		snapshot.bootAt = state.bootAt
		snapshot.transcript = state.transcript and table.Copy(state.transcript)
	end

	if (room) then
		local roster, ready = BuildRoom()
		snapshot.roster = roster
		snapshot.ready = #ready
		snapshot.required = Required()
		snapshot.roomStatus = ix.arg.roomStatus
	end

	watch.token = token
	watch.roomRevision = roomRevision

	netstream.Start(client, "ixArgMonitor", snapshot)
end

local function ResolveMonitorTarget(name)
	local named
	for _, candidate in ipairs(player.GetHumans()) do
		if (candidate:SteamID64() == name or candidate:SteamID() == name) then return candidate end

		if (!named and candidate:SteamName() == name) then named = candidate end
	end

	local isSteamID = name:match("^STEAM_%d+:%d+:%d+$")
	local isSteamID64 = #name == STEAM_ID64_LENGTH and name:match("^%d+$")
	if (isSteamID or isSteamID64) then return end

	return named or ix.util.FindPlayer(name)
end

function ix.arg.OpenMonitor(client, name)
	if (!ix.arg.HasPreviewAccess(client)) then return "@argNoAccess" end
	if (!Enabled()) then return "@argMonitorDisabled" end
	if (!CanMonitor(client)) then return "@argMonitorBusy" end

	name = string.Trim(name or "")
	local target
	if (name != "") then
		target = ResolveMonitorTarget(name)
		if (!CanWatch(target)) then return "@argMonitorMissing" end
	end

	ix.arg.monitorRevision = ix.arg.monitorRevision + 1
	local watch = {id = ix.arg.monitorRevision, target = target}
	ix.arg.monitors[client] = watch

	SendMonitor(client, watch)
end

netstream.Hook("ixArgMonitorAction", function(client, action, id)
	local watch = ix.arg.monitors[client]
	if (!watch or watch.id != id or !CanMonitor(client)) then return end

	if (action == "close") then
		CloseMonitor(client)
	elseif (action == "room" and watch.target) then
		ix.arg.OpenMonitor(client)
	end
end)

local function StopOpening(launch)
	local live = launch.opening
	local cine = ix.cinematic and ix.cinematic.session
	if (!live or !cine or !rawequal(cine.active[live.uniqueID], live)) then return end

	local ok, err = pcall(cine.Stop, live.uniqueID)
	if (!ok) then ErrorNoHalt("[Gra'tua ARG] Opening cleanup: "..tostring(err).."\n") end
end

local function ReturnToRoom(launch)
	ix.arg.launch = nil
	StopOpening(launch)

	for _, client in ipairs(launch.run.audience) do
		if (!IsParticipant(client)) then continue end

		local state = ix.arg.players[client]
		if (state and (state.phase == "playing" or state.phase == "launching")) then
			state:Enter("lobby", nil, nil, launch.failure)
		elseif (!Enabled()) then
			SendState(client)
		end
	end

	ix.arg.rosterDirty = true
end

local function Launch(episode, audience, scene)
	local ok, started = pcall(ix.pcs.StartSession, ix.pcs, episode, audience)
	if (!ok) then ErrorNoHalt("[Gra'tua ARG] PCS start: "..tostring(started).."\n") end
	if (!ok or started != true) then return end

	local run = ix.pcs.assignmentRun
	ix.arg.launch = {
		run = run,
		scene = scene,
		required = Required(),
		expires = RealTime() + ASSIGNMENT_TIMEOUT
	}

	for _, client in ipairs(run.audience) do
		local state = ix.arg.players[client]
		if (!IsParticipant(client) or !state or state.phase != "lobby") then continue end

		state:Enter("launching")
		SendState(client)
	end

	return true
end

local function StartOpening(launch, audience)
	local scene = launch.scene
	if (!scene) then return end

	local cine = ix.cinematic and ix.cinematic.session
	if (!cine) then return "argLaunchMissingScene" end
	if (cine.active[scene.uniqueID]) then return "argLaunchSceneBusy" end

	local success, live = pcall(cine.Start, scene, audience)
	if (success and live) then
		if (ix.arg.launch == launch) then
			launch.opening = live
		else
			StopOpening({opening = live})
		end
	else
		ErrorNoHalt("[Gra'tua ARG] Opening scene did not start: "..tostring(scene.uniqueID).."\n")
		return "argLaunchFailed"
	end
end

local function AdvanceLaunch(excluded)
	local launch = ix.arg.launch
	if (!launch) then return end

	local run = launch.run
	if (!ix.pcs or ix.pcs.assignmentRun != run) then
		ReturnToRoom(launch)
		return
	end

	if (launch.started or run.ending) then return end

	local audience = {}
	local pending = false
	local failed = false
	local assigned = false

	for _, client in ipairs(run.audience) do
		if (client == excluded or !IsParticipant(client)) then continue end

		local outcome = run.outcome[client]
		if (outcome == "pending") then
			pending = true
		elseif (outcome == "assigned" or outcome == "observing") then
			audience[#audience + 1] = client
			assigned = assigned or outcome == "assigned"
		else
			failed = true
		end
	end

	if (!failed and pending and RealTime() < launch.expires) then return end
	if (failed or pending or !assigned or #audience < launch.required) then
		launch.failure = "argAssignmentFailed"
	else
		launch.failure = StartOpening(launch, audience)
	end

	if (ix.arg.launch != launch) then return end
	if (launch.failure) then
		ix.pcs:EndSession()
		return
	end

	launch.started = true
	for _, client in ipairs(audience) do
		local state = ix.arg.players[client]
		if (!state or state.phase != "launching") then continue end

		state:Enter("playing")
		SendState(client)
	end

	ix.arg.rosterDirty = true
end

local function RefreshRoom(excluded, dirty)
	local status, episode, scene = FindLaunch()
	status = status or ix.arg.launchFailed
	local roster, ready = BuildRoom(excluded)

	if (!status and #ready >= Required()) then
		if (Launch(episode, ready, scene)) then
			status = "argLaunchInProgress"
			roster, ready = BuildRoom(excluded)
		else
			status = "argLaunchFailed"
			ix.arg.launchFailed = status
		end

		dirty = true
	end

	if (dirty or status != ix.arg.roomStatus) then
		ix.arg.roomStatus = status
		PublishRoom(roster, #ready)
	end
end

local function GetState(client)
	local state = ix.arg.players[client]
	if (!state) then
		state = ix.meta.argPlayer:New()
		ix.arg.players[client] = state

		local launch = ix.arg.launch
		if (launch and launch.run.outcome[client]) then
			state:Enter(launch.started and "playing" or "launching")
		elseif (ix.arg.passedAt) then
			state:SyncPassedRun(ix.arg.passedAt, CurTime())
		end
	end

	return state
end

local function PublishPass(winner, state)
	if (ix.arg.passedAt) then return end

	ix.arg.passedAt = state.at

	for _, client in ipairs(player.GetHumans()) do
		if (!IsParticipant(client) or client:IsAdmin()) then continue end

		local peer = ix.arg.players[client]
		if (!peer) then
			GetState(client)
		elseif (client != winner) then
			peer:SyncPassedRun(state.at, state.at)
		end

		SendState(client)
	end

	ix.arg.rosterDirty = true
end

local function ClosePreview(client)
	ix.arg.previews[client] = nil
	if (!IsParticipant(client)) then return end

	if (Enabled() and !client:IsAdmin()) then
		GetState(client)
		ix.arg.rosterDirty = true
	end

	SendCurrent(client)
end

local function Tick()
	AdvanceLaunch()
	local now = CurTime()

	for client, state in pairs(ix.arg.previews) do
		if (!CanPreview(client)) then
			ClosePreview(client)
		elseif (state:Advance(now)) then
			SendPreview(client, state)
		end
	end

	if (!Enabled()) then
		if (!ix.arg.launch and !next(ix.arg.previews)) then timer.Remove(TIMER) end
		return
	end

	local dirty = ix.arg.rosterDirty
	ix.arg.rosterDirty = nil

	for _, client in ipairs(player.GetHumans()) do
		if (!IsParticipant(client)) then continue end

		local state = ix.arg.players[client]
		if (client:IsAdmin() and !IsInLaunch(client)) then
			if (state) then
				ix.arg.players[client] = nil
				if (!ix.arg.previews[client]) then SendState(client) end
				dirty = true
			end

			continue
		end

		if (!state) then
			state = GetState(client)
			if (state.phase != "lobby") then SendState(client) end
			dirty = true
			continue
		end

		if (!state:Advance(now)) then continue end
		if (state.phase == "lobby") then
			dirty = true
		elseif (state.phase == "ending") then
			PublishPass(client, state)
		else
			SendState(client)
		end
	end

	RefreshRoom(nil, dirty)
	for client, watch in pairs(ix.arg.monitors) do SendMonitor(client, watch) end
end

function ix.arg.TogglePreview(client)
	if (!ix.arg.HasPreviewAccess(client)) then return "@noPerm" end

	if (ix.arg.previews[client]) then
		ClosePreview(client)
		return
	end

	if (!client:GetCharacter()) then return "@argPreviewNeedsCharacter" end
	if (IsInLaunch(client)) then return "@argPreviewBusy" end

	CloseMonitor(client)
	local state = ix.meta.argPlayer:New(true)
	ix.arg.previews[client] = state
	if (!timer.Exists(TIMER)) then timer.Create(TIMER, STEP_INTERVAL, 0, Tick) end

	SendPreview(client, state)
end

function ix.arg.RefreshConfig()
	ix.arg.launchFailed = nil

	if (!Enabled()) then
		if (!ix.arg.launch and !next(ix.arg.previews)) then timer.Remove(TIMER) end
		ix.arg.players = {}
		ix.arg.passedAt = nil
		ix.arg.nextSync = {}
		ix.arg.roomStatus = nil

		for client in pairs(ix.arg.monitors) do CloseMonitor(client) end

		for _, client in ipairs(player.GetHumans()) do
			if (IsParticipant(client) and !ix.arg.previews[client]) then SendState(client) end
		end

		return
	end

	timer.Create(TIMER, STEP_INTERVAL, 0, Tick)

	for _, client in ipairs(player.GetHumans()) do
		if (IsParticipant(client) and (!client:IsAdmin() or IsInLaunch(client)) and !ix.arg.players[client]) then
			local state = GetState(client)
			if (state.phase != "lobby") then SendState(client) end
		end
	end

	RefreshRoom(nil, true)
end

netstream.Hook("ixArgSync", function(client)
	if (!IsParticipant(client)) then return end

	local now = RealTime()
	if ((ix.arg.nextSync[client] or 0) > now) then return end

	ix.arg.nextSync[client] = now + SYNC_INTERVAL

	local preview = ix.arg.previews[client]
	if (preview and CanPreview(client)) then
		SendPreview(client, preview)
		return
	end

	if (Enabled() and (!client:IsAdmin() or IsInLaunch(client)) and !ix.arg.players[client]) then
		GetState(client)
		ix.arg.rosterDirty = true
	end

	SendCurrent(client)
end)

netstream.Hook("ixArgAction", function(client, action, token, value)
	if (!IsParticipant(client)) then return end

	local preview = CanPreview(client) and ix.arg.previews[client]
	local state = preview or (Enabled() and !client:IsAdmin() and ix.arg.players[client])
	if (!state) then return end

	if (action == "close") then
		if (preview and token == preview.previewID) then ClosePreview(client) end
		return
	end

	local now = RealTime()
	if ((state.nextAction or 0) > now) then return end

	state.nextAction = now + ACTION_INTERVAL
	if (token != state.token) then return end

	if (action == "answer") then
		state:QueueAnswer(value)
		return
	end

	local previous = state.phase
	if (!state:HandleAction(action, value)) then return end

	if (preview) then
		SendPreview(client, preview)
	elseif (state.phase == "lobby") then
		ix.arg.launchFailed = nil
		RefreshRoom(nil, true)
	else
		SendState(client)
		if (previous == "intro") then RefreshRoom(nil, true) end
	end
end)

function PLUGIN:OnLoaded()
	if (Enabled()) then
		ix.arg.RefreshConfig()
	elseif (next(ix.arg.previews) or ix.arg.launch) then
		timer.Create(TIMER, STEP_INTERVAL, 0, Tick)
	end
end

function PLUGIN:InitializedConfig()
	if (Enabled()) then ix.arg.RefreshConfig() end
end

function PLUGIN:GratuaPCSRunEnding(run)
	local launch = ix.arg.launch
	if (launch and launch.run == run) then StopOpening(launch) end
end

function PLUGIN:GratuaPCSRunEnded(run)
	local launch = ix.arg.launch
	if (launch and launch.run == run) then ReturnToRoom(launch) end
end

function PLUGIN:GetHookCallPriority(name)
	if (name == "CanPlayerUseCharacter" or name == "CanPlayerCreateCharacter") then return GATE_PRIORITY end
end

function PLUGIN:CanPlayerUseCharacter(client)
	if (Enabled() and !client:IsAdmin()) then return false, "@argCharacterLocked" end
end

function PLUGIN:CanPlayerCreateCharacter(client)
	if (Enabled() and !client:IsAdmin()) then return false, "argCharacterLocked" end
end

function PLUGIN:PlayerInitialSpawn()
	if (Enabled()) then ix.arg.rosterDirty = true end
end

function PLUGIN:PlayerDisconnected(client)
	ix.arg.players[client] = nil
	ix.arg.previews[client] = nil
	ix.arg.nextSync[client] = nil
	ix.arg.monitors[client] = nil
	for watcher, watch in pairs(ix.arg.monitors) do
		if (watch.target == client) then CloseMonitor(watcher) end
	end

	AdvanceLaunch(client)
	if (Enabled()) then RefreshRoom(client, true) end
end
