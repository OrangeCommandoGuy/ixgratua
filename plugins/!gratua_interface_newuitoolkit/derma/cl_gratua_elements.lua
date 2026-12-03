local backgroundColor = Color(22, 22, 22)
local mainColor = Color(223, 62, 50)
local backMainColor = Color(201, 50, 35)

DEFINE_BASECLASS("DButton")
local PANEL = {}

function PANEL:Init()
	self:SetFont("GCButtonFont")
	self:SetTextColor(mainColor)
	self:SetPaintBackground(false)
	self:SetContentAlignment(4)
	self:SetTextInset(ix.gratua.Scale(18), 0)
end

function PANEL:SetText(text, noTranslation)
	BaseClass.SetText(self, noTranslation and text:utf8upper() or L(text):utf8upper())
end

function PANEL:PaintBackground(width, height)
	local clr = Color(223, 62, 50)
	local hoverFactor

	if (self:IsHovered() or self.bSelected) then
		clr.a = 255
		hoverFactor = 1
	else
		clr.a = 45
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

	local newHoverFactor = Lerp(FrameTime() * 5, self.oldHoverFactor, hoverFactor)
	self.oldHoverFactor = newHoverFactor

	local pad = math.min(width, height) * 0.05

	local barW = math.min(ix.gratua.Scale(12), math.max(1, width * 0.04))
	local barH = math.max(1, height * 0.33)
	local barX = pad * 0.5
	local barY1 = pad
	local barY2 = height - barH - pad

	local underlineH = math.max(1, height * 0.05)
	local underlineW = math.max(0, (width - pad * 2) * newHoverFactor)
	local underlineX = pad * 0.5
	local underlineY = underlineH + barY2 + barH * 0.825

	surface.DrawRect(underlineX, underlineY, underlineW, underlineH)

	surface.DrawRect(barX, barY1, barW, barH)
	surface.DrawRect(barX, barY2, barW, barH)
end

function PANEL:PlaySound(snd, vol)
	EmitSound(snd, Vector(0, 0, 0), -2, CHAN_AUTO, vol or 1, 75, 0, math.random(90, 110), 1)
end

function PANEL:OnCursorEntered()
	self:PlaySound("gratua/bank/cyberpunk/ui_menu_hover.wav", 0.2)
end

function PANEL:OnMousePressed(code)
	self:PlaySound("gratua/bank/elysium/switch-0"..math.random(1, 4)..".wav")

	if (code == MOUSE_LEFT and self.DoClick) then
		self:DoClick(self)
	elseif (code == MOUSE_RIGHT and self.DoRightClick) then
		self:DoRightClick(self)
	end
end

function PANEL:Paint(width, height)
	self:PaintBackground(width, height)
	BaseClass.Paint(self, width, height)
end

vgui.Register("ixGCTextButton", PANEL, "DButton")

DEFINE_BASECLASS("DTextEntry")
PANEL = {}

function PANEL:Init()
	self:SetFont("GCTextEntryFont")
	self:SetTextColor(mainColor)
	self:SetHighlightColor(mainColor)
	self:SetCursorColor(mainColor)
	self:SetContentAlignment(4)
	self:SetTextInset(ix.gratua.Scale(10), 0)
	self:SetDrawLanguageID(false)

	self:SetPlaceholderColor(backMainColor)
	self:SetPlaceholderText(L("gcTypeSomething"))
end

function PANEL:PlaySound(snd)
	EmitSound(snd, Vector(0, 0, 0), -2, CHAN_AUTO, 1, 75, 0, math.random(90, 110), 1)
end

function PANEL:OnMousePressed(code)
	self:PlaySound("gratua/bank/elysium/small-button-click-01.wav")

	if (code == MOUSE_LEFT and self.DoClick) then
		self:DoClick(self)
	elseif (code == MOUSE_RIGHT and self.DoRightClick) then
		self:DoRightClick(self)
	end
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(mainColor)
	surface.DrawOutlinedRect(0, 0, w, h, 1)

	if (self.GetPlaceholderText
		and self.GetPlaceholderColor
		and self:GetPlaceholderText()
		and self:GetPlaceholderText():Trim() != ""
		and self:GetPlaceholderColor()
		and (!self:GetText() or self:GetText() == "")) then
		local oldText = self:GetText()

		local str = self:GetPlaceholderText()
		if (str:StartWith("#")) then
			str = str:utf8sub(2)
		end

		str = language.GetPhrase(str)

		self:SetText(str)
		self:DrawTextEntryText(self:GetPlaceholderColor(), self:GetHighlightColor(), self:GetCursorColor())
		self:SetText(oldText)

		return
	end

	self:DrawTextEntryText(self:GetTextColor(), self:GetHighlightColor(), self:GetCursorColor())
end

vgui.Register("ixGCTextEntry", PANEL, "DTextEntry")

DEFINE_BASECLASS("DScrollPanel")
PANEL = {}

local length = 0.5
local ease = 0.25
local amount = 30

local function Sign(num)
	return num > 0
end

local function GetBiggerPos(signOld, signNew, old, new)
	if (signOld != signNew) then return new end

	if (signNew) then
		return math.max(old, new)
	else
		return math.min(old, new)
	end
end

local tScroll = 0
local newerT = 0

