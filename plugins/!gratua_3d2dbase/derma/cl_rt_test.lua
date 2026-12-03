local PANEL = {}
PANEL.CHANNEL_COUNT = 24
PANEL.AUXILIARY_COUNT = 16
PANEL.VALUE_MIN = 0
PANEL.VALUE_MAX = 100

local backgroundColor = Color(8, 8, 8)
local accentColor = Color(223, 62, 50)
local textColor = Color(250, 240, 196)
local mutedColor = Color(157, 153, 138)
local trackColor = Color(30, 28, 25)

local function CanvasScale(value)
	return ix.gratua.Scale(value) / ix.gratua.Scale(1)
end

local function PaintScrollTrack(_, width, height)
	surface.SetDrawColor(trackColor)
	surface.DrawRect(0, 0, width, height)
end

local function PaintScrollGrip(_, width, height)
	surface.SetDrawColor(accentColor)
	surface.DrawRect(0, 0, width, height)
end

function PANEL:OnAnchored()
	self:BuildControls()
end

function PANEL:AddTestButton(parent, text, callback)
	local button = parent:Add("ixGCButton")
	button:SetFont("GCButtonFont3D2D")
	button:SetText(text, true)
	button:SetContentAlignment(5)
	button:SetTextInset(0, 0)
	button.DoClick = callback

	return button
end

function PANEL:AddTestScroll()
	local scroll = self:Add("DScrollPanel")
	local bar = scroll:GetVBar()
	bar:SetWide(CanvasScale(24))
	bar.Paint = PaintScrollTrack
	bar.btnGrip.Paint = PaintScrollGrip

	return scroll
end

function PANEL:SelectChannel(index)
	self.clickCount = self.clickCount + 1
	self.selectedChannel = index

	for id = 1, #self.channelButtons do
		self.channelButtons[id].bSelected = id == index
	end
end

function PANEL:BuildControls()
	self:Clear()
	self.clickCount = 0
	self.selectedChannel = 0
	self.channelButtons = {}
	self.auxiliaryButtons = {}
	self.channelValues = {}

	self.randomizeButton = self:AddTestButton(self, L("gcRTTestRandomize"), function()
		self:BuildControls()
	end)

	self.resetButton = self:AddTestButton(self, L("gcRTTestReset"), function()
		self.clickCount = 0
		self.selectedChannel = 0

		for index = 1, #self.channelButtons do
			self.channelButtons[index].bSelected = false
		end
	end)

	self.uvEditorButton = self:AddTestButton(self, L("gcRTUVEdit"), function()
		ix.worldPanel.OpenUVEditor(self:GetAnchorEntity(), "ixGCWorldPanelTest")
	end)

	self.channelScroll = self:AddTestScroll()
	self.auxiliaryScroll = self:AddTestScroll()

	for index = 1, self.CHANNEL_COUNT do
		local value = math.random(self.VALUE_MIN, self.VALUE_MAX)
		self.channelValues[index] = value
		local button = self:AddTestButton(self.channelScroll, L("gcRTTestChannel", index, value), function()
			self:SelectChannel(index)
		end)
		button:Dock(TOP)
		button:SetTall(CanvasScale(72))
		button:DockMargin(0, 0, CanvasScale(8), CanvasScale(8))
		self.channelButtons[index] = button
	end

	for index = 1, self.AUXILIARY_COUNT do
		local button = self:AddTestButton(self.auxiliaryScroll, L("gcRTTestRelay", index), function(control)
			self.clickCount = self.clickCount + 1
			control.bSelected = !control.bSelected
		end)
		button.bSelected = math.random(0, 1) == 1
		button:Dock(TOP)
		button:SetTall(CanvasScale(72))
		button:DockMargin(0, 0, CanvasScale(8), CanvasScale(8))
		self.auxiliaryButtons[index] = button
	end

	self.disabledButton = self:AddTestButton(self.auxiliaryScroll, L("gcRTTestDisabled"), function() end)
	self.disabledButton:SetEnabled(false)
	self.disabledButton:Dock(TOP)
	self.disabledButton:SetTall(CanvasScale(72))
	self.disabledButton:DockMargin(0, 0, CanvasScale(8), CanvasScale(8))

	self.powerSlider = self:Add("ixGC3D2DSlider")
	self.powerSlider:SetLabel(L("gcRTTestPower"))
	self.powerSlider:SetMin(self.VALUE_MIN)
	self.powerSlider:SetMax(self.VALUE_MAX)
	self.powerSlider:SetDecimals(0)
	self.powerSlider:SetValue(math.random(self.VALUE_MIN, self.VALUE_MAX))

	self.gainSlider = self:Add("ixGC3D2DSlider")
	self.gainSlider:SetLabel(L("gcRTTestGain"))
	self.gainSlider:SetMin(self.VALUE_MIN)
	self.gainSlider:SetMax(self.VALUE_MAX)
	self.gainSlider:SetDecimals(0)
	self.gainSlider:SetValue(math.random(self.VALUE_MIN, self.VALUE_MAX))

	self:InvalidateLayout(true)
