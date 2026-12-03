local gc = ix.gratua

local EN = {}

function EN:Init()
	local base = vgui.GetControlTable("ixGratuaEntry")
	if (base and base.Init) then
		base.Init(self)
	end

	self:SetEntryFont("val", 15)
end

function EN:SetPlaceholder(t) self:SetPlaceholderText(t) end

vgui.Register("ixEventEntry", EN, "ixGratuaEntry")

local FLD = {}

function FLD:Init()
	self.entry = self:Add("ixEventEntry")
end

function FLD:Setup(label, value, opts)
	opts = opts or {}
	self.label = label or ""
	self.entry:SetMultiline(opts.multiline or false)
	self.entry:SetText(tostring(value or ""))

	if (opts.placeholder) then
		self.entry:SetPlaceholder(opts.placeholder)
	end

	self.entry:SetEditable(opts.readOnly != true)
	self.entry.OnChange = function(e)
		if (opts.onSet) then
			opts.onSet(e:GetValue())
		end
	end
	self.entry.OnEnter = function(e)
		if (opts.onEnter) then
			opts.onEnter(string.Trim(e:GetValue()))
		end
	end

	self:SetTall(gc.Scale(opts.multiline and 84 or 52))
	self:InvalidateLayout()

	return self
end

function FLD:GetEntry() return self.entry end

function FLD:GetValue() return self.entry:GetValue() end

function FLD:PerformLayout(w, h)
	local top = self.label != "" and gc.Scale(18) or 0
	self.entry:SetPos(0, top)
	self.entry:SetSize(w, h - top)
end

