surface.CreateFont("GCTitleFont3D2D", {
	font = "Sofia Sans",
	extended = true,
	size = 40,
	weight = 900,
	antialias = true
})

surface.CreateFont("GCBigFont3D2D", {
	font = "Sofia Sans",
	extended = true,
	size = 128,
	weight = 900,
	antialias = true
})

surface.CreateFont("GCSubTitleFont3D2D", {
	font = "Sofia Sans",
	extended = true,
	size = 30,
	weight = 500,
	antialias = true
})

surface.CreateFont("GCSmallFont3D2D", {
	font = "Sofia Sans",
	extended = true,
	size = 25,
	weight = 800,
	antialias = true
})

surface.CreateFont("GCButtonFont3D2D", {
	font = "Sofia Sans",
	extended = true,
	size = 26,
	weight = 800,
	antialias = true
})

surface.CreateFont("GCFontelloSmallFont3D2D", {
	font = "fontello",
	extended = true,
	size = 25,
	weight = 800,
	antialias = true
})

surface.CreateFont("GCFontelloLargeFont3D2D", {
	font = "fontello",
	extended = true,
	size = 85,
	weight = 800,
	antialias = true
})

surface.CreateFont("GCFontelloGiantFont3D2D", {
	font = "fontello",
	extended = true,
	size = 300,
	weight = 800,
	antialias = true
})

local redMain = Color(223, 62, 50, 255)
local redSecondary = Color(201, 50, 35)
local whiteYellow = Color(158, 151, 134)
local backgroundColor = Color(22, 22, 22, 100)

local function SyncTheme()
	local kit = ix.gratua and ix.gratua.colors
	if (!kit or !kit.red) then return end

	redMain.r, redMain.g, redMain.b = kit.red.r, kit.red.g, kit.red.b
	redSecondary.r, redSecondary.g, redSecondary.b = kit.redMid.r, kit.redMid.g, kit.redMid.b
	whiteYellow.r, whiteYellow.g, whiteYellow.b = kit.txDim.r, kit.txDim.g, kit.txDim.b
end

SyncTheme()
hook.Add("GratuaThemeChanged", "ixGC3D2DTheme", SyncTheme)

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

function PANEL:SetAnchorEntity(anchorEntity)
	if (!IsValid(anchorEntity)) then
		return
	end

	self.anchorEntity = anchorEntity

	if (self.OnAnchored) then
		self:OnAnchored()
	end
end

function PANEL:GetAnchorEntity()
	return self.anchorEntity
end

function PANEL:Init()
	self:SetSize(810, 1520)
	self:SetPaintedManually(true)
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
	surface.SetDrawColor(8, 8, 8, 255)
	surface.DrawRect(0, 0, w, h)
end

vgui.Register("ixGC3D2DBase", PANEL, "EditablePanel")

PANEL = {}

AccessorFunc(PANEL, "color", "Color", FORCE_COLOR)

function PANEL:Init()
end

function PANEL:Paint(w, h)
	render.SetStencilEnable(true)
	StartMask(true)
	surface.SetDrawColor(redMain)
	surface.DrawRect(0, 0, w, h)
	EndMask()

	render.SetStencilCompareFunction(STENCILCOMPARISONFUNCTION_EQUAL)
	surface.SetDrawColor(self:GetColor() or redMain)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(8, 8, 8, 240)
	surface.SetMaterial(gradL)
	surface.DrawTexturedRect(0, 0, w - w * 0.5, h)

	surface.SetMaterial(gradR)
	surface.DrawTexturedRect(0, 0, w + w * 0.1, h)

	render.SetStencilEnable(false)
end

vgui.Register("ixGC3D2DDivider", PANEL, "Panel")

DEFINE_BASECLASS("ixGCButton")
PANEL = {}

AccessorFunc(PANEL, "color", "Color", FORCE_COLOR)

function PANEL:Init()
	self:SetFont("GCButtonFont3D2D")
	self:SetTextColor(redMain)
	self:SetPaintBackground(false)
	self:SetContentAlignment(5)
	self:SetTextInset(0, 0)
end

function PANEL:SetIcon(icon)
	self.icon = icon
	self:SetTextInset(75, 0)
	self:SetContentAlignment(4)
