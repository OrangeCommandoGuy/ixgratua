DEFINE_BASECLASS("ixSubpanelParent")
local PANEL = {}

local animationTime = 1

AccessorFunc(PANEL, "bCharacterOverview", "CharacterOverview", FORCE_BOOL)

do
	local stock = baseclass.Get("ixMenu")
	if (stock) then
		for _, name in ipairs({
			"TransitionSubpanel",
			"HideBackground",
			"ShowBackground",
			"GetActiveTab",
			"OnKeyCodePressed",
			"Think",
			"Remove",
			"AddManuallyPaintedChild"
		}) do
			if (isfunction(stock[name])) then
				PANEL[name] = stock[name]
			end
		end
	end
end

local function Sw(px) return ix.gratua.ScaleW(px) end
local function Sh(px) return ix.gratua.ScaleH(px) end
local function Ss(px) return ix.gratua.Scale(px) end

function PANEL:GetContentRect()
	local x, y = Sw(486), Sh(150)

	return x, y, ScrW() - Sw(54) - x, ScrH() - Sh(150) - y
end

function PANEL:GetStandardSubpanelSize()
	local _, _, w, h = self:GetContentRect()
	return w, h
end

function PANEL:SetSubpanelPos(id, x)
	local active = self.subpanels[id]
	if (!active) then return end

	active:SetPos(x, 0)

	local cur = active
	while (IsValid(cur)) do
		local left = cur.GetLeftPanel and cur:GetLeftPanel()
		if (IsValid(left)) then
			left:MoveLeftOf(cur, self.padding + self.leftOffset)
		end

		cur = left
	end

	cur = active

	while (IsValid(cur)) do
		local right = cur.GetRightPanel and cur:GetRightPanel()
		if (IsValid(right)) then
			right:MoveRightOf(cur, self.padding)
		end

		cur = right
	end
end

function PANEL:Init()
	if (IsValid(ix.gui.menu)) then
		ix.gui.menu:Remove()
	end

	ix.gui.menu = self

	BaseClass.Init(self)

	self:SetPadding(0)
	self.leftOffset = 0

	self.manualChildren = {}
	self.noAnchor = CurTime() + 0.4
	self.anchorMode = true
	self.currentAlpha = 0
	self.currentBlur = 0

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)

	self:BuildChrome()
	self:PopulateTabs()

	self:MakePopup()
	self:OnOpened()
end

function PANEL:BuildChrome()
	local GC = ix.gratua
	local c = GC.colors

	self.scanrail = self:Add("ixGratuaScanrail")
	self.scanrail:SetPos(0, Sh(6))
	self.scanrail:SetSize(ScrW(), Ss(26))

	self.sigil = self:Add("ixGratuaSigil")
	self.sigil:SetPos(Sw(54), Sh(120))
	self.sigil:SetSize(Ss(360), Ss(80))
	self.sigil:SetTitle("")
	self.sigil:SetSubtitle("THE TERMINAL · BUILD "..(Schema and Schema.ver or "3.2.0"))

	self.nav = self:Add("ixGratuaTabRail")
	self.nav:SetPos(Sw(54), Sh(212))
	self.nav:SetSize(Ss(392), Sh(640))
	self.nav:SetTitle(L("gcTerminalNav"))

	self.nav:AddAction(L("gcBackToMenu"), "EXIT", function()
		Derma_Query(L("gcReturnConfirm"), L("gcBackToMenu"), L("gcYes"), function()
			net.Start("ixReturnToMenu")
			net.SendToServer()

			if (IsValid(self)) then
				self:Remove()
			end
		end, L("gcNo"))
	end)

	self.chevrons = self:Add("ixGratuaChevrons")
	self.chevrons:SetCount(8)
	self.chevrons:SetGap(7)
	self.chevrons:SetColor(GC.WithAlpha(c.red, 215))
	self.chevrons:SetPattern(function(i)
		local outline = (i % 3 == 0)
		return outline and "o" or "t", outline and 42 or 56, outline and 26 or 18
	end)
	self.chevrons:SetSize(Sw(440), Ss(28))
	self.chevrons:SetPos(Sw(54), ScrH() - Sh(48) - Ss(28))

	self.protocol = self:Add("ixGratuaLabel")
	self.protocol:SetPreset("aur")
	self.protocol:SetTextSize(15)
	self.protocol:SetText("CLAN ORDO · VENGEANCE PROTOCOL")
	self.protocol:SizeToContents()
	self.protocol:SetPos(Sw(54), ScrH() - Sh(118))

	self.ruler = self:Add("ixGratuaRuler")
	self.ruler:SetPos(Sw(520), ScrH() - Sh(54) - Ss(28))
	self.ruler:SetSize(ScrW() - Sw(60) - Sw(520), Ss(28))

	self.parallax = {
		{
			p = self.sigil,
			x = Sw(54),
			y = Sh(120),
			dx = 0.55,
			dy = 0.45
		},
		{
			p = self.chevrons,
			x = Sw(54),
			y = ScrH() - Sh(48) - Ss(28),
			dx = 0.85,
			dy = 0.55
		},
		{
			p = self.protocol,
			x = Sw(54),
			y = ScrH() - Sh(118),
			dx = 0.70,
			dy = 0.50
		},
		{
			p = self.ruler,
			x = Sw(520),
			y = ScrH() - Sh(54) - Ss(28),
			dx = 0.40,
			dy = 0.30
		}
	}
