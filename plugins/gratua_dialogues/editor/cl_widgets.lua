local GC = ix.gratua
local OPS = ix.dlgops

local ss = OPS.ss
local C, A = OPS.C, OPS.A
local Over, Tone = OPS.Over, OPS.Tone
local PALETTE, PANE = OPS.palette, OPS.PANE
local Hover, Press, Enter, Punch = OPS.Hover, OPS.Press, OPS.Enter, OPS.Punch
local DrawTracked, TrackedWidth = OPS.DrawTracked, OPS.TrackedWidth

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

BTN.SIZES = SIZES

function BTN:Init()
	self:SetLabel("")
	self:SetVariant("")
	self:SetHoldTime(0.75)
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)
	self.sizeClass = ""
	self:SetTall(ss(28))

	GC.TrackCursor(self)

	self.enabled = true
end

function BTN:SetSizeClass(class)
	self.sizeClass = SIZES[class] and class or ""
	self:SetTall(ss(SIZES[self.sizeClass][1]))

	return self
end

function BTN:Metrics() return unpack(SIZES[self.sizeClass or ""] or SIZES[""]) end

function BTN:SetEnabled2(bEnabled)
	self.enabled = bEnabled != false
	self:SetCursor(self.enabled and "hand" or "no")

	return self
end

function BTN:Tracking()
	return (self.sizeClass == "x") and 0.12 or ((self.sizeClass == "sm") and 0.08 or 0.1)
end

function BTN:HoldFraction()
	if (!self.armed) then return 0 end

	return OPS.Clamp((SysTime() - self.armed) / math.max(0.05, self:GetHoldTime()), 0, 1)
end

function BTN:SizeToLabel(padding)
	local _, fontPx, pad, keyPx = self:Metrics()
	local w = TrackedWidth(
		tostring(self:GetLabel()):utf8upper(),
		GC.GetFont("label", fontPx),
		self:Tracking()
	) + ss(padding or pad) * 2

	if (self:GetKeycap()) then
		w = w + ss(7) + OPS.KeyWidth(self:GetKeycap(), keyPx)
	end

	self:SetWide(math.Round(w))

	return self
end

function BTN:Paint(w, h)
	local danger = self:GetVariant() == "dgr"
	local primary = self:GetVariant() == "pri"
	local hf = self.enabled and Hover(self) or 0

	local border, text = A("red", 77), C.txDim

	if (!self.enabled) then
		border, text = A("red", 40), A("txFaint", 130)
	elseif (danger) then
		border, text = C.red, C.redHot
	elseif (primary) then
		border, text = C.red, C.tx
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
	local keyW = self:GetKeycap() and (OPS.KeyWidth(self:GetKeycap(), keyPx) + ss(7)) or 0

	local tw = TrackedWidth(label, font, em)
	local x = math.max(ss(4), (w - tw - keyW) * 0.5)

	DrawTracked(label, font, x, h * 0.5, (frac > 0.35) and C.tx or (hf > 0.5 and C.redHot or text), em)

	if (self:GetKeycap()) then
		OPS.DrawKey(self:GetKeycap(), x + tw + ss(7), h * 0.5 - ss(9.5), ss(19), hf > 0.5 and 115 or 66, keyPx)
	end
end

function BTN:OnCursorEntered()
	if (self.enabled) then
		GC.PlayHover(self)
	end
end

function BTN:OnCursorExited() self.armed = nil end

function BTN:OnMousePressed(code)
	if (!self.enabled or code != MOUSE_LEFT) then return end

	GC.PlayPress(self)
	Punch(self)

	if (self:GetVariant() == "dgr") then
		self.armed = SysTime()

		return
	end

	if (self.DoClick) then
		self:DoClick(self)
	end
end

function BTN:OnMouseReleased() self.armed = nil end

function BTN:Think()
	if (self.armed and self:HoldFraction() >= 1) then
		self.armed = nil
		if (self.DoClick) then
			self:DoClick(self)
		end
	end
end

vgui.Register("ixDlgBtn", BTN, "EditablePanel")

local ROW = {}

function ROW:Init()
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)
	self:SetTall(ss(48))

	GC.TrackCursor(self)

	self.name, self.sub = "", ""
	self.selected = false
