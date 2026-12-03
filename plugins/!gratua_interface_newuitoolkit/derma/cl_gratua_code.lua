local GC = ix.gratua
local function ED() return ix.gratua.editor end

local fontCache = {}
local function CodeFont(px)
	px = math.max(10, math.Round(px))
	local key = "ixGratuaCode_"..px
	if (!fontCache[key]) then
		surface.CreateFont(key, {
			font = "Consolas",
			extended = true,
			size = px,
			weight = 500
		})
		fontCache[key] = true
	end

	return key
end

local function InsertAtCaret(entry, str)
	local caret = entry:GetCaretPos()
	local text = entry:GetText()
	entry:SetText(text:sub(1, caret)..str..text:sub(caret + 1))
	entry:SetCaretPos(caret + #str)
end

local function RemoveEmptyLine(entry)
	local caret = entry:GetCaretPos()
	if (caret <= 0) then return false end

	local text = entry:GetText()
	local atLineStart = text:sub(caret, caret) == "\n"
	local atLineEnd = caret >= #text or text:sub(caret + 1, caret + 1) == "\n"
	if (!(atLineStart and atLineEnd)) then return false end

	entry:SetText(text:sub(1, caret - 1)..text:sub(caret + 1))
	entry:SetCaretPos(caret - 1)

	return true
end

local PANEL = {}

function PANEL:HeadH() return GC.Scale(28) end
function PANEL:GutterW() return GC.Scale(46) end
function PANEL:LeftPad() return GC.Scale(9) end
function PANEL:TextTop() return GC.Scale(6) end
function PANEL:Font() return CodeFont(GC.Scale(17)) end

function PANEL:LineHeight()
	surface.SetFont(self:Font())
	return (select(2, surface.GetTextSize("Wg")))
end

function PANEL:Init()
	self.label, self.sig = "CODE", ""
	self.focusFrac = 0
	local gc = GC

	self:DockPadding(gc.Scale(2), self:HeadH(), gc.Scale(2), gc.Scale(2))

	self.scroll = self:Add("DScrollPanel")
	self.scroll:Dock(FILL)

	self.scroll.PaintOver = function(_, w, h)
		surface.SetDrawColor(gc.colors.redLine)
		surface.DrawOutlinedRect(0, 0, w, h, math.max(1, gc.Scale(1)))
	end

	local bar = self.scroll:GetVBar()
	bar:SetHideButtons(true)
	bar.Paint = function() end
	bar.btnGrip.Paint = function(_, w, h)
		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(w * 0.5 - GC.Scale(2), GC.Scale(2), GC.Scale(4), h - GC.Scale(4))
	end

	self.holder = self.scroll:Add("Panel")
	self.holder:Dock(TOP)
	self.holder.Paint = function(_, w, h) self:PaintBody(w, h) end

	self.gutter = self.holder:Add("DTextEntry")
	self.gutter:Dock(LEFT)
	self.gutter:SetWide(self:GutterW() - self:LeftPad())
	self.gutter:DockMargin(self:LeftPad(), self:TextTop(), 0, gc.Scale(6))
	self.gutter:SetMultiline(true)
	self.gutter:SetEditable(false)
	self.gutter:SetMouseInputEnabled(false)
	self.gutter:SetDrawLanguageID(false)
	self.gutter:SetPaintBackground(false)
	self.gutter:SetTextColor(gc.colors.txFaint)
	self.gutter.Paint = function(s, w, h)
		s:DrawTextEntryText(gc.colors.txFaint, gc.colors.txFaint, gc.colors.txFaint)
	end

	self.entry = self.holder:Add("DTextEntry")
	self.entry:Dock(FILL)
	self.entry:DockMargin(gc.Scale(6), self:TextTop(), gc.Scale(4), gc.Scale(6))
	self.entry:SetMultiline(true)
	self.entry:SetDrawLanguageID(false)
	self.entry:SetPaintBackground(false)
	self.entry:SetTextColor(gc.colors.tx)
	self.entry:SetCursorColor(gc.colors.red)
	self.entry:SetHighlightColor(gc.WithAlpha(gc.colors.red, 90))

	self.entry.OnValueChange = function()
		if (self.OnChange) then
			self:OnChange()
		end

		self:Refresh()
	end

	self.entry.OnSizeChanged = function() self:Refresh() end

	self.entry.OnMouseWheeled = function(_, delta)
		if (IsValid(self.scroll)) then return self.scroll:OnMouseWheeled(delta) end
	end

	local baseKeyTyped = self.entry.OnKeyCodeTyped
	self.entry.OnKeyCodeTyped = function(s, key)
		if (key == KEY_TAB or key == KEY_ENTER or key == KEY_PAD_ENTER) then
			InsertAtCaret(s, key == KEY_TAB and "    " or "\n")

			if (self.OnChange) then
				self:OnChange()
			end

			self:Refresh()

			return true
		end

		if (key == KEY_BACKSPACE and RemoveEmptyLine(s)) then
			if (self.OnChange) then
				self:OnChange()
			end

			self:Refresh()

			return true
		end

		if (baseKeyTyped) then return baseKeyTyped(s, key) end
	end

	self.entry.Paint = function(s, w, h)
		s:DrawTextEntryText(s:GetTextColor(), s:GetHighlightColor(), s:GetCursorColor())
	end
end

function PANEL:SetLabel(label, sig)
	self.label = label or ""
	self.sig = sig or ""
	return self
end

function PANEL:SetCode(code)
	self.entry:SetText(tostring(code or ""))
	self:Refresh()

	return self
end

function PANEL:GetCode() return self.entry:GetText() end

function PANEL:Refresh()
	if (!IsValid(self.entry) or !IsValid(self.holder) or !IsValid(self.scroll)) then return end

	local gc = GC
	local font = self:Font()
	local textW = math.max(1, self.entry:GetWide() - gc.Scale(4))

	local parts, n, rows = {}, 1, 0

	for _, para in ipairs(string.Explode("\n", self.entry:GetText() or "")) do
		parts[#parts + 1] = tostring(n)
		local wr = (para == "" and 1 or ED().WrapLineCount(para, font, textW))

		for _ = 2, wr do
			parts[#parts + 1] = ""
		end

		rows = rows + wr
		n = n + 1
	end

	self.gutter:SetText(table.concat(parts, "\n"))

	local top, lineH = self:TextTop(), self:LineHeight()
	local target = math.max(self.scroll:GetTall(), top + (rows + 1) * lineH)
	if (math.abs((self.holder:GetTall() or 0) - target) > 1) then
		self.holder:SetTall(target)
	end
end

function PANEL:PerformLayout(w, h)
	self.entry:SetFont(self:Font())
	self.entry:SetTextInset(0, 0)

	self.gutter:SetFont(self:Font())
	self.gutter:SetTextInset(0, 0)

	self:Refresh()
end

function PANEL:PaintBody(w, h)
	local gc = GC
	local c = gc.colors
	local gutterW = self:GutterW()

	surface.SetDrawColor(gc.WithAlpha(c.well, 240))
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(gc.WithAlpha(c.surfaceTop, 235))
	surface.DrawRect(0, 0, gutterW, h)

	gc.DrawGradient(0, 0, w, h, gc.WithAlpha(c.surfaceTop, 70), true)

	surface.SetDrawColor(c.redLine)
	surface.DrawRect(gutterW, 0, gc.Scale(1), h)
end

function PANEL:Paint(w, h)
	local gc = GC
	local c = gc.colors
	local headH = self:HeadH()

	self.focusFrac = gc.Approach(self.focusFrac, self.entry:HasFocus() and 1 or 0)

	gc.DrawSurfacePanel(0, 0, w, h, {
		alpha = 240,
		border = gc.LerpColor(self.focusFrac, c.redLine, c.red)
	})

	gc.DrawHeaderBand(0, 0, w, headH, "red", {
		border = c.redLine,
		borderT = math.max(1, gc.Scale(1))
	})

	local labelFont = gc.GetFont("sub", 13)
	local sigFont = gc.GetFont("sub", 12)
	local sigText = self.sig.."   LUA"
	local sigW = ED().TextWidth(sigFont, sigText)

	gc.DrawText(
		ED().Ellipsize(self.label, labelFont, w - sigW - gc.Scale(26)),
		labelFont,
		gc.Scale(9),
		headH * 0.5,
		c.amber,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	gc.DrawText(
		ED().Ellipsize(sigText, sigFont, w * 0.55),
		sigFont,
		w - gc.Scale(9),
		headH * 0.5,
		c.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixGratuaCode", PANEL, "EditablePanel")

vgui.Register("ixDlgCode", PANEL, "EditablePanel")