function FLD:Paint(w, h)
	if (self.label != "") then
		gc.DrawText(
			self.label,
			gc.GetFont("cond", 11),
			0,
			gc.Scale(1),
			gc.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end
end

vgui.Register("ixEventField", FLD, "EditablePanel")

local KB = {}

function KB:Init() self:SetTall(gc.Scale(56)) end

function KB:Setup(accent, num, badge, name, sub)
	self.accent = accent or gc.colors.red
	self.num, self.badge, self.nm, self.sub = num, badge, name, sub
end

function KB:Paint(w, h)
	local a = self.accent
	gc.DrawGradient(0, 0, w, h, gc.WithAlpha(a, 22))

	surface.SetDrawColor(a.r, a.g, a.b, 100)
	surface.DrawRect(0, h - gc.Scale(2), w, gc.Scale(2))

	local x = gc.Scale(16)
	if (self.num) then
		gc.DrawNotchedRect(x, h * 0.5 - gc.Scale(15), gc.Scale(30), gc.Scale(30), a, gc.Notch(gc.Scale(7), "all"))
		gc.DrawText(
			self.num,
			gc.GetFont("disp", 16),
			x + gc.Scale(15),
			h * 0.5,
			gc.colors.ink,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
		x = x + gc.Scale(40)
	end

	if (self.badge and self.badge != "") then
		local bf = gc.GetFont("disp", 17)
		surface.SetFont(bf)
		local bw = surface.GetTextSize(self.badge) + gc.Scale(20)
		gc.DrawNotchedRect(x, h * 0.5 - gc.Scale(14), bw, gc.Scale(28), a, gc.Notch(gc.Scale(7), "bl"))
		gc.DrawText(
			self.badge,
			bf,
			x + bw * 0.5,
			h * 0.5,
			gc.colors.ink,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
		x = x + bw + gc.Scale(11)
	end

	gc.DrawText(
		ix.event.editorUI.Ellipsize(tostring(self.nm or ""), gc.GetFont("label", 16), w - x - gc.Scale(12)),
		gc.GetFont("label", 16),
		x,
		h * 0.40,
		gc.colors.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	gc.DrawText(
		ix.event.editorUI.Ellipsize(tostring(self.sub or ""), gc.GetFont("cond", 11), w - x - gc.Scale(12)),
		gc.GetFont("cond", 11),
		x,
		h * 0.72,
		gc.colors.txFaint,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixEventKindBar", KB, "EditablePanel")

local SC = {}

function SC:Init()
	self:SetTall(gc.Scale(52))
	self.value, self.decimals, self.step, self.label = 0, 0, 1, ""
end

function SC:SetLabel(text, col) self.label, self.labelCol = text or "", col end

function SC:Accent() return self.labelCol or gc.colors.red end

function SC:Setup(value, opts)
	opts = opts or {}
	self.value = tonumber(value) or 0
	self.decimals = opts.decimals or 0
	self.step = opts.step or (self.decimals > 0 and 0.1 or 1)
	self.unit = opts.unit
	self.min, self.max = opts.min, opts.max

	if (opts.unbounded) then
		self.max = nil
	end

	self.onSet = opts.onSet

	return self
end

function SC:LabelH() return self.label != "" and gc.Scale(18) or 0 end

function SC:BtnW() return gc.Scale(30) end

function SC:Fmt() return string.format("%."..self.decimals.."f", self.value) end

function SC:Commit(v)
	if (self.min) then
		v = math.max(self.min, v)
	end

	if (self.max) then
		v = math.min(self.max, v)
	end

	self.value = math.Round(v, self.decimals)

	if (self.onSet) then
		self.onSet(self.value)
	end
end

function SC:OnMousePressed(code)
	if (code != MOUSE_LEFT or IsValid(self.entry)) then return end
	local mx, my = self:CursorPos()
	if (my < self:LabelH()) then return end
	local w = self:GetWide()
	if (mx < self:BtnW()) then
		self:Commit(self.value - self.step)

		return
	end

	if (mx > w - self:BtnW()) then
		self:Commit(self.value + self.step)

		return
	end

	self.dragging, self.moved = true, false
	self.dragX, self.dragStart = gui.MouseX(), self.value
	self:MouseCapture(true)
end

function SC:OnMouseReleased()
	local wasDrag = self.dragging
	self.dragging = false
	self:MouseCapture(false)
	self:SetCursor("arrow")

	if (wasDrag and !self.moved) then
		self:BeginType()
	end
end

function SC:Think()
	if (!self.dragging) then return end
	if (!input.IsMouseDown(MOUSE_LEFT)) then
		self:OnMouseReleased()

		return
	end

	local dx = gui.MouseX() - self.dragX
	if (math.abs(dx) > 2) then
		self.moved = true
		self:SetCursor("sizewe")
	end

	local mul = input.IsKeyDown(KEY_LSHIFT) and 0.1 or (input.IsKeyDown(KEY_LCONTROL) and 10 or 1)
	self:Commit(self.dragStart + dx * self.step * mul)
end

function SC:BeginType()
	local e = self:Add("ixEventEntry")
	self.entry = e
	local top = self:LabelH()
	e:SetPos(self:BtnW(), top)
	e:SetSize(self:GetWide() - self:BtnW() * 2, self:GetTall() - top)
	e:SetText(self:Fmt())
	e:RequestFocus()

	if (e.SelectAllOnFocus) then
		e:SelectAllOnFocus()
	end

	e.OnEnter = function() self:EndType() end
	e.OnLoseFocus = function() self:EndType() end
end

function SC:EndType()
	if (!IsValid(self.entry)) then return end
	local s = ((self.entry:GetValue() or ""):gsub(",", "."))
	self.entry:Remove()
	self.entry = nil

	local v = tonumber(s)
	if (v) then
		self:Commit(v)
	end
end

function SC:Paint(w, h)
	local top = self:LabelH()
	if (self.label != "") then
		gc.DrawText(
			self.label,
			gc.GetFont("cond", 11),
			0,
			gc.Scale(1),
			self.labelCol or gc.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end

	local by, bh, bw = top, h - top, self:BtnW()
	local ac = self:Accent()

	gc.DrawNotchedRect(0, by, w, bh, gc.WithAlpha(gc.colors.surface, 210), nil)
	surface.SetDrawColor(gc.WithAlpha(ac, self:IsHovered() and 150 or 80))
	surface.DrawOutlinedRect(0, by, w, bh, 1)

	local mx, my = self:CursorPos()
	local hov = self:IsHovered()
	surface.SetDrawColor(gc.WithAlpha(ac, (hov and mx < bw and my >= by) and 40 or 12))
	surface.DrawRect(0, by, bw, bh)

	surface.SetDrawColor(gc.WithAlpha(ac, (hov and mx > w - bw and my >= by) and 40 or 12))
	surface.DrawRect(w - bw, by, bw, bh)

	gc.DrawText(
		"–",
		gc.GetFont("disp", 18),
		bw * 0.5,
		by + bh * 0.5,
		gc.WithAlpha(ac, 200),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	gc.DrawText(
		"+",
		gc.GetFont("disp", 18),
		w - bw * 0.5,
		by + bh * 0.5,
		gc.WithAlpha(ac, 200),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	if (!IsValid(self.entry)) then
		local txt = self:Fmt()..(self.unit and (" "..self.unit) or "")
		gc.DrawText(
			txt,
			gc.GetFont("val", 16),
			w * 0.5,
			by + bh * 0.5,
			gc.colors.tx,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
end

vgui.Register("ixEventScrub", SC, "EditablePanel")

local XF = {}

function XF:Init()
	self.cells = {}
	self:SetTall(gc.Scale(52))
end

function XF:SetCells(cells, onChange)
	for _, c in ipairs(self.cells) do
		if (IsValid(c)) then
			c:Remove()
		end
	end

	self.cells = {}

	for _, spec in ipairs(cells) do
		local s = self:Add("ixEventScrub")
		s:Dock(LEFT)
		s:SetLabel(spec.label, spec.color)
		s:Setup(spec.value, {
			decimals = spec.decimals or 0,
			step = spec.step,
			onSet = function(v)
				spec.onSet(v)

				if (onChange) then
					onChange()
				end
			end
		})
		self.cells[#self.cells + 1] = s
	end

	self:InvalidateLayout()
end

function XF:PerformLayout(w, h)
	local n = #self.cells
	if (n == 0) then return end
	local gap = gc.Scale(6)
	local cw = (w - (n - 1) * gap) / n

	for i, s in ipairs(self.cells) do
		s:SetWide(cw)
		s:DockMargin(i > 1 and gap or 0, 0, 0, 0)
	end
end

vgui.Register("ixEventXform", XF, "EditablePanel")

local CH = {}

function CH:Init()
	self:SetTall(gc.Scale(52))
	self.values = {}
end

function CH:Setup(label, current, values, onPick, accent)
	self.label = label or ""
	self.current = current
	self.onPick = onPick
	self.accent = accent or gc.colors.red
	self.values = {}

	for _, v in ipairs(values or {}) do
		if (istable(v)) then
			self.values[#self.values + 1] = {value = v.value, label = tostring(v.label or v.value)}
		else
			self.values[#self.values + 1] = {value = v, label = tostring(v)}
		end
	end

	self:InvalidateLayout()

	return self
end

function CH:Rects()
	local rects = {}
	local top = gc.Scale(20)
	local ch = gc.Scale(26)
	local gap = gc.Scale(6)
	local x, y = 0, top
	local w = self:GetWide()
	surface.SetFont(gc.GetFont("cond", 13))

	for i, v in ipairs(self.values) do
		local cw = surface.GetTextSize(v.label) + gc.Scale(18)
		if (x > 0 and x + cw > w) then
			x = 0
			y = y + ch + gap
		end

		rects[i] = {x = x, y = y, w = cw, h = ch}
		x = x + cw + gap
	end

	return rects, y + ch
end

function CH:PerformLayout()
	local _, bottom = self:Rects()
	self:SetTall(bottom + gc.Scale(2))
end

function CH:OnMousePressed(code)
	if (code != MOUSE_LEFT) then return end
	local mx, my = self:CursorPos()

	for i, r in ipairs(self:Rects()) do
		if (mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h) then
			self.current = self.values[i].value

			if (self.onPick) then
				self.onPick(self.current)
			end

			return
		end
	end
end

function CH:Paint(w, h)
	gc.DrawText(
		self.label,
		gc.GetFont("cond", 11),
		0,
		gc.Scale(1),
		gc.colors.txFaint,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local f = gc.GetFont("cond", 13)
	local a = self.accent
	local hovered = self:IsHovered()
	local cx, cy = self:CursorPos()
	for i, r in ipairs(self:Rects()) do
		local v = self.values[i]
		local on = v.value == self.current
		local notch = gc.Notch(gc.Scale(5), "tr")
		if (on) then
			gc.DrawNotchedRect(r.x, r.y, r.w, r.h, a, notch)
		else
			local hov = hovered and cx >= r.x and cx <= r.x + r.w and cy >= r.y and cy <= r.y + r.h
			gc.DrawNotchedRect(r.x, r.y, r.w, r.h, gc.WithAlpha(a, hov and 22 or 10), notch)
			gc.DrawNotchedBorder(r.x, r.y, r.w, r.h, gc.WithAlpha(a, hov and 220 or 90), 1, notch)
		end

		gc.DrawText(
			v.label,
			f,
			r.x + r.w * 0.5,
			r.y + r.h * 0.5,
			on and gc.colors.ink or gc.colors.txDim,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
end

vgui.Register("ixEventChips", CH, "EditablePanel")

local TG = {}

function TG:Init() self:SetTall(gc.Scale(40)) end

function TG:Setup(label, state, onSet, onText, offText)
	self.label = label or ""
	self.state = state and true or false
	self.onSet = onSet
	self.onText = onText or L("placeOn")
	self.offText = offText or L("placeOff")

	return self
end

function TG:OnMousePressed(code)
	if (code != MOUSE_LEFT) then return end

	self.state = !self.state

	if (self.onSet) then
		self.onSet(self.state)
	end
end

function TG:Paint(w, h)
	local pw = gc.Scale(76)
	local px = w - pw
	gc.DrawText(
		ix.event.editorUI.Ellipsize(tostring(self.label or ""), gc.GetFont("cond", 13), px - gc.Scale(8)),
		gc.GetFont("cond", 13),
		0,
		h * 0.5,
		self.state and gc.colors.tx or gc.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	local notch = gc.Notch(gc.Scale(6), "tr")
	local py = h * 0.5 - gc.Scale(13)
	if (self.state) then
		gc.DrawNotchedRect(px, py, pw, gc.Scale(26), gc.colors.greenGhost, notch)
		gc.DrawNotchedBorder(px, py, pw, gc.Scale(26), gc.colors.greenDim, 1, notch)
	else
		gc.DrawNotchedRect(px, py, pw, gc.Scale(26), gc.WithAlpha(gc.colors.well, 200), notch)
		gc.DrawNotchedBorder(px, py, pw, gc.Scale(26), gc.colors.redLine, 1, notch)
	end

	gc.DrawText(
		self.state and self.onText or self.offText,
		gc.GetFont("label", 12),
		px + pw * 0.5,
		h * 0.5,
		self.state and gc.colors.green or gc.colors.txFaint,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixEventToggle", TG, "EditablePanel")

local TP = {}
TP.tools = {
	{id = "select", key = "Q", label = "storyAdminPhaseDecision"},
	{id = "place", key = "E", label = "eventPlace"},
	{id = "area", key = "T", label = "trColZone"}
}

function TP:CellW() return gc.Scale(70) end

function TP:Init()
	self:SetMouseInputEnabled(true)
	self:SetSize(#self.tools * self:CellW(), gc.Scale(40))
end

function TP:SetEditor(ed) self.editor = ed end

local function ToolColor(id)
	local UI = ix.event.editorUI
	if (id == "select") then return gc.colors.red end
	if (id == "place") then return gc.colors.green end
	return UI.hot
end

local function Glyph(id, cx, cy, r, col)
	surface.SetDrawColor(col.r, col.g, col.b, col.a or 255)
	draw.NoTexture()
	if (id == "select") then
		surface.DrawPoly({
			{x = cx - r, y = cy - r},
			{x = cx + r * 0.5, y = cy},
			{x = cx - r * 0.2, y = cy + r * 0.2}
		})
	elseif (id == "place") then
		surface.DrawLine(cx, cy - r, cx + r, cy)
		surface.DrawLine(cx + r, cy, cx, cy + r)
		surface.DrawLine(cx, cy + r, cx - r, cy)
		surface.DrawLine(cx - r, cy, cx, cy - r)
	else
		surface.DrawLine(cx - r, cy - r * 0.6, cx + r * 0.4, cy - r)
		surface.DrawLine(cx + r * 0.4, cy - r, cx + r, cy + r * 0.4)
		surface.DrawLine(cx + r, cy + r * 0.4, cx - r * 0.3, cy + r)
		surface.DrawLine(cx - r * 0.3, cy + r, cx - r, cy - r * 0.6)
	end
end

function TP:OnMousePressed()
	if (!IsValid(self.editor)) then return end
	local mx = self:CursorPos()
	local i = math.floor(mx / self:CellW()) + 1
	local t = self.tools[i]
	if (t) then
		self.editor:SetTool(t.id)
	end
end

function TP:Paint(w, h)
	local cw = self:CellW()
	local active = IsValid(self.editor) and self.editor.tool
	surface.SetDrawColor(gc.WithAlpha(gc.colors.red, 10))
	surface.DrawRect(0, 0, w, h)
	surface.SetDrawColor(gc.colors.redLine)
	surface.DrawOutlinedRect(0, 0, w, h, 2)

	local mx, my = self:CursorPos()
	local hoverCell = (mx >= 0 and mx <= w and my >= 0 and my <= h) and math.floor(mx / cw) + 1 or -1

	for i, t in ipairs(self.tools) do
		local x = (i - 1) * cw
		local col = ToolColor(t.id)
		local on = active == t.id
		if (on) then
			surface.SetDrawColor(col.r, col.g, col.b, 255)
			surface.DrawRect(x, 0, cw, h)
		elseif (hoverCell == i) then
			surface.SetDrawColor(col.r, col.g, col.b, 26)
			surface.DrawRect(x, 0, cw, h)
		end

		if (i > 1) then
			surface.SetDrawColor(gc.colors.redGhost)
			surface.DrawRect(x, gc.Scale(6), 1, h - gc.Scale(12))
		end

		Glyph(t.id, x + cw * 0.5, h * 0.38, gc.Scale(7), on and gc.colors.ink or col)

		gc.DrawText(
			L(t.label),
			gc.GetFont("label", 11),
			x + cw * 0.5,
			h * 0.74,
			on and gc.colors.ink or gc.colors.txDim,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)

		gc.DrawText(
			t.key,
			gc.GetFont("cond", 9),
			x + cw - gc.Scale(5),
			gc.Scale(4),
			on and gc.WithAlpha(gc.colors.ink, 160) or gc.colors.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_TOP
		)
	end
end

vgui.Register("ixEventToolPalette", TP, "EditablePanel")

local RP = {}

function RP:Init()
	self:SetTall(gc.Scale(42))
	self:SetCursor("hand")
end

function RP:Setup(accent, badge, name, sub, go, onClick, dashed)
	self.accent = accent or gc.colors.red
	self.badge, self.nm, self.sub, self.go = badge, name, sub, go
	self.onClick = onClick
	self.dashed = dashed
end

function RP:OnMousePressed(code)
	if (code == MOUSE_RIGHT and self.onRemove) then
		self.onRemove()

		return
	end

	if (self.onClick) then
		self.onClick()
	end
end

local function DashedRect(x, y, w, h, col, dash)
	surface.SetDrawColor(col.r, col.g, col.b, col.a or 255)
	dash = dash or gc.Scale(5)

	for px = x, x + w, dash * 2 do
		surface.DrawRect(px, y, math.min(dash, x + w - px), 1)
		surface.DrawRect(px, y + h - 1, math.min(dash, x + w - px), 1)
	end

	for py = y, y + h, dash * 2 do
		surface.DrawRect(x, py, 1, math.min(dash, y + h - py))
		surface.DrawRect(x + w - 1, py, 1, math.min(dash, y + h - py))
	end
end

function RP:Paint(w, h)
	local a = self.accent
	local hov = self:IsHovered()
	surface.SetDrawColor(a.r, a.g, a.b, hov and 26 or 14)
	surface.DrawRect(0, 0, w, h)
	if (self.dashed) then
		DashedRect(0, 0, w, h, gc.WithAlpha(a, hov and 235 or 150))
	else
		surface.SetDrawColor(a.r, a.g, a.b, hov and 235 or 120)
		surface.DrawOutlinedRect(0, 0, w, h, 1)
	end

	local x = gc.Scale(11)
	if (self.badge) then
		gc.DrawNotchedRect(x, h * 0.5 - gc.Scale(11), gc.Scale(22), gc.Scale(22), a, gc.Notch(gc.Scale(5), "all"))
		gc.DrawText(
			self.badge,
			gc.GetFont("disp", 12),
			x + gc.Scale(11),
			h * 0.5,
			gc.colors.ink,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
		x = x + gc.Scale(32)
	end

	local goW = gc.Scale(70)
	gc.DrawText(
		ix.event.editorUI.Ellipsize(tostring(self.nm or ""), gc.GetFont("label", 14), w - x - goW),
		gc.GetFont("label", 14),
		x,
		self.sub and h * 0.36 or h * 0.5,
		self.dashed and gc.colors.red or gc.colors.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	if (self.sub) then
		gc.DrawText(
			ix.event.editorUI.Ellipsize(tostring(self.sub), gc.GetFont("cond", 10), w - x - goW),
			gc.GetFont("cond", 10),
			x,
			h * 0.70,
			gc.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	if (self.go) then
		gc.DrawText(
			self.go,
			gc.GetFont("label", 11),
			w - gc.Scale(12),
			h * 0.5,
			a,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end
end

vgui.Register("ixEventRefpick", RP, "EditablePanel")

local BTN = {}

function BTN:Paint(w, h)
	local enabled = self:IsEnabled()
	local accent = self:GetAccent()
	local hot = self:GetAccentHot()
	local style = self:GetButtonStyle()
	local hovered = enabled and (self:IsHovered() or self.bSelected)

	self.hoverFrac = gc.Approach(self.hoverFrac or 0, hovered and 1 or 0)
	local hf = self.hoverFrac
	local pf = enabled and self:PressFrac() or 0

	local notch = gc.Notch(gc.Scale(11), "trbl")
	local font = self:GetButtonFont()
	local txt = self:GetActiveText():utf8upper()
	local sink = gc.Scale(2) * pf
	local ink = enabled and gc.LerpColor(hf, accent, hot) or gc.colors.txFaint

	if (style == "solid") then
		if (enabled) then
			gc.DrawStateGlow(0, 0, w, h, gc.WithAlpha(accent, 60), 0.35 + 0.65 * hf, {
				outer = 13,
				notch = notch
			})
		end

		gc.DrawNotchedRect(
			0,
			0,
			w,
			h,
			enabled and gc.LerpColor(hf, accent, hot) or gc.WithAlpha(accent, 55),
			notch
		)
		gc.DrawText(
			txt,
			font,
			w * 0.5,
			h * 0.5 + sink,
			enabled and gc.colors.ink or gc.colors.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	elseif (style == "ghost") then
		gc.DrawText(txt, font, 0, h * 0.5 + sink, ink, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	else
		local faint = gc.WithAlpha(accent, 14)
		gc.DrawNotchedRect(0, 0, w, h, faint, notch)
		if (hf > 0.01) then
			gc.DrawNotchedRect(0, 0, w, h, gc.WithAlpha(accent, (34 + 16 * pf) * hf), notch)
			gc.DrawStateGlow(0, 0, w, h, gc.WithAlpha(accent, 55), hf, {outer = 11, notch = notch})
		end

		gc.DrawNotchedBorder(
			0,
			0,
			w,
			h,
			enabled and gc.WithAlpha(accent, Lerp(hf, 150, 255)) or gc.WithAlpha(accent, 60),
			gc.Scale(2),
			notch
		)
		gc.DrawText(txt, font, w * 0.5, h * 0.5 + sink, ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end
end

vgui.Register("ixEventBtn", BTN, "ixGratuaButton")