end

function PANEL:PerformLayout(width, height)
	if (!IsValid(self.channelScroll)) then return end

	local padding = CanvasScale(32)
	local gap = CanvasScale(24)
	local columnWidth = (width - padding * 2 - gap) * 0.5
	local rightX = padding + columnWidth + gap
	local listY = CanvasScale(300)
	local listHeight = math.max(CanvasScale(80), height - listY - CanvasScale(440))
	local actionWidth = (width - padding * 2 - gap * 2) / 3

	self.randomizeButton:SetPos(padding, CanvasScale(160))
	self.randomizeButton:SetSize(actionWidth, CanvasScale(64))

	self.resetButton:SetPos(padding + actionWidth + gap, CanvasScale(160))
	self.resetButton:SetSize(actionWidth, CanvasScale(64))

	self.uvEditorButton:SetPos(padding + (actionWidth + gap) * 2, CanvasScale(160))
	self.uvEditorButton:SetSize(actionWidth, CanvasScale(64))

	self.channelScroll:SetPos(padding, listY)
	self.channelScroll:SetSize(columnWidth, listHeight)

	self.auxiliaryScroll:SetPos(rightX, listY)
	self.auxiliaryScroll:SetSize(columnWidth, listHeight)

	self.powerSlider:SetPos(padding, height - CanvasScale(408))
	self.powerSlider:SetSize(width - padding * 2, CanvasScale(96))

	self.gainSlider:SetPos(padding, height - CanvasScale(296))
	self.gainSlider:SetSize(width - padding * 2, CanvasScale(96))
end

function PANEL:Paint(width, height)
	surface.SetDrawColor(backgroundColor)
	surface.DrawRect(0, 0, width, height)

	if (!self.clickCount) then return end

	local padding = CanvasScale(32)
	local columnWidth = (width - padding * 2 - CanvasScale(24)) * 0.5
	local rightX = padding + columnWidth + CanvasScale(24)

	draw.SimpleText(L("gcRTTestTitle"), "GCTitleFont3D2D", padding, padding, textColor)
	draw.SimpleText(L("gcRTTestSubtitle"), "GCButtonFont3D2D", padding, CanvasScale(100), mutedColor)

	draw.SimpleText(L("gcRTTestChannels"), "GCButtonFont3D2D", padding, CanvasScale(252), textColor)
	draw.SimpleText(L("gcRTTestRelays"), "GCButtonFont3D2D", rightX, CanvasScale(252), textColor)

	surface.SetDrawColor(accentColor)
	surface.DrawRect(padding, height - CanvasScale(192), width - padding * 2, CanvasScale(2))

	draw.SimpleText(
		L("gcRTTestClicks", self.clickCount),
		"GCButtonFont3D2D",
		padding,
		height - CanvasScale(168),
		textColor
	)
	draw.SimpleText(
		L("gcRTTestSelected", self.selectedChannel),
		"GCButtonFont3D2D",
		padding,
		height - CanvasScale(128),
		textColor
	)

	draw.SimpleText(L("gcRTTestScrollHint"), "GCButtonFont3D2D", padding, height - CanvasScale(80), mutedColor)
	draw.SimpleText(L("gcRTTestExitHint"), "GCButtonFont3D2D", padding, height - CanvasScale(44), mutedColor)
end

vgui.Register("ixGCWorldPanelTest", PANEL, "ixGC3D2DBase")
