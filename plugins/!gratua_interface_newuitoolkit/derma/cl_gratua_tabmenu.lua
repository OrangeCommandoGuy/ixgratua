local playHover, playPress = ix.gratua.PlayHover, ix.gratua.PlayPress

local PANEL = {}

AccessorFunc(PANEL, "activeText", "ActiveText")
AccessorFunc(PANEL, "code", "Code")
AccessorFunc(PANEL, "textSizeRef", "TextSizeRef")
AccessorFunc(PANEL, "selected", "Selected", FORCE_BOOL)
AccessorFunc(PANEL, "buttonList", "ButtonList")

function PANEL:Init()
	self:SetActiveText("")
	self:SetCode("")
	self:SetTextSizeRef(40)
	self:SetSelected(false)
	self:SetButtonList({})
	self:SetCursor("hand")

	self.slide = 0
	self.bLast = false
	self:SetMouseInputEnabled(true)
end

function PANEL:GetFontName()
	return ix.gratua.GetFont("disp", self:GetTextSizeRef())
end

function PANEL:GetCodeFont()
	return ix.gratua.GetFont("aur", 13)
end

function PANEL:SetText(text, bNoTranslation)
	self:SetActiveText(bNoTranslation and text or text)
	return self
end

function PANEL:SizeToContents()
	local GC = ix.gratua
	surface.SetFont(self:GetFontName())
	local _, th = surface.GetTextSize(self:GetActiveText():utf8upper())
	self:SetTall(th + GC.Scale(14) * 2)
	return self
end

function PANEL:SetButtonList(list, bNoAdd)
	if (!bNoAdd) then
		list[#list + 1] = self
	end

	self.buttonList = list
end

function PANEL:SetSelected(bValue)
	self.selected = bValue

	if (bValue) then
		self:OnSelected()
	end
end

function PANEL:OnSelected()
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local active = self:GetSelected()
	local hovered = self:IsHovered()
	local lit = hovered or active

	self.slide = GC.Approach(self.slide, lit and 1 or 0)
	local slideX = GC.Scale(7) * self.slide

	if (!self.bLast) then
		local t = math.max(1, GC.Scale(2))
		surface.SetDrawColor(c.redGhost)
		surface.DrawRect(0, h - t, w, t)
	end

	local color = active and c.red or GC.LerpColor(self.slide, c.txDim, c.tx)
	local cy = h * 0.5
	local x = slideX

	local code = self:GetCode()
	if (code and code != "") then
		local codeFont = self:GetCodeFont()
		GC.DrawAurText(code, codeFont, x, cy, GC.WithAlpha(c.redDim, 178), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		x = x + GC.AurTextSize(code, codeFont) + GC.Scale(14)
	end

	local label = self:GetActiveText():utf8upper()
	label = ix.gratua.editor.Ellipsize(label, self:GetFontName(), w - x - GC.Scale(14))
	GC.DrawText(label, self:GetFontName(), x, cy, color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

function PANEL:OnCursorEntered()
	playHover(self)
end

function PANEL:OnCursorExited()
	self.armed = nil
end

function PANEL:OnMousePressed(code)
	if (code != MOUSE_LEFT) then return end
	playPress(self)
	self.armed = true
end

function PANEL:OnMouseReleased(code)
	local armed = self.armed
	self.armed = nil
	if (code != MOUSE_LEFT or !armed) then return end

	for i = 1, #self.buttonList do
		local other = self.buttonList[i]
		if (IsValid(other)) then
			other.selected = false
		end
	end

	self:SetSelected(true)

	if (self.DoClick) then
		self:DoClick(self)
	end
end

ix.gratua.Focusable(PANEL)
vgui.Register("ixGratuaTabButton", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	local GC = ix.gratua

	self.buttons = {}
	self.barY = nil

	GC.DockPadding(self, 34, 30, 34, 34)

	self.title = self:Add("ixGratuaLabel")
	self.title:SetPreset("sub")
	self.title:SetTextSize(14)
	self.title:SetText(L("gcTerminalNav"))
	self.title:Dock(TOP)
	GC.DockMargin(self.title, 0, 0, 0, 18)

	self.scroll = self:Add("ixGratuaScroll")
	self.scroll:Dock(FILL)
end

function PANEL:SetTitle(text)
	self.title:SetText(text)
	self:InvalidateLayout()
	return self
end

function PANEL:AddItem(name, code)
	local GC = ix.gratua

	local button = self.scroll:Add("ixGratuaTabButton")
	button:SetActiveText(name)
	button:SetCode(code or GC.Codeify(name))
	button:SetButtonList(self.buttons)
	button:Dock(TOP)
	button:SizeToContents()

	for i = 1, #self.buttons do
		self.buttons[i].bLast = (i == #self.buttons)
	end

	return button
end

function PANEL:Select(button)
	for i = 1, #self.buttons do
		self.buttons[i]:SetSelected(self.buttons[i] == button)
	end
end

function PANEL:AddAction(name, code, callback)
	local GC = ix.gratua

	local button = self:Add("ixGratuaTabButton")
	button:SetActiveText(name)
	button:SetCode(code or GC.Codeify(name))
	button:SetButtonList({})
	button:SetTextSizeRef(30)
	button.bLast = true
	button:Dock(BOTTOM)
	GC.DockMargin(button, 0, 12, 0, 0)
	button:SizeToContents()

	button.DoClick = function(s)
		s:SetSelected(false)

		if (isfunction(callback)) then
			callback()
		end
	end

	self.actionButton = button
	self:InvalidateLayout()

	return button
end

function PANEL:Relayout()
	self.maxTall = self.maxTall or self:GetTall()

	self.title:SizeToContents()

	local _, padTop, _, padBottom = self:GetDockPadding()
	local _, _, _, titleGap = self.title:GetDockMargin()
	local needed = padTop + padBottom + self.title:GetTall() + titleGap

	for i = 1, #self.buttons do
		needed = needed + self.buttons[i]:GetTall()
	end

	if (IsValid(self.actionButton)) then
		needed = needed + self.actionButton:GetTall() + ix.gratua.Scale(12)
	end

	self:SetTall(math.min(needed, self.maxTall))
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors

	GC.DrawDashedRect(0, 0, w, h, c.redLine, math.max(1, GC.Scale(2)))

	DisableClipping(true)
	GC.DrawBrackets(0, 0, w, h, GC.Scale(34), GC.Scale(3), c.red, "tlbr", GC.Scale(-2))
	DisableClipping(false)

	local active
	for i = 1, #self.buttons do
		if (self.buttons[i]:GetSelected()) then
			active = self.buttons[i]
			break
		end
	end

	if (!IsValid(active)) then
		return
	end

	local _, screenY = active:LocalToScreen(0, active:GetTall() * 0.5)
	local _, target = self:ScreenToLocal(0, screenY)
	self.barY = self.barY and GC.Approach(self.barY, target) or target

	local barW = math.max(1, GC.Scale(7))
	local barH = GC.Scale(34)
	local bx = w - barW - GC.Scale(3)
	local top = self.scroll:GetY() + barH * 0.5
	local bottom = self.scroll:GetY() + self.scroll:GetTall() - barH * 0.5
	local y = math.Clamp(self.barY, top, bottom) - barH * 0.5

	if (RNDX) then
		GC.DrawGlow(bx, y, barW, barH, GC.WithAlpha(c.redGlow, 160), GC.Scale(10))
	end

	surface.SetDrawColor(c.red)
	surface.DrawRect(bx, y, barW, barH)
end

vgui.Register("ixGratuaTabRail", PANEL, "EditablePanel")
