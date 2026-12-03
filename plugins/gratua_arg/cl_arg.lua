local PLUGIN = PLUGIN
local ROOT_CLASS = "ixGCImperialTerminal"
local MENU_CLASS = "ixGCMainMenu"

local RETRY_DELAY = 1
local ANSWER_REPLY_TIMEOUT = 8.5
local restoringMenu = false

local function RefreshMenuMusic()
	local menu = ix.gui.characterMenu
	if (IsValid(menu) and menu.RefreshMusicPlayback) then menu:RefreshMusicPlayback() end
end

function PLUGIN:ShouldPlayGratuaCharacterMenuMusic()
	if (IsValid(ix.gui.argTerminal) or IsValid(ix.gui.argMonitor)) then return false end
end

local function Show(snapshot)
	local panel = ix.gui.argTerminal
	if (!IsValid(panel)) then
		panel = vgui.Create(ROOT_CLASS)
		ix.gui.argTerminal = panel
	end

	RefreshMenuMusic()
	panel:SetSnapshot(snapshot)
end

local function RetirePanel(panel)
	if (!IsValid(panel)) then return end

	panel.audioPhase = nil
	ix.arg.StopAudio(panel)

	panel:SetVisible(false)
	panel:Remove()
end

local function Close()
	RetirePanel(ix.gui.argTerminal)

	ix.gui.argTerminal = nil
	RefreshMenuMusic()
end

local function RestoreMenu(snapshot)
	if (!ix.arg.restoreOwed or snapshot.waitForPCS) then return end

	ix.arg.restoreOwed = nil
	if (!snapshot.restoreMenu or IsValid(ix.gui.characterMenu)) then return end

	restoringMenu = true
	vgui.Create(MENU_CLASS)
	restoringMenu = false
end

local function GetIntent(snapshot, text)
	if (snapshot.phase == "intro") then return "begin" end
	if (snapshot.phase == "lobby") then return "ready", !snapshot.isReady end
	if (snapshot.phase != "quiz" or !snapshot.canAnswer) then return end

	local answer = string.Trim(text)
	if (answer == "" or #text > ix.arg.MAX_ANSWER_BYTES or !utf8.len(answer)) then
		return nil, nil, "argAnswerInvalid"
	end

	return "answer", answer
end

function ix.arg.Submit(text)
	local snapshot = ix.arg.clientSnapshot
	if (!snapshot or RealTime() < (ix.arg.pendingUntil or 0)) then return end

	local action, value, errorKey = GetIntent(snapshot, text)
	if (!action) then return errorKey end

	local timeout = action == "answer" and ANSWER_REPLY_TIMEOUT or RETRY_DELAY
	ix.arg.pendingUntil = RealTime() + timeout
	netstream.Start("ixArgAction", action, snapshot.token, value)

	if (action == "answer") then return nil, value, ix.arg.pendingUntil end
end

function ix.arg.CanDiscoverPreview(client)
	return IsValid(client) and client:IsAdmin()
end

function ix.arg.ClosePreview()
	local snapshot = ix.arg.clientSnapshot
	if (snapshot and snapshot.preview) then netstream.Start("ixArgAction", "close", snapshot.previewID) end
end

local function CloseMonitor()
	RetirePanel(ix.gui.argMonitor)

	ix.gui.argMonitor = nil
end

function ix.arg.MonitorAction(panel, action)
	if (ix.gui.argMonitor != panel or !ix.arg.CanDiscoverPreview(LocalPlayer())) then return end

	netstream.Start("ixArgMonitorAction", action, panel.snapshot.monitorID)
end

netstream.Hook("ixArgMonitor", function(snapshot)
	local id = snapshot.monitorID
	local last = ix.arg.lastMonitorID or 0
	if (id < last) then return end

	if (snapshot.phase == "disabled" or !ix.arg.CanDiscoverPreview(LocalPlayer())) then
		ix.arg.lastMonitorID = id
		CloseMonitor()
		RefreshMenuMusic()
		return
	end

	local panel = ix.gui.argMonitor
	if (id > last) then
		CloseMonitor()
		ix.arg.lastMonitorID = id
		panel = vgui.Create(ROOT_CLASS)
		ix.gui.argMonitor = panel
	end

	if (IsValid(panel)) then
		RefreshMenuMusic()
		panel:SetSnapshot(snapshot)
	end
end)

function PLUGIN:ShouldShowGratuaCharacterMenu()
	if (restoringMenu or ix.arg.CanDiscoverPreview(LocalPlayer()) or !ix.config.Get("argEnabled", false)) then return end

	local snapshot = ix.arg.clientSnapshot
	if (snapshot and snapshot.phase == "playing") then return end

	ix.arg.restoreOwed = true
	Show(snapshot or {phase = "sync"})
	netstream.Start("ixArgSync")

	return false
end

netstream.Hook("ixArgState", function(snapshot)
	local previous = ix.arg.clientSnapshot
	if (!previous or previous.token != snapshot.token) then ix.arg.pendingUntil = nil end

	ix.arg.clientSnapshot = snapshot.phase != "disabled" and snapshot or nil

	if (snapshot.phase == "disabled") then
		Close()
		RestoreMenu(snapshot)
		return
	end

	CloseMonitor()
	if (snapshot.phase == "playing") then
		Close()
		return
	end

	if (!snapshot.preview) then
		ix.arg.restoreOwed = true
		ix.gratua.ReleaseCharacterMenu()
	end

	Show(snapshot)
end)
