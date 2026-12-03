local playHover, playPress = ix.gratua.PlayHover, ix.gratua.PlayPress

local ENTRY_HEIGHT_MUL = 1.5
local ENTRY_NATIVE_INSET_X = 3
local ENTRY_NATIVE_INSET_Y = 1
local NAV_BULLET_HEIGHT_MUL = 1.43

local function ControlNotch()
	return ix.gratua.Notch(ix.gratua.Scale(10), "trbl")
end

local PANEL = {}

AccessorFunc(PANEL, "accent", "Accent")
AccessorFunc(PANEL, "accentHot", "AccentHot")
AccessorFunc(PANEL, "btnStyle", "ButtonStyle")
AccessorFunc(PANEL, "textSizeRef", "TextSizeRef")
AccessorFunc(PANEL, "notchRef", "NotchRef")

function PANEL:Init()
	local GC = ix.gratua

	self.activeText = ""
	self:SetAccent(GC.colors.red)
	self:SetAccentHot(GC.colors.redHot)
	self:SetButtonStyle("outline")
	self:SetTextSizeRef(22)
	self:SetNotchRef(0)
	self:SetCursor("hand")

	self.hoverFrac = 0
	self:SetMouseInputEnabled(true)
end

function PANEL:SetActiveText(text)
	self.activeText = text or ""
	return self
end

function PANEL:GetActiveText()
	return self.activeText or ""
end

function PANEL:GetButtonFont()
	return ix.gratua.GetFont("label", self:GetTextSizeRef())
end

function PANEL:GetNotch()
	if (self:GetButtonStyle() == "ghost" or self:GetNotchRef() <= 0) then return nil end

	return ix.gratua.Notch(ix.gratua.Scale(self:GetNotchRef()), "trbl")
end

function PANEL:SizeToContents()
	local GC = ix.gratua
	surface.SetFont(self:GetButtonFont())
	local tw, th = surface.GetTextSize(self:GetActiveText():utf8upper())
	self:SetSize(tw + GC.Scale(26) * 2, th + GC.Scale(12) * 2)
	return self
end

