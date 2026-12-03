local GC = ix.gratua
local function ED() return ix.gratua.editor end

local SW = {}

function SW:Init()
	self.items = {}
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)
end

function SW:SetItems(items, current, onPick)
	self.items = items or {}
	self.value = current
	self.onPick = onPick

	return self
end

function SW:SquareSize()
	local count = #self.items
	if (count == 0) then return 0, 0, 0 end

	local w, h = self:GetSize()
	local gap = math.max(0, math.min(GC.Scale(6), w / (count * 2 + 1)))
	local outline = math.min(GC.Scale(2), gap * 0.5, h * 0.5)
	local square = math.max(0, math.min(h * 0.62, h - outline * 2, (w - gap * (count + 1)) / count))

	return square, gap, outline
end

function SW:OnMousePressed()
	local mx, my = self:CursorPos()
	local sq, gap = self:SquareSize()
	local cy = (self:GetTall() - sq) * 0.5
	if (sq <= 0 or my < cy or my > cy + sq) then return end

	for i = 1, #self.items do
		local x = gap + (i - 1) * (sq + gap)
		if (mx >= x and mx <= x + sq) then
			self.value = self.items[i].value
			if (self.onPick) then
				self.onPick(self.value)
			end

			return
		end
	end
end

function SW:Paint(w, h)
	if (#self.items == 0) then return end

	local sq, gap, outline = self:SquareSize()
	if (sq <= 0) then return end

	local cy = h * 0.5 - sq * 0.5

	for i, item in ipairs(self.items) do
		local x = gap + (i - 1) * (sq + gap)
		local sel = self.value == item.value

		surface.SetDrawColor(GC.WithAlpha(item.color, sel and 255 or 120))
		surface.DrawRect(x, cy, sq, sq)

		if (sel) then
			surface.SetDrawColor(GC.WithAlpha(GC.colors.tx, 235))
			surface.DrawOutlinedRect(x - outline, cy - outline, sq + outline * 2, sq + outline * 2, outline)
		end
	end

	local label
	for _, item in ipairs(self.items) do
		if (item.value == self.value) then
			label = item.label or tostring(item.value)
		end
	end

	local squaresEnd = gap + #self.items * (sq + gap)
	local labelFont = GC.GetFont("cond", 18)
	GC.DrawText(
		ED().Ellipsize(label or "—", labelFont, w - squaresEnd - GC.Scale(10)),
		labelFont,
		w - GC.Scale(8),
		h * 0.5,
		GC.colors.txDim,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixGratuaSwatch", SW, "EditablePanel")
vgui.Register("ixDlgSwatch", SW, "EditablePanel")

local PANEL = {}

PANEL.maxContentRef = 720
PANEL.labelFrac = 0.42

PANEL.METRICS = {
	normal = {
		entryStyle = "cond",
		entryPx = 24,
		labelPx = 17,
		fieldLabelPx = 17,
		rowTall = 34,
		toggleTall = 40,
		buttonTall = 40,
		sectionTall = 40,
		noteTall = 22,
		sectionPx = 19,
		aurPx = 11,
		countPx = 15,
		notePx = 15,
		togglePx = 18,
		toggleWide = 70,
		marginX = 12,
		marginTop = 1,
		marginBot = 3,
		indent = 22,
		codeHead = 24,
		spacer = 40
	},
	compact = {
		entryStyle = "val",
		entryPx = 16,
		labelPx = 14,
		fieldLabelPx = 14,
		rowTall = 28,
		toggleTall = 28,
		buttonTall = 30,
		sectionTall = 30,
		noteTall = 18,
		sectionPx = 16,
		aurPx = 10,
		countPx = 13,
		notePx = 13,
		togglePx = 14,
		toggleWide = 58,
		marginX = 10,
		marginTop = 0,
		marginBot = 2,
		indent = 14,
		codeHead = 20,
		spacer = 24
	}
}

function PANEL:Metrics()
	return self.bCompact and PANEL.METRICS.compact or PANEL.METRICS.normal
end

function PANEL:SetCompact(bCompact)
	self.bCompact = bCompact != false
	self.labelFrac = self.labelFrac or PANEL.labelFrac

	return self
end

function PANEL:RowMargin(panel, indentRef)
	local m = self:Metrics()

	GC.DockMargin(panel, indentRef or m.marginX, m.marginTop, m.marginX, m.marginBot)

	return panel
end

local function InlineRow(form, label, tall)
	local gc = GC
	local m = form:Metrics()
	local frac = form.labelFrac or PANEL.labelFrac
	local row = form.scroll:Add("EditablePanel")
	row:Dock(TOP)
	form:RowMargin(row)
	row:SetTall(gc.Scale(tall or m.rowTall))

	row.ixLabel = label

	row.Paint = function(pnl, w, h)
		local f = gc.GetFont("cond", m.labelPx)
		local lw = math.floor(w * frac) - gc.Scale(8)
		gc.DrawText(
			ED().Ellipsize(label, f, lw),
			f,
			0,
			h * 0.5,
			gc.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	function row:Attach(control)
		self.control = control
		control:SetParent(self)

		return control
	end

	row.PerformLayout = function(pnl, w, h)
		if (!IsValid(pnl.control)) then return end

		local lw = math.floor(w * frac)
		pnl.control:SetPos(lw, 0)
		pnl.control:SetSize(w - lw, h)
	end

	return row
end

local function Tint(panel, accent, key)
	if (!IsValid(panel) or !isfunction(panel.SetAccent)) then return end

	if (isfunction(panel.GetAccent)) then
		panel:SetAccent(accent.main)
	else
		panel:SetAccent(key)
	end
end

function PANEL:SetAccent(key)
	self.accentKey = key

	return self
end

function PANEL:Accent()
	return GC.Accent(self.accentKey or "red")
end

function PANEL:Init()
	self.scroll = self:Add("ixGratuaScroll")
	self.scroll:Dock(FILL)
	self._collapsed = {}
	self._defaulted = {}
	self._sectionIndex = 0
end

function PANEL:Clear()
	self.scroll:Clear()
	self._sectionIndex = 0
end

function PANEL:SetMaxContentWidth(refPx)
	self.maxContentRef = refPx
	self:InvalidateLayout()

	return self
end

function PANEL:PerformLayout(w)
	local pad = math.max(0, math.floor((w - GC.Scale(self.maxContentRef)) * 0.5))
	if (self._contentPad != pad) then
		self._contentPad = pad
		self.scroll:DockMargin(pad, 0, pad, 0)
	end
end

function PANEL:PaintGroupWells(canvas)
	local gc = GC

	for _, child in ipairs(canvas:GetChildren()) do
		if (child.ixIsSection and !self._collapsed[child.ixSectionTitle]) then
			local last = child.ixLastChild
			if (IsValid(last) and last:IsVisible()) then
				local x, top = child:GetX(), child:GetY() + child:GetTall()
				local tall = (last:GetY() + last:GetTall()) - top + gc.Scale(4)
				if (tall > 0) then
					local w = child:GetWide()

					surface.SetDrawColor(gc.WithAlpha(gc.colors.bg2, 200))
					surface.DrawRect(x, top, w, tall)

					local wellAccent = self:Accent().main
					surface.SetDrawColor(gc.WithAlpha(wellAccent, 60))
					surface.DrawRect(x, top, gc.Scale(4), tall)

					surface.SetDrawColor(gc.WithAlpha(wellAccent, 40))
					surface.DrawRect(x, top + tall, w, math.max(1, gc.Scale(1)))
				end
			end
		end
	end
end

function PANEL:ApplySectionCollapse()
	local canvas = self.scroll.GetCanvas and self.scroll:GetCanvas() or self.scroll
	if (!IsValid(canvas)) then return end

	if (!canvas.ixWellsHooked) then
		canvas.ixWellsHooked = true
		canvas.Paint = function(pnl) self:PaintGroupWells(pnl) end
	end

	local head, collapsed, count = nil, false, 0

	local function Close()
		if (head) then
			head.ixSectionCount = count
		end
	end

	for _, child in ipairs(canvas:GetChildren()) do
		if (child.ixIsSection) then
			Close()
			head, count = child, 0
			head.ixLastChild = nil
			collapsed = self._collapsed[child.ixSectionTitle] and true or false
		else
			count = count + 1
			child:SetVisible(!collapsed)

			if (head) then
				head.ixLastChild = child
				self:RowMargin(child, head.ixIndentRef or self:Metrics().indent)
			end
		end
	end

	Close()

	self.scroll:InvalidateLayout()

	if (canvas != self.scroll) then
		canvas:InvalidateLayout()
	end
end

function PANEL:SectionHeads()
	local canvas = self.scroll.GetCanvas and self.scroll:GetCanvas() or self.scroll
	local heads = {}

	if (IsValid(canvas)) then
		for _, child in ipairs(canvas:GetChildren()) do
			if (child.ixIsSection and child.ixSectionTitle) then
				heads[#heads + 1] = child
			end
		end
	end

	return heads
end

function PANEL:ToggleAllSections()
	local heads = self:SectionHeads()
	local anyOpen = false

	for _, head in ipairs(heads) do
		if (!self._collapsed[head.ixSectionTitle]) then
			anyOpen = true

			break
		end
	end

	for _, head in ipairs(heads) do
		self._collapsed[head.ixSectionTitle] = anyOpen
	end

	self:ApplySectionCollapse()
end

function PANEL:GetCanvas() return self.scroll.GetCanvas and self.scroll:GetCanvas() or self.scroll end

function PANEL:MarkChanged()
	if (self.OnChanged) then
		self:OnChanged()
	end
end

function PANEL:AddSection(title, aur, bOpenByDefault, key, badgeOverride)
	local gc = GC
	local m = self:Metrics()
	local head = self.scroll:Add("EditablePanel")
	AccessorFunc(head, "authoredAurebesh", "AuthoredAurebesh", FORCE_BOOL)
	head:Dock(TOP)
	gc.DockMargin(head, m.marginX - 2, self.bCompact and 6 or 10, m.marginX - 2, 2)
	head:SetMouseInputEnabled(true)
	head:SetCursor("hand")
	head.ixIsSection = true
	head.ixSectionTitle = key or title
	head.ixBadgeOverride = badgeOverride

	local stateKey = head.ixSectionTitle

	self._sectionIndex = self._sectionIndex + 1

	if (!self._defaulted[stateKey]) then
		self._defaulted[stateKey] = true
		self._collapsed[stateKey] = !(bOpenByDefault or self._sectionIndex == 1)
	end

	local font = gc.GetFont("label", m.sectionPx)
	local aurFont = gc.GetFont("aur", m.aurPx)
	local countFont = gc.GetFont("val", m.countPx)

	head:SetTall(gc.Scale(m.sectionTall))

	head.Severity = function(pnl)
		if (!pnl.ixSeverityFn) then return nil end

		if (!pnl._sevAt or CurTime() - pnl._sevAt > 0.4) then
			pnl._sev = pnl.ixSeverityFn()
			pnl._sevAt = CurTime()
		end

		return pnl._sev
	end

	head.Paint = function(pnl, w, h)
		local collapsed = self._collapsed[stateKey]
		local hovered = pnl:IsHovered()
		local severity = pnl:Severity()
		local tone = self:Accent()
		local accent = collapsed and gc.WithAlpha(tone.main, 170) or tone.main
		if (severity) then
			accent = severity == "error" and gc.colors.red or gc.colors.amber
		end

		local barW = gc.Scale(4)
		local chevX = gc.Scale(18)
		local textX = chevX + gc.Scale(14)

		surface.SetDrawColor(gc.WithAlpha(tone.main, hovered and 46 or (collapsed and 16 or 30)))
		surface.DrawRect(0, 0, w, h)

		surface.SetDrawColor(accent)
		surface.DrawRect(0, 0, barW, h)

		local s = gc.Scale(4)
		local py = h * 0.5

		if (collapsed) then
			gc.DrawPoly({
				{x = chevX - s, y = py - s * 1.4, u = 0, v = 0},
				{x = chevX + s * 0.8, y = py, u = 0, v = 0},
				{x = chevX - s, y = py + s * 1.4, u = 0, v = 0}
			}, accent)
		else
			gc.DrawPoly({
				{x = chevX - s * 1.4, y = py - s, u = 0, v = 0},
				{x = chevX + s * 1.4, y = py - s, u = 0, v = 0},
				{x = chevX, y = py + s * 0.9, u = 0, v = 0}
			}, accent)
		end

		local badge = ""
		local count = head.ixBadgeOverride or head.ixSectionCount or 0

		if (collapsed and count > 0) then
			badge = tostring(count)
		end

		local badgeW = badge != "" and (ED().TextWidth(countFont, badge) + gc.Scale(14)) or gc.Scale(6)

		local avail = w - textX - badgeW
		gc.DrawText(
			ED().Ellipsize(title, font, avail),
			font,
			textX,
			py,
			collapsed and gc.colors.txDim or gc.colors.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		if (aur and aur != "") then
			local caption = gc.AurText(aur, pnl:GetAuthoredAurebesh())
			local ax = textX + ED().TextWidth(font, title) + gc.Scale(10)
			if (ax < w - badgeW) then
				gc.DrawText(
					ED().Ellipsize(caption, aurFont, w - badgeW - ax),
					aurFont,
					ax,
					py + gc.Scale(1),
					gc.colors.txFaint,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_CENTER,
					true
				)
			end
		end

		if (badge != "") then
			gc.DrawText(
				badge,
				countFont,
				w - gc.Scale(8),
				py,
				gc.WithAlpha(tone.main, 190),
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
		end

		if (severity) then
			local size = gc.Scale(7)
			surface.SetDrawColor(severity == "error" and gc.colors.red or gc.colors.amber)
			surface.DrawRect(w - badgeW - size - gc.Scale(4), py - size * 0.5, size, size)
		end
	end

	head.OnMousePressed = function()
		self._collapsed[stateKey] = !self._collapsed[stateKey]
		self:ApplySectionCollapse()
		surface.PlaySound("ui/buttonrollover.wav")
	end

	if (!self._collapsePending) then
		self._collapsePending = true
		timer.Simple(0, function()
			if (IsValid(self)) then
				self._collapsePending = nil
				self:ApplySectionCollapse()
			end
		end)
	end

	function head:SetIssueSource(fn)
		self.ixSeverityFn = fn
		self._sevAt = nil

		return self
	end

	return head
end

function PANEL:AddField(label, value, opts)
	opts = opts or {}
	local gc = GC
	local m = self:Metrics()

	local field = self.scroll:Add("ixGratuaField")
	field:Dock(TOP)
	self:RowMargin(field)
	field:SetLabelGap(2)
	field.label:SetTextSize(m.fieldLabelPx)
	field.label:SetTextColor(gc.colors.txDim)
	field:SetLabel(label)
	field.ixLabel = label

	local entry = field:GetEntry()

	if (opts.readOnly) then
		entry:SetEditable(false)
	end

	if (opts.placeholder) then
		field:SetPlaceholder(opts.placeholder)
	end

	entry:SetEntryFont(m.entryStyle, m.entryPx)

	Tint(entry, self:Accent(), self.accentKey)

	if (opts.multiline) then
		entry:SetMultiline(true)

		local minRef = opts.tall or 88
		local function Grow()
			if (!IsValid(entry)) then return end

			local availW = entry:GetWide() - gc.Scale(40)
			if (availW < gc.Scale(80)) then return end

			local font = entry:GetFont() or "DermaDefault"
			surface.SetFont(font)
			local _, lineH = surface.GetTextSize("Wg")
			local lines = math.Clamp(ED().WrapLineCount(entry:GetText(), font, availW), 1, 30)
			local et = math.max(gc.Scale(minRef), lines * lineH + gc.Scale(20))

			if (math.abs((entry:GetTall() or 0) - et) > 1) then
				entry:SetTall(et)
				field:SizeToContents()

				if (IsValid(self.scroll)) then
					self.scroll:InvalidateLayout()
				end
			end
		end

		entry.GrowToFit = Grow

		local baseLayout = entry.PerformLayout
		function entry:PerformLayout(pw, ph)
			if (baseLayout) then
				baseLayout(self, pw, ph)
			end

			Grow()
		end

		entry:SetTall(gc.Scale(minRef))
		field:SizeToContents()
	else
		field:SetEntryTall(m.rowTall)
		field:SetInline(true, self.labelFrac)
	end

	entry:SetText(tostring(value != nil and value or ""))

	if (opts.maxChars) then
		local cap = opts.maxChars
		local counter = vgui.Create("Panel")
		counter.Paint = function(_, w, h)
			local count = gc.TextLength(entry:GetValue())
			local col = gc.colors.txFaint

			if (count > cap) then
				col = gc.colors.red
			elseif (count > cap * 0.85) then
				col = gc.colors.amber
			end

			gc.DrawText(
				count.." / "..cap,
				gc.GetFont("val", 12),
				w,
				h * 0.5,
				col,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
		end

		field:SetAccessory(counter, 82)
	end

	if (opts.validate) then
		entry.ixRevalidate = function()
			local valid, msg = opts.validate(entry:GetValue())
			entry.ixInvalid = !valid

			if (!entry.SetHelixTooltip) then return end

			if (valid) then
				entry:SetHelixTooltip(nil)
			else
				entry:SetHelixTooltip(function(tooltip)
					local row = tooltip:AddRow("validation")
					row:SetText(tostring(msg or ""))
					row:SetBackgroundColor(gc.colors.amber)
					row:SizeToContents()
				end)
			end
		end

		entry.PaintOver = function(_, w, h)
			if (entry.ixInvalid) then
				gc.DrawNotchedBorder(0, 0, w, h, gc.colors.amber, gc.Scale(2), entry:SafeNotch(h))
			end
		end

		entry.ixRevalidate()
	end

	if (opts.onSet) then
		local function Commit()
			if (entry.GrowToFit) then
				entry.GrowToFit()
			end

			if (entry.ixRevalidate) then
				entry.ixRevalidate()
			end

			if (entry.ixInvalid) then return end

			opts.onSet(entry:GetValue())
			self:MarkChanged()
		end

		entry.OnChange = Commit
		entry.OnValueChange = Commit
	end

	if (opts.onEnter) then
		entry.OnEnter = function(s) opts.onEnter(string.Trim(s:GetValue())) end
	end

	if (opts.multiline) then
		timer.Simple(0, function()
			if (IsValid(entry) and entry.GrowToFit) then
				entry.GrowToFit()
			end
		end)
	end

	return field
end

function PANEL:AddNumber(label, value, opts)
	opts = opts or {}

	local row = InlineRow(self, label)
	local slider = row:Attach(vgui.Create("ixGratuaNumberSlider"))
	slider:SetRange(opts.min or 0, opts.max or 100, opts.decimals or 0)

	if (opts.suffix) then
		slider:SetSuffix(opts.suffix)
	end

	if (opts.step) then
		slider:SetStep(opts.step)
	end

	if (opts.format) then
		slider:SetFormat(opts.format)
	end

	slider:SetUnbounded(opts.unbounded == true)
	slider:SetAllowEmpty(opts.allowEmpty != false)
	Tint(slider, self:Accent(), self.accentKey)
	slider:SetValue(value, true)

	slider.OnValueChanged = function(_, v)
		if (opts.onSet) then
			opts.onSet(v)
		end

		self:MarkChanged()
	end

	return slider
end

function PANEL:AddCode(label, sig, value, tall, onSet)
	local gc = GC
	local m = self:Metrics()

	local code = self.scroll:Add("ixGratuaCode")
	code:Dock(TOP)
	self:RowMargin(code)
	code:SetTall(gc.Scale(m.codeHead) + gc.Scale(tall or 96))
	code:SetLabel(label, sig)
	code:SetCode(value)
	code.ixLabel = label

	local function Commit()
		onSet(code:GetCode())
		self:MarkChanged()
	end

	code.OnChange = Commit

	if (IsValid(code.entry)) then
		code.entry.OnChange = Commit
	end

	return code
end

function PANEL:AddToggle(label, state, onSet)
	local gc = GC
	local m = self:Metrics()

	local row = self.scroll:Add("EditablePanel")
	row:Dock(TOP)
	self:RowMargin(row)
	row:SetTall(gc.Scale(m.toggleTall))

	local tog = row:Add("ixGratuaToggle")
	Tint(tog, self:Accent(), self.accentKey)
	tog:Dock(RIGHT)
	tog:SetWide(gc.Scale(m.toggleWide))
	tog:SetState(state and true or false)

	tog.OnChanged = function(_, st)
		onSet(st)
		self:MarkChanged()
	end

	row.ixLabel = label

	row.Paint = function(_, w, h)
		local f = gc.GetFont("cond", m.togglePx)
		gc.DrawText(
			ED().Ellipsize(label, f, w - gc.Scale(m.toggleWide + 12)),
			f,
			0,
			h * 0.5,
			gc.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	return row
end

function PANEL:AddButton(text, style, accent, onClick)
	local gc = GC
	local m = self:Metrics()

	local btn = self.scroll:Add("ixGratuaButton")
	btn:Dock(TOP)
	gc.DockMargin(btn, m.marginX, m.marginBot, m.marginX, m.marginTop + 2)
	btn:SetTall(gc.Scale(m.buttonTall))

	if (self.bCompact) then
		btn:SetTextSizeRef(16)
	end

	btn:SetButtonStyle(style or "outline")
	btn:SetActiveText(text)
	btn.ixLabel = text
	Tint(btn, self:Accent(), self.accentKey)

	if (accent) then
		btn:SetAccent(accent)
	end

	btn.DoClick = onClick

	return btn
end

local function PickerText(items, value)
	if (value == nil or value == "") then return "—" end

	for _, item in ipairs(items) do
		if (istable(item)) then
			if (item.value == value) then return tostring(item.label or item.value) end
		elseif (item == value) then
			return tostring(item)
		end
	end

	return tostring(value)
end

function PANEL:AddPicker(label, current, items, onPick, bRebuild)
	local row = InlineRow(self, label)
	local btn = row:Attach(vgui.Create("ixGratuaButton"))
	btn:SetButtonStyle("outline")

	if (self.bCompact) then
		btn:SetTextSizeRef(15)
	end

	Tint(btn, self:Accent(), self.accentKey)
	btn:SetActiveText(PickerText(items, current))

	btn.DoClick = function()
		local menuItems = {}
		for _, item in ipairs(items) do
			local value = istable(item) and item.value or item
			local text = istable(item) and (item.label or item.value) or item
			menuItems[#menuItems + 1] = {
				text = tostring(text),
				fn = function()
					onPick(value)
					btn:SetActiveText(PickerText(items, value))
					self:MarkChanged()

					if (bRebuild and self.OnRebuild) then
						self:OnRebuild()
					end
				end
			}
		end

		local mx, my = btn:LocalToScreen(0, btn:GetTall())
		ED().Menu(mx, my, menuItems)
	end

	return row
end

function PANEL:AddNote(getText)
	local gc = GC
	local m = self:Metrics()
	local row = self.scroll:Add("EditablePanel")
	row:Dock(TOP)
	gc.DockMargin(row, m.marginX, 0, m.marginX, m.marginBot)
	row:SetTall(gc.Scale(m.noteTall))
	row.ixNote = true

	local function Lines(w)
		local f = gc.GetFont("cond", m.notePx)
		surface.SetFont(f)
		local _, lineH = surface.GetTextSize("Wg")

		return ED().WrapLines(tostring(getText() or ""), f, w), f, lineH
	end

	row.PerformLayout = function(s, w)
		local wrapped, _, lineH = Lines(w)
		local tall = math.max(gc.Scale(m.noteTall), #wrapped * lineH + gc.Scale(4))

		if (math.abs(s:GetTall() - tall) > 1) then
			s:SetTall(tall)
		end
	end

	row.Paint = function(s, w, h)
		local wrapped, f, lineH = Lines(w)
		local y = (h - #wrapped * lineH) * 0.5

		for i, line in ipairs(wrapped) do
			gc.DrawText(line, f, 0, y + (i - 0.5) * lineH, gc.colors.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
	end

	return row
end

function PANEL:AddSwatch(caption, items, current, onSet)
	local wrap = InlineRow(self, caption)
	local sw = wrap:Attach(vgui.Create("ixGratuaSwatch"))
	sw:SetItems(items, current, function(v)
		onSet(v)
		self:MarkChanged()
	end)

	return wrap
end

function PANEL:AddSpacer(tall)
	local spacer = self.scroll:Add("Panel")
	spacer:Dock(TOP)
	spacer:SetTall(GC.Scale(tall or self:Metrics().spacer))
	spacer.Paint = function() end

	return spacer
end

vgui.Register("ixGratuaForm", PANEL, "EditablePanel")