end

function ROW:SetRow(name, sub)
	self.name = tostring(name or "")
	self.sub = tostring(sub or "")

	return self
end

function ROW:SetLead(text, tone)
	self.lead = text and tostring(text) or nil
	self.leadTone = tone

	return self
end

function ROW:SetRight(text, state)
	self.right = text and tostring(text) or nil
	self.state = state

	return self
end

function ROW:SetBadge(text, state)
	self.badge = text and tostring(text) or nil
	self.badgeState = state

	return self
end

function ROW:SetSelected(b)
	self.selected = b == true

	return self
end

function ROW:SetEnterDelay(d)
	self.enterDelay = d

	return self
end

function ROW:Paint(w, h)
	local hf = Hover(self)

	local ef = Enter(self, 0.26, self.enterDelay)
	local slide = ss(22) * (1 - ef)

	if (ef < 1) then
		surface.SetAlphaMultiplier(ef)
	end

	local sf = GC.Anim(self, "select", self.selected and 1 or 0, GC.HOVER_SPEED_FAST or GC.HOVER_SPEED)

	if (sf > 0.01) then
		local from, to = Over(PALETTE.red, 0.22, PANE), Over(PALETTE.red, 0.06, PANE)
		local band = math.max(1, math.floor(w / 40))

		for x = 0, w - 1, band do
			local t = x / w
			surface.SetDrawColor(Lerp(t, from.r, to.r), Lerp(t, from.g, to.g), Lerp(t, from.b, to.b), 255 * sf)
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

	local x = ss(10) - slide

	if (self.lead) then
		local lf = GC.GetFont("label", 12)
		DrawTracked(self.lead, lf, x, h * 0.5, self.leadTone or C.txFaint, 0.08)
		x = x + TrackedWidth(self.lead, lf, 0.08) + ss(8)
	end

	local rightW = 0

	if (self.right) then
		local live = self.state != nil
		local font = GC.GetFont("sub", live and 10.5 or 11)
		rightW = DrawTracked(
			self.right:utf8upper(),
			font,
			w - ss(12),
			h * 0.5 - (self.badge and ss(8) or 0),
			OPS.StateTone(self.state),
			live and 0.12 or 0.06,
			TEXT_ALIGN_RIGHT
		) + ss(10)
	end

	if (self.badge) then
		local font = GC.GetFont("sub", 10)
		local label = self.badge:utf8upper()
		local bw = TrackedWidth(label, font, 0.09) + ss(10)
		local bx, by = w - ss(12) - bw, h * 0.5 + ss(1)
		local tone = OPS.StateTone(self.badgeState or "warn")

		surface.SetDrawColor(Over(PALETTE[self.badgeState == "bad" and "red" or "amber"], 0.1, PANE))
		surface.DrawRect(bx, by, bw, ss(15))
		surface.SetDrawColor(ColorAlpha(tone, 120))
		surface.DrawOutlinedRect(bx, by, bw, ss(15), math.max(1, ss(1)))
		DrawTracked(label, font, bx + bw * 0.5, by + ss(7.5), tone, 0.09, TEXT_ALIGN_CENTER)

		rightW = math.max(rightW, bw + ss(10))
	end

	local avail = w - x - rightW - ss(12)
	local nameFont = GC.GetFont("label", 15)
	local subFont = GC.GetFont("cond", 11.5)

	GC.DrawText(
		OPS.Fit(self.name, nameFont, avail),
		nameFont,
		x,
		h * 0.36,
		(self.selected or hf > 0.5) and C.tx or C.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	if (self.sub != "") then
		GC.DrawText(
			OPS.Fit(self.sub, subFont, avail),
			subFont,
			x,
			h * 0.70,
			C.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	if (ef < 1) then
		surface.SetAlphaMultiplier(1)
	end
end

function ROW:OnCursorEntered() GC.PlayHover(self) end

function ROW:OnMousePressed(code)
	GC.PlayPress(self)
	Punch(self)

	if (code == MOUSE_RIGHT and self.DoRightClick) then return self:DoRightClick(self) end
	if (self.DoClick) then
		self:DoClick(self)
	end
end

vgui.Register("ixDlgRow", ROW, "EditablePanel")

local FIELD = {}

FIELD.labelRef = 118

function FIELD:Init()
	self:SetTall(ss(30))
	self:SetMouseInputEnabled(true)

	GC.TrackCursor(self)

	self.label, self.kind = "", "text"
end

function FIELD:SetSpec(spec)
	self.spec = spec or {}
	self.kind = self.spec.kind or "text"
	self.mono = self.spec.mono == true

	local labelKey, descKey = OPS.FieldKey(self.spec.key)

	self.label = labelKey and OPS.L(labelKey) or tostring(self.spec.label or "")
	self.desc = self.spec.desc or (descKey and OPS.Desc(descKey))

	OPS.Tooltip(self, self.label, self.desc, self.spec.warn)

	self:SetCursor(self.kind == "static" and "arrow" or "hand")

	if (self.kind == "text") then
		self:SetCursor("beam")
	end

	return self
end

function FIELD:Lang()
	return self.langOverride or OPS.EditLang()
end

function FIELD:Value()
	local spec = self.spec or {}
	if (!spec.get) then return nil end

	if (spec.lang) then
		return ix.dialogues:LocRaw(spec.get(), self:Lang())
	end

	return spec.get()
end

function FIELD:Commit(value)
	local spec = self.spec or {}

	self._labelFor = nil

	if (spec.lang and spec.set) then
		spec.set(ix.dialogues:SetLocValue(spec.get and spec.get() or nil, self:Lang(), value))
		if (self.OnCommitted) then
			self:OnCommitted(value)
		end

		return
	end

	if (spec.set) then
		spec.set(value)
	end

	if (self.OnCommitted) then
		self:OnCommitted(value)
	end
end

function FIELD:Live() return self.kind != "static" end

function FIELD:LabelWidth() return ss(self.spec and self.spec.labelRef or FIELD.labelRef) end

function FIELD:Display()
	local spec = self.spec or {}
	local value = self:Value()

	if (self.kind == "toggle") then return L(value and "dlguOn" or "dlguOff") end

	if (self.kind == "number") then
		if (value == nil) then return "—" end
		return string.format("%."..(spec.decimals or 0).."f", value)..(spec.suffix and (" "..spec.suffix) or "")
	end

	if (self.kind == "pick" or self.kind == "browse") then
		if (value == nil or value == "") then return spec.placeholder or L("dlguNone") end

		if (self._labelFor != value) then
			self._labelFor = value
			self._label = spec.display and tostring(spec.display(value)) or self:LookupLabel(value)
		end

		return self._label
	end

	if (self.kind == "swatch") then return tostring(value or spec.placeholder or "—") end

	if (value == nil or value == "") then return spec.placeholder or "—" end

	return tostring(value)
end

function FIELD:LookupLabel(value)
	if (!self._labelMap) then
		self._labelMap = {}

		for _, item in ipairs(self:Choices()) do
			if (istable(item)) then
				self._labelMap[item.value] = tostring(item.label or item.value)
			end
		end
	end

	return self._labelMap[value] or tostring(value)
end

function FIELD:Choices()
	local spec = self.spec or {}

	if (!self._choices) then
		self._choices = isfunction(spec.choices) and spec.choices() or (spec.choices or {})
	end

	return self._choices
end

function FIELD:LiveChoices()
	local spec = self.spec or {}

	self._choices = isfunction(spec.choices) and spec.choices() or (spec.choices or {})
	self._labelMap = nil
	self._labelFor = nil

	return self._choices
end

function FIELD:SwatchItems()
	return self:Choices()
end

function FIELD:Paint(w, h)
	local hf = self:Live() and Hover(self) or 0
	local labelW = self:LabelWidth()

	OPS.DrawDottedRule(0, h - 1, w)

	DrawTracked(self.label:utf8upper(), GC.GetFont("sub", 11), 0, h * 0.5, C.txFaint, 0.13)

	if (self.editing) then return end

	local spec = self.spec or {}
	local value = self:Value()
	local unset = (value == nil or value == "")
	local avail = w - labelW - (self:Live() and ss(20) or 0)

	if (self.kind == "swatch") then
		local items = self:SwatchItems()
		local sq = h * 0.5
		local gap = ss(5)
		local x = labelW

		for _, item in ipairs(items) do
			local sel = item.value == value
			surface.SetDrawColor(ColorAlpha(item.color or C.txFaint, sel and 255 or 110))
			surface.DrawRect(x, h * 0.5 - sq * 0.5, sq, sq)

			if (sel) then
				surface.SetDrawColor(C.tx)
				surface.DrawOutlinedRect(
					x - ss(2),
					h * 0.5 - sq * 0.5 - ss(2),
					sq + ss(4),
					sq + ss(4),
					math.max(1, ss(1))
				)
			end

			x = x + sq + gap
		end

		local labelFont = GC.GetFont("cond", 12)
		GC.DrawText(
			OPS.Fit(self:Display(), labelFont, w - x - ss(6)),
			labelFont,
			w - ss(4),
			h * 0.5,
			C.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)

		return
	end

	if (self.kind == "toggle") then
		local on = value and true or false
		local pw, ph = ss(54), ss(17)
		local px, py = labelW, h * 0.5 - ph * 0.5

		surface.SetDrawColor(on and Over(PALETTE.green, 0.16, PANE) or Over(PALETTE.red, 0.06, PANE))
		surface.DrawRect(px, py, pw, ph)

		surface.SetDrawColor(on and ColorAlpha(C.green, 150) or A("red", 70))
		surface.DrawOutlinedRect(px, py, pw, ph, math.max(1, ss(1)))

		DrawTracked(
			self:Display(),
			GC.GetFont("sub", 10),
			px + pw * 0.5,
			py + ph * 0.5,
			on and C.green or C.txFaint,
			0.1,
			TEXT_ALIGN_CENTER
		)

		if (spec.hint) then
			local hintFont = GC.GetFont("cond", 11)
			GC.DrawText(
				OPS.Fit(spec.hint, hintFont, w - px - pw - ss(14)),
				hintFont,
				px + pw + ss(8),
				h * 0.5,
				C.txFaint,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
		end

		return
	end

	if ((self.spec or {}).lang) then
		local raw = self.spec.get and self.spec.get() or nil
		local badge = string.upper(self:Lang() == "english" and "en" or "ru")
		local bothSet = ix.dialogues:LocValue(raw, "russian") != ""
			and ix.dialogues:LocValue(raw, "english") != ""

		DrawTracked(
			badge,
			GC.GetFont("sub", 9),
			labelW - ss(8),
			h * 0.5,
			bothSet and C.green or A("amber", 200),
			0.08,
			TEXT_ALIGN_RIGHT
		)
	end

	local font = GC.GetFont(self.mono and "cond" or "val", self.mono and 13.5 or 14.5)
	local tone = C.tx

	if (unset) then
		tone = C.txFaint
	elseif (hf > 0.5) then
		tone = C.redHot
	elseif (self.mono) then
		tone = C.txDim
	elseif (spec.state) then
		tone = OPS.StateTone(spec.state)
	end

	GC.DrawText(
		OPS.Fit(self:Display(), font, avail),
		font,
		labelW,
		h * 0.5,
		tone,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	if (self:Live() and hf > 0.01) then
		local mark = "✎"
		if (self.kind == "pick") then
			mark = "▾"
		elseif (self.kind == "browse") then
			mark = "⋯"
		elseif (self.kind == "number") then
			mark = "↔"
		end

		GC.DrawText(
			mark,
			GC.GetFont("cond", 11),
			w - ss(4),
			h * 0.5,
			A("red", 204 * hf),
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)

		surface.SetDrawColor(A("red", 115 * hf))
		surface.DrawRect(labelW, h - 1, w - labelW, 1)
	end
end

function FIELD:OnCursorEntered()
	if (self:Live()) then
		GC.PlayHover(self)
	end
end

function FIELD:OnMousePressed(code)
	if (!self:Live()) then return end

	local spec = self.spec or {}
	GC.PlayPress(self)
	Punch(self)

	if (code == MOUSE_RIGHT and spec.clearable) then
		self:Commit(nil)

		return
	end

	if (self.kind == "toggle") then
		self:Commit(!self:Value())

		return
	end

	if (self.kind == "swatch") then
		local mx = self:CursorPos()
		local labelW, sq, gap = self:LabelWidth(), self:GetTall() * 0.5, ss(5)

		for i, item in ipairs(self:SwatchItems()) do
			local x = labelW + (i - 1) * (sq + gap)
			if (mx >= x and mx <= x + sq) then
				self:Commit(item.value)

				return
			end
		end

		return
	end

	if (self.kind == "pick" or self.kind == "browse") then
		local x, y = self:LocalToScreen(0, self:GetTall())
		ix.dlgops.Browse({
			title = spec.browseTitle or self.label,
			items = self:LiveChoices(),
			current = self:Value(),
			clearable = spec.clearable != false,
			free = spec.free,
			x = x,
			y = y,
			modal = self.kind == "browse",
			onPick = function(value) self:Commit(value) end
		})

		return
	end

	if (self.kind == "number") then
		self.dragging, self.moved = true, false
		self.dragX = gui.MouseX()
		self.dragStart = tonumber(self:Value()) or 0
		self:MouseCapture(true)

		return
	end

	self:BeginEdit()
end

function FIELD:OnMouseReleased()
	local wasDrag = self.dragging
	self.dragging = false
	self:MouseCapture(false)
	self:SetCursor("hand")

	if (wasDrag and !self.moved) then
		self:BeginEdit()
	end
end

function FIELD:Think()
	if (!self.dragging) then return end

	if (!input.IsMouseDown(MOUSE_LEFT)) then
		self:OnMouseReleased()

		return
	end

	local spec = self.spec or {}
	local dx = gui.MouseX() - self.dragX
	if (math.abs(dx) > 2) then
		self.moved = true
		self:SetCursor("sizewe")
	end

	local step = spec.step or ((spec.decimals or 0) > 0 and 0.05 or 1)
	local mul = input.IsKeyDown(KEY_LSHIFT) and 0.1 or (input.IsKeyDown(KEY_LCONTROL) and 10 or 1)

	self:CommitNumber(self.dragStart + dx * step * mul)
end

function FIELD:CommitNumber(raw)
	local spec = self.spec or {}
	local value = tonumber(raw)

	if (value == nil) then
		if (spec.allowEmpty != false) then
			self:Commit(nil)
		end

		return
	end

	if (spec.min and !spec.unbounded) then
		value = math.max(spec.min, value)
	end

	if (spec.max and !spec.unbounded) then
		value = math.min(spec.max, value)
	end

	self:Commit(math.Round(value, spec.decimals or 0))
end

function FIELD:BeginEdit()
	if (self.editing) then return end

	local spec = self.spec or {}
	self.editing = true

	local entry = OPS.FlatEntry(self, "val", 14.5, 6, function(_, w, h)
		surface.SetDrawColor(Over(PALETTE.red, 0.12, PANE))
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(C.red)
		surface.DrawOutlinedRect(0, 0, w, h, math.max(1, ss(1)))
	end)

	local labelW = self:LabelWidth()
	entry:SetPos(labelW, ss(3))
	entry:SetSize(self:GetWide() - labelW, self:GetTall() - ss(7))

	local value = self:Value()
	entry:SetText(self.kind == "number" and (value != nil and tostring(value) or "") or tostring(value or ""))
	entry:SetEnterAllowed(true)
	entry:RequestFocus()

	if (spec.markup) then
		ix.dialogues.AttachMarkupMenu(entry, function(text) self:Commit(text) end)
	end

	local function Finish(bCommit)
		if (!IsValid(entry)) then return end

		local text = entry:GetValue()
		self.editing = nil
		entry:Remove()

		if (!bCommit) then return end

		if (self.kind == "number") then
			self:CommitNumber((tostring(text):gsub(",", ".")))
		else
			text = string.Trim(text)
			self:Commit(text != "" and text or nil)
		end
	end

	entry.OnEnter = function() Finish(true) end
	entry.OnLoseFocus = function() Finish(true) end
	entry.OnKeyCodeTyped = function(_, key)
		if (key == KEY_ESCAPE) then
			Finish(false)

			return true
		end
	end
end

vgui.Register("ixDlgField", FIELD, "EditablePanel")

local BODY = {}

function BODY:Init()
	self:SetTall(ss(96))
	self.label = ""

	self.entry = OPS.FlatEntry(self, "val", 14.5, 8, function(_, w, h)
		local focus = IsValid(self.entry) and self.entry:HasFocus()
		surface.SetDrawColor(Over(PALETTE.red, focus and 0.1 or 0.045, PANE))
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(focus and C.red or A("red", 60))
		surface.DrawOutlinedRect(0, 0, w, h, math.max(1, ss(1)))
	end)
	self.entry:SetMultiline(true)
end

function BODY:Lang()
	return self.langOverride or OPS.EditLang()
end

function BODY:SetSpec(spec)
	self.spec = spec or {}

	local labelKey, descKey = OPS.FieldKey(self.spec.key)

	self.label = labelKey and OPS.L(labelKey) or tostring(self.spec.label or "")
	self.desc = self.spec.desc or (descKey and OPS.Desc(descKey))
	self.minRows = self.spec.rows or 3

	OPS.Tooltip(self, self.label, self.desc)

	local function Raw()
		local value = self.spec.get and self.spec.get() or nil
		if (self.spec.lang) then return ix.dialogues:LocRaw(value, self:Lang()) end

		return tostring(value or "")
	end

	self.entry:SetText(Raw())

	local function Commit()
		if (self.spec.set) then
			if (self.spec.lang) then
				self.spec.set(ix.dialogues:SetLocValue(
					self.spec.get and self.spec.get() or nil,
					self:Lang(),
					self.entry:GetValue()
				))
			else
				self.spec.set(self.entry:GetValue())
			end
		end

		if (self.OnCommitted) then
			self:OnCommitted()
		end

		self:InvalidateLayout()
	end

	self.entry.OnChange = Commit

	if (self.spec.markup != false) then
		ix.dialogues.AttachMarkupMenu(self.entry, function(text)
			if (self.spec.set) then
				if (self.spec.lang) then
					self.spec.set(ix.dialogues:SetLocValue(
						self.spec.get and self.spec.get() or nil,
						self:Lang(),
						text
					))
				else
					self.spec.set(text)
				end
			end

			if (self.OnCommitted) then
				self:OnCommitted()
			end
		end)
	end

	self:InvalidateLayout()

	return self
end

function BODY:GetValue() return self.entry:GetValue() end

function BODY:CapH() return ss(15) end

function BODY:PerformLayout(w, h)
	local capH = self:CapH()
	local font = GC.GetFont("val", 14.5)

	surface.SetFont(font)
	local _, lineH = surface.GetTextSize("Wg")

	local rows = math.Clamp(OPS.WrapCount(self.entry:GetValue() or "", font, w - ss(20)), self.minRows or 3, 24)
	local want = capH + rows * lineH + ss(14)

	if (math.abs(self:GetTall() - want) > 1) then
		self:SetTall(want)

		local parent = self:GetParent()
		if (IsValid(parent)) then
			parent:InvalidateLayout()
		end
	end

	self.entry:SetPos(0, capH)
	self.entry:SetSize(w, self:GetTall() - capH)
end

function BODY:Paint(w, h)
	local hint = self.spec and self.spec.hint or L("dlguMarkupHint")
	local caption = self.label:utf8upper()

	if ((self.spec or {}).lang) then
		caption = caption.."  "..string.upper(self:Lang() == "english" and "en" or "ru")
	end

	local used = DrawTracked(caption, GC.GetFont("sub", 11), 0, self:CapH() * 0.5, C.txFaint, 0.13)
	local hintFont = GC.GetFont("cond", 11)

	GC.DrawText(
		OPS.Fit(hint, hintFont, w - used - ss(10)),
		hintFont,
		w,
		self:CapH() * 0.5,
		A("txFaint", 150),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixDlgBody", BODY, "EditablePanel")

local PLATE = {}

PLATE.aspect = 540 / 779

function PLATE:Init()
	self:SetTall(ss(150))
end

function PLATE:SetSource(fn)
	self.source = fn

	return self
end

function PLATE:Frame() return (self.source and self.source()) or {} end

function PLATE:PerformLayout(w)
	local want = math.floor(math.max(ss(90), w * 0.56 / self.aspect))

	if (math.abs(self:GetTall() - want) > 1) then
		self:SetTall(want)

		local parent = self:GetParent()
		if (IsValid(parent)) then
			parent:InvalidateLayout()
		end
	end
end

function PLATE:Paint(w, h)
	local frame = self:Frame()
	local plateH = h - ss(16)
	local plateW = math.floor(plateH * self.aspect)
	local px = math.floor((w - plateW) * 0.5)

	surface.SetDrawColor(Over(PALETTE.ink, 1))
	surface.DrawRect(0, 0, w, h)

	local path = frame.path
	local mat = (isstring(path) and path != "" and path != "false") and ix.util.GetMaterial(path) or nil

	if (mat) then
		local u0, v0, u1, v1 = ix.dialogues.PortraitUV(mat:Width(), mat:Height(), plateW, plateH, frame)

		surface.SetMaterial(mat)
		surface.SetDrawColor(255, 255, 255, 255)
		surface.DrawTexturedRectUV(px, ss(14), plateW, plateH, u0, v0, u1, v1)
	else
		GC.DrawText(
			L("dlguNoPortrait"),
			GC.GetFont("label", 12),
			w * 0.5,
			h * 0.5,
			C.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	surface.SetDrawColor(A("violet", 170))
	surface.DrawOutlinedRect(px, ss(14), plateW, plateH, math.max(1, ss(1)))

	local label = mat and (math.Round((frame.zoom or 1) * 100).."%  ·  "
		..L(frame.fit == "stretch" and "dlgvFitStretch" or "dlgvFitCover"))
		or "540 × 779"
	DrawTracked(label, GC.GetFont("sub", 10), 0, ss(6), C.txFaint, 0.13)
end

vgui.Register("ixDlgPortraitPreview", PLATE, "EditablePanel")

local GRID = {}

function GRID:Init()
	self:SetMouseInputEnabled(true)
	self.title = ""
	self.rows = {}
	self.collapsed = false

	GC.TrackCursor(self)

	self.head = self:Add("EditablePanel")
	self.head:Dock(TOP)
	self.head:SetTall(ss(24))
	self.head:SetMouseInputEnabled(true)
	self.head:SetCursor("hand")
	self.head.Paint = function(_, w, h) self:PaintHead(w, h) end
	self.head.OnMousePressed = function() self:Toggle() end

	self.body = self:Add("EditablePanel")
	self.body:Dock(TOP)
	self.body.Paint = function() end
end

function GRID:SetTitle(title, aur)
	self.title, self.aur = tostring(title or ""), aur

	return self
end

function GRID:SetDesc(text)
	OPS.Tooltip(self.head, self.title, text)

	return self
end

function GRID:SetIssueSource(fn)
	self.issueFn = fn
	self._issueAt = nil

	return self
end

function GRID:Issue()
	if (!self.issueFn) then return nil end

	if (!self._issueAt or CurTime() - self._issueAt > 0.4) then
		self._issue = self.issueFn()
		self._issueAt = CurTime()
	end

	return self._issue
end

function GRID:SetCollapsed(b)
	self.collapsed = b == true
	self.body:SetVisible(!self.collapsed)
	self:InvalidateLayout()

	return self
end

function GRID:Toggle()
	self:SetCollapsed(!self.collapsed)
	GC.PlayHover(self)

	if (self.OnToggled) then
		self:OnToggled(self.collapsed)
	end
end

function GRID:PaintHead(w, h)
	local hf = Hover(self.head)
	local issue = self:Issue()
	local tone = issue and OPS.StateTone(issue == "bad" and "bad" or "warn") or C.txFaint

	local chev = self.collapsed and "▸" or "▾"
	GC.DrawText(
		chev,
		GC.GetFont("cond", 11),
		0,
		h * 0.5,
		hf > 0.5 and C.red or A("red", 150),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	local x = ss(13)
	local used = DrawTracked(
		self.title:utf8upper(),
		GC.GetFont("label", 11.5),
		x,
		h * 0.5,
		issue and tone or (hf > 0.5 and C.tx or C.txDim),
		0.14
	)

	x = x + used + ss(8)

	if (self.count and self.count > 0) then
		local cf = GC.GetFont("val", 11)
		GC.DrawText(
			tostring(self.count),
			cf,
			w - ss(2),
			h * 0.5,
			A("red", 170),
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
		x = x + ss(4)
	end

	local rx = x
	local rw = w - rx - (self.count and ss(20) or ss(2))
	if (rw > 0) then
		surface.SetDrawColor(issue and ColorAlpha(tone, 90) or A("red", 26))
		surface.DrawRect(rx, math.Round(h * 0.5), rw, 1)
	end
end

function GRID:Field(spec)
	local row = self.body:Add("ixDlgField")
	row:Dock(TOP)
	row:SetSpec(spec)
	row.OnCommitted = function()
		if (self.OnInteracted) then
			self:OnInteracted(self.stateKey)
		end

		if (self.OnChanged) then
			self:OnChanged(spec)
		end
	end

	self.rows[#self.rows + 1] = row

	return row
end

function GRID:Body(spec)
	local row = self.body:Add("ixDlgBody")
	row:Dock(TOP)
	GC.DockMargin(row, 0, 4, 0, 4)
	row:SetSpec(spec)
	row.OnCommitted = function()
		if (self.OnInteracted) then
			self:OnInteracted(self.stateKey)
		end

		if (self.OnChanged) then
			self:OnChanged(spec)
		end
	end

	self.rows[#self.rows + 1] = row

	return row
end

function GRID:Note(text)
	local row = self.body:Add("EditablePanel")
	row:Dock(TOP)
	GC.DockMargin(row, 0, 2, 0, 4)

	local font = GC.GetFont("cond", 11.5)

	row.PerformLayout = function(pnl, w)
		surface.SetFont(font)
		local _, lineH = surface.GetTextSize("Wg")
		local lines = OPS.WrapLines(tostring(text or ""), font, w)
		local want = #lines * lineH + ss(2)

		if (math.abs(pnl:GetTall() - want) > 1) then
			pnl:SetTall(want)
			if (IsValid(self.body)) then
				self.body:InvalidateLayout()
			end
		end
	end

	row.Paint = function(pnl, w, h)
		surface.SetFont(font)
		local _, lineH = surface.GetTextSize("Wg")

		for i, line in ipairs(OPS.WrapLines(tostring(text or ""), font, w)) do
			GC.DrawText(
				line,
				font,
				0,
				(i - 0.5) * lineH,
				A("txFaint", 190),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
		end
	end

	return row
end

function GRID:Action(label, variant, onClick, anchor)
	local btn = self.body:Add("ixDlgBtn")
	btn:Dock(TOP)
	GC.DockMargin(btn, 0, 4, 0, 2)
	btn:SetSizeClass("sm")
	btn:SetLabel(label)
	btn:SetVariant(variant or "")
	btn.DoClick = function(...)
		if (self.OnInteracted) then
			self:OnInteracted(anchor or self.stateKey)
		end

		if (onClick) then
			onClick(...)
		end
	end

	return btn
end

function GRID:Custom(class)
	local panel = self.body:Add(class)
	if (!IsValid(panel)) then return end

	panel:Dock(TOP)
	GC.DockMargin(panel, 0, 4, 0, 4)

	return panel
end

function GRID:SetCount(n)
	self.count = n

	return self
end

function GRID:PerformLayout(w, h)
	local tall = self.head:GetTall()

	if (!self.collapsed) then
		local used = 0

		for _, child in ipairs(self.body:GetChildren()) do
			if (child:IsVisible()) then
				local _, mt, _, mb = child:GetDockMargin()
				used = used + child:GetTall() + (mt or 0) + (mb or 0)
			end
		end

		self.body:SetTall(used)
		tall = tall + used
	else
		self.body:SetTall(0)
	end

	tall = tall + ss(10)

	if (math.abs(self:GetTall() - tall) > 1) then
		self:SetTall(tall)

		local parent = self:GetParent()
		if (IsValid(parent)) then
			parent:InvalidateLayout()
		end
	end
end

vgui.Register("ixDlgGrid", GRID, "EditablePanel")