function PANEL:Init()
	local vBar = self:GetVBar()

	function vBar.btnGrip:Paint(w, h)
		local clr = Color(223, 62, 50)
		clr.a = self:GetAlpha()

		surface.SetDrawColor(clr)
		surface.DrawRect(0, 0, w, h)
	end

	function vBar:AddScroll(dlta)
		self.Old_Pos = nil
		self.Old_Sign = nil

		local oldScroll = self:GetScroll()

		dlta = dlta * amount

		local anim = self:NewAnimation(length, 0, ease)
		anim.StartPos = oldScroll
		anim.TargetPos = oldScroll + dlta + tScroll
		tScroll = tScroll + dlta

		local ctime = RealTime()
		local doingScroll = true
		newerT = ctime

		anim.Think = function(anim, pnl, fraction)
			local nowpos = Lerp(fraction, anim.StartPos, anim.TargetPos)

			if (ctime == newerT) then
				self:SetScroll(GetBiggerPos(self.Old_Sign, Sign(dlta), self.Old_Pos, nowpos))
				tScroll = tScroll - (tScroll * fraction)
			end

			if (doingScroll) then
				self.Old_Sign = Sign(dlta)
				self.Old_Pos = nowpos
			end

			if (ctime != newerT) then
				doingScroll = false
			end
		end

		return math.Clamp(self:GetScroll() + tScroll, 0, self.CanvasSize) != self:GetScroll()
	end
end

vgui.Register("ixGCScrollPanel", PANEL, "DScrollPanel")

DEFINE_BASECLASS("DButton")
PANEL = {}

function PANEL:Init()
	self:SetFont("GCButtonFontBox")
	self:SetTextColor(mainColor)
	self:SetPaintBackground(false)
	self:SetContentAlignment(4)
	self:SetTextInset(ix.gratua.Scale(5), 0)
end

function PANEL:SetText(text, noTranslation)
	BaseClass.SetText(self, noTranslation and text:utf8upper() or L(text):utf8upper())
end

function PANEL:PaintBackground(width, height)
	local clr = Color(223, 62, 50)
	local hoverFactor

	if (self:IsHovered() or self.bSelected) then
		clr.a = 255
		hoverFactor = 1
	else
		clr.a = 45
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

	local newHoverFactor = Lerp(FrameTime() * 5, self.oldHoverFactor, hoverFactor)
	self.oldHoverFactor = newHoverFactor

	draw.RoundedBox(8, 0, 0, width, height, clr)
	draw.RoundedBox(8, 1, 1, width - 2, height - 2, backgroundColor)
end

function PANEL:Paint(width, height)
	self:PaintBackground(width, height)
	BaseClass.Paint(self, width, height)
end

function PANEL:PlaySound(snd, vol)
	EmitSound(snd, Vector(0, 0, 0), -2, CHAN_AUTO, vol or 1, 75, 0, math.random(90, 110), 1)
end

function PANEL:OnCursorEntered()
	self:PlaySound("gratua/bank/cyberpunk/ui_menu_hover.wav", 0.2)
end

function PANEL:OnMousePressed(code)
	self:PlaySound("gratua/bank/elysium/switch-0"..math.random(1, 4)..".wav")

	if (code == MOUSE_LEFT and self.DoClick) then
		self:DoClick(self)
	elseif (code == MOUSE_RIGHT and self.DoRightClick) then
		self:DoRightClick(self)
	end
end

vgui.Register("ixGCButton", PANEL, "DButton")

DEFINE_BASECLASS("ixGCButton")
PANEL = {}

AccessorFunc(PANEL, "classIcon", "ClassIcon")

function PANEL:Init()
	self:SetFont("GCButtonFontBox")
	self:SetTextColor(mainColor)
	self:SetPaintBackground(false)
	self:SetContentAlignment(7)
	self:SetTextInset(ix.gratua.Scale(35), 0)

	self.lowerText = self:Add("DLabel")
	self.lowerText:Dock(FILL)
	self.lowerText:SetText("")
	self.lowerText:SetFont("GCButtonFontSmallBox")
	self.lowerText:SetTextColor(mainColor)
	self.lowerText:SetContentAlignment(1)
	self.lowerText:SetTextInset(ix.gratua.Scale(45), 0)
end

function PANEL:SetLowerText(text)
	self.lowerText:SetText(string.utf8upper(text))
end

function PANEL:PaintBackground(width, height)
	local clr = Color(223, 62, 50)
	local hoverFactor

	if (self:IsHovered() or self.bSelected) then
		clr.a = 255
		hoverFactor = 1
	else
		clr.a = 45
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

	local newHoverFactor = Lerp(FrameTime() * 5, self.oldHoverFactor, hoverFactor)
	self.oldHoverFactor = newHoverFactor

	paint.startPanel(self)
	paint.outlines.drawOutline(0, 0, 0, width, height, {clr, clr}, nil, 1)
	paint.endPanel()

	surface.DrawRect(15, 6, width * 0.02, height * 0.33)
	surface.DrawRect(15, height - height * 0.33 - 6, width * 0.02, height * 0.33)
end

function PANEL:Paint(width, height)
	self:PaintBackground(width, height)
	BaseClass.Paint(self, width, height)
end

function PANEL:PlaySound(snd, vol)
	EmitSound(snd, Vector(0, 0, 0), -2, CHAN_AUTO, vol or 1, 75, 0, math.random(90, 110), 1)
end

function PANEL:OnCursorEntered()
	self:PlaySound("gratua/bank/cyberpunk/ui_menu_hover.wav", 0.2)
end

function PANEL:OnMousePressed(code)
	self:PlaySound("gratua/bank/elysium/switch-0"..math.random(1, 4)..".wav")

	if (code == MOUSE_LEFT and self.DoClick) then
		self:DoClick(self)
	elseif (code == MOUSE_RIGHT and self.DoRightClick) then
		self:DoRightClick(self)
	end
end

vgui.Register("ixGCLoadButton", PANEL, "DButton")
