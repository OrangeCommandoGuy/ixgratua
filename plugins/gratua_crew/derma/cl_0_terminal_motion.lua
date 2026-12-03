local ENTER_DURATION = 0.2
local ENTER_ALPHA = 128
local EXIT_DURATION = 0.14
local CLICK_DURATION = 0.12
local FEEDBACK_SPEED = 24
local HOVER_SPEED = 16
local CHANGE_DURATION = 0.18
local MOTION_CHROME = {fill = 12, outline = 90, interaction = 100, thickness = 2}
local MOTION_EASE = 0.35
local PANEL = {}

local function AnimationThink(animation, panel, fraction)
	panel:ApplyTerminalAnimation(animation, fraction)
end

local function AnimationEnded(animation, panel)
	panel:FinishTerminalAnimation(animation)
end

function PANEL:AnimateTerminalValue(channel, target, duration, initial, callback)
	self.motionValues = self.motionValues or {}
	self.motionAnimations = self.motionAnimations or {}

	local animation = self:NewAnimation(duration, 0, MOTION_EASE, AnimationEnded)
	animation.channel = channel
	animation.initial = initial or self.motionValues[channel] or 0
	animation.target = target
	animation.callback = callback
	animation.Think = AnimationThink

	self.motionValues[channel] = animation.initial
	self.motionAnimations[channel] = animation

	return animation
end

function PANEL:ApplyTerminalAnimation(animation, fraction)
	if (self.motionAnimations[animation.channel] != animation) then return end

	local value = Lerp(fraction, animation.initial, animation.target)
	self.motionValues[animation.channel] = value

	if (animation.channel == "alpha") then
		self:SetAlpha(value)
	end
end

function PANEL:FinishTerminalAnimation(animation)
	if (self.motionAnimations[animation.channel] != animation) then return end

	self:ApplyTerminalAnimation(animation, 1)
	self.motionAnimations[animation.channel] = nil

	if (animation.callback) then
		animation.callback(self)
	end
end

function PANEL:GetTerminalMotion(channel)
	return self.motionValues and self.motionValues[channel] or 0
end

function PANEL:TrackTerminalState(channel, identity)
	if (self.bClosing) then return end

	self.motionIdentities = self.motionIdentities or {}
	local previous = self.motionIdentities[channel]
	identity = tostring(identity or "")
	if (previous == identity) then return end

	self.motionIdentities[channel] = identity

	if (previous == nil and identity == "") then return end

	self:AnimateTerminalValue(channel, 0, CHANGE_DURATION, 1)
end

function PANEL:DrawTerminalMotion(channel, x, y, w, h)
	local fraction = self:GetTerminalMotion(channel)
	if (fraction <= 0) then return end

	local accent = ix.gratua.colors.red
	surface.SetDrawColor(accent.r, accent.g, accent.b, MOTION_CHROME.fill * fraction)
	surface.DrawRect(x, y, w, h)
	surface.SetDrawColor(accent.r, accent.g, accent.b, MOTION_CHROME.outline * fraction)
	surface.DrawOutlinedRect(x, y, w, h, MOTION_CHROME.thickness)
end

function PANEL:PaintOver(w, h)
	local fraction = self:GetTerminalMotion("interaction")
	if (fraction <= 0) then return end

	local accent = ix.gratua.colors.red
	surface.SetDrawColor(accent.r, accent.g, accent.b, MOTION_CHROME.interaction * fraction)
	surface.DrawOutlinedRect(0, 0, w, h, MOTION_CHROME.thickness)
end

function PANEL:OnOpened()
	if (self.bClosing or self.terminalOpened) then return end

	self.terminalOpened = true
	self:AnimateTerminalValue("interaction", 1, ENTER_DURATION)
end

function PANEL:UpdateTerminalMouseInput()
	local entity = self:GetAnchorEntity()
	local client = LocalPlayer()
	local enabled = !self.bClosing and IsValid(entity) and IsValid(client) and client:Alive()
		and client:Get3D2DInteraction() == entity and entity:GetUser() == client

	if (self:IsMouseInputEnabled() != enabled) then
		self:SetMouseInputEnabled(enabled)
	end
end

function PANEL:CancelTerminalFeedback()
	for _, child in ipairs(self:GetChildren()) do
		if (child.CancelTerminalFeedback) then
			child:CancelTerminalFeedback()
		end
	end
end

function PANEL:OnClosed()
	self:CancelTerminalFeedback()
	if (self.bClosing or !self.terminalOpened) then return end

	self.terminalOpened = false
	self:AnimateTerminalValue("interaction", 0, EXIT_DURATION)