function PANEL:FittedText(w, h)
	local GC = ix.gratua
	local text = self:GetActiveText():utf8upper()
	local font = self:GetButtonFont()
	local avail = w - GC.Scale(self:GetButtonStyle() == "ghost" and 6 or 16)
	h = h or self:GetTall()
	local notch = GC.FitNotch(w, h, self:GetNotch())

	if (notch) then
		surface.SetFont(font)
		local textH = select(2, surface.GetTextSize(text))
		local top = (h - textH) * 0.5 + GC.Scale(2) * (self.pressFrac or 0)
		local bottom = h - top - textH
		local cut = math.max(0, notch.tl - top, notch.tr - top, notch.bl - bottom, notch.br - bottom)
		avail = w - math.max(GC.Scale(16), (cut + GC.Scale(2)) * 2)
	end

	if (self._fitText != text or self._fitW != avail or self._fitFont != font) then
		self._fitText, self._fitW, self._fitFont = text, avail, font
		self._fitOut = (avail <= 0) and "" or ix.gratua.editor.Ellipsize(text, font, avail)
	end

	return self._fitOut
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local enabled = self:IsEnabled()
	local accent = self:GetAccent()
	local hot = self:GetAccentHot()
	local style = self:GetButtonStyle()
	local hovered = enabled and (self:IsHovered() or self.bSelected)

	self.hoverFrac = GC.Approach(self.hoverFrac, hovered and 1 or 0)
	local hf = self.hoverFrac
	local pf = enabled and self:PressFrac() or 0

	local notch = self:GetNotch()
	local font = self:GetButtonFont()
	local txt = self:FittedText(w, h)

	local sink = GC.Scale(2) * pf
	local glow = GC.WithAlpha(accent, 55)
	local ink = enabled and GC.LerpColor(hf, accent, hot) or GC.colors.txFaint

	if (style == "solid") then
		GC.DrawNotchedRect(0, 0, w, h, enabled and GC.LerpColor(hf, accent, hot) or GC.WithAlpha(accent, 55), notch)
		GC.DrawStateGlow(0, 0, w, h, glow, hf, {outer = 12, inset = 5, notch = notch})

		GC.DrawText(txt, font, w * 0.5, h * 0.5 + sink, enabled and GC.colors.ink or GC.colors.txFaint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	elseif (style == "ghost") then
		GC.DrawText(txt, font, 0, h * 0.5 + sink, ink, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	else
		if (hf > 0.01) then
			GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(accent, (26 + 16 * pf) * hf), notch)
		end

		GC.DrawStateGlow(0, 0, w, h, glow, hf, {outer = 12, inset = 5, notch = notch})
		GC.DrawNotchedBorder(
			0,
			0,
			w,
			h,
			enabled and GC.WithAlpha(accent, Lerp(hf, 160, 255)) or GC.WithAlpha(accent, 55),
			GC.Scale(2),
			notch
		)

		GC.DrawText(txt, font, w * 0.5, h * 0.5 + sink, ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end

function PANEL:SetDisabled(b)
	self:SetEnabled(!b)
	self:SetCursor(b and "no" or "hand")
	return self
end

function PANEL:OnCursorEntered()
	if (self:IsEnabled()) then
		playHover(self)
	end
end

function PANEL:OnCursorExited()
	self.armed = nil
end

function PANEL:OnMousePressed(code)
	if (!self:IsEnabled()) then return end
	playPress(self)
	self.armed = code
end

function PANEL:OnMouseReleased(code)
	local armed = self.armed
	self.armed = nil
	if (!self:IsEnabled() or armed != code) then return end

	if (code == MOUSE_LEFT and self.DoClick) then
		self:DoClick(self)
	elseif (code == MOUSE_RIGHT and self.DoRightClick) then
		self:DoRightClick(self)
	end
end

ix.gratua.Pressable(PANEL)
ix.gratua.Focusable(PANEL)
vgui.Register("ixGratuaButton", PANEL, "EditablePanel")

PANEL = {}

AccessorFunc(PANEL, "activeText", "ActiveText")
AccessorFunc(PANEL, "textSizeRef", "TextSizeRef")
AccessorFunc(PANEL, "active", "Active")
AccessorFunc(PANEL, "accent", "Accent")

function PANEL:Init()
	local GC = ix.gratua

	self:SetActiveText("")
	self:SetTextSizeRef(46)
	self:SetActive(false)
	self:SetAccent(GC.colors.red)
	self:SetCursor("hand")

	self.slide = 0
	self:SetMouseInputEnabled(true)
end

function PANEL:GetFontName()
	return ix.gratua.GetFont("disp", self:GetTextSizeRef())
end

function PANEL:SizeToContents()
	local GC = ix.gratua
	surface.SetFont(self:GetFontName())
	local tw, th = surface.GetTextSize(self:GetActiveText():utf8upper())
	self:SetSize(tw + GC.Scale(7 + 18) + GC.Scale(10), math.max(th, GC.Scale(self:GetTextSizeRef())))
	return self
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local active = self:GetActive()
	local lit = self:IsHovered() or active

	self.slide = GC.Approach(self.slide, lit and 1 or 0)

	local off = GC.Scale(8) * self.slide
	local accent = self:GetAccent()
	local color = lit and GC.colors.redHot or accent

	local bulletW = GC.Scale(7)
	local bulletH = math.min(GC.Scale(30 + 8 * self.slide), h / NAV_BULLET_HEIGHT_MUL)
	local bulletY = (h - bulletH * NAV_BULLET_HEIGHT_MUL) * 0.5 + bulletH * (NAV_BULLET_HEIGHT_MUL - 1)
	GC.DrawBullet(off, bulletY, bulletW, bulletH, GC.WithAlpha(color, Lerp(self.slide, 128, 255)))

	local tx = off + bulletW + GC.Scale(18)
	GC.DrawText(self:GetActiveText():utf8upper(), self:GetFontName(), tx, h * 0.5, color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

function PANEL:OnCursorEntered() playHover(self) end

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

	if (self.DoClick) then
		self:DoClick(self)
	end
end

ix.gratua.Focusable(PANEL)
vgui.Register("ixGratuaNavItem", PANEL, "EditablePanel")

PANEL = {}

AccessorFunc(PANEL, "activeText", "ActiveText")
AccessorFunc(PANEL, "selected", "Selected")
AccessorFunc(PANEL, "accent", "Accent")
AccessorFunc(PANEL, "value", "Value")

function PANEL:Init()
	self:SetActiveText("")
	self:SetSelected(false)
	self:SetAccent(ix.gratua.colors.red)
	self:SetCursor("hand")
	self.hoverFrac = 0
	self.selFrac = 0
	self:SetMouseInputEnabled(true)
end

function PANEL:GetFontName()
	return ix.gratua.GetFont("cond", 20)
end

function PANEL:SizeToContents()
	local GC = ix.gratua
	surface.SetFont(self:GetFontName())
	local tw, th = surface.GetTextSize(self:GetActiveText():utf8upper())
	self:SetSize(tw + GC.Scale(22) * 2, th + GC.Scale(10) * 2)
	return self
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local accent = self:GetAccent()
	local on = self:GetSelected()
	local hovered = self:IsHovered()

	self.hoverFrac = GC.Approach(self.hoverFrac, hovered and 1 or 0)
	self.selFrac = GC.Approach(self.selFrac, on and 1 or 0, 14)
	local sf = self.selFrac
	local pf = self:PressFrac()

	GC.DrawStateGlow(0, 0, w, h, GC.WithAlpha(accent, 70), math.max(sf, pf * 0.6), {outer = 11})

	if (sf > 0.01) then
		GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(accent, 255 * sf))
	end

	if (sf < 0.99) then
		GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(accent, Lerp(math.max(self.hoverFrac, sf), 160, 255)), GC.Scale(2))
	end

	local off = hovered and GC.colors.tx or GC.colors.txDim
	local font = self:GetFontName()
	local text = GC.editor.Ellipsize(self:GetActiveText():utf8upper(), font, w - GC.Scale(16))
	GC.DrawText(text, font, w * 0.5, h * 0.5 + GC.Scale(1.5) * pf,
		GC.LerpColor(sf, off, GC.colors.ink), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

function PANEL:OnCursorEntered() playHover(self) end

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

	if (self.group and IsValid(self.group)) then
		self.group:Select(self)
	else
		self:SetSelected(!self:GetSelected())
	end

	if (self.DoClick) then
		self:DoClick(self)
	end
end

ix.gratua.Pressable(PANEL)
ix.gratua.Focusable(PANEL)
vgui.Register("ixGratuaChip", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self.chips = {}
end

function PANEL:AddChip(text, value)
	local chip = self:Add("ixGratuaChip")
	chip:SetActiveText(text)
	chip:SetValue(value != nil and value or text)
	chip.group = self
	chip:SizeToContents()

	self.chips[#self.chips + 1] = chip
	self:InvalidateLayout()

	return chip
end

function PANEL:Select(chip)
	for i, v in ipairs(self.chips) do
		v:SetSelected(v == chip)
	end

	if (self.OnChanged) then
		self:OnChanged(chip, chip:GetValue())
	end
end

function PANEL:GetSelected()
	for i, v in ipairs(self.chips) do
		if (v:GetSelected()) then return v end
	end
end

function PANEL:PerformLayout(w, h)
	local GC = ix.gratua
	local gap = GC.Scale(10)
	local x, y, rowH = 0, 0, 0

	for i, chip in ipairs(self.chips) do
		chip:SizeToContents()
		local cw, ch = chip:GetSize()
		cw = math.min(cw, math.max(0, w))
		chip:SetWide(cw)

		if (x + cw > w and x > 0) then
			x = 0
			y = y + rowH + gap
			rowH = 0
		end

		chip:SetPos(x, y)
		x = x + cw + gap
		rowH = math.max(rowH, ch)
	end

	self:SetTall(y + rowH)
end

vgui.Register("ixGratuaChipGroup", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "textInsetRef", "TextInsetRef")
AccessorFunc(PANEL, "textInsetTopRef", "TextInsetTopRef")
AccessorFunc(PANEL, "notchRef", "NotchRef")
AccessorFunc(PANEL, "notchCorners", "NotchCorners")

local ENTRY_INPUT_METHODS = {
	"SetText",
	"GetText",
	"SetValue",
	"GetValue",
	"GetInt",
	"GetFloat",
	"SetFont",
	"GetFont",
	"SetFontInternal",
	"SetTextColor",
	"GetTextColor",
	"SetCursorColor",
	"GetCursorColor",
	"SetHighlightColor",
	"GetHighlightColor",
	"SetPlaceholderText",
	"GetPlaceholderText",
	"SetPlaceholderColor",
	"GetPlaceholderColor",
	"SetMultiline",
	"IsMultiline",
	"SetNumeric",
	"GetNumeric",
	"SetEditable",
	"SetEnterAllowed",
	"GetEnterAllowed",
	"SetUpdateOnType",
	"GetUpdateOnType",
	"SetHistoryEnabled",
	"GetHistoryEnabled",
	"AddHistory",
	"SetTabbingDisabled",
	"GetTabbingDisabled",
	"SetConVar",
	"GetConVar",
	"UpdateConvarValue",
	"ConVarStringThink",
	"SelectAll",
	"SelectAllText",
	"SelectAllOnFocus",
	"SelectNone",
	"SetCaretPos",
	"GetCaretPos",
	"GetSelectedTextRange",
	"GetScrollStartIndexes",
	"CopySelected",
	"CutSelected",
	"Paste",
	"SaveUndoState",
	"Undo",
	"SetTextHidden",
	"SetDrawLanguageID",
	"SetAllowNonAsciiCharacters",
	"SetVerticalScrollbarEnabled",
	"DrawTextEntryText",
	"HasFocus",
	"RequestFocus",
	"KillFocus",
	"IsEditing"
}

for _, name in ipairs(ENTRY_INPUT_METHODS) do
	PANEL[name] = function(self, ...)
		return self.input[name](self.input, ...)
	end
end

function PANEL:SetTextHidden(hidden)
	self.textHidden = hidden and true or false
	return self.input:SetTextHidden(hidden)
end

function PANEL:SetEnabled(enabled)
	FindMetaTable("Panel").SetEnabled(self, enabled)

	if (IsValid(self.input)) then
		self.input:SetEnabled(enabled)
	end
end

function PANEL:Init()
	local GC = ix.gratua
	if (IsValid(self.input)) then return end

	self.input = self:Add("DTextEntry")
	self.input:SetEnabled(self:IsEnabled())
	self.input.ixEntryOwner = self
	self.input.Paint = function(_, w, h) return self:PaintInput(w, h) end
	self.input.OnGetFocus = function() return self:OnGetFocus() end
	self.input.OnLoseFocus = function() return self:OnLoseFocus() end
	self.input.OnKeyCodeTyped = function(_, key) return self:OnKeyCodeTyped(key) end
	self.input.OnKeyCode = function(_, key) return self:OnKeyCode(key) end
	self.input.OnTextChanged = function(_, ...) return self:OnTextChanged(...) end
	self.input.OnChange = function(_, ...) return self:OnChange(...) end
	self.input.OnEnter = function(_, ...) return self:OnEnter(...) end
	self.input.OnValueChange = function(_, ...) return self:OnValueChange(...) end
	self.input.GetAutoComplete = function(_, ...) return self:GetAutoComplete(...) end
	self.input.AllowInput = function(_, ...) return self:AllowInput(...) end
	self.input.OnMousePressed = function(_, code)
		self.ixFocusByMouse = true
		local base = vgui.GetControlTable("DTextEntry")
		if (base and base.OnMousePressed) then return base.OnMousePressed(self.input, code) end
	end
	self:SetCursor("beam")

	self:SetTextColor(GC.colors.txDim)
	self:SetCursorColor(GC.colors.red)
	self:SetHighlightColor(GC.WithAlpha(GC.colors.red, 90))
	self:SetDrawLanguageID(false)
	self:SetPlaceholderColor(GC.colors.txFaint)

	self:SetContentAlignment(4)

	self:SetTextInsetRef(18)
	self:SetTextInsetTopRef(12)
	self:SetNotchRef(0)
	self:SetNotchCorners("trbl")

	self.focusFrac = 0
	self.fontStyle, self.fontPx = "cond", 24
	self.curFont = GC.GetFont(self.fontStyle, self.fontPx)
	self:SetFont(self.curFont)
	self:ApplyTextInset()
end

function PANEL:SetEntryFont(style, px)
	self.fontStyle, self.fontPx = style or self.fontStyle, px or self.fontPx
	self.curFont = ix.gratua.GetFont(self.fontStyle, self.fontPx)
	self:SetFont(self.curFont)
	self:InvalidateLayout()
	return self
end

function PANEL:SetFlat(bFlat, paintFrame)
	self.flat = bFlat != false

	if (self.flat) then
		self.PaintFrame = paintFrame or function() end
	else
		self.PaintFrame = nil
		self.flat = nil
	end

	self:InvalidateLayout()
	return self
end

function PANEL:IsFlat()
	return self.flat == true
end

function PANEL:CutOf(corner)
	local c = self:GetNotchCorners() or ""
	return (c == "all" or c:find(corner)) and self:GetNotchRef() or 0
end

function PANEL:FontHeight()
	surface.SetFont(self.curFont or ix.gratua.GetFont("cond", 24))
	return select(2, surface.GetTextSize("Wg"))
end

function PANEL:ApplyTextInset()
	local GC = ix.gratua
	local fontH = self:FontHeight()

	local leftCut = GC.Scale(math.max(self:CutOf("tl"), self:CutOf("bl")))
	local insetX = self:IsFlat() and GC.Scale(self:GetTextInsetRef())
		or math.max(GC.Scale(self:GetTextInsetRef()), fontH * 0.55, leftCut)

	local insetY = 0
	if (self:IsMultiline() and !self:IsFlat()) then
		insetY = math.max(GC.Scale(self:GetTextInsetTopRef()), GC.Scale(self:CutOf("tl")))
	end

	self:SetTextInset(insetX, insetY)
end

function PANEL:SetTextInset(x, y)
	local w, h = self:GetSize()
	self.insetX = math.Clamp(math.Round(x or 0), 0, math.max(0, (w - 1) * 0.5))
	self.insetY = math.Clamp(math.Round(y or 0), 0, math.max(0, (h - 1) * 0.5))
	self.input:SetPos(self.insetX, self.insetY)
	self.input:SetSize(math.max(1, w - self.insetX * 2), math.max(1, h - self.insetY * 2))
end

function PANEL:GetTextInset()
	return self.insetX or 0, self.insetY or 0
end

function PANEL:SizeToText()
	if (self:IsMultiline()) then return self end

	self:SetTall(math.ceil(self:FontHeight() * ENTRY_HEIGHT_MUL))
	return self
end

function PANEL:PerformLayout()
	if (!self:IsFlat()) then
		self:SizeToText()
	end

	self:ApplyTextInset()
end

function PANEL:Think()
	local GC = ix.gratua
	local font = GC.GetFont(self.fontStyle or "cond", self.fontPx or 24)
	if (font != self.curFont) then
		self.curFont = font
		self:SetFont(font)
		self:InvalidateLayout()
	end

	self.focusFrac = GC.Approach(self.focusFrac or 0, self:HasFocus() and 1 or 0)
	self:SetTextColor(GC.LerpColor(self.focusFrac, GC.colors.txDim, GC.colors.txEntry))
end

function PANEL:SetValidity(s)
	if (s == "error" and self.validity != "error") then
		self.errFlash = CurTime()
	end

	self.validity = s

	return self
end

function PANEL:GetValidity() return self.validity end

function PANEL:SetAccent(color)
	self.accent = color

	return self
end

function PANEL:GetAccent()
	return self.accent or ix.gratua.colors.red
end

function PANEL:PaintFrame(w, h)
	local GC = ix.gratua
	local notch = self:SafeNotch(h)
	local f = self.focusFrac or 0

	local tone = self:GetAccent()
	local ok = self:GetValidity() == "ok"
	local accent = ok and GC.colors.green or tone
	local glowCol = ok and GC.colors.greenDim or GC.WithAlpha(tone, 140)
	local flash = math.Clamp(1 - (CurTime() - (self.errFlash or -10)) / 0.5, 0, 1)
	local lit = math.max(f, flash)

	GC.DrawSurfacePanel(0, 0, w, h, {
		notch = notch,
		alpha = 210 + 22 * f,
		ghost = (f > 0.01) and GC.WithAlpha(GC.colors.surfaceTop, 120 * f) or nil,
		border = false,
		shadow = "control"
	})

	if (lit > 0.01) then
		GC.DrawGlow(0, 0, w, h, GC.WithAlpha(glowCol, 55 * lit), GC.Scale(10))
	end

	GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(accent, Lerp(lit, 160, 255)), GC.Scale(2), notch)
end

function PANEL:SafeNotch(h)
	local GC = ix.gratua
	local want = GC.Scale(self:GetNotchRef())
	if (self:IsMultiline()) then return GC.Notch(want, self:GetNotchCorners()) end
	local room = math.max(0, (h - self:FontHeight()) * 0.5 - GC.Scale(1))
	return GC.Notch(math.min(want, room), self:GetNotchCorners())
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	self.focusFrac = GC.Approach(self.focusFrac, self:HasFocus() and 1 or 0)

	self:PaintFrame(w, h)
end

function PANEL:PaintInput(w, h)
	local GC = ix.gratua
	local text = self:GetText() or ""
	if (text != "" and !self:HasFocus() and !self.textHidden) then
		local display = text:utf8upper()
		local lineH = self:FontHeight()
		if (self:IsMultiline()) then
			local lines = GC.WrapText(display, self.curFont, math.max(1, w - ENTRY_NATIVE_INSET_X * 2))
			for i, line in ipairs(lines) do
				GC.DrawText(line, self.curFont, ENTRY_NATIVE_INSET_X, ENTRY_NATIVE_INSET_Y + (i - 1) * lineH,
					self:GetTextColor(), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, true)
			end
		else
			local y = math.floor((h - lineH) * 0.5)
			GC.DrawText(display, self.curFont, ENTRY_NATIVE_INSET_X, y,
				self:GetTextColor(), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, true)
		end

		return
	end

	local ph = self:GetPlaceholderText()
	if (text == "" and ph and ph:Trim() != "" and self:GetPlaceholderColor()) then
		if (ph:sub(1, 1) == "#") then
			ph = ph:sub(2)
		end

		local text = (language and language.GetPhrase(ph) or ph):utf8upper()
		local y = self:IsMultiline() and ENTRY_NATIVE_INSET_Y or math.floor((h - self:FontHeight()) * 0.5)
		ix.gratua.DrawText(text, self.curFont, ENTRY_NATIVE_INSET_X, y, self:GetPlaceholderColor())
	end

	self:DrawTextEntryText(self:GetTextColor(), self:GetHighlightColor(), self:GetCursorColor())
end

function PANEL:PaintOver(w, h)
	if (!self:IsMultiline()) then return end

	local text = self:GetText() or ""
	local lines = select(2, text:gsub("\n", "")) + 1
	local lineH = self:FontHeight()
	if (lines < 2 or lines * lineH <= h) then return end

	local GC = ix.gratua
	local caretLine = select(2, string.sub(text, 1, self:GetCaretPos()):gsub("\n", ""))
	local frac = math.Clamp(caretLine / (lines - 1), 0, 1)

	local x = w - GC.Scale(4)
	local pad = GC.Scale(6)
	local trackH = math.max(1, h - pad * 2)
	local t = math.max(1, GC.Scale(2))

	surface.SetDrawColor(GC.WithAlpha(GC.colors.redLine, 60))
	surface.DrawRect(x, pad, t, trackH)

	local thumbH = math.Clamp(trackH * (h / (lines * lineH)), GC.Scale(12), trackH)
	surface.SetDrawColor(GC.WithAlpha(GC.colors.red, self:HasFocus() and 220 or 130))
	surface.DrawRect(x, pad + (trackH - thumbH) * frac, t, thumbH)
end

function PANEL:OnGetFocus()
	playPress(self)
end

function PANEL:OnLoseFocus()
	local base = vgui.GetControlTable("DTextEntry")
	if (base and base.OnLoseFocus) then return base.OnLoseFocus(self.input) end
end

function PANEL:OnTextChanged(...)
	local base = vgui.GetControlTable("DTextEntry")
	if (base and base.OnTextChanged) then return base.OnTextChanged(self.input, ...) end
end

function PANEL:OnEnter(...)
	local base = vgui.GetControlTable("DTextEntry")
	if (base and base.OnEnter) then return base.OnEnter(self.input, ...) end
end

function PANEL:AllowInput(...)
	local base = vgui.GetControlTable("DTextEntry")
	if (base and base.AllowInput) then return base.AllowInput(self.input, ...) end
end

function PANEL:OnKeyCode() end
function PANEL:OnChange() end
function PANEL:OnValueChange() end
function PANEL:GetAutoComplete() end

function PANEL:OnMousePressed(code)
	if (code != MOUSE_LEFT) then return end
	self.ixFocusByMouse = true
	self.input:RequestFocus()
end

function PANEL:OnKeyCodeTyped(key)
	if (key == KEY_TAB and !self:IsMultiline()) then
		ix.gratua.FocusMove(self, input.IsKeyDown(KEY_LSHIFT) and -1 or 1)
		return true
	end

	local base = vgui.GetControlTable and vgui.GetControlTable("DTextEntry")
	if (base and base.OnKeyCodeTyped) then return base.OnKeyCodeTyped(self.input, key) end
end

PANEL.ixFocusable = true
vgui.Register("ixGratuaEntry", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	local GC = ix.gratua

	self.labelGapRef = 8
	self.entryTallRef = 54

	self.labelRow = self:Add("Panel")
	self.labelRow:Dock(TOP)
	self.labelRow:SetTall(GC.Scale(20))
	self.labelRow.Paint = function() end

	self.label = self.labelRow:Add("ixGratuaLabel")
	self.label:SetPreset("label")
	self.label:SetTextSize(20)
	self.label:Dock(FILL)

	self.entry = self:Add("ixGratuaEntry")
	self.entry:Dock(TOP)
	GC.DockMargin(self.entry, 0, self.labelGapRef, 0, 0)
	self.entry:SetTall(GC.Scale(self.entryTallRef))
end

function PANEL:SetLabel(text)
	self.label:SetText(text)
	surface.SetFont(self.label:GetFontName())
	local th = select(2, surface.GetTextSize(text:utf8upper()))
	self.label:SetTall(th)
	self.labelRow:SetTall(math.max(th, ix.gratua.Scale(22)))
	self:InvalidateLayout()
	return self
end

function PANEL:SetAccessory(panel, wideRef)
	if (self.bInline) then
		self:SetInline(false)
	end

	panel:SetParent(self.labelRow)
	panel:Dock(RIGHT)
	ix.gratua.DockMargin(panel, 6, 0, 0, 0)
	panel:SetWide(ix.gratua.Scale(wideRef or 96))
	return panel
end

function PANEL:SetPlaceholder(text)
	self.entry:SetPlaceholderText(text)
	return self
end

function PANEL:SetEntryTall(refPx)
	self.entryTallRef = refPx
	self.entry:SetTall(ix.gratua.Scale(refPx))
	self:InvalidateLayout()
	return self
end

function PANEL:SetLabelGap(refPx)
	self.labelGapRef = refPx
	ix.gratua.DockMargin(self.entry, 0, refPx, 0, 0)
	self:InvalidateLayout()
	return self
end

function PANEL:SetInline(bInline, labelFrac)
	local GC = ix.gratua
	self.bInline = bInline != false
	self.labelFrac = labelFrac or self.labelFrac or 0.42

	if (self.bInline) then
		self.labelRow:Dock(LEFT)
		self.label:SetAlignY(TEXT_ALIGN_CENTER)
		self.entry:Dock(FILL)
		GC.DockMargin(self.entry, 8, 0, 0, 0)
	else
		self.labelRow:Dock(TOP)
		self.label:SetAlignY(TEXT_ALIGN_TOP)
		self.entry:Dock(TOP)
		GC.DockMargin(self.entry, 0, self.labelGapRef, 0, 0)
	end

	self:SizeToContents()
	self:InvalidateLayout()
	return self
end

function PANEL:PerformLayout(w)
	if (!self.bInline) then return end

	self.labelRow:SetWide(math.floor(w * self.labelFrac))
end

function PANEL:SetMultiline(bMulti, tall)
	local GC = ix.gratua
	self.entry:SetMultiline(bMulti != false)
	self.entryTallRef = tall or 96
	self.entry:SetTall(GC.Scale(self.entryTallRef))
	return self
end

function PANEL:SizeToContents()
	local GC = ix.gratua

	if (self.bInline) then
		self:SetTall(self.entry:GetTall())
	else
		self:SetTall(self.labelRow:GetTall() + GC.Scale(self.labelGapRef) + self.entry:GetTall())
	end

	return self
end

function PANEL:GetEntry()
	return self.entry
end

function PANEL:GetValue()
	return self.entry:GetValue()
end

vgui.Register("ixGratuaField", PANEL, "EditablePanel")

PANEL = {}

AccessorFunc(PANEL, "total", "Total")
AccessorFunc(PANEL, "onColor", "OnColor")
AccessorFunc(PANEL, "offColor", "OffColor")

function PANEL:Init()
	local GC = ix.gratua
	self:SetTotal(24)
	self:SetOnColor(GC.colors.red)
	self:SetOffColor(GC.colors.redDim)
	self:SetMouseInputEnabled(false)

	self.targetFrac = 0
	self.curFrac = 0
	self.glow = false
	self.animated = true
end

function PANEL:SetAccent(key)
	local a = ix.gratua.Accent(key)
	self:SetOnColor(a.main)
	self:SetOffColor(ix.gratua.WithAlpha(a.main, 60))
	return self
end

function PANEL:SetGlow(b)
	self.glow = b != false

	return self
end

function PANEL:SetFraction(f, bInstant)
	self.targetFrac = math.Clamp(f or 0, 0, 1)

	if (bInstant) then
		self.curFrac = self.targetFrac
	end

	return self
end

function PANEL:Paint(w, h)
	if (self.animated) then
		self.curFrac = ix.gratua.Approach(self.curFrac, self.targetFrac, 8)
	else
		self.curFrac = self.targetFrac
	end

	local filled = math.Round(self:GetTotal() * self.curFrac)
	ix.gratua.DrawMeter(0, 0, w, h, self:GetTotal(), filled, self:GetOnColor(), self:GetOffColor(), self.glow)
end

vgui.Register("ixGratuaMeter", PANEL, "Panel")

local function HexPoly(x, y, w, h)
	return {
		{x = x + w * 0.5, y = y,          u = 0, v = 0},
		{x = x + w,       y = y + h * 0.25, u = 0, v = 0},
		{x = x + w,       y = y + h * 0.75, u = 0, v = 0},
		{x = x + w * 0.5, y = y + h,        u = 0, v = 0},
		{x = x,           y = y + h * 0.75, u = 0, v = 0},
		{x = x,           y = y + h * 0.25, u = 0, v = 0}
	}
end

ix.gratua.HexPoly = HexPoly

local stepTallRef, stepGapRef = 82, 6

PANEL = {}

AccessorFunc(PANEL, "number", "Number")
AccessorFunc(PANEL, "activeText", "ActiveText")
AccessorFunc(PANEL, "active", "Active")
AccessorFunc(PANEL, "done", "Done")

function PANEL:Init()
	self:SetNumber("01")
	self:SetActiveText("")
	self:SetActive(false)
	self:SetDone(false)
	self:SetCursor("hand")
	self:SetTall(ix.gratua.Scale(stepTallRef))
	self.slide = 0
	self:SetMouseInputEnabled(true)
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local active = self:GetActive()
	local done = self:GetDone()
	local lit = self:IsHovered() or active

	self.slide = GC.Approach(self.slide, lit and 1 or 0)
	local off = GC.Scale(6) * self.slide

	local discSize = GC.Scale(54)
	local discY = h * 0.5 - discSize * 0.5
	local poly = HexPoly(off, discY, discSize, discSize)

	if (active) then
		GC.DrawPoly(poly, c.red)

		GC.DrawText(self:GetNumber(), GC.GetFont("disp", 26), off + discSize * 0.5, h * 0.5, c.ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	else
		GC.StrokeClosed(poly, done and c.greenDim or c.redLine, GC.Scale(2))

		GC.DrawText(self:GetNumber(), GC.GetFont("disp", 26), off + discSize * 0.5, h * 0.5,
			done and c.green or c.redDim, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	local tx = off + discSize + GC.Scale(18)
	local labelCol = active and c.redHot or (lit and c.tx or c.txDim)
	GC.DrawText(self:GetActiveText():utf8upper(), GC.GetFont("disp", 40), tx, h * 0.5, labelCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

function PANEL:OnCursorEntered() playHover(self) end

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

	if (self.DoClick) then
		self:DoClick(self)
	end
end

ix.gratua.Focusable(PANEL)
vgui.Register("ixGratuaStep", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	local GC = ix.gratua

	self.steps = {}
	self.list = self:Add("Panel")
	self.list:Dock(TOP)

	self.progLabel = self:Add("ixGratuaLabel")
	self.progLabel:SetPreset("sub")
	self.progLabel:SetTextSize(13)
	self.progLabel:Dock(TOP)
	GC.DockMargin(self.progLabel, 0, 34, 0, 8)
	self.progLabel:SetTall(GC.Scale(16))

	self.progMeter = self:Add("ixGratuaMeter")
	self.progMeter:SetTotal(24)
	self.progMeter:Dock(TOP)
	self.progMeter:SetTall(GC.Scale(12))

	self.selected = 1
end

function PANEL:AddStep(number, label)
	local GC = ix.gratua
	local step = self.list:Add("ixGratuaStep")
	step:SetNumber(number)
	step:SetActiveText(label)
	step:Dock(TOP)
	GC.DockMargin(step, 0, 0, 0, stepGapRef)

	local index = #self.steps + 1
	step.DoClick = function()
		self:SelectIndex(index)
	end

	self.steps[index] = step

	local tall = 0
	for _, v in ipairs(self.steps) do
		tall = tall + v:GetTall() + GC.Scale(stepGapRef)
	end
	self.list:SetTall(tall)

	return step
end

function PANEL:SelectIndex(index)
	self.selected = index

	for i, step in ipairs(self.steps) do
		step:SetActive(i == index)
		step:SetDone(i < index)
	end

	local total = #self.steps
	self.progLabel:SetText(L("gcProgress", index, total))
	self.progMeter:SetFraction(index / total)

	if (self.OnChanged) then
		self:OnChanged(index, self.steps[index]:GetActiveText())
	end
end

vgui.Register("ixGratuaStepNav", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "suffix", "Suffix")
AccessorFunc(PANEL, "textSizeRef", "TextSizeRef")

PANEL.GetNotch = ControlNotch

function PANEL:Init()
	local GC = ix.gratua

	self:SetSuffix("")
	self:SetTextSizeRef(26)
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)

	self.options = nil
	self.min, self.max, self.step = 0, 10, 1
	self.value = 0
	self.hoverL, self.hoverR = 0, 0
	self.flash = 0
	self.slide = 0
	self.holdSide = nil
	self.holdNext = 0
	self.holdCount = 0
end

function PANEL:SetRange(min, max, step, default)
	self.options = nil
	self.min, self.max, self.step = min, max, step or 1
	self.value = math.Clamp(default or min, min, max)
	return self
end

function PANEL:SetOptions(options, defaultIndex)
	self.options = options or {}
	self.value = math.Clamp(defaultIndex or 1, 1, math.max(1, #self.options))
	return self
end

function PANEL:SetValue(value)
	if (self.options) then
		for i, opt in ipairs(self.options) do
			if (opt.value == value) then
				self.value = i
				return self
			end
		end
		return self
	end

	self.value = math.Clamp(tonumber(value) or self.min, self.min, self.max)
	return self
end

function PANEL:GetValue()
	if (self.options) then
		local opt = self.options[self.value]
		return opt and opt.value or nil
	end

	return self.value
end

function PANEL:GetDisplayText()
	if (self.options) then
		local opt = self.options[self.value]
		return opt and tostring(opt.text or opt.value) or "—"
	end

	local suffix = self:GetSuffix()
	return tostring(self.value)..(suffix != "" and (" "..suffix) or "")
end

function PANEL:ArrowZone(w, h)
	return math.min(math.max(0, (w or self:GetWide()) * 0.5), math.max(ix.gratua.Scale(48), h or self:GetTall()))
end

function PANEL:Bump(dir)
	local old = self.value

	if (self.options) then
		local count = #self.options
		if (count == 0) then return end
		self.value = (self.value - 1 + dir) % count + 1
	else
		self.value = math.Clamp(self.value + dir * self.step, self.min, self.max)
	end

	if (self.value != old) then
		self.flash = 1
		self.slide = dir
		playPress(self)

		if (self.OnChanged) then
			self:OnChanged(self:GetValue())
		end
	end
end

function PANEL:OnMousePressed(code)
	if (code != MOUSE_LEFT) then return end

	local mx = self:CursorPos()
	local zone = self:ArrowZone()
	local side = (mx < zone) and -1 or ((mx >= self:GetWide() - zone) and 1 or nil)
	if (!side) then return end

	self:Bump(side)
	self.holdSide = side
	self.holdNext = CurTime() + 0.38
	self.holdCount = 0
	self:MouseCapture(true)
end

function PANEL:OnMouseReleased()
	self.holdSide = nil
	self:MouseCapture(false)
end

function PANEL:Think()
	if (!self.holdSide) then return end

	if (!input.IsMouseDown(MOUSE_LEFT)) then
		self.holdSide = nil
		self:MouseCapture(false)
		return
	end

	if (CurTime() >= self.holdNext) then
		self:Bump(self.holdSide)
		self.holdCount = self.holdCount + 1
		self.holdNext = CurTime() + math.max(0.035, 0.14 - self.holdCount * 0.012)
	end
end

function PANEL:OnCursorEntered() playHover(self) end

local function DrawCaret(GC, cx, cy, size, dir, color)
	GC.DrawPoly({
		{x = cx - size * 0.5 * dir, y = cy - size, u = 0, v = 0},
		{x = cx + size * 0.5 * dir, y = cy, u = 0, v = 0},
		{x = cx - size * 0.5 * dir, y = cy + size, u = 0, v = 0}
	}, color)
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local zone = self:ArrowZone(w, h)
	local mx = self:CursorPos()
	local hovered = self:IsHovered()

	self.hoverL = GC.Approach(self.hoverL, (hovered and mx < zone) and 1 or 0)
	self.hoverR = GC.Approach(self.hoverR, (hovered and mx >= w - zone) and 1 or 0)
	self.flash = GC.Approach(self.flash, 0, 6)
	self.slide = GC.Approach(self.slide, 0, 10)

	local notch = self:GetNotch()

	GC.DrawSurfacePanel(0, 0, w, h, {
		notch = notch,
		alpha = 216,
		border = false,
		shadow = "control"
	})

	if (self.flash > 0.01) then
		GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(c.red, 26 * self.flash), notch)
	end

	GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(c.red, 160 + 60 * math.max(self.hoverL, self.hoverR, self.flash)), GC.Scale(2), notch)

	for _, side in ipairs({{-1, zone * 0.5, self.hoverL}, {1, w - zone * 0.5, self.hoverR}}) do
		local dir, cx, frac = side[1], side[2], side[3]
		local color = GC.LerpColor(frac, c.redMid, c.redHot)

		if (frac > 0.01) then
			GC.DrawGlowCircle(cx, h * 0.5, GC.Scale(26) * frac, GC.WithAlpha(c.redGlow, 60 * frac), GC.Scale(14))
		end

		DrawCaret(GC, cx + dir * GC.Scale(2) * frac, h * 0.5, GC.Scale(9 + 2 * frac), dir, color)
	end

	surface.SetDrawColor(GC.WithAlpha(c.redLine, 70))
	surface.DrawRect(zone, h * 0.28, math.max(1, GC.Scale(1)), h * 0.44)
	surface.DrawRect(w - zone, h * 0.28, math.max(1, GC.Scale(1)), h * 0.44)

	local slideOff = GC.Scale(14) * self.slide
	GC.DrawText(self:GetDisplayText():utf8upper(), GC.GetFont("disp", self:GetTextSizeRef()),
		w * 0.5 - slideOff, h * 0.5, GC.LerpColor(self.flash, c.tx, c.redHot), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

ix.gratua.Focusable(PANEL)
vgui.Register("ixGratuaCycler", PANEL, "EditablePanel")

PANEL = {}

AccessorFunc(PANEL, "textSizeRef", "TextSizeRef")
AccessorFunc(PANEL, "placeholder", "Placeholder")

PANEL.GetNotch = ControlNotch

function PANEL:Init()
	self:SetTextSizeRef(24)
	self:SetPlaceholder("—")
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)

	self.options = {}
	self.value = nil
	self.hoverFrac = 0
	self.openFrac = 0
end

function PANEL:SetOptions(options)
	self.options = options or {}
	return self
end

function PANEL:SetValue(value)
	self.value = value
	return self
end

function PANEL:GetValue()
	return self.value
end

function PANEL:GetDisplay()
	for _, opt in ipairs(self.options) do
		if (opt.value == self.value) then
			return tostring(opt.text or opt.value), opt.color
		end
	end

	return self:GetPlaceholder(), nil
end

function PANEL:CloseList()
	if (IsValid(self.list)) then
		self.list:Remove()
	end

	if (IsValid(self.catcher)) then
		self.catcher:Remove()
	end
end

function PANEL:OnRemove()
	self:CloseList()
end

function PANEL:OpenList()
	local GC = ix.gratua
	self:CloseList()

	local root = self
	while (IsValid(root:GetParent()) and root:GetParent() != vgui.GetWorldPanel()) do
		root = root:GetParent()
	end

	local sx, sy = self:LocalToScreen(0, self:GetTall())
	local rx, ry = root:ScreenToLocal(sx, sy)

	local catcher = root:Add("EditablePanel")
	catcher:SetSize(root:GetWide(), root:GetTall())
	catcher:SetPos(0, 0)
	catcher:SetZPos(30000)
	catcher:SetCursor("arrow")
	catcher.Paint = function() end
	catcher.OnMousePressed = function()
		self:CloseList()
	end
	self.catcher = catcher

	local rowH = GC.Scale(46)
	local count = #self.options
	local maxTall = GC.Scale(46 * 7)
	local tall = math.min(count * rowH + GC.Scale(12), maxTall)

	local list = root:Add("EditablePanel")
	list:SetSize(self:GetWide(), tall)
	list:SetPos(rx, math.min(ry + GC.Scale(4), root:GetTall() - tall - GC.Scale(8)))
	list:SetZPos(30001)
	list:SetAlpha(0)
	list:AlphaTo(255, 0.12, 0)
	list.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {
			notch = GC.Notch(GC.Scale(10), "brbl"),
			alpha = 252,
			border = GC.colors.red,
			shadow = "overlay"
		})
	end
	self.list = list

	local scroll = list:Add("ixGratuaScroll")
	scroll:Dock(FILL)
	GC.DockMargin(scroll, 4, 6, 4, 6)

	for _, opt in ipairs(self.options) do
		local row = scroll:Add("EditablePanel")
		row:Dock(TOP)
		row:SetTall(rowH)
		row:SetCursor("hand")
		row.hoverFrac = 0
		row.Paint = function(s, w, h)
			s.hoverFrac = GC.Approach(s.hoverFrac, s:IsHovered() and 1 or 0)
			local f = s.hoverFrac
			local selected = (opt.value == self.value)

			if (f > 0.01) then
				GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.red, 26 * f))
			end

			if (selected) then
				surface.SetDrawColor(GC.colors.red)
				surface.DrawRect(0, GC.Scale(6), GC.Scale(4), h - GC.Scale(12))
			end

			local tx = GC.Scale(18)

			if (opt.color) then
				local sq = h * 0.42
				GC.DrawNotchedRect(tx, h * 0.5 - sq * 0.5, sq, sq, opt.color)
				GC.DrawNotchedBorder(tx, h * 0.5 - sq * 0.5, sq, sq, GC.WithAlpha(GC.colors.tx, 90 + 120 * f), math.max(1, GC.Scale(1)))
				tx = tx + sq + GC.Scale(14)
			end

			local color = selected and GC.colors.redHot or GC.LerpColor(f, GC.colors.txDim, GC.colors.tx)
			GC.DrawText(
				tostring(opt.text or opt.value):utf8upper(),
				GC.GetFont("cond", 22),
				tx,
				h * 0.5,
				color,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
		end
		row.OnCursorEntered = function() playHover(row) end
		row.OnMousePressed = function()
			playPress(row)
			self.value = opt.value
			self:CloseList()

			if (self.OnSelected) then
				self:OnSelected(opt.value, opt)
			end
		end
	end
end

function PANEL:OnMousePressed(code)
	if (code != MOUSE_LEFT) then return end
	playPress(self)

	if (IsValid(self.list)) then
		self:CloseList()
	else
		self:OpenList()
	end
end

function PANEL:OnCursorEntered() playHover(self) end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local open = IsValid(self.list)

	self.hoverFrac = GC.Approach(self.hoverFrac, (self:IsHovered() or open) and 1 or 0)
	self.openFrac = GC.Approach(self.openFrac, open and 1 or 0, 14)

	local f = self.hoverFrac
	local notch = self:GetNotch()

	GC.DrawSurfacePanel(0, 0, w, h, {
		notch = notch,
		alpha = 216 + 24 * f,
		border = false,
		shadow = "control"
	})

	if (f > 0.01) then
		GC.DrawGlow(0, 0, w, h, GC.WithAlpha(c.redGlow, 40 * f), GC.Scale(10))
	end

	GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(c.red, 160 + 70 * f), GC.Scale(2), notch)

	local display, swatch = self:GetDisplay()
	local tx = GC.Scale(18)

	if (swatch) then
		local sq = h * 0.42
		GC.DrawNotchedRect(tx, h * 0.5 - sq * 0.5, sq, sq, swatch)
		GC.DrawNotchedBorder(tx, h * 0.5 - sq * 0.5, sq, sq, GC.WithAlpha(c.tx, 140), math.max(1, GC.Scale(1)))
		tx = tx + sq + GC.Scale(14)
	end

	local hasValue = self.value != nil
	local font = GC.GetFont(hasValue and "disp" or "cond", self:GetTextSizeRef())
	local text = GC.editor.Ellipsize(display:utf8upper(), font, w - tx - GC.Scale(26 + 7 + 12))
	GC.DrawText(text, font, tx, h * 0.5,
		hasValue and c.tx or c.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	local cx = w - GC.Scale(26)
	local cy = h * 0.5
	local size = GC.Scale(7)
	local rot = self.openFrac

	GC.DrawPoly({
		{x = cx - size, y = cy - size * 0.5 + size * rot, u = 0, v = 0},
		{x = cx + size, y = cy - size * 0.5 + size * rot, u = 0, v = 0},
		{x = cx, y = cy + size * 0.5 - size * rot, u = 0, v = 0}
	}, GC.LerpColor(f, c.redMid, c.redHot))
end

ix.gratua.Focusable(PANEL)
vgui.Register("ixGratuaSelect", PANEL, "EditablePanel")

PANEL = {}

AccessorFunc(PANEL, "monogram", "Monogram")
AccessorFunc(PANEL, "accent", "Accent")
AccessorFunc(PANEL, "activeFrac", "ActiveFrac")

function PANEL:Init()
	self:SetMonogram("?")
	self:SetAccent(ix.gratua.colors.red)
	self:SetActiveFrac(0)
	self:SetMouseInputEnabled(false)
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local accent = self:GetAccent()
	local f = math.Clamp(self:GetActiveFrac() or 0, 0, 1)
	local size = math.min(w, h)
	local ox, oy = (w - size) * 0.5, (h - size) * 0.5
	local poly = ix.gratua.HexPoly(ox, oy, size, size)

	if (f > 0.01) then
		GC.DrawGlowCircle(w * 0.5, h * 0.5, size * 0.55, GC.WithAlpha(accent, 70 * f), GC.Scale(12))
		local fillPoly = ix.gratua.HexPoly(ox + size * 0.06, oy + size * 0.06, size * 0.88, size * 0.88)
		GC.DrawPoly(fillPoly, GC.WithAlpha(accent, 255 * f))
	end

	GC.StrokeClosed(poly, GC.WithAlpha(accent, Lerp(f, 150, 255)), math.max(1, GC.Scale(2)))

	local ink = GC.LerpColor(f, accent, GC.colors.ink)
	GC.DrawText(tostring(self:GetMonogram()):utf8upper(), GC.GetFontExact("disp", size * 0.42),
		w * 0.5, h * 0.5, ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

vgui.Register("ixGratuaIconDisc", PANEL, "Panel")

PANEL = {}

PANEL.GetNotch = ControlNotch

function PANEL:Init()
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)

	self.value = 0
	self.capturing = false
	self.hoverFrac = 0
end

function PANEL:SetValue(code)
	self.value = tonumber(code) or 0
	return self
end

function PANEL:GetValue()
	return self.value
end

function PANEL:KeyName()
	if ((self.value or 0) <= 0) then return "—" end

	local name = input.GetKeyName(self.value)
	return name and string.upper(name) or ("#"..self.value)
end

function PANEL:StartCapture()
	self.capturing = true
	self:SetKeyboardInputEnabled(true)
	self:RequestFocus()
	playPress(self)
end

function PANEL:StopCapture()
	self.capturing = false
	self:SetKeyboardInputEnabled(false)
end

function PANEL:Commit(code)
	self.value = code
	self:StopCapture()
	playPress(self)

	if (self.OnChanged) then
		self:OnChanged(code)
	end
end

function PANEL:OnKeyCodePressed(key)
	if (!self.capturing) then return end

	if (key == KEY_ESCAPE) then
		self:StopCapture()
		return
	end

	self:Commit(key)
end

function PANEL:OnMousePressed(code)
	if (self.capturing) then
		if (code == MOUSE_LEFT) then
			self:StopCapture()
		else
			self:Commit(code)
		end

		return
	end

	if (code == MOUSE_LEFT) then
		self:StartCapture()
	end
end

function PANEL:OnCursorEntered()
	playHover(self)
end

function PANEL:Think()
	if (self.capturing and !self:HasFocus()) then
		self:StopCapture()
	end
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors

	self.hoverFrac = GC.Approach(self.hoverFrac, (self:IsHovered() or self.capturing) and 1 or 0)
	local f = self.hoverFrac
	local notch = self:GetNotch()

	GC.DrawSurfacePanel(0, 0, w, h, {
		notch = notch,
		alpha = 216 + 24 * f,
		border = false,
		shadow = "control"
	})

	if (self.capturing) then
		local pulse = 0.5 + 0.5 * math.sin(CurTime() * 6)

		GC.DrawGlow(0, 0, w, h, GC.WithAlpha(c.amber, 40 + 50 * pulse), GC.Scale(12))
		GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(c.amber, 170 + 85 * pulse), GC.Scale(2), notch)

		GC.DrawText(L("gcPressKey"), GC.GetFont("label", 18), w * 0.5, h * 0.5,
			GC.WithAlpha(c.amber, 190 + 65 * pulse), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

		return
	end

	if (f > 0.01) then
		GC.DrawGlow(0, 0, w, h, GC.WithAlpha(c.redGlow, 36 * f), GC.Scale(10))
	end

	GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(c.red, 160 + 70 * f), GC.Scale(2), notch)

	local keyName = self:KeyName()
	GC.DrawText(keyName, GC.GetFont("disp", 22), w * 0.5, h * 0.5,
		keyName == "—" and c.txFaint or GC.LerpColor(f, c.tx, c.redHot), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

ix.gratua.Focusable(PANEL)
vgui.Register("ixGratuaKeybind", PANEL, "EditablePanel")
