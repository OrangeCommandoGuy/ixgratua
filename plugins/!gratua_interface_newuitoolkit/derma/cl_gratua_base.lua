local PANEL = {}

AccessorFunc(PANEL, "fillColor", "FillColor")
AccessorFunc(PANEL, "borderColor", "BorderColor")
AccessorFunc(PANEL, "borderThickness", "BorderThickness")
AccessorFunc(PANEL, "notchSize", "NotchSize")
AccessorFunc(PANEL, "notchCorners", "NotchCorners")
AccessorFunc(PANEL, "bracketColor", "BracketColor")
AccessorFunc(PANEL, "bracketSize", "BracketSize")
AccessorFunc(PANEL, "bracketThickness", "BracketThickness")
AccessorFunc(PANEL, "bracketInset", "BracketInset")

function PANEL:Init()
	local GC = ix.gratua

	self:SetFillColor(nil)
	self:SetBorderColor(GC.colors.lineRest)
	self:SetBorderThickness(2)
	self:SetNotchSize(0)
	self:SetNotchCorners("all")
	self:SetBracketColor(GC.colors.red)
	self:SetBracketSize(34)
	self:SetBracketThickness(3)
	self:SetBracketInset(-2)

	self.brackets = false
	self.dashed = false
	self.gradient = true
	self.worn = false
end

function PANEL:SetBrackets(corners)
	self.brackets = corners or "all"
	return self
end

function PANEL:SetDashed(bEnabled)
	self.dashed = bEnabled != false
	return self
end

function PANEL:SetGradient(bEnabled, color)
	self.gradient = bEnabled != false
	self.gradientColor = color
	return self
end

function PANEL:SetFillColor(color)
	self.fillColor = color
	self.surfaceAlpha = nil
end

function PANEL:SetWorn(opts)
	self.worn = opts != false
	self.wornOpts = istable(opts) and opts or nil
	return self
end

function PANEL:SetShadow(tier)
	self.shadowTier = tier or false
	return self
end

function PANEL:SetGlow(bEnabled)
	self.glow = bEnabled != false
	return self
end

function PANEL:SetVariant(name)
	local GC = ix.gratua
	local c = GC.colors

	if (name == "panel") then
		self:SetFillColor(GC.WithAlpha(c.surface, 224))
		self.surfaceAlpha = 224
		self:SetBorderColor(c.lineRest)
		self:SetBorderThickness(2)
		self.shadowTier = self.shadowTier or "rest"
	elseif (name == "panelOpaque") then
		self:SetFillColor(GC.WithAlpha(c.surfaceTop, 255))
		self.surfaceAlpha = 255
		self:SetBorderColor(c.lineRest)
		self.shadowTier = self.shadowTier or "rest"
	elseif (name == "clipTR") then
		self:SetVariant("panel")
		self:SetNotchSize(26)
		self:SetNotchCorners("tr")
	elseif (name == "clipBL") then
		self:SetVariant("panel")
		self:SetNotchSize(26)
		self:SetNotchCorners("bl")
	elseif (name == "clipBoth") then
		self:SetVariant("panel")
		self:SetNotchSize(26)
		self:SetNotchCorners("trbl")
	elseif (name == "cyan") then
		self:SetFillColor(Color(8, 14, 16, 235))
		self:SetBorderColor(c.cyanDim)
		self:SetBracketColor(c.cyan)
		self.gradientColor = c.cyan
		self.shadowTier = self.shadowTier or "rest"
	elseif (name == "amber") then
		self:SetFillColor(GC.WithAlpha(c.surface, 220))
		self.surfaceAlpha = 220
		self:SetBorderColor(c.amberDim)
		self:SetBracketColor(c.amber)
		self.gradientColor = c.amber
		self.shadowTier = self.shadowTier or "rest"
	elseif (name == "dashed") then
		self:SetFillColor(nil)
		self:SetBorderColor(c.redLine)
		self:SetDashed(true)
	elseif (name == "ghost") then
		self:SetFillColor(nil)
		self:SetBorderColor(nil)
	end

	return self
end

