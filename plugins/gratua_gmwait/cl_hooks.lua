local PLUGIN = PLUGIN

local TOGGLE_KEY = KEY_RBRACKET
local REFRESH_RATE = 0.25
local REQUEST_TIMER = "ixGMWaitRequest"
local REQUEST_INTERVAL = 3

local function ArmRequest()
	ix.gmwait.bSynced = false

	timer.Create(REQUEST_TIMER, REQUEST_INTERVAL, 0, function()
		if (ix.gmwait.bSynced) then
			return timer.Remove(REQUEST_TIMER)
		end

		ix.gmwait.RequestState()
	end)
end

netstream.Hook("ixGMWaitStart", function(faction)
	ix.gmwait.bSynced = true

	ix.gmwait:Start(faction)
end)

netstream.Hook("ixGMWaitEnd", function()
	ix.gmwait.bSynced = true

	ix.gmwait:Stop()
end)

netstream.Hook("ixGMWaitSetHidden", function(bHidden)
	ix.gmwait.ApplyHidden(bHidden)
end)

function PLUGIN:CharacterLoaded(character)
	ArmRequest()

	ix.gmwait.Refresh()
end

ArmRequest()

local function IsTyping()
	if (gui.IsConsoleVisible()) then return true end

	local chat = ix.gui.chat

	if (IsValid(chat) and chat.GetActive and chat:GetActive()) then return true end

	local focus = vgui.GetKeyboardFocus()

	return IsValid(focus) and isfunction(focus.AllowInput)
end

local bWasDown = false
local nextRefresh = 0

function PLUGIN:Think()
	if (!ix.gmwait.active and !IsValid(ix.gui.gmwait)) then return end

	local bDown = input.IsKeyDown(TOGGLE_KEY)

	if (bDown and !bWasDown and !IsTyping() and LocalPlayer():IsAdmin()) then
		ix.gmwait.ToggleHidden()
	end

	bWasDown = bDown

	if (CurTime() < nextRefresh) then return end

	nextRefresh = CurTime() + REFRESH_RATE
	ix.gmwait.Refresh()
end
