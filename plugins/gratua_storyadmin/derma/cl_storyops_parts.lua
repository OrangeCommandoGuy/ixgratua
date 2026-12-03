local GC = ix.gratua

local ss = ix.storyops.ss
local PALETTE = ix.storyops.palette
local C, A = ix.storyops.C, ix.storyops.A
local Tone, Over = ix.storyops.Tone, ix.storyops.Over
local DrawTracked, TrackedWidth = ix.storyops.DrawTracked, ix.storyops.TrackedWidth
local Hover, Press, Enter = ix.storyops.Hover, ix.storyops.Press, ix.storyops.Enter
local Clamp = ix.storyops.Clamp

local PANE = {12, 9, 8}

function ix.storyops.KeyWidth(text, px)
	surface.SetFont(GC.GetFont("sub", px or 10.5))
	return math.max(ss(19), surface.GetTextSize(tostring(text or "")) + ss(8))
end

function ix.storyops.DrawKey(text, x, y, tall, alpha, px)
	text = tostring(text or "")

	local font = GC.GetFont("sub", px or 10.5)
	surface.SetFont(font)

	local textW = surface.GetTextSize(text)
	local bx, by = math.Round(x), math.Round(y)
	local w = math.Round(math.max(ss(19), textW + ss(8)))
	local h = math.Round(tall or ss(19))

	h = h + h % 2

	surface.SetDrawColor(0, 0, 0, 90)
	surface.DrawRect(bx, by, w, h)

	surface.SetDrawColor(A("red", alpha or 66))
	surface.DrawOutlinedRect(bx, by, w, h, math.max(1, ss(1)))

	GC.DrawText(text, font, bx + w * 0.5, by + h * 0.5, C.txFaint,
		TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	return w
end

function ix.storyops.FlatEntry(parent, style, px, inset, paintFrame)
	local entry = parent:Add("ixGratuaEntry")

	entry:SetEntryFont(style or "val", px or 15)
	entry:SetTextInsetRef(inset or 0)
	entry:SetFlat(true, paintFrame)

	return entry
end

local BTN = {}

AccessorFunc(BTN, "label", "Label")
AccessorFunc(BTN, "keycap", "Keycap")
AccessorFunc(BTN, "variant", "Variant")
AccessorFunc(BTN, "holdTime", "HoldTime")

local SIZES = {
	[""] = {28, 12, 13, 9.5},
	sm   = {23, 11, 9, 9},
	lg   = {34, 13.5, 20, 10},
	x    = {38, 15, 18, 10.5}
}

ix.storyops.BTN_SIZES = SIZES

function BTN:Init()
	self:SetLabel("")
	self:SetVariant("")
	self:SetHoldTime(0.75)
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)
	self.sizeClass = ""
	self:SetTall(ss(28))

	GC.TrackCursor(self)

	self.armed = nil
	self.enabled = true
end

function BTN:SetSizeClass(class)
	self.sizeClass = SIZES[class] and class or ""
	self:SetTall(ss(SIZES[self.sizeClass][1]))
	return self
end

function BTN:Metrics()
	return unpack(SIZES[self.sizeClass or ""] or SIZES[""])
end

function BTN:SetEnabled2(bEnabled)
	self.enabled = bEnabled != false
	self:SetCursor(self.enabled and "hand" or "no")
	return self
end

function BTN:IsArmed()
	return self.armed != nil
end

function BTN:HoldFraction()
	if (!self.armed) then
		return 0
	end

	return Clamp((SysTime() - self.armed) / math.max(0.05, self:GetHoldTime()), 0, 1)
end

function BTN:SizeToLabel(padding)
	local _, fontPx, pad, keyPx = self:Metrics()
	local w = TrackedWidth(tostring(self:GetLabel()):utf8upper(), GC.GetFont("label", fontPx),
		self:Tracking()) + ss(padding or pad) * 2

	if (self:GetKeycap()) then
		w = w + ss(7) + ix.storyops.KeyWidth(self:GetKeycap(), keyPx)
	end

	self:SetWide(math.Round(w))
	return self