function PANEL:GetNotch()
	local size = self:GetNotchSize()
	if (!size or size <= 0) then return nil end

	return ix.gratua.Notch(ix.gratua.Scale(size), self:GetNotchCorners())
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local notch = self:GetNotch()
	local fill = self:GetFillColor()
	local border = self:GetBorderColor()
	local t = GC.Scale(self:GetBorderThickness())
	local bGlow = self.glow != false

	if (self.shadowTier) then
		GC.DrawPanelShadow(0, 0, w, h, self.shadowTier, notch, !bGlow)
	end

	if (border and bGlow and GC.DrawGlow) then
		GC.DrawGlow(0, 0, w, h, GC.WithAlpha(border, 18), GC.Scale(9), notch)
	end

	local surfaceCard = self.surfaceAlpha and self.gradient != false and !self.dashed

	if (self.dashed) then
		if (fill) then
			GC.DrawNotchedRect(0, 0, w, h, fill, notch)
		end

		GC.DrawDashedRect(0, 0, w, h, border or GC.colors.redLine, math.max(1, t))
	elseif (surfaceCard) then
		local scope = self.worn and GC.MGFXBegin(self, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {
			notch = notch,
			alpha = self.surfaceAlpha,
			ghost = self.gradientColor and GC.WithAlpha(self.gradientColor, 20) or nil,
			border = (border and t > 0) and border or false,
			borderT = math.max(1, t),
			worn = self.worn and (self.wornOpts or true) or nil
		})
		if (scope) then
			GC.MGFXEnd()
		end
	else
		if (fill) then
			GC.DrawNotchedRect(0, 0, w, h, fill, notch)
			if (self.gradient != false) then
				GC.DrawNotchedGradient(0, 0, w, h,
					self.gradientColor and GC.WithAlpha(self.gradientColor, 26) or Color(0, 0, 0, 26), notch, true)
			end
		end

		if (border and t > 0) then
			GC.DrawNotchedBorder(0, 0, w, h, border, t, notch)
		end
	end

	if (self.worn and !surfaceCard and GC.MGFXBegin(self, w, h)) then
		GC.WornChamfer(0, 0, w, h, self:GetNotchSize() or 0, self:GetNotchCorners(), self.wornOpts)
		GC.MGFXEnd()
	end

	self:PaintBrackets(w, h)
end

function PANEL:PaintBrackets(w, h, size, corners)
	if (!self.brackets) then return end

	local GC = ix.gratua
	local oldClip = DisableClipping(true)

	GC.DrawBrackets(
		0, 0, w, h, size or GC.Scale(self:GetBracketSize()), GC.Scale(self:GetBracketThickness()),
		self:GetBracketColor() or GC.colors.red, corners or self.brackets, GC.Scale(self:GetBracketInset())
	)
	DisableClipping(oldClip)
end

vgui.Register("ixGratuaPanel", PANEL, "EditablePanel")

PANEL = {}

AccessorFunc(PANEL, "text", "Text")
AccessorFunc(PANEL, "fontStyle", "Style")
AccessorFunc(PANEL, "textSize", "TextSize")
AccessorFunc(PANEL, "textColor", "TextColor")
AccessorFunc(PANEL, "glowColor", "GlowColor")
AccessorFunc(PANEL, "alignX", "AlignX")
AccessorFunc(PANEL, "alignY", "AlignY")
AccessorFunc(PANEL, "authoredAurebesh", "AuthoredAurebesh", FORCE_BOOL)

function PANEL:Init()
	local GC = ix.gratua

	self:SetText("")
	self:SetStyle("cond")
	self:SetTextSize(24)
	self:SetTextColor(GC.colors.tx)
	self:SetGlowColor(nil)
	self:SetAlignX(TEXT_ALIGN_LEFT)
	self:SetAlignY(TEXT_ALIGN_TOP)
	self:SetMouseInputEnabled(false)

	self.upper = false
	self.shadow = false
end

