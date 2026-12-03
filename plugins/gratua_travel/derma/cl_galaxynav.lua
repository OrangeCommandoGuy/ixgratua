DEFINE_BASECLASS("ixGC3D2DBase")

local PANEL = {}

local blueMain = Color(73, 114, 230)
local redSecondary = Color(201, 50, 35)
local whiteYellow = Color(158, 151, 134)
local backgroundColor = Color(22, 22, 22, 100)

local gradUp = Material("vgui/gradient-u")
local gradDown = Material("vgui/gradient-d")
local gradR = Material("vgui/gradient-r")
local gradL = Material("vgui/gradient-l")

local PLANET_GLYPH = "3"

function PANEL:Init()
	self:SetSize(1500, 1100)

	self.contents = self:Add("Panel")
	self.contents:Dock(FILL)
	self.contents:DockMargin(45, 45, 45, 45)
	self.contents:InvalidateParent(true)

	self.upperLabels = self.contents:Add("Panel")
	self.upperLabels:Dock(TOP)
	self.upperLabels:SetTall(50)
	self.upperLabels.Paint = function(s, w, h)
		draw.SimpleText(L("navSystemHeader"), "GCSmallFont3D2D", 0, 0, whiteYellow, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		draw.SimpleText(L("navConnected"), "GCSmallFont3D2D", w - 36, 0, whiteYellow, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		draw.SimpleText("3", "GCFontelloSmallFont3D2D", w, 0, whiteYellow, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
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
		draw.SimpleText(L("navModule"), "GCTitleFont3D2D", 0, 0 + hOffsetMain, blueMain, TEXT_ALIGN_LEFT, TEXT_ALIGN_BOTTOM)
		draw.SimpleText(
			L("navPlotPrompt")..loading[loadingIndex],
			"GCSubTitleFont3D2D",
			0,
			25 + hOffsetMain,
			blueMain,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)

		local glyph = "s"
		surface.SetFont("GCFontelloLargeFont3D2D")
		local fW, fH = surface.GetTextSize(glyph)

		local thickness = 4
		local hOffset = 12
		RNDX.Draw(16, w - fW - 16, fH * 0.1, fW * 1.25 + 16, fH * 1.25, backgroundColor)
		RNDX.DrawOutlined(16, w - fW - 16, fH * 0.1, fW * 1.25 + 16, fH * 1.25, blueMain, thickness)
		draw.SimpleText(glyph, "GCFontelloLargeFont3D2D", w, hOffset + hOffsetMain, blueMain, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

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
	self.divider:SetColor(blueMain)
	self.divider:DockMargin(0, 0, 0, 10)
	self.divider:SetTall(3)

	self.navContents = self.contents:Add("Panel")
	self.navContents:Dock(FILL)
	self.navContents:DockMargin(12, 12, 12, 12)

	self.navButton = self.navContents:Add("ixGC3D2DButton")
	self.navButton:SetFont("GCSubTitleFont3D2D")
	self.navButton:SetText(L("navOpenMap"))
	self.navButton:SetColor(blueMain)
	self.navButton:Dock(BOTTOM)
	self.navButton:SetTall(75)
	self.navButton.DoClick = function()
		vgui.Create("ixGratuaGalaxyMap")
	end

	self.navData = self.navContents:Add("Panel")
	self.navData:Dock(FILL)
	self.navData.Paint = function(s, w, h)
		local GC = ix.gratua
		local planet = ix.spaceFlights.GetCurrentPlanet()
		local inHyper = ix.spaceFlights.IsInHyperspace()
		local fuel, maxFuel = ix.spaceFlights.GetFuel(), ix.spaceFlights.GetMaxFuel()
		local frac = (maxFuel > 0) and (fuel / maxFuel) or 0
		local fuelColor = (frac <= 0.2) and redSecondary or blueMain

		local colW = w * 0.4
		local cx, cy = colW * 0.5, h * 0.5
		surface.SetFont("GCFontelloGiantFont3D2D")
		local _, gH = surface.GetTextSize(PLANET_GLYPH)
		local r = gH * 0.5

		GC.DrawDotField(cx - colW * 0.44, cy - h * 0.38, colW * 0.88, h * 0.76, GC.WithAlpha(blueMain, 30), 30, 2)
		GC.DrawFilledCircle(cx, cy, r * 0.92, GC.WithAlpha(blueMain, 18))
		GC.DrawRing(cx, cy, r * 1.16, 2, GC.WithAlpha(blueMain, 70), 64)
		GC.DrawRing(cx, cy, r, 3, blueMain, 64)
		draw.SimpleText(PLANET_GLYPH, "GCFontelloGiantFont3D2D", cx, cy, blueMain, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		GC.DrawBrackets(colW * 0.05, h * 0.1, colW * 0.9, h * 0.8, 22, 3, GC.WithAlpha(blueMain, 150), "all")

		local dx, dw, pad = w * 0.44, w * 0.56, 28
		GC.DrawBrackets(dx, h * 0.1, dw - pad, h * 0.8, 22, 3, GC.WithAlpha(blueMain, 150), "all")

		local rx, rw = dx + pad, dw - pad * 2
		GC.DrawChevron(rx, h * 0.18 - 9, 34, 18, GC.WithAlpha(blueMain, 180), "o")
		draw.SimpleText(L("navDataHeader"), "GCSubTitleFont3D2D", rx + 48, h * 0.18, whiteYellow, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		GC.DrawTitleRule(rx, h * 0.26, rw, GC.WithAlpha(blueMain, 200), 3)

		local function StatRow(ry, caption, value, vColor)
			draw.SimpleText(caption, "GCSmallFont3D2D", rx, ry, whiteYellow, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			draw.SimpleText(value, "GCTitleFont3D2D", rx + rw, ry, vColor or blueMain, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
			surface.SetDrawColor(GC.WithAlpha(blueMain, 55))
			surface.DrawRect(rx, ry + h * 0.08, rw, 2)
		end

		local locationText = inHyper and L("navInHyperspace") or (planet and planet:GetName() or L("navUnknown"))
		StatRow(h * 0.38, L("navCurrentPlanet"), locationText)

		local statusKey = inHyper and "navStatusTransit"
			or (ix.spaceFlights.GetLocationByMap() and "navStatusDocked")
			or (ix.spaceFlights.IsHubMap() and "navStatusOrbit")
			or "navUnknown"
		StatRow(h * 0.54, L("navStatus"), L(statusKey))

		draw.SimpleText(L("mapStatFuel"), "GCSmallFont3D2D", rx, h * 0.68, whiteYellow, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		draw.SimpleText(fuel.." / "..maxFuel, "GCTitleFont3D2D", rx + rw, h * 0.68, fuelColor, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		GC.DrawMeter(rx, h * 0.76, rw, h * 0.08, 24, math.Round(24 * frac), fuelColor, GC.WithAlpha(blueMain, 45), false)
	end
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(8, 8, 8, 255)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(blueMain)
	local gridSize = 100
	local offsetX = (w % gridSize) / 2
	local offsetY = (h % gridSize) / 2

	for x = offsetX, w - 3, gridSize do
		surface.DrawRect(x, 0, 3, h)
	end

	for y = offsetY, h - 3, gridSize do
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
end

vgui.Register("ixGCGalaxyNav", PANEL, "ixGC3D2DBase")
