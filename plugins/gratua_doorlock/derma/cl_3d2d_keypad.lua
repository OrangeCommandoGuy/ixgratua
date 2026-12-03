DEFINE_BASECLASS("ixGC3D2DBase")

local redMain = Color(223, 62, 50, 255)
local redSecondary = Color(201, 50, 35)
local whiteYellow = Color(158, 151, 134)
local backgroundColor = Color(22, 22, 22, 100)
local rustClr = Color(182, 138, 119)

local function SyncTheme()
	local kit = ix.gratua and ix.gratua.colors
	if (!kit or !kit.red) then return end

	redMain.r, redMain.g, redMain.b = kit.red.r, kit.red.g, kit.red.b
	redSecondary.r, redSecondary.g, redSecondary.b = kit.redMid.r, kit.redMid.g, kit.redMid.b
	whiteYellow.r, whiteYellow.g, whiteYellow.b = kit.txDim.r, kit.txDim.g, kit.txDim.b
end

SyncTheme()
hook.Add("GratuaThemeChanged", "ixGC3D2DKeypadTheme", SyncTheme)

local gradUp = Material("vgui/gradient-u")
local gradDown = Material("vgui/gradient-d")
local gradR = Material("vgui/gradient-r")
local gradL = Material("vgui/gradient-l")

local function StartMask(bClean)
	if (bClean) then
		render.ClearStencil()
	end

	render.SetStencilTestMask(255)
	render.SetStencilWriteMask(255)

	render.SetStencilPassOperation(STENCILOPERATION_KEEP)
	render.SetStencilZFailOperation(STENCILOPERATION_KEEP)

	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_NEVER)

	render.SetStencilReferenceValue(9)
	render.SetStencilFailOperation(STENCILOPERATION_REPLACE)
end

local function EndMask()
	render.SetStencilFailOperation(STENCILOPERATION_KEEP)
end

local PANEL = {}

function PANEL:OnOpened()
	local anchorEntity = self:GetAnchorEntity()

	if (IsValid(anchorEntity) and anchorEntity:GetAllowHacking()) then
		anchorEntity:CreateHackDevice()
	end
end

function PANEL:OnClosed()
	local anchorEntity = self:GetAnchorEntity()

	if (IsValid(anchorEntity)) then
		anchorEntity:RemoveHackDevice()
	end
end