function PANEL:SetPreset(name)
	local c = ix.gratua.colors

	if (name == "disp") then
		self:SetStyle("disp")
		self:SetTextColor(c.red)
		self.upper = true
	elseif (name == "dispGlow") then
		self:SetStyle("disp")
		self:SetTextColor(c.red)
		self:SetGlowColor(c.redGlow)
		self.upper = true
	elseif (name == "label") then
		self:SetStyle("label")
		self:SetTextColor(c.red)
		self.upper = true
	elseif (name == "sub") then
		self:SetStyle("sub")
		self:SetTextColor(c.txDim)
		self.upper = true
	elseif (name == "val") then
		self:SetStyle("val")
		self:SetTextColor(c.tx)
	elseif (name == "aur") then
		self:SetStyle("aur")
		self:SetTextColor(c.redMid)
		self.upper = true
	elseif (name == "body") then
		self:SetStyle("body")
		self:SetTextColor(c.tx)
	end

	return self
end

function PANEL:SetUppercase(b)
	self.upper = b != false

	return self
end

function PANEL:SetShadow(b, color)
	self.shadow = b != false
	self.shadowColor = color

	return self
end

function PANEL:SetEllipsize(b)
	self.noEllipsize = b == false

	return self
end

function PANEL:GetFontName()
	return ix.gratua.GetFont(self:GetStyle(), self:GetTextSize())
end

function PANEL:GetDisplayText()
	local raw = self:GetText() or ""
	local style = self:GetStyle()
	local authored = self:GetAuthoredAurebesh()

	if (self.cacheRaw != raw or self.cacheUpper != self.upper
		or self.cacheStyle != style or self.cacheAuthored != authored) then
		self.cacheRaw = raw
		self.cacheUpper = self.upper
		self.cacheStyle = style
		self.cacheAuthored = authored
		self.cacheDisplay = self.upper and raw:utf8upper() or raw

		if (style == "aur") then
			self.cacheDisplay = ix.gratua.AurText(self.cacheDisplay, authored)
		end

		self.cacheFitFont = nil
	end

	return self.cacheDisplay
end

function PANEL:SizeToContents()
	surface.SetFont(self:GetFontName())
	local tw, th

	if (self:GetStyle() == "aur" and !self:GetGlowColor() and !self.shadow) then
		tw, th = ix.gratua.AurTextSize(self:GetDisplayText(), self:GetFontName(), true)
	else
		tw, th = surface.GetTextSize(self:GetDisplayText())
	end

	self:SetSize(tw, th)

	return self
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local font = self:GetFontName()
	local ax = self:GetAlignX()
	local ay = self:GetAlignY()

	local x = 0
	if (ax == TEXT_ALIGN_CENTER) then
		x = w * 0.5
	elseif (ax == TEXT_ALIGN_RIGHT) then
		x = w
	end

	local y = 0
	if (ay == TEXT_ALIGN_CENTER) then
		y = h * 0.5
	elseif (ay == TEXT_ALIGN_BOTTOM) then
		y = h
	end

	local txt = self:GetDisplayText()
	local separatorLayout = self:GetStyle() == "aur" and !self:GetGlowColor() and !self.shadow

	surface.SetFont(font)
	if (self.cacheFitFont != font or self.cacheFitW != w or self.cacheFitSeparators != separatorLayout) then
		self.cacheFitFont = font
		self.cacheFitW = w
		self.cacheFitSeparators = separatorLayout
		local textW = separatorLayout and GC.AurTextSize(txt, font, true) or surface.GetTextSize(txt)
		self.cacheOverflow = textW > w + 1

		if (self.cacheOverflow and self.noEllipsize != true and self:GetStyle() != "aur" and GC.editor) then
			self.cacheFit = GC.editor.Ellipsize(txt, font, w)
		else
			self.cacheFit = txt
		end
	end

	local overflow = self.cacheOverflow
	txt = self.cacheFit or txt

	DisableClipping(true)
	if (self:GetGlowColor()) then
		local blurFont = GC.GetFont(self:GetStyle(), self:GetTextSize(), self:GetTextSize() * 0.5)
		GC.DrawGlowText(txt, font, blurFont, x, y, self:GetTextColor(), self:GetGlowColor(), ax, ay, true)
	elseif (self.shadow) then
		GC.DrawShadowText(txt, font, x, y, self:GetTextColor(), self.shadowColor or GC.colors.redMid, nil, ax, ay, true)
	elseif (self:GetStyle() == "aur") then
		GC.DrawAurText(txt, font, x, y, self:GetTextColor(), ax, ay, true)
	else
		GC.DrawText(txt, font, x, y, self:GetTextColor(), ax, ay)
	end
	DisableClipping(false)

	if (overflow and GC.BoundsDebug and GC.BoundsDebug()) then
		surface.SetDrawColor(255, 40, 30, 40)
		surface.DrawRect(0, 0, w, h)
	end