end

function BTN:Tracking()
	return (self.sizeClass == "x") and 0.12 or ((self.sizeClass == "sm") and 0.08 or 0.1)
end

function BTN:Paint(w, h)
	local danger = self:GetVariant() == "dgr"
	local primary = self:GetVariant() == "pri"

	local hf = self.enabled and Hover(self) or 0

	local border = A("red", 77)
	local text = C.txDim

	if (!self.enabled) then
		border = A("red", 40)
		text = A("txFaint", 130)
	elseif (danger) then
		border = C.red
		text = C.redHot
	elseif (primary) then
		border = C.red
		text = C.tx
	end

	if (primary and self.enabled) then
		surface.SetDrawColor(Over(PALETTE.red, 0.18, PANE))
		surface.DrawRect(0, 0, w, h)

		if (hf > 0.01) then
			surface.SetDrawColor(A("red", 44 * hf))
			surface.DrawRect(0, 0, w, h)
		end
	elseif (hf > 0.01 and self.enabled) then
		surface.SetDrawColor(A("red", 36 * hf))
		surface.DrawRect(0, 0, w, h)
	end

	if (danger and self.enabled) then
		GC.DrawDiagonalHatch(0, 0, w, h, A("red", 51 + 20 * hf), ss(11))
	end

	local frac = self:HoldFraction()
	if (frac > 0) then
		surface.SetDrawColor(A("red", 140))
		surface.DrawRect(0, 0, w * frac, h)
	end

	local pf = Press(self)

	if (pf > 0) then
		surface.SetDrawColor(A("red", 90 * pf))
		surface.DrawRect(0, 0, w, h)
	end

	surface.SetDrawColor(self.enabled and (hf > 0.5 or pf > 0) and C.red or border)
	surface.DrawOutlinedRect(0, 0, w, h, math.max(1, ss(1)))

	local _, fontPx, _, keyPx = self:Metrics()
	local font = GC.GetFont("label", fontPx)
	local label = tostring(self:GetLabel()):utf8upper()
	local em = self:Tracking()
	local keyW = 0

	if (self:GetKeycap()) then
		keyW = ix.storyops.KeyWidth(self:GetKeycap(), keyPx) + ss(7)
	end

	local tw = TrackedWidth(label, font, em)
	local x = math.max(ss(4), (w - tw - keyW) * 0.5)

	DrawTracked(label, font, x, h * 0.5,
		(frac > 0.35) and C.tx or (hf > 0.5 and C.redHot or text), em)

	if (self:GetKeycap()) then
		ix.storyops.DrawKey(self:GetKeycap(), x + tw + ss(7), h * 0.5 - ss(9.5), ss(19),
			hf > 0.5 and 115 or 66, keyPx)
	end
end

function BTN:OnCursorEntered()
	if (self.enabled) then
		GC.PlayHover(self)
	end
end

function BTN:OnCursorExited()
	self.armed = nil
end

function BTN:OnMousePressed(code)
	if (!self.enabled or code != MOUSE_LEFT) then
		return
	end

	GC.PlayPress(self)
	ix.storyops.Punch(self)

	if (self:GetVariant() == "dgr") then
		self.armed = SysTime()
		return
	end

	if (self.DoClick) then
		self:DoClick(self)
	end
end

function BTN:OnMouseReleased()
	self.armed = nil
end

function BTN:Think()
	if (self.armed and self:HoldFraction() >= 1) then
		self.armed = nil

		if (self.DoClick) then
			self:DoClick(self)
		end
	end
end

vgui.Register("ixStoryBtn", BTN, "EditablePanel")

local ROW = {}

function ROW:Init()
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)
	self:SetTall(ss(53))

	GC.TrackCursor(self)

	self.name = ""
	self.sub = ""
	self.mark = nil
	self.right = nil
	self.state = nil
	self.selected = false
end

function ROW:SetRow(name, sub, lead)
	self.name = tostring(name or "")
	self.sub = tostring(sub or "")
	self.lead = lead and tostring(lead) or nil
	return self