function PANEL:Init()
	self:SetSize(800, 1410)

	self.contents = self:Add("Panel")
	self.contents:Dock(FILL)
	self.contents:DockMargin(45, 45, 45, 45)
	self.contents:InvalidateParent(true)

	self.upperLabels = self.contents:Add("Panel")
	self.upperLabels:Dock(TOP)
	self.upperLabels:SetTall(50)
	self.upperLabels.Paint = function(s, w, h)
		draw.SimpleText(L("kpControlPanel"), "GCSmallFont3D2D", 0, 0, whiteYellow, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		draw.SimpleText("VER 2.4.0952OINT", "GCSmallFont3D2D", w - 36, 0, whiteYellow, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		draw.SimpleText("V", "GCFontelloSmallFont3D2D", w, 0, whiteYellow, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	local loading = {
		"/",
		"-",
		"\\"
	}
	local loadingIndex = 1

	self.authReq = self.contents:Add("Panel")
	self.authReq:Dock(TOP)
	self.authReq:DockMargin(25, 75, 25, 40)
	self.authReq:SetTall(100)
	self.authReq.Paint = function(s, w, h)
		local hOffsetMain = h * 0.5
		draw.SimpleText(L("kpMechControl"), "GCTitleFont3D2D", 0, 0 + hOffsetMain, redMain, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)

		draw.SimpleText(
			L("kpAwaitingCode")..loading[loadingIndex],
			"GCSubTitleFont3D2D",
			0,
			25 + hOffsetMain,
			redMain,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)

		surface.SetFont("GCFontelloLargeFont3D2D")
		local fW, fH = surface.GetTextSize("'")

		local thickness = 4
		local hOffset = 12
		RNDX.Draw(16, w - fW - 16, fH * 0.1, fW * 1.25 + 16, fH * 1.25, backgroundColor)

		RNDX.DrawOutlined(16, w - fW - 16, fH * 0.1, fW * 1.25 + 16, fH * 1.25, redMain, thickness)

		draw.SimpleText("'", "GCFontelloLargeFont3D2D", w, hOffset + hOffsetMain, redMain, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

		s.nextUpdate = s.nextUpdate or 0

		if (s.nextUpdate <= CurTime()) then
			loadingIndex = loadingIndex + 1

			if (loadingIndex > #loading) then
				loadingIndex = 1
			end

			s.nextUpdate = CurTime() + 0.25
		end
	end

	self.divider = self.contents:Add("ixGC3D2DDivider")
	self.divider:Dock(TOP)
	self.divider:DockMargin(0, 0, 0, 10)
	self.divider:SetTall(3)

	self.lockStatus = self.contents:Add("Panel")
	self.lockStatus:Dock(BOTTOM)
	self.lockStatus:SetTall(500)
	self.lockStatus.Paint = function(s, w, h)
		local cornerSize = 40
		local thickness = 3
		local color = redMain

		surface.SetDrawColor(color)
		surface.DrawRect(0, 0, cornerSize, thickness)
		surface.DrawRect(0, 0, thickness, cornerSize)

		surface.DrawRect(w - cornerSize, 0, cornerSize, thickness)
		surface.DrawRect(w - thickness, 0, thickness, cornerSize)

		surface.DrawRect(0, h - thickness, cornerSize, thickness)
		surface.DrawRect(0, h - cornerSize, thickness, cornerSize)

		surface.DrawRect(w - cornerSize, h - thickness, cornerSize, thickness)
		surface.DrawRect(w - thickness, h - cornerSize, thickness, cornerSize)

		draw.SimpleText(
			self:GetAnchorEntity():GetLocked() and "P" or "Q",
			"GCFontelloGiantFont3D2D",
			w * 0.5,
			h * 0.5,
			redMain,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	self.passwordEntry = self.contents:Add("Panel")
	self.passwordEntry:Dock(FILL)
	self.passwordEntry:DockMargin(0, 150, 0, 150)
	self.passwordEntry:SetTall(250)
	self.passwordEntry:InvalidateParent(true)

	self.digitButtons = {}
	local digitNumber = 4
	local buttonWidth = self.passwordEntry:GetWide() / digitNumber

	for i = 1, digitNumber do
		local btn = self.passwordEntry:Add("ixGC3D2DButton")
		btn:Dock(LEFT)
		btn:SetWide(buttonWidth)
		btn:DockMargin(2, 2, 2, 2)
		btn:SetFont("GCBigFont3D2D")
		btn:SetText("0")
		btn.DoClick = function(s)
			local v = tonumber(s:GetValue())
			s:SetText((v + 1) % 10)

			self:TestPasscode()
		end

		btn.DoRightClick = function(s)
			local v = tonumber(s:GetValue())
			s:SetText((v - 1) % 10)

			self:TestPasscode()
		end

		table.insert(self.digitButtons, btn)
	end
end

function PANEL:TestPasscode()
	local passcode = ""
	for _, btn in ipairs(self.digitButtons) do
		passcode = passcode..btn:GetValue()
	end

	netstream.Start("ixKeypadTestPasscode", self:GetAnchorEntity(), passcode)
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(8, 8, 8, 255)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(223, 62, 50, 255)
	local gridSize = 100
	local offsetX = (w % gridSize) / 2
	local offsetY = (h % gridSize) / 2

	for x = offsetX, w, gridSize do
		surface.DrawRect(x, 0, 3, h)
	end

	for y = offsetY, h, gridSize do
		surface.DrawRect(0, y, w, 3)
	end

	local time = CurTime()
	local waveSpeed = 200
	local scanY = (time * waveSpeed) % h

	surface.SetDrawColor(141, 141, 141, 255)
	surface.DrawRect(0, scanY, w, 3)

	surface.SetMaterial(gradUp)
	surface.SetDrawColor(8, 8, 8, 255)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradDown)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradR)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradL)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetDrawColor(223, 62, 50, 150)
	surface.DrawOutlinedRect(0, 0, w, h, 3)
end

function PANEL:PaintOver(w, h)
end

vgui.Register("ixGCKeyPad", PANEL, "ixGC3D2DBase")

PANEL = {}

local function DrawSine(x, y, width, amplitude, frequency, phase, samples, color)
	samples = math.max(2, samples or 200)
	color = color or Color(255, 255, 255, 255)

	surface.SetDrawColor(color)
	local prevX, prevY

	for i = 0, samples do
		local t = i / samples
		local px = x + t * width

		local vy = math.sin(t * width * frequency + phase + CurTime() * 2)
		local py = y + vy * amplitude

		if (prevX) then
			surface.DrawLine(prevX, prevY, px, py)
		end

		prevX, prevY = px, py
	end
end

function PANEL:CreateEmptySine()
	self.sine = ix.sinecode.New()
end

function PANEL:Init()
	self:CreateEmptySine()
	self:SetSize(1150, 1050)

	self:SetAlpha(0)
	self:AlphaTo(255, 1, 0)

	self.contents = self:Add("Panel")
	self.contents:Dock(FILL)
	self.contents:DockMargin(275 * 0.5, 255, 265 * 0.5, 250)

	local loading = {
		"/",
		"-",
		"\\"
	}
	local loadingIndex = 1

	self.upperLabels = self.contents:Add("Panel")
	self.upperLabels:Dock(TOP)
	self.upperLabels:SetTall(30)
	self.upperLabels.Paint = function(s, w, h)
		draw.SimpleText(
			self:GetReadoutText()..loading[loadingIndex],
			"GCTitleFont3D2D",
			0,
			0,
			rustClr,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		s.nextUpdate = s.nextUpdate or 0

		if (s.nextUpdate <= CurTime()) then
			loadingIndex = loadingIndex + 1

			if (loadingIndex > #loading) then
				loadingIndex = 1
			end

			s.nextUpdate = CurTime() + 0.25
		end
	end

	self.sineDisplay = self.contents:Add("Panel")
	self.sineDisplay:Dock(TOP)
	self.sineDisplay:DockMargin(0, 10, 0, 0)
	self.sineDisplay:SetTall(200)
	self.sineDisplay.Paint = function(s, w, h)
		local amp = math.Clamp(self.sine:GetAmplitude(), 0, h * 0.45)
		local freq = self.sine:GetFrequency() * 0.01
		local phase = self.sine:GetPhase()

		DrawSine(0, h * 0.5, w, amp, freq, phase, 400, rustClr)

		surface.SetDrawColor(rustClr)
		surface.DrawRect(0, 0, 10, h)
		surface.DrawRect(w - 10, 0, 10, h)
		surface.DrawRect(0, 0, w, 4)
		surface.DrawRect(0, 0, w, 4)
		surface.DrawRect(0, h - 4, w, 4)
	end

	self.sineControls = self.contents:Add("Panel")
	self.sineControls:Dock(TOP)
	self.sineControls:DockMargin(75, 35, 75, 0)
	self.sineControls:SetTall(200)

	self.sineAmplitude = self:AddSineControl(self.sineControls, rustClr, L("kpAmplitude"))
	self.sineAmplitude:Dock(LEFT)
	self.sineAmplitude:SetWide(200)
	self.sineAmplitude:DockMargin(5, 5, 5, 5)
	self.sineAmplitude.slider.OnValueChanged = function(_, value)
		self.sine:SetAmplitude(value)
	end

	self.sinePhase = self:AddSineControl(self.sineControls, rustClr, L("kpPhase"))
	self.sinePhase:Dock(RIGHT)
	self.sinePhase:SetWide(200)
	self.sinePhase:DockMargin(5, 5, 5, 5)
	self.sinePhase.slider.OnValueChanged = function(_, value)
		self.sine:SetPhase(value)
	end

	self.sineFrequency = self:AddSineControl(self.sineControls, rustClr, L("kpFrequency"))
	self.sineFrequency:Dock(FILL)
	self.sineFrequency:DockMargin(5, 5, 5, 5)
	self.sineFrequency.slider.OnValueChanged = function(_, value)
		self.sine:SetFrequency(value)
	end

	self.transmitButton = self.contents:Add("ixGC3D2DButton")
	self.transmitButton:Dock(TOP)
	self.transmitButton:DockMargin(250, 25, 250, 0)
	self.transmitButton:SetTall(75)
	self.transmitButton:SetFont("GCSubTitleFont3D2D")
	self.transmitButton:SetText(L("kpHackButton"))
	self.transmitButton.DoClick = function()
		local anchor = self:GetAnchorEntity()
		if (!IsValid(anchor) or !anchor:GetAllowHacking()) then return end

		netstream.Start("ixKeypadSinePing", anchor, self.sine:GetAmplitude(), self.sine:GetFrequency(), self.sine:GetPhase())
	end
end

function PANEL:GetReadoutText()
	local anchor = self:GetAnchorEntity()
	if (!IsValid(anchor)) then return L("kpEstablishing") end
	if (!anchor:GetAllowHacking()) then return L("kpHackDisabled") end
	if (anchor.lastHackAccepted) then return L("kpHackAccepted") end
	if (!anchor.lastKnownPolarity) then return L("kpEstablishing") end

	local data = ix.sinecode.GetComplexity(anchor:GetSecurityLevel())

	return L("kpIntercept").." "..L("kpReadout", data.tolerance, math.Round(anchor.lastKnownPolarity, 2))
end

function PANEL:AddSineControl(pnl, mainClr, label)
	local sineContent = pnl:Add("ixGC3D2DFrame")
	sineContent:SetMainColor(mainClr)

	sineContent.label = sineContent:Add("DLabel")
	sineContent.label:Dock(TOP)
	sineContent.label:DockMargin(0, 8, 0, 0)
	sineContent.label:SetFont("GCSmallFont3D2D")
	sineContent.label:SetText(label)
	sineContent.label:SetTextColor(mainClr)
	sineContent.label:SetContentAlignment(5)
	sineContent.label.PaintOver = function(s, w, h)
		surface.SetDrawColor(mainClr)
		surface.DrawRect(0, h - 2, w, 2)
	end

	sineContent.slider = sineContent:Add("ixGC3D2DSlider")
	sineContent.slider:Dock(FILL)
	sineContent.slider:DockMargin(15, 10, 15, 10)
	sineContent.slider:SetMainColor(mainClr)

	return sineContent
end

function PANEL:ConfigureControls()
	local anchor = self:GetAnchorEntity()
	local level = (IsValid(anchor) and anchor.GetSecurityLevel) and anchor:GetSecurityLevel() or nil
	local data = ix.sinecode.GetComplexity(level)
	local enabled = IsValid(anchor) and anchor:GetAllowHacking()
	self.transmitButton:SetEnabled(enabled)
	self.transmitButton:SetText(L(enabled and "kpHackButton" or "kpHackDisabled"))

	self.sineAmplitude.slider:SetRange(data.amplitude[1], data.amplitude[2], 2)
	self.sineFrequency.slider:SetRange(data.frequency[1], data.frequency[2], 3)
	self.sinePhase.slider:SetRange(data.phase[1], data.phase[2], 3)

	for _, frame in ipairs({self.sineAmplitude, self.sineFrequency, self.sinePhase}) do
		frame.slider:SetFraction(0.5)
		frame.slider:SnapDisplay()
	end
end

function PANEL:OnAnchored()
	self:ConfigureControls()
end

function PANEL:OnOpened()
	self:ConfigureControls()
end

function PANEL:GetTransmitted()
	return self.sine
end

function PANEL:Close(callback)
	if (self.bClosing) then return end
	self.bClosing = true

	self:AlphaTo(0, 1, 0, function()
		self:Remove()
		if (callback) then
			callback()
		end
	end)
end

function PANEL:Paint(w, h)
	render.SetStencilEnable(true)

	StartMask(true)
	surface.SetDrawColor(255, 255, 255)
	surface.DrawRect(0, 0, 200, 150)
	surface.DrawRect(0, 0, 100, 200)

	surface.DrawRect(w - 100, 0, 100, 200)

	surface.DrawRect(w - 100, h - 150, 100, 150)
	surface.DrawRect(w - 200, h - 250, 200, 250)
	surface.DrawRect(w - 300, h - 150, 100, 150)
	surface.DrawRect(w - 20, h - 420, 20, 420)

	surface.DrawRect(100, h - 150, 200, 150)
	surface.DrawRect(0, h - 300, 200, 300)
	surface.DrawRect(0, h - 450, 40, 450)
	EndMask()

	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_NOTEQUAL)

	surface.SetDrawColor(8, 8, 8, 225)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(rustClr)
	local gridSize = 200
	local width = 8
	local offsetX = (w % gridSize) / 2
	local offsetY = (h % gridSize) / 2

	for x = offsetX, w, gridSize do
		surface.DrawRect(x, 0, width, h)
	end

	for y = offsetY, h, gridSize do
		surface.DrawRect(0, y, w, width)
	end

	local time = CurTime()
	local waveSpeed = 200
	local scanY = (time * waveSpeed) % h - 3

	surface.SetDrawColor(141, 141, 141, 255)
	surface.DrawRect(0, scanY, w, 3)

	surface.SetMaterial(gradUp)
	surface.SetDrawColor(8, 8, 8, 255)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradDown)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradR)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradL)
	surface.DrawTexturedRect(0, 0, w, h)

	render.SetStencilEnable(false)
end

vgui.Register("ixGCKeypadHack", PANEL, "ixGC3D2DBase")