end

function PANEL:GetIcon()
	return self.icon
end

function PANEL:PaintBackground(width, height)
	local clr = Color(whiteYellow.r, whiteYellow.g, whiteYellow.b)
	local hoverFactor

	if (self:IsHovered() or self.bSelected) then
		clr.r = self:GetColor() or redMain.r
		clr.g = self:GetColor() or redMain.g
		clr.b = self:GetColor() or redMain.b
		clr.a = 255
		hoverFactor = 1
	else
		clr.r = whiteYellow.r
		clr.g = whiteYellow.g
		clr.b = whiteYellow.b
		clr.a = 75
		hoverFactor = 0
	end

	if (!self.oldAlpha) then
		self.oldAlpha = clr.a
	end

	if (!self.oldHoverFactor) then
		self.oldHoverFactor = hoverFactor
	end

	local actualAlpha = Lerp(FrameTime() * 5, self.oldAlpha, clr.a)
	clr.a = actualAlpha
	self.oldAlpha = clr.a

	surface.SetDrawColor(clr)
	self:SetTextColor(clr)

	local newHoverFactor = Lerp(FrameTime() * 5, self.oldHoverFactor, hoverFactor)
	self.oldHoverFactor = newHoverFactor

	local thickness = 4
	RNDX.Draw(8, 0, 0, width, height, backgroundColor)
	RNDX.DrawOutlined(8, 0, 0, width, height, clr, thickness)

	local icon = self:GetIcon()
	if (icon) then
		surface.SetFont("GCFontelloSmallFont3D2D")
		local thickness2 = 2
		local tW, tH = surface.GetTextSize(icon)
		local insetX, _ = self:GetTextInset()
		local center = (insetX * 0.5)

		local tW2, tH2 = tW * 1.5, tH * 1.5
		local boxX = center - (tW2 - tW) * 0.5
		local boxY = height * 0.5 - tH2 * 0.5

		RNDX.Draw(8, boxX, boxY, tW2, tH2, backgroundColor)
		RNDX.DrawOutlined(
			8,
			boxX + thickness2 * 0.5,
			boxY + thickness2 * 0.5,
			tW2 - thickness2,
			tH2 - thickness2,
			clr,
			thickness2
		)

		draw.SimpleText(icon, "GCFontelloSmallFont3D2D", center, height * 0.5, clr, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end
end

vgui.Register("ixGC3D2DButton", PANEL, "ixGCButton")

PANEL = {}
AccessorFunc(PANEL, "thickness", "Thickness", FORCE_NUMBER)
AccessorFunc(PANEL, "rounded", "Rounded", FORCE_NUMBER)
AccessorFunc(PANEL, "mainColor", "MainColor", FORCE_COLOR)

function PANEL:Init()
	self:SetThickness(2)
	self:SetRounded(8)

	self.randDirt = "gratua/overlays/SG-Dirt-Texture-0"..math.random(1, 9)..".png"
end

function PANEL:Paint(w, h)
	local thickness = self:GetThickness()
	local r = self:GetRounded()

	RNDX.Draw(r, 0, 0, w, h, backgroundColor)

	surface.SetDrawColor(8, 8, 8, 100)
	surface.SetMaterial(gradL)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradR)
	surface.DrawTexturedRect(0, 0, w, h)

	RNDX.DrawOutlined(r, 0, 0, w, h, self:GetMainColor() or redMain, thickness)
end

vgui.Register("ixGC3D2DFrame", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "minValue", "Min", FORCE_NUMBER)
AccessorFunc(PANEL, "maxValue", "Max", FORCE_NUMBER)
AccessorFunc(PANEL, "decimals", "Decimals", FORCE_NUMBER)
AccessorFunc(PANEL, "trackHeight", "TrackHeight", FORCE_NUMBER)
AccessorFunc(PANEL, "label", "Label")
AccessorFunc(PANEL, "mainColor", "MainColor", FORCE_COLOR)

function PANEL:Init()
	self:SetMin(0)
	self:SetMax(1)
	self:SetDecimals(2)
	self:SetTrackHeight(14)
	self:SetLabel("")
	self:SetMainColor(redMain)
	self:SetMouseInputEnabled(true)

	self.value = 0
	self.fraction = 0
	self.displayFraction = 0
	self.dragging = false