end

vgui.Register("ixGratuaLabel", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "placeholder", "Placeholder")

function PANEL:Init()
	self:SetPlaceholder("")
	self.material = nil
end

function PANEL:SetImage(pathOrMat)
	if (isstring(pathOrMat)) then
		self.material = Material(pathOrMat, "smooth")
	else
		self.material = pathOrMat
	end
	return self
end

function PANEL:Paint(w, h)
	local GC = ix.gratua

	if (self.material) then
		surface.SetDrawColor(255, 255, 255, self:GetAlpha())
		surface.SetMaterial(self.material)
		surface.DrawTexturedRect(0, 0, w, h)
		return
	end

	surface.SetDrawColor(GC.colors.bg2)
	surface.DrawRect(0, 0, w, h)

	local x1, y1 = self:LocalToScreen(0, 0)
	render.SetScissorRect(x1, y1, x1 + w, y1 + h, true)
	GC.DrawDiagonalHatch(0, 0, w, h, Color(0, 0, 0, 88))
	render.SetScissorRect(0, 0, 0, 0, false)

	local label = self:GetPlaceholder()
	if (label and label != "") then
		draw.SimpleText(label:utf8upper(), GC.GetFont("sub", 16), w * 0.5, h * 0.5,
			GC.colors.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end

vgui.Register("ixGratuaImageSlot", PANEL, "Panel")

PANEL = {}

function PANEL:Init()
	local GC = ix.gratua
	local bar = self:GetVBar()
	bar:SetWide(GC.Scale(6))

	bar.Paint = function() end
	bar.btnUp.Paint = function() end
	bar.btnDown.Paint = function() end

	bar.btnGrip.Paint = function(grip, w, h)
		grip.frac = GC.Approach(grip.frac, (grip.Hovered or grip.Depressed) and 1 or 0)

		local gw = w * Lerp(grip.frac, 0.4, 0.72)
		local gx = w * 0.5 - gw * 0.5
		if (grip.frac > 0.01 and GC.DrawGlow) then
			GC.DrawGlow(gx, 0, gw, h, GC.WithAlpha(GC.colors.red, 70 * grip.frac), GC.Scale(6))
		end

		surface.SetDrawColor(GC.WithAlpha(GC.colors.red, Lerp(grip.frac, 140, 255)))
		surface.DrawRect(gx, 0, gw, h)
	end
end

vgui.Register("ixGratuaScroll", PANEL, "DScrollPanel")

PANEL = {}

AccessorFunc(PANEL, "minZoom", "MinZoom")
AccessorFunc(PANEL, "maxZoom", "MaxZoom")

function PANEL:Init()
	self:SetMouseInputEnabled(true)
	self.zoom = 1
	self.panX = 0
	self.panY = 0
	self:SetMinZoom(0.45)
	self:SetMaxZoom(2.6)
	self.dragging = false
end

function PANEL:GetZoom() return self.zoom end
function PANEL:GetPan() return self.panX, self.panY end

function PANEL:ToScreen(wx, wy)
	return wx * self.zoom + self.panX, wy * self.zoom + self.panY
end

function PANEL:SetView(zoom, panX, panY)
	self.zoom = math.Clamp(zoom or self.zoom, self:GetMinZoom(), self:GetMaxZoom())

	if (panX) then
		self.panX = panX
	end

	if (panY) then
		self.panY = panY
	end

	self:ApplyView()
end

function PANEL:ResetView()
	self.zoom = 1
	self.panX = 0
	self.panY = 0
	self:ApplyView()
end

function PANEL:ApplyView()
	if (self.LayoutWorld) then
		self:LayoutWorld()
	end
end

function PANEL:PerformLayout(w, h)
	self:ApplyView()
end

function PANEL:OnMouseWheeled(delta)
	local mx, my = self:CursorPos()
	local old = self.zoom
	local new = math.Clamp(old * (delta > 0 and 1.12 or 1 / 1.12), self:GetMinZoom(), self:GetMaxZoom())
	if (new == old) then return true end

	self.panX = mx - (mx - self.panX) / old * new
	self.panY = my - (my - self.panY) / old * new
	self.zoom = new
	self:ApplyView()
	return true
end

PANEL.doubleClickMomentum = 0.25

function PANEL:OnMousePressed(code)
	if (code != MOUSE_LEFT) then return end
	self.doubleClickDue = self.doubleClickDue or 0

	if (self.doubleClickDue > CurTime()) then
		self:OnMouseDoublePressed()
	end

	self.doubleClickDue = CurTime() + self.doubleClickMomentum

	self.dragging = true
	self.dragMX, self.dragMY = self:CursorPos()
	self.dragPX, self.dragPY = self.panX, self.panY
	self:MouseCapture(true)
	self:SetCursor("sizeall")
end

function PANEL:OnMouseReleased()
	self.dragging = false
	self:MouseCapture(false)
	self:SetCursor("arrow")
end

function PANEL:OnMouseDoublePressed()
	self:ResetView()
end

function PANEL:Think()
	if (!self.dragging) then return end
	if (!input.IsMouseDown(MOUSE_LEFT)) then
		self.dragging = false
		self:MouseCapture(false)
		self:SetCursor("arrow")
		return
	end

	local mx, my = self:CursorPos()
	self.panX = self.dragPX + (mx - self.dragMX)
	self.panY = self.dragPY + (my - self.dragMY)
	self:ApplyView()
end

function PANEL:Paint(w, h)
	if (self.PaintWorld) then
		self:PaintWorld(w, h)
	end
end

vgui.Register("ixGratuaViewport", PANEL, "EditablePanel")

PANEL = {}

local CLOSE_GLYPH = 11
local CLOSE_STROKE = 2
local CLOSE_FILL = 40
local CLOSE_LINE_REST = 80
local CLOSE_GLYPH_REST = 170

function PANEL:Init()
	self.hover = 0
	self.accent = ix.gratua.colors.red
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)
	self:SetKeyboardInputEnabled(false)
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local accent = self.accent

	self.hover = GC.Approach(self.hover, self:IsHovered() and 1 or 0)

	local f = self.hover
	if (f > 0.01) then
		GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(accent, CLOSE_FILL * f))
	end

	GC.DrawChamferOutline(0, 0, w, h, GC.WithAlpha(accent, Lerp(f, CLOSE_LINE_REST, 255)),
		math.max(1, GC.Scale(1)))

	draw.NoTexture()
	surface.SetDrawColor(GC.WithAlpha(accent, Lerp(f, CLOSE_GLYPH_REST, 255)))
	surface.DrawTexturedRectRotated(w * 0.5, h * 0.5, GC.Scale(CLOSE_GLYPH), math.max(1, GC.Scale(CLOSE_STROKE)), 45)
	surface.DrawTexturedRectRotated(w * 0.5, h * 0.5, GC.Scale(CLOSE_GLYPH), math.max(1, GC.Scale(CLOSE_STROKE)), -45)