end

function PANEL:UpdateChromeParallax()
	if (!self.parallax) then
		return
	end

	local maxX, maxY = Ss(12), Ss(8)
	local tx = (gui.MouseX() / ScrW() - 0.5) * 2
	local ty = (gui.MouseY() / ScrH() - 0.5) * 2

	self.pX = ix.gratua.Approach(self.pX, tx, 6)
	self.pY = ix.gratua.Approach(self.pY, ty, 6)

	for _, l in ipairs(self.parallax) do
		if (IsValid(l.p)) then
			l.p:SetPos(l.x + self.pX * maxX * l.dx, l.y + self.pY * maxY * l.dy)
		end
	end
end

function PANEL:OnOpened()
	self:SetAlpha(0)

	self:CreateAnimation(animationTime, {
		target = {currentAlpha = 255},
		easing = "outQuint",

		Think = function(animation, panel)
			panel:SetAlpha(panel.currentAlpha)
		end
	})
end

function PANEL:PopulateTabs()
	local default
	local tabs = {}

	hook.Run("CreateMenuButtons", tabs)

	if (ix.gratua.ApplyTabPages) then
		ix.gratua.ApplyTabPages(tabs)
	end

	for name, info in SortedPairsByMemberValue(tabs, "RowNumber", false) do
		local bTable = istable(info)

		if (bTable and info.gratuaCuun) then
			local subpanel = self:AddSubpanel(name, true)
			local id = subpanel.subpanelID
			subpanel.info = info
			subpanel:SetPaintedManually(true)
			subpanel:SetTitle(nil)
			subpanel:SetSize(ScrW(), ScrH())
			subpanel.Paint = function(panel, width, height) end

			local code = info.code or info.Code or ix.gratua.Codeify(name, 4, tostring(info.RowNumber or ""))

			local button = self.nav:AddItem(L(name), code)
			button.id = id
			button.OnSelected = function()
				self:TransitionSubpanel(id)
			end

			if (info.PopulateTabButton) then
				info:PopulateTabButton(button)
			end

			if (info.bDefault) then
				default = button
			end
		end
	end

	if (ix.gui.lastMenuTab) then
		for i = 1, #self.nav.buttons do
			if (self.nav.buttons[i].id == ix.gui.lastMenuTab) then
				default = self.nav.buttons[i]
				break
			end
		end
	end

	if (!IsValid(default) and #self.nav.buttons > 0) then
		default = self.nav.buttons[1]
	end

	self.nav:Relayout()

	self.nav:MoveToFront()

	if (IsValid(default)) then
		default:SetSelected(true)
		self:SetActiveSubpanel(default.id, 0)
	end
end

function PANEL:Paint(width, height)
	self:UpdateChromeParallax()

	Derma_DrawBackgroundBlur(self)

	ix.gratua.DrawMenuBackground(width, height)

	self:PaintSubpanels(width, height)

	for i = 1, #self.childPanels do
		local panel = self.childPanels[i]
		if (IsValid(panel)) then
			panel:PaintManual()
		end
	end

	for i = 1, #self.manualChildren do
		local panel = self.manualChildren[i]
		if (IsValid(panel)) then
			panel:PaintManual()
		end
	end

	if (self.GetActiveTab and self:GetActiveTab() == ix.gratua.PAGE_CHAR
		and IsValid(ix.gui.inv1) and ix.gui.inv1.childPanels) then
		for i = 1, #ix.gui.inv1.childPanels do
			local panel = ix.gui.inv1.childPanels[i]
			if (IsValid(panel)) then
				panel:PaintManual()
			end
		end
	end
end

PANEL.vhsX = 0.001
PANEL.vhsY = 0.001
PANEL.videoGlitch = 0.005

function PANEL:PaintOver(w, h)
	local GC = ix.gratua
	local factor = (self:GetAlpha() / 255)

	GC.DrawMenuEffects(w, h, factor, self.vhsX, self.vhsY)

	if (ix.shader and ix.shader.Panel) then
		ix.shader.Panel(self, "crt", "ui", {scanPitch = 5, scanGlow = 0.0025, grille = 0.5})
	end
end

vgui.Register("ixMenu", PANEL, "ixSubpanelParent")

ix.gui.lastMenuTab = nil
