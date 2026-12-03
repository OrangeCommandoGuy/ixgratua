local PLUGIN = PLUGIN
local BAL = ix.balance
local UI = ix.balance.ui

local function Scale(px)
	return ix.gratua.Scale(px)
end

local SPARK = {}

function SPARK:Init()
	self.points = {}
	self.sampled = {}
	self.sampledCount = -1
	self.overlay = nil
	self.accent = "cyan"
	self:SetMouseInputEnabled(false)
end

function SPARK:SetSeries(points)
	self.points = istable(points) and points or {}

	return self
end

function SPARK:Append(value)
	self.points[#self.points + 1] = value

	while (#self.points > BAL.MINUTE_RING) do
		table.remove(self.points, 1)
	end
end

function SPARK:SetBand(lo, hi)
	self.lo, self.hi = lo, hi

	return self
end

function SPARK:SetAccent(key)
	self.accent = key

	return self
end

function SPARK:SetOverlay(points)
	self.overlay = istable(points) and points or nil

	return self
end

function SPARK:Sampled()
	local count = #self.points
	local last = self.points[count]

	if (count != self.sampledCount or last != self.sampledLast) then
		self.sampled = PLUGIN:Downsample(self.points, BAL.SPARK_POINTS)
		self.sampledCount = count
		self.sampledLast = last
	end

	return self.sampled
end

local function Extent(points, lo, hi)
	local minV, maxV = math.huge, -math.huge

	for _, value in ipairs(points) do
		minV = math.min(minV, value)
		maxV = math.max(maxV, value)
	end

	if (lo and hi) then
		minV = math.min(minV, lo)
		maxV = math.max(maxV, hi)
	end

	if (minV == math.huge) then
		return 0, 1
	end

	if (maxV - minV < 0.000001) then
		maxV = minV + 1
	end

	return minV, maxV
end

local function Polyline(points, w, h, minV, maxV, color)
	local n = #points
	if (n < 2) then
		return
	end

	surface.SetDrawColor(color)

	local span = maxV - minV
	local prevX, prevY

	for index, value in ipairs(points) do
		local x = (index - 1) / (n - 1) * w
		local y = h - ((value - minV) / span) * h

		if (prevX) then
			surface.DrawLine(prevX, prevY, x, y)
		end

		prevX, prevY = x, y
	end

	return prevX, prevY
end

function SPARK:Paint(w, h)
	local GC = ix.gratua
	local points = self:Sampled()
	local accent = PLUGIN:AccentColor(self.accent)

	if (#points < 2 and !self.overlay) then
		GC.DrawDashedRect(0, h * 0.5, w, 1, GC.WithAlpha(GC.colors.txFaint, 90), 1, Scale(4), Scale(4))

		return
	end

	local minV, maxV = Extent(points, self.lo, self.hi)

	if (self.overlay) then
		local oMin, oMax = Extent(self.overlay)
		minV, maxV = math.min(minV, oMin), math.max(maxV, oMax)
	end

	if (self.lo and self.hi) then
		local span = maxV - minV
		local yHi = h - ((self.hi - minV) / span) * h
		local yLo = h - ((self.lo - minV) / span) * h

		surface.SetDrawColor(GC.WithAlpha(GC.Accent("green").main, UI.SPARK_BAND_ALPHA))
		surface.DrawRect(0, yHi, w, math.max(1, yLo - yHi))
	end

	local lastX, lastY = Polyline(points, w, h, minV, maxV, GC.WithAlpha(accent, UI.SPARK_LINE_ALPHA))
	if (lastX) then
		GC.DrawFilledCircle(lastX, lastY, Scale(3), accent, 10)
	end

	if (self.overlay) then
		Polyline(self.overlay, w, h, minV, maxV, GC.WithAlpha(GC.Accent("amber").main, UI.SPARK_OVERLAY_ALPHA))
	end
end

vgui.Register("ixBalanceSpark", SPARK, "EditablePanel")

local BARS = {}

function BARS:Init()
	self.rows = {}
	self.afrac = {}
	self:SetMouseInputEnabled(false)
end

function BARS:SetRows(rows)
	self.rows = istable(rows) and rows or {}

	local maxValue = 0

	for _, row in ipairs(self.rows) do
		maxValue = math.max(maxValue, row.value or 0)
	end

	for index, row in ipairs(self.rows) do
		row.frac = (maxValue > 0) and ((row.value or 0) / maxValue) or 0
		self.afrac[index] = self.afrac[index] or 0
	end

	self:SetTall(Scale(UI.BAR_ROW_H) * #self.rows + Scale(6))

	return self
end

function BARS:Paint(w, h)
	local GC = ix.gratua
	local rowH = Scale(UI.BAR_ROW_H)
	local labelW = w * 0.34
	local valueW = Scale(90)
	local trackX = labelW + Scale(8)
	local trackW = w - trackX - valueW
	local font = GC.GetFont("cond", 15)
	local ft = FrameTime()

	for index, row in ipairs(self.rows) do
		local y = (index - 1) * rowH
		local accent = PLUGIN:AccentColor(row.accent or "cyan")

		self.afrac[index] = Lerp(ft * 9, self.afrac[index] or 0, row.frac or 0)

		GC.DrawText(row.label or "", font, 0, y + rowH * 0.5, GC.colors.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

		surface.SetDrawColor(GC.WithAlpha(accent, 26))
		surface.DrawRect(trackX, y + Scale(4), trackW, rowH - Scale(8))

		surface.SetDrawColor(accent)
		surface.DrawRect(trackX, y + Scale(4), math.max(Scale(2), self.afrac[index] * trackW), rowH - Scale(8))

		GC.DrawText(row.text or "", font, w, y + rowH * 0.5, GC.colors.txDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end
end

vgui.Register("ixBalanceBars", BARS, "EditablePanel")

local BUTTON = {}

function BUTTON:Init()
	self.label = ""
	self.variant = "outline"
	self.disabled = false
	self.active = false
	self.hoverFrac = 0
	self.px = 14
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)
end

function BUTTON:SetLabel(text, px)
	self.label = tostring(text or "")
	self.px = px or self.px

	return self
end

function BUTTON:SetVariant(variant)
	self.variant = variant or "outline"

	return self
end

function BUTTON:SetActive(bActive)
	self.active = bActive == true

	return self
end

function BUTTON:SetDisabled(bDisabled)
	self.disabled = bDisabled == true
	self:SetCursor(self.disabled and "no" or "hand")

	return self
end

function BUTTON:SizeToLabel(padRef)
	local GC = ix.gratua

	surface.SetFont(GC.GetFont("label", self.px))
	local tw = surface.GetTextSize(self.label:utf8upper())

	self:SetWide(tw + Scale(padRef or 28))

	return self
end

function BUTTON:Paint(w, h)
	local GC = ix.gratua
	local accent = GC.Accent("red")

	self.hoverFrac = GC.Approach(self.hoverFrac, (self:IsHovered() and !self.disabled) and 1 or 0)

	local hf = self.hoverFrac
	local ink = self.disabled and GC.colors.txFaint or GC.colors.tx
	local font = GC.GetFont("label", self.px)

	if (self.variant == "solid" or self.active) then
		surface.SetDrawColor(GC.WithAlpha(accent.main, self.disabled and 60 or (200 + 55 * hf)))
		surface.DrawRect(0, 0, w, h)
		ink = self.disabled and GC.colors.txFaint or GC.colors.ink
	elseif (self.variant == "ghost") then
		if (hf > 0.01) then
			surface.SetDrawColor(GC.WithAlpha(accent.main, 255 * hf))
			surface.DrawRect(0, h - Scale(2), w, Scale(2))
		end

		ink = self.disabled and GC.colors.txFaint or GC.colors.txDim
	else
		if (hf > 0.01) then
			surface.SetDrawColor(GC.WithAlpha(accent.main, 30 * hf))
			surface.DrawRect(0, 0, w, h)
		end

		surface.SetDrawColor(self.disabled and GC.WithAlpha(accent.main, 55) or GC.WithAlpha(accent.main, 160 + 95 * hf))
		surface.DrawOutlinedRect(0, 0, w, h)
	end

	GC.DrawText(self.label:utf8upper(), font, w * 0.5, h * 0.5, ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

PLUGIN:Pressable(BUTTON)
vgui.Register("ixBalanceButton", BUTTON, "EditablePanel")

local TAB = {}

function TAB:Init()
	self.label = ""
	self.keycap = ""
	self.active = false
	self.hoverFrac = 0
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)
end

function TAB:SetTab(label, keycap, active)
	self.label = label or ""
	self.keycap = keycap or ""
	self.active = active == true

	local GC = ix.gratua

	surface.SetFont(GC.GetFont("label", 15))
	local tw = surface.GetTextSize(self.label:utf8upper())

	self:SetWide(tw + Scale(54))

	return self
end

function TAB:Paint(w, h)
	local GC = ix.gratua

	self.hoverFrac = GC.Approach(self.hoverFrac, self:IsHovered() and 1 or 0)

	local accent = GC.Accent("red").main
	local ink = self.active and GC.colors.tx or GC.WithAlpha(GC.colors.txDim, 200 + 55 * self.hoverFrac)
	local capW = Scale(18)

	surface.SetDrawColor(GC.WithAlpha(accent, self.active and 200 or 70))
	surface.DrawOutlinedRect(Scale(6), h * 0.5 - capW * 0.5, capW, capW)
	GC.DrawText(self.keycap, GC.GetFont("val", 11), Scale(6) + capW * 0.5, h * 0.5, ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	GC.DrawText(
		self.label:utf8upper(),
		GC.GetFont("label", 15),
		Scale(6) + capW + Scale(10),
		h * 0.5,
		ink,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	if (self.active or self.hoverFrac > 0.01) then
		surface.SetDrawColor(GC.WithAlpha(accent, self.active and 255 or 120 * self.hoverFrac))
		surface.DrawRect(Scale(6), h - Scale(3), w - Scale(12), Scale(3))
	end
end

PLUGIN:Pressable(TAB)
vgui.Register("ixBalanceTab", TAB, "EditablePanel")

local ROW = {}

function ROW:Init()
	self.title = ""
	self.value = ""
	self.sub = ""
	self.accent = nil
	self.selected = false
	self.hoverFrac = 0
	self:SetTall(Scale(UI.ROW_H))
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)
end

function ROW:SetRow(data)
	self.title = data.title or ""
	self.value = data.value or ""
	self.sub = data.sub or ""
	self.accent = data.accent
	self.selected = data.selected == true
	self.key = data.key

	return self
end

function ROW:Paint(w, h)
	local GC = ix.gratua

	self.hoverFrac = GC.Approach(self.hoverFrac, self:IsHovered() and 1 or 0)

	if (self.selected or self.hoverFrac > 0.01) then
		surface.SetDrawColor(GC.WithAlpha(GC.Accent("red").main, self.selected and 30 or 16 * self.hoverFrac))
		surface.DrawRect(0, 0, w, h)
	end

	if (self.selected) then
		surface.SetDrawColor(GC.Accent("red").main)
		surface.DrawRect(0, 0, Scale(3), h)
	end

	PLUGIN:PaintDot(Scale(18), h * 0.5, self.accent)

	local font = GC.GetFont("label", 15)
	local valueFont = GC.GetFont("val", 16)

	surface.SetFont(valueFont)
	local valueW = surface.GetTextSize(self.value)

	local titleX = Scale(34)
	local titleW = w - titleX - valueW - Scale(24)
	local title = GC.editor.Ellipsize(self.title, font, titleW)

	if (self.sub != "") then
		GC.DrawText(title, font, titleX, h * 0.5 - Scale(9), GC.colors.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		GC.DrawText(
			GC.editor.Ellipsize(self.sub, GC.GetFont("cond", 12), titleW),
			GC.GetFont("cond", 12),
			titleX,
			h * 0.5 + Scale(9),
			GC.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	else
		GC.DrawText(title, font, titleX, h * 0.5, GC.colors.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	end

	GC.DrawText(
		self.value,
		valueFont,
		w - Scale(12),
		h * 0.5,
		PLUGIN:AccentColor(self.accent or "cyan"),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)

	surface.SetDrawColor(GC.WithAlpha(GC.colors.lineRest, 40))
	surface.DrawRect(Scale(12), h - 1, w - Scale(24), 1)
end

PLUGIN:Pressable(ROW)
vgui.Register("ixBalanceRow", ROW, "EditablePanel")

local HEAD = {}

function HEAD:Init()
	self.text = ""
	self:SetTall(Scale(UI.HEAD_H))
	self:SetMouseInputEnabled(false)
end

function HEAD:SetText(text)
	self.text = text or ""

	return self
end

function HEAD:Paint(w, h)
	local GC = ix.gratua
	local font = GC.GetFont("sub", 12)
	local used = GC.DrawTracked(self.text:utf8upper(), font, 0, h - Scale(10), GC.colors.txDim, 0.14)

	GC.DrawTitleRule(used + Scale(10), h - Scale(10), w - used - Scale(10), GC.WithAlpha(GC.colors.lineRest, 70), 1)
end

vgui.Register("ixBalanceHead", HEAD, "EditablePanel")

local TABLE = {}

function TABLE:Init()
	self.columns = {}
	self.rows = {}
	self:SetMouseInputEnabled(false)
end

function TABLE:SetTable(columns, rows)
	self.columns = istable(columns) and columns or {}
	self.rows = istable(rows) and rows or {}
	self:SetTall(Scale(UI.TABLE_ROW_H) * (#self.rows + 1) + Scale(8))

	return self
end

function TABLE:Paint(w, h)
	local GC = ix.gratua
	local rowH = Scale(UI.TABLE_ROW_H)
	local font = GC.GetFont("cond", 14)
	local headFont = GC.GetFont("sub", 11)
	local count = #self.columns
	if (count == 0) then
		return
	end

	local firstW = w * 0.34
	local otherW = (w - firstW) / math.max(1, count - 1)

	for index, column in ipairs(self.columns) do
		local x = (index == 1) and 0 or (firstW + (index - 2) * otherW)
		local align = (index == 1) and TEXT_ALIGN_LEFT or TEXT_ALIGN_RIGHT
		local ax = (index == 1) and x or (x + otherW)

		GC.DrawText(tostring(column):utf8upper(), headFont, ax, rowH * 0.5, GC.colors.txFaint, align, TEXT_ALIGN_CENTER)
	end

	surface.SetDrawColor(GC.WithAlpha(GC.colors.lineRest, 70))
	surface.DrawRect(0, rowH - 1, w, 1)

	for rowIndex, row in ipairs(self.rows) do
		local y = rowH * rowIndex

		for index = 1, count do
			local cell = row[index]
			local x = (index == 1) and 0 or (firstW + (index - 2) * otherW)
			local align = (index == 1) and TEXT_ALIGN_LEFT or TEXT_ALIGN_RIGHT
			local ax = (index == 1) and x or (x + otherW)
			local color = (index == 1) and GC.colors.tx or GC.colors.txDim

			if (row.accent and index == count) then
				color = PLUGIN:AccentColor(row.accent)
			end

			local text = tostring(cell == nil and "" or cell)

			if (index == 1) then
				text = GC.editor.Ellipsize(text, font, firstW - Scale(6))
			end

			GC.DrawText(text, font, ax, y + rowH * 0.5, color, align, TEXT_ALIGN_CENTER)
		end
	end
end

vgui.Register("ixBalanceTable", TABLE, "EditablePanel")

local TEXT = {}

function TEXT:Init()
	self.text = ""
	self.lines = {}
	self.style = "cond"
	self.px = 13
	self:SetMouseInputEnabled(false)
end

function TEXT:SetText(text, style, px)
	self.text = tostring(text or "")
	self.style = style or "cond"
	self.px = px or 13
	self.wrappedW = nil

	return self
end

function TEXT:PerformLayout(w, h)
	if (self.wrappedW != w) then
		local GC = ix.gratua

		self.wrappedW = w
		self.lines = GC.WrapText(self.text, GC.GetFont(self.style, self.px), w - Scale(4))
		self:SetTall(Scale(self.px + 5) * math.max(1, #self.lines) + Scale(10))
	end
end

function TEXT:Paint(w, h)
	local GC = ix.gratua
	local font = GC.GetFont(self.style, self.px)
	local lineH = Scale(self.px + 5)

	for index, line in ipairs(self.lines) do
		GC.DrawText(line, font, 0, Scale(4) + (index - 1) * lineH, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end
end

vgui.Register("ixBalanceText", TEXT, "EditablePanel")