end

function PANEL:OnCursorEntered()
	ix.gratua.PlayHover()
end

function PANEL:OnMousePressed(code)
	if (code != MOUSE_LEFT) then return end

	ix.gratua.PlayPress()

	if (self.DoClick) then
		self:DoClick()
	end
end

vgui.Register("ixGratuaFrameClose", PANEL, "EditablePanel")

PANEL = {}

AccessorFunc(PANEL, "accentKey", "AccentKey")

local TAB_HEIGHT = 48
local TAB_PAD = 24
local TAB_LINE = 70
local TAB_RIGHT_SHARE = 0.4
local CLOSE_SIZE = 32
local CLOSE_GAP = 14
local FOOTER_HEIGHT = 30
local FOOTER_LINE = 40
local PAD_X = 24
local PAD_Y = 22
local FRAME_ALPHA = 205
local FRAME_BLUR = 6
local FRAME_BRACKET_SIZE = 44
local FRAME_OPEN_TIME = 0.22
local FRAME_CLOSE_TIME = 0.16

local function FinishFrameClose(_, panel)
	if (IsValid(panel)) then
		panel:Remove()
	end
end

function PANEL:Init()
	local GC = ix.gratua

	local base = vgui.GetControlTable and vgui.GetControlTable("ixGratuaPanel")
	if (base and base.Init) then
		base.Init(self)
	end

	self:SetAccentKey("red")
	self:SetVariant("panel")
	self:SetFillColor(GC.WithAlpha(GC.colors.surface, FRAME_ALPHA))
	self:SetGradient(false)
	self:SetShadow(false)
	self:SetGlow(false)

	self:SetNotchSize(0)
	self:SetBorderThickness(1)
	self:SetBrackets("tlbr")
	self:SetBracketSize(FRAME_BRACKET_SIZE)
	self:SetBracketInset(0)

	self.fx = false
	self.title, self.aur, self.right, self.footer = "", "", "", ""

	self.close = self:Add("ixGratuaFrameClose")
	self.close.accent = GC.Accent("red").main
	self.close.DoClick = function()
		self:Close()
	end

	self:UpdatePadding()
	self:SetAlpha(0)
	self:AlphaTo(255, FRAME_OPEN_TIME, 0)