end

function PANEL:OnValueChanged(value)
end

function PANEL:GetValue()
	return self.value
end

function PANEL:GetFraction()
	return self.fraction
end

function PANEL:GetValueText()
	local dec = self:GetDecimals()

	if (!dec or dec <= 0) then
		return tostring(math.Round(self.value))
	end

	return string.format("%."..dec.."f", self.value)
end

function PANEL:SetValue(value, bSilent)
	local min, max = self:GetMin(), self:GetMax()
	value = math.Clamp(tonumber(value) or min, min, max)

	local dec = self:GetDecimals()
	if (dec) then
		value = math.Round(value, dec)
	end

	local changed = (value != self.value)
	self.value = value

	local range = max - min
	self.fraction = (range > 0) and ((value - min) / range) or 0

	if (changed and !bSilent) then
		self:OnValueChanged(value)
	end
end

function PANEL:SetFraction(fraction, bSilent)
	fraction = math.Clamp(fraction, 0, 1)

	local min, max = self:GetMin(), self:GetMax()
	self:SetValue(min + fraction * (max - min), bSilent)
end

function PANEL:SetRange(min, max, decimals)
	self:SetMin(min)
	self:SetMax(max)

	if (decimals) then
		self:SetDecimals(decimals)
	end

	self:SetValue(self.value, true)
end

function PANEL:SnapDisplay()
	self.displayFraction = self.fraction
end

function PANEL:GetTrackInset()
	return math.max(6, self:GetTrackHeight() * 0.5)
end

function PANEL:UpdateFromCursor()
	local inset = self:GetTrackInset()
	local usable = self:GetWide() - inset * 2

	if (usable <= 0) then return end

	local planeX = self:LocalToScreen(0, 0)
	local localX = gui.MouseX() - planeX

	self:SetFraction((localX - inset) / usable)
end

function PANEL:OnMousePressed(mouseCode)
	if (mouseCode != MOUSE_LEFT) then return end

	self.dragging = true
	self:UpdateFromCursor()
end

function PANEL:OnMouseReleased(mouseCode)
	self.dragging = false
end

function PANEL:Paint(w, h)
	if (self.dragging) then
		if (input.IsMouseDown(MOUSE_LEFT)) then
			self:UpdateFromCursor()
		else
			self.dragging = false
		end
	end

	self.displayFraction = Lerp(FrameTime() * 12, self.displayFraction, self.fraction)

	local clr = self:GetMainColor() or redMain
	local label = self:GetLabel()
	local labelH = 0

	if (label and label != "") then
		labelH = 34

		draw.SimpleText(label, "GCSmallFont3D2D", 0, 0, whiteYellow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		draw.SimpleText(self:GetValueText(), "GCSmallFont3D2D", w, 0, clr, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
	else
		labelH = 30

		draw.SimpleText(self:GetValueText(), "GCSmallFont3D2D", w * 0.5, 0, clr, TEXT_ALIGN_CENTER, TEXT_ALIGN_TOP)
	end

	local trackH = self:GetTrackHeight()
	local inset = self:GetTrackInset()
	local usable = w - inset * 2
	local trackY = labelH + (h - labelH - trackH) * 0.5
	local radius = trackH * 0.5

	RNDX.Draw(radius, inset, trackY, usable, trackH, backgroundColor)

	local fillW = usable * self.displayFraction
	if (fillW > 0) then
		RNDX.Draw(radius, inset, trackY, fillW, trackH, Color(clr.r, clr.g, clr.b, 200))
	end

	RNDX.DrawOutlined(radius, inset, trackY, usable, trackH, clr, 2)

	local knobBonus = self.dragging and 8 or (self:IsHovered() and 4 or 0)
	local knobSize = trackH + 10 + knobBonus
	local knobX = inset + usable * self.displayFraction
	local knobY = trackY + trackH * 0.5

	RNDX.Draw(knobSize * 0.5, knobX - knobSize * 0.5, knobY - knobSize * 0.5, knobSize, knobSize, clr)
end

vgui.Register("ixGC3D2DSlider", PANEL, "Panel")