end

function ROW:SetRight(text, state)
	self.right = text and tostring(text) or nil
	self.state = state
	return self
end

function ROW:SetBadge(text)
	self.badge = text and tostring(text) or nil
	return self
end

function ROW:SetAttention(bAttention)
	self.mark = bAttention and "!" or nil
	return self
end

function ROW:SetSelected(bSelected)
	self.selected = bSelected == true
	return self
end

function ROW:Paint(w, h)
	local hf = Hover(self)

	local ef = Enter(self, 0.26, self.enterDelay)
	local slide = ss(26) * (1 - ef)

	if (ef < 1) then
		surface.SetAlphaMultiplier(ef)
	end

	local sf = GC.Anim(self, "select", self.selected and 1 or 0, GC.HOVER_SPEED_FAST)

	if (sf > 0.01) then
		local from, to = Over(PALETTE.red, 0.22, PANE), Over(PALETTE.red, 0.06, PANE)
		local band = math.max(1, math.floor(w / 40))

		for x = 0, w - 1, band do
			local t = x / w
			surface.SetDrawColor(Lerp(t, from.r, to.r), Lerp(t, from.g, to.g),
				Lerp(t, from.b, to.b), 255 * sf)
			surface.DrawRect(x, 0, band, h)
		end

		local bar = math.max(1, ss(3))
		surface.SetDrawColor(Tone(PALETTE.redHot))
		surface.DrawRect(0, h * 0.5 * (1 - sf), bar, h * sf)
	end

	if (hf > 0.01 and sf < 0.99) then
		surface.SetDrawColor(A("red", 22 * hf * (1 - sf)))
		surface.DrawRect(0, 0, w, h)
	end

	local pf = Press(self)

	if (pf > 0) then
		surface.SetDrawColor(A("red", 70 * pf))
		surface.DrawRect(0, 0, w, h)
	end

	surface.SetDrawColor(A("red", 20))
	surface.DrawRect(0, h - 1, w, 1)

	if (self.mark) then
		GC.DrawText(self.mark, GC.GetFont("label", 12), ss(8) + ss(7) - slide, h * 0.5, C.amber,
			TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	local x = ss(32) - slide
	local rightW = 0

	if (self.right) then
		local live = self.state != nil
		local font = GC.GetFont("sub", live and 10.5 or 11)
		local tone = C.txFaint

		if (self.state == "on") then
			tone = C.green
		elseif (self.state == "warn") then
			tone = C.amber
		end

		rightW = DrawTracked(self.right:utf8upper(), font, w - ss(12),
			h * 0.5 - (self.badge and ss(9) or 0), tone, live and 0.12 or 0.06,
			TEXT_ALIGN_RIGHT) + ss(10)
	end

	if (self.badge) then
		local font = GC.GetFont("sub", 10)
		local label = self.badge:utf8upper()
		local bw = TrackedWidth(label, font, 0.09) + ss(10)
		local bx, by = w - ss(12) - bw, h * 0.5 + ss(2)

		surface.SetDrawColor(Over(PALETTE.amber, 0.1, PANE))
		surface.DrawRect(bx, by, bw, ss(15))
		surface.SetDrawColor(A("amber", 120))
		surface.DrawOutlinedRect(bx, by, bw, ss(15), math.max(1, ss(1)))
		DrawTracked(label, font, bx + bw * 0.5, by + ss(7.5), C.amber, 0.09, TEXT_ALIGN_CENTER)

		rightW = math.max(rightW, bw + ss(10))
	end

	local avail = w - x - rightW - ss(12)
	local nameFont = GC.GetFont("label", 15.5)
	local subFont = GC.GetFont("cond", 12)

	GC.DrawText(GC.editor.Ellipsize(self.name, nameFont, avail), nameFont, x, ss(7 + 10),
		(self.selected or hf > 0.5) and C.tx or C.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	if (self.sub != "") then
		GC.DrawText(GC.editor.Ellipsize(self.sub, subFont, avail), subFont, x, ss(7 + 21 + 1 + 8),
			C.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	if (ef < 1) then
		surface.SetAlphaMultiplier(1)
	end
end

function ROW:OnCursorEntered()
	GC.PlayHover(self)
end

function ROW:OnMousePressed(code)
	GC.PlayPress(self)
	ix.storyops.Punch(self)

	if (code == MOUSE_RIGHT and self.DoRightClick) then
		return self:DoRightClick(self)
	end

	if (self.DoClick) then
		self:DoClick(self)
	end
end

vgui.Register("ixStoryRow", ROW, "EditablePanel")

local FIELD = {}

function FIELD:Init()
	self:SetTall(ss(30))
	self:SetMouseInputEnabled(true)

	GC.TrackCursor(self)

	self.label = ""
	self.value = ""
end

function FIELD:SetField(label, value, bEditable)
	self.label = tostring(label or "")
	self.value = tostring(value or "")
	self.editable = bEditable == true
	self:SetCursor(self.editable and "beam" or "arrow")

	return self
end

function FIELD:SetMono(bMono)
	self.mono = bMono == true
	return self
end

function FIELD:SetCopyable(bCopyable)
	self.copyable = bCopyable == true
	self:SetCursor(self.copyable and "hand" or (self.editable and "beam" or "arrow"))
	return self
end

function FIELD:Live()
	return self.editable or self.copyable
end

function FIELD:Paint(w, h)
	local hf = self:Live() and Hover(self) or 0

	local dot = A("red", 36)

	for x = 0, w - 1, ss(4) do
		surface.SetDrawColor(dot)
		surface.DrawRect(x, h - 1, math.max(1, ss(2)), 1)
	end

	local labelW = ss(116 + 8)

	DrawTracked(self.label:utf8upper(), GC.GetFont("sub", 11), 0, h * 0.5, C.txFaint, 0.13)

	if (self.editing) then
		return
	end

	local font = GC.GetFont(self.mono and "cond" or "val", self.mono and 13.5 or 15)
	local tone = hf > 0.5 and C.redHot or (self.mono and C.txDim or C.tx)
	local avail = w - labelW - (self:Live() and ss(20) or 0) - (self.reserveRight or 0)

	GC.DrawText(GC.editor.Ellipsize(self.value, font, avail), font, labelW, h * 0.5, tone,
		TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	if (self:Live() and hf > 0.01) then
		GC.DrawText(self.copyable and "⧉" or "✎", GC.GetFont("cond", 11), w - ss(4), h * 0.5,
			A("red", 204 * hf), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

		surface.SetDrawColor(A("red", 115 * hf))
		surface.DrawRect(labelW, h - 1, w - labelW, 1)
	end
end

function FIELD:OnCursorEntered()
	if (self:Live()) then
		GC.PlayHover(self)
	end
end

function FIELD:OnMousePressed()
	if (self.copyable) then
		GC.PlayPress(self)
		SetClipboardText(self.value)

		if (self.OnCopy) then
			self:OnCopy(self.value)
		end

		return
	end

	if (!self.editable or self.editing) then
		return
	end

	GC.PlayPress(self)

	self.editing = true

	local entry = ix.storyops.FlatEntry(self, "val", 15, 6, function(_, w, h)
		surface.SetDrawColor(Over(PALETTE.red, 0.12, PANE))
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(C.red)
		surface.DrawOutlinedRect(0, 0, w, h, math.max(1, ss(1)))
	end)

	entry:SetPos(ss(116 + 8), ss(3))
	entry:SetSize(self:GetWide() - ss(116 + 8), self:GetTall() - ss(7))
	entry:SetText(self.value)
	entry:SetEnterAllowed(true)
	entry:RequestFocus()

	local function Finish(bCommit)
		if (!IsValid(entry)) then
			return
		end

		local text = entry:GetValue()

		self.editing = nil
		entry:Remove()

		if (bCommit and self.OnCommit) then
			self:OnCommit(text)
		end
	end

	entry.OnEnter = function() Finish(true) end
	entry.OnLoseFocus = function() Finish(false) end
	entry.OnKeyCodeTyped = function(_, key)
		if (key == KEY_ESCAPE) then
			Finish(false)
			return true
		end
	end
end

vgui.Register("ixStoryField", FIELD, "EditablePanel")

local CARD = {}

function CARD:Init()
	self.title = ""
	self.variant = ""
	self.rows = {}

	GC.DockPadding(self, 13, 11 + 15 + 8, 13, 11)
end

function CARD:SetCard(title, variant)
	self.title = tostring(title or "")
	self.variant = variant or ""
	return self
end

function CARD:Tone()
	if (self.variant == "live") then
		return C.green
	elseif (self.variant == "warn") then
		return C.amber
	end

	return C.txFaint
end

function CARD:AddKV(key, value, tone)
	local row = self:Add("EditablePanel")
	row:Dock(TOP)
	row:SetTall(ss(24))

	local valueTone = C.tx

	if (tone == "dim") then
		valueTone = C.txFaint
	elseif (tone == "on") then
		valueTone = C.green
	elseif (tone == "warn") then
		valueTone = C.amber
	end

	row.Paint = function(_, w, h)
		local keyFont = GC.GetFont("sub", 11)
		local avail = w - ss(12) - DrawTracked(tostring(key):utf8upper(), keyFont, 0, h * 0.5,
			C.txFaint, 0.12)

		local font = GC.GetFont("val", 13.5)
		GC.DrawText(GC.editor.Ellipsize(tostring(value), font, avail), font, w, h * 0.5,
			valueTone, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end

	self.rows[#self.rows + 1] = row
	return row
end

function CARD:Finish()
	local tall = ss(11 + 15 + 8) + ss(11)

	for _, row in ipairs(self:GetChildren()) do
		tall = tall + row:GetTall()
	end

	self:SetTall(tall)
	return self
end

function CARD:Paint(w, h)
	local border, fill = A("red", 51), Over(PALETTE.red, 0.04, PANE)

	if (self.variant == "live") then
		border, fill = A("green", 71), Over(PALETTE.green, 0.07, PANE)
	elseif (self.variant == "warn") then
		border, fill = A("amber", 77), Over(PALETTE.amber, 0.09, PANE)
	end

	surface.SetDrawColor(fill)
	surface.DrawRect(0, 0, w, h)
	surface.SetDrawColor(border)
	surface.DrawOutlinedRect(0, 0, w, h, math.max(1, ss(1)))

	DrawTracked(self.title:utf8upper(), GC.GetFont("sub", 11), ss(13), ss(11 + 7.5),
		self:Tone(), 0.18)
end

vgui.Register("ixStoryCard", CARD, "EditablePanel")

local FOLD = {}

local HEAD_H = 34

function FOLD:Init()
	self.title = ""
	self.sub = ""
	self.state = nil
	self.badge = nil
	self.open = false

	self.head = self:Add("EditablePanel")
	self.head:Dock(TOP)
	self.head:SetTall(ss(HEAD_H))
	self.head:SetMouseInputEnabled(true)
	self.head:SetCursor("hand")
	self.head.Paint = function(_, w, h) self:PaintHead(w, h) end
	self.head.OnCursorEntered = function(pnl) GC.PlayHover(pnl) end
	self.head.OnMousePressed = function(pnl)
		GC.PlayPress(pnl)
		self:SetOpen(!self.open)
	end

	GC.TrackCursor(self.head)

	self.body = self:Add("EditablePanel")
	self.body:Dock(TOP)
	GC.DockPadding(self.body, 13, 10, 13, 12)
	self.body:SetVisible(false)

	self.body.PaintOver = function(pnl, w, h) end

	GC.DockMargin(self, 0, 0, 0, 6)
end

function FOLD:SetHeader(title, sub, state, badge)
	self.title = tostring(title or "")
	self.sub = tostring(sub or "")
	self.state = state
	self.badge = badge and tostring(badge) or nil
	return self
end

function FOLD:SetOpen(bOpen)
	self.open = bOpen == true
	self.body:SetVisible(true)

	if (self.OnToggled) then
		self:OnToggled(self.open)
	end

	self:InvalidateLayout()

	local parent = self:GetParent()

	if (IsValid(parent)) then
		parent:InvalidateLayout()
	end

	return self
end

function FOLD:Body()
	return self.body
end

function FOLD:PaintHead(w, h)
	local hf = Hover(self.head)

	if (self.open) then
		surface.SetDrawColor(Over(PALETTE.red, 0.14, PANE))
		surface.DrawRect(0, 0, w, h)
	elseif (hf > 0.01) then
		surface.SetDrawColor(A("red", 24 * hf))
		surface.DrawRect(0, 0, w, h)
	end

	surface.SetDrawColor(self.open and C.red or A("red", 51))
	surface.DrawOutlinedRect(0, 0, w, h, math.max(1, ss(1)))

	local cx, cy, r = ss(15), h * 0.5, ss(4)
	surface.SetDrawColor(self.open and C.redHot or C.txFaint)

	if (self.open) then
		draw.NoTexture()
		surface.DrawPoly({
			{x = cx - r, y = cy - r * 0.6},
			{x = cx + r, y = cy - r * 0.6},
			{x = cx, y = cy + r * 0.8}
		})
	else
		draw.NoTexture()
		surface.DrawPoly({
			{x = cx - r * 0.6, y = cy - r},
			{x = cx + r * 0.8, y = cy},
			{x = cx - r * 0.6, y = cy + r}
		})
	end

	local x = ss(28)
	local right = ss(12)

	if (self.state) then
		local tone = C.txFaint

		if (self.state == "on") then
			tone = C.green
		elseif (self.state == "warn") then
			tone = C.amber
		end

		right = right + DrawTracked(tostring(self.badge or ""):utf8upper(), GC.GetFont("sub", 10.5),
			w - ss(12), h * 0.5, tone, 0.12, TEXT_ALIGN_RIGHT) + ss(12)
	end

	local font = GC.GetFont("label", 14)
	local titleW = surface.GetTextSize(GC.editor.Ellipsize(self.title, font, w - x - right))

	GC.DrawText(GC.editor.Ellipsize(self.title, font, w - x - right), font, x, h * 0.5,
		(self.open or hf > 0.5) and C.tx or C.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	if (self.sub != "") then
		local subFont = GC.GetFont("cond", 12)
		GC.DrawText(GC.editor.Ellipsize(self.sub, subFont, math.max(0, w - x - titleW - right - ss(12))),
			subFont, x + titleW + ss(12), h * 0.5 + ss(1), C.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end
end

function FOLD:Paint(w, h)
	if (h <= ss(HEAD_H) + 1) then
		return
	end

	surface.SetDrawColor(Over(PALETTE.red, 0.03, PANE))
	surface.DrawRect(0, ss(HEAD_H), w, h - ss(HEAD_H))
	surface.SetDrawColor(A("red", 51))
	surface.DrawOutlinedRect(0, ss(HEAD_H) - 1, w, h - ss(HEAD_H) + 1, math.max(1, ss(1)))
end

function FOLD:Think()
	local target = self.open and 1 or 0

	if (GC.Anim(self, "open", target, 16) != self.lastOpenFrac) then
		self.lastOpenFrac = self.ixAnim.open
		self:InvalidateLayout()

		local parent = self:GetParent()

		if (IsValid(parent)) then
			parent:InvalidateLayout()
		end
	end
end

function FOLD:PerformLayout(w)
	local tall = ss(HEAD_H)
	local frac = (self.ixAnim and self.ixAnim.open) or (self.open and 1 or 0)

	if (frac > 0.001) then
		local inner = ss(10) + ss(12)

		for _, child in ipairs(self.body:GetChildren()) do
			if (child:IsVisible()) then
				local _, top, _, bottom = child:GetDockMargin()
				inner = inner + child:GetTall() + (top or 0) + (bottom or 0)
			end
		end

		self.body:SetTall(inner * frac)
		tall = tall + inner * frac
	else
		self.body:SetTall(0)
	end

	self:SetTall(tall)
end

vgui.Register("ixStoryFold", FOLD, "EditablePanel")

local CHK = {}

function CHK:Init()
	self:SetTall(ss(8 + 20 + 1 + 16 + 8))

	self.status = "ok"
	self.id = ""
	self.desc = ""
end

function CHK:SetCheck(status, id, desc)
	self.status = status or "ok"
	self.id = tostring(id or "")
	self.desc = tostring(desc or "")
	return self
end

local CHECK_PHRASE = {ok = "storyOpsCheckOk", warn = "storyOpsCheckWarn", fail = "storyOpsCheckFail"}

function CHK:Paint(w, h)
	local tone = C.green

	if (self.status == "warn") then
		tone = C.amber
	elseif (self.status == "fail") then
		tone = C.redHot
	end

	surface.SetDrawColor(A("red", 26))
	surface.DrawRect(0, h - 1, w, 1)

	DrawTracked(L(CHECK_PHRASE[self.status] or CHECK_PHRASE.ok):utf8upper(),
		GC.GetFont("sub", 11), 0, h * 0.5, tone, 0.13)

	local x = ss(74 + 12)
	local right = self.fixWide or 0
	local avail = w - x - right

	GC.DrawText(GC.editor.Ellipsize(self.id, GC.GetFont("val", 14), avail), GC.GetFont("val", 14),
		x, ss(8 + 10), (self.status == "ok") and C.txDim or C.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	if (self.desc != "") then
		GC.DrawText(GC.editor.Ellipsize(self.desc, GC.GetFont("cond", 12.5), avail),
			GC.GetFont("cond", 12.5), x, ss(8 + 20 + 1 + 8), C.txFaint,
			TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end
end

vgui.Register("ixStoryChk", CHK, "EditablePanel")

local TOASTS = {}

function TOASTS:Init()
	self.items = {}
end

function TOASTS:Push(tag, message)
	local item = {tag = tostring(tag or ""), text = tostring(message or ""), born = SysTime()}
	table.insert(self.items, 1, item)

	while (#self.items > 5) do
		table.remove(self.items)
	end
end

function TOASTS:Paint(w, h)
	local now = SysTime()
	local y = h

	for index = #self.items, 1, -1 do
		local item = self.items[index]
		local age = now - item.born

		if (age > 4.5) then
			table.remove(self.items, index)
		end
	end

	for _, item in ipairs(self.items) do
		local age = now - item.born
		local alpha = Clamp(math.min(age * 6, (4.5 - age) * 2), 0, 1)

		if (alpha > 0) then
			local font = GC.GetFont("val", 13)
			local tagFont = GC.GetFont("sub", 10.5)
			local tagW = TrackedWidth(item.tag:utf8upper(), tagFont, 0.14) + ss(10)

			surface.SetFont(font)
			local boxW = tagW + surface.GetTextSize(item.text) + ss(28)
			local boxH = ss(34)

			y = y - boxH - ss(7)

			local from, to = Over(PALETTE.red, 0.22, PALETTE.bg2), Tone(PALETTE.bg2)
			local band = math.max(1, math.floor(boxW / 40))

			for x = 0, boxW - 1, band do
				local t = x / boxW
				surface.SetDrawColor(Lerp(t, from.r, to.r), Lerp(t, from.g, to.g),
					Lerp(t, from.b, to.b), 245 * alpha)
				surface.DrawRect(w - boxW + x, y, band, boxH)
			end

			surface.SetDrawColor(A("red", 255 * alpha))
			surface.DrawOutlinedRect(w - boxW, y, boxW, boxH, math.max(1, ss(1)))

			DrawTracked(item.tag:utf8upper(), tagFont, w - boxW + ss(14), y + boxH * 0.5,
				A("redHot", 255 * alpha), 0.14)
			GC.DrawText(item.text, font, w - boxW + ss(14) + tagW, y + boxH * 0.5,
				A("tx", 255 * alpha), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
	end
end

vgui.Register("ixStoryToasts", TOASTS, "EditablePanel")