end

function PANEL:SetAccent(key)
	local GC = ix.gratua
	local accent = GC.Accent(key)

	self:SetAccentKey(key)
	self:SetBorderColor(accent.dim or accent.main)
	self:SetBracketColor(accent.main)
	self.close.accent = accent.main

	return self
end

function PANEL:SetFX(bEnabled)
	self.fx = bEnabled != false

	return self
end

function PANEL:SetClosable(bEnabled)
	self.closable = bEnabled != false
	self:LayoutClose()

	return self
end

function PANEL:SetTitle(text, aur, right)
	self.title = tostring(text or "")
	self.aur = tostring(aur or "")
	self.right = tostring(right or "")

	self:UpdatePadding()
	self:LayoutClose()
	self:InvalidateLayout()

	return self
end

function PANEL:GetTitle()
	return self.title
end

function PANEL:SetFooter(text)
	self.footer = tostring(text or "")

	self:UpdatePadding()
	self:InvalidateLayout()

	return self
end

function PANEL:GetTabHeight()
	if (self.title == "") then return 0 end

	return ix.gratua.Scale(TAB_HEIGHT)
end

function PANEL:GetFooterHeight()
	if (self.footer == "") then return 0 end

	return ix.gratua.Scale(FOOTER_HEIGHT)
end

function PANEL:UpdatePadding()
	local GC = ix.gratua

	self:DockPadding(GC.Scale(PAD_X), self:GetTabHeight() + GC.Scale(PAD_Y),
		GC.Scale(PAD_X), self:GetFooterHeight() + GC.Scale(PAD_Y))
end

function PANEL:LayoutClose()
	if (!IsValid(self.close)) then return end

	local GC = ix.gratua
	local tabH = self:GetTabHeight()
	local bShown = self.closable != false and tabH > 0

	self.close:SetVisible(bShown)

	if (!bShown) then return end

	local size = GC.Scale(CLOSE_SIZE)

	self.close:SetSize(size, size)
	self.close:SetPos(self:GetWide() - GC.Scale(self:GetNotchSize() or 0) - GC.Scale(TAB_PAD) - size,
		math.floor((tabH - size) * 0.5))
end

function PANEL:OnSizeChanged()
	self:LayoutClose()
end

function PANEL:Close()
	if (self.closing) then return end

	self.closing = true
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
	self:OnClose()

	if (!IsValid(self)) then return end

	self:Stop()
	self:AlphaTo(0, FRAME_CLOSE_TIME, 0, FinishFrameClose)