end

function PANEL:FinishTerminalClose()
	self:Remove()

	if (self.terminalCloseCallback) then
		self.terminalCloseCallback()
	end

	self.terminalCloseCallback = nil
end

function PANEL:Close(callback)
	if (self.bClosing) then return end

	self.bClosing = true
	self:CancelTerminalFeedback()
	self.terminalCloseCallback = callback
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
	self:AnimateTerminalValue("alpha", 0, EXIT_DURATION, self:GetAlpha(), self.FinishTerminalClose)
end

function PANEL:SetAnchorEntity(entity)
	if (!IsValid(entity) or self.bClosing) then return end

	local changed = self:GetAnchorEntity() != entity
	vgui.GetControlTable("ixGC3D2DBase").SetAnchorEntity(self, entity)
	if (!changed) then return end

	self:SetAlpha(ENTER_ALPHA)
	self:AnimateTerminalValue("alpha", 255, ENTER_DURATION, ENTER_ALPHA)
end

vgui.Register("ixGCCrewTerminal", PANEL, "ixGC3D2DBase")

local BUTTON = {}
BUTTON.AnimateTerminalValue = PANEL.AnimateTerminalValue
BUTTON.ApplyTerminalAnimation = PANEL.ApplyTerminalAnimation
BUTTON.FinishTerminalAnimation = PANEL.FinishTerminalAnimation
BUTTON.GetTerminalMotion = PANEL.GetTerminalMotion
BUTTON.TrackTerminalState = PANEL.TrackTerminalState
BUTTON.DrawTerminalMotion = PANEL.DrawTerminalMotion

function BUTTON:Init()
	self.feedbackTime = RealTime()
end

function BUTTON:CanActivateTerminal()
	local terminal = self.terminal
	if (!self:IsEnabled() or !self:IsVisible() or !IsValid(terminal) or terminal.bClosing) then return false end

	if (terminal.CanOperate) then return terminal:CanOperate() end
	if (terminal.CanViewContracts) then return terminal:CanViewContracts() end

	return true
end

function BUTTON:CancelTerminalFeedback()
	self.Depressed = nil
	self.pressFraction = 0
	self:MouseCapture(false)

	if (self.motionValues) then
		self.motionValues.click = 0
	end

	if (self.motionAnimations) then
		self.motionAnimations.click = nil
	end
end

function BUTTON:OnMousePressed(code)
	if (!self:CanActivateTerminal()) then return end

	return vgui.GetControlTable("DButton").OnMousePressed(self, code)
end

function BUTTON:OnMouseReleased(code)
	if (!self:CanActivateTerminal()) then
		self:CancelTerminalFeedback()

		return
	end

	return vgui.GetControlTable("DButton").OnMouseReleased(self, code)
end

function BUTTON:OnCursorExited()
	self.pressFraction = 0
	local callback = vgui.GetControlTable("DButton").OnCursorExited

	if (callback) then return callback(self) end
end

function BUTTON:DoClick()
	if (!self:CanActivateTerminal()) then return end

	self:AnimateTerminalValue("click", 0, CLICK_DURATION, 1)

	if (self.OnTerminalClick) then return self:OnTerminalClick() end
end

function BUTTON:GetTerminalFeedback(selected)
	local enabled = self:CanActivateTerminal()
	local hovered = enabled and self:IsHovered()
	local pressed = hovered and self.Depressed and input.IsMouseDown(MOUSE_LEFT)
	local now = RealTime()
	local elapsed = math.max(0, now - (self.feedbackTime or now))
	local hoverStep = 1 - math.exp(-HOVER_SPEED * elapsed)
	local feedbackStep = 1 - math.exp(-FEEDBACK_SPEED * elapsed)
	self.feedbackTime = now
	self.hoverFraction = Lerp(hoverStep, self.hoverFraction or 0, hovered and 1 or 0)
	self.selectionFraction = Lerp(feedbackStep, self.selectionFraction or 0, selected and 1 or 0)
	self.readyFraction = Lerp(feedbackStep, self.readyFraction or (enabled and 1 or 0), enabled and 1 or 0)

	if (!enabled) then
		self:CancelTerminalFeedback()
	elseif (pressed) then
		self.pressFraction = Lerp(feedbackStep, self.pressFraction or 0, 1)
	else
		self.pressFraction = 0
	end

	return self.hoverFraction, math.max(self.pressFraction, self:GetTerminalMotion("click")),
		self.selectionFraction, self.readyFraction
end

vgui.Register("ixGCCrewTerminalButton", BUTTON, "DButton")