end

function PANEL:OnClose()
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE) then
		self:Close()

		return true
	end
end

function PANEL:GetTabNotch()
	local corners = self:GetNotchCorners() or ""

	if (corners != "all" and !corners:find("tr")) then return nil end

	return ix.gratua.Notch(ix.gratua.Scale(self:GetNotchSize() or 0), "tr")
end

function PANEL:PaintTab(w, h)
	local GC = ix.gratua
	local tabH = self:GetTabHeight()
	if (tabH <= 0) then return end

	local c = GC.colors
	local accent = GC.Accent(self:GetAccentKey())

	local pad = GC.Scale(TAB_PAD)
	local lineT = math.max(1, GC.Scale(1))
	local midY = tabH * 0.5

	surface.SetDrawColor(GC.WithAlpha(accent.main, TAB_LINE))
	surface.DrawRect(lineT, tabH - lineT, w - lineT * 2, lineT)

	local rightEdge = w - pad

	if (self.close:IsVisible()) then
		rightEdge = self.close:GetX() - GC.Scale(CLOSE_GAP)
	end

	local titleEdge = rightEdge
	local rFont = GC.GetFont("sub", 14)
	local rText = ""

	if (self.right != "") then
		rText = GC.editor.Ellipsize(
			self.right:utf8upper(), rFont, math.max(0, rightEdge - pad) * TAB_RIGHT_SHARE
		)

		surface.SetFont(rFont)
		titleEdge = rightEdge - surface.GetTextSize(rText) - GC.Scale(CLOSE_GAP)
	end

	local hFont = GC.GetFont("disp", 30)
	local title = GC.editor.Ellipsize(self.title:utf8upper(), hFont, math.max(0, titleEdge - pad))

	GC.DrawText(title, hFont, pad, midY, accent.main, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	if (rText != "") then
		GC.DrawText(rText, rFont, rightEdge, midY, c.txDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	if (self.aur != "") then
		surface.SetFont(hFont)
		local cursor = pad + surface.GetTextSize(title) + GC.Scale(CLOSE_GAP)
		local aFont = GC.GetFont("aur", 12)

		surface.SetFont(aFont)

		if (cursor + GC.AurTextSize(self.aur, aFont) < titleEdge) then
			GC.DrawAurText(self.aur, aFont, cursor, midY,
				GC.WithAlpha(accent.main, 150), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
	end
end

function PANEL:PaintFooter(w, h)
	local GC = ix.gratua
	local footH = self:GetFooterHeight()
	if (footH <= 0) then return end

	local accent = GC.Accent(self:GetAccentKey())
	local y = h - footH

	surface.SetDrawColor(GC.WithAlpha(accent.main, FOOTER_LINE))
	surface.DrawRect(0, y, w, math.max(1, GC.Scale(1)))

	GC.DrawText(self.footer, GC.GetFont("cond", 14), GC.Scale(PAD_X), y + footH * 0.5,
		GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

function PANEL:Paint(w, h)
	ix.util.DrawBlur(self, FRAME_BLUR)

	vgui.GetControlTable("ixGratuaPanel").Paint(self, w, h)

	self:PaintTab(w, h)

	self:PaintFooter(w, h)
end

function PANEL:PaintBrackets(w, h)
	local base = vgui.GetControlTable("ixGratuaPanel")

	if (self.brackets != "tlbr") then
		base.PaintBrackets(self, w, h)

		return
	end

	local size = ix.gratua.Scale(self:GetBracketSize())
	local tabH = self:GetTabHeight()
	local footH = self:GetFooterHeight()

	base.PaintBrackets(self, w, h, tabH > 0 and tabH or size, "tl")
	base.PaintBrackets(self, w, h, footH > 0 and footH or size, "br")
end

function PANEL:PaintOver(w, h)
	if (self.fx) then
		ix.gratua.FrameFX(self, w, h, self:GetNotch())
	end
end

vgui.Register("ixGratuaFrame", PANEL, "ixGratuaPanel")
