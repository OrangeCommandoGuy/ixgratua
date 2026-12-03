local PLUGIN = PLUGIN

ix.balance.ui.PLOT_PAD_L = 34
ix.balance.ui.PLOT_PAD_R = 8
ix.balance.ui.PLOT_PAD_T = 8
ix.balance.ui.PLOT_PAD_B = 16
ix.balance.ui.PLOT_GRID = 4
ix.balance.ui.PLOT_FILL_ALPHA = 46
ix.balance.ui.PLOT_ENVELOPE_ALPHA = 30
ix.balance.ui.PLOT_BAND_ALPHA = 24
ix.balance.ui.PLOT_GRID_ALPHA = 26
ix.balance.ui.GAUGE_START = 135
ix.balance.ui.GAUGE_SWEEP = 270
ix.balance.ui.GAUGE_SEGMENTS = 54
ix.balance.ui.RADAR_RINGS = 4
ix.balance.ui.GAUGE_ASPECT = 1.7072
ix.balance.ui.LEGEND_ROW_H = 24
ix.balance.ui.LEGEND_MIN_W = 150
ix.balance.ui.HEAT_COLUMNS = 24
ix.balance.ui.STACK_KEYS = {
	"red",
	"cyan",
	"amber",
	"green",
	"purple",
	"violet",
	"hot"
}

local UI = ix.balance.ui

local function Scale(px)
	return ix.gratua.Scale(px)
end

local function UnitScale()
	return math.max(0.0001, ix.gratua.Scale(1000) / 1000)
end

local function AccentAt(index)
	return UI.STACK_KEYS[(index - 1) % #UI.STACK_KEYS + 1]
end

local function CursorAt(panel, w, h)
	if (!gui or !gui.MouseX) then
		return nil
	end

	local x, y = panel:ScreenToLocal(gui.MouseX(), gui.MouseY())

	if (x < 0 or y < 0 or x > w or y > h) then
		return nil
	end

	return x, y
end

local function PlotRect(w, h, opts)
	opts = opts or {}

	local left = Scale(opts.left or UI.PLOT_PAD_L)
	local top = Scale(opts.top or UI.PLOT_PAD_T)
	local right = Scale(opts.right or UI.PLOT_PAD_R)
	local bottom = Scale(opts.bottom or UI.PLOT_PAD_B)

	return left, top, math.max(1, w - left - right), math.max(1, h - top - bottom)
end

local function SpanOf(low, high)
	if (high - low < 0.000001) then
		return low, low + 1
	end

	return low, high
end

local function ExtentOf(lists, extra)
	local low, high = math.huge, -math.huge

	for _, list in ipairs(lists) do
		for _, value in ipairs(list) do
			low = math.min(low, value)
			high = math.max(high, value)
		end
	end

	for _, value in ipairs(extra or {}) do
		if (value != nil) then
			low = math.min(low, value)
			high = math.max(high, value)
		end
	end

	if (low == math.huge) then
		return 0, 1
	end

	return SpanOf(low, high)
end

local function EmptyPlot(w, h, key)
	local GC = ix.gratua

	GC.DrawDashedRect(0, h * 0.5, w, 1, GC.WithAlpha(GC.colors.txFaint, 80), 1, Scale(4), Scale(4))

	GC.DrawText(
		L(key or "balChartWaiting"),
		GC.GetFont("sub", 11),
		w * 0.5,
		h * 0.5 - Scale(10),
		GC.WithAlpha(GC.colors.txFaint, 170),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
end

local function Grid(x, y, w, h, rows)
	local GC = ix.gratua
	local color = GC.WithAlpha(GC.colors.lineRest, UI.PLOT_GRID_ALPHA)

	surface.SetDrawColor(color)

	for index = 0, rows do
		local gy = math.floor(y + h * index / rows)

		surface.DrawRect(x, gy, w, 1)
	end
end

local function AreaPoly(points, x, y, w, h, low, high, baseline)
	local n = #points
	if (n < 2) then
		return nil
	end

	local span = high - low
	local verts = {}
	local floorY = y + h - math.Clamp((baseline - low) / span, 0, 1) * h

	verts[1] = {x = x, y = floorY}

	for index, value in ipairs(points) do
		verts[#verts + 1] = {
			x = x + (index - 1) / (n - 1) * w,
			y = y + h - math.Clamp((value - low) / span, 0, 1) * h
		}
	end

	verts[#verts + 1] = {x = x + w, y = floorY}

	return verts
end

local function StrokeSeries(points, x, y, w, h, low, high, color, thickness)
	local n = #points
	if (n < 2) then
		return nil
	end

	local span = high - low
	local previousX, previousY

	surface.SetDrawColor(color)

	for index, value in ipairs(points) do
		local px = x + (index - 1) / (n - 1) * w
		local py = y + h - math.Clamp((value - low) / span, 0, 1) * h

		if (previousX) then
			surface.DrawLine(previousX, previousY, px, py)

			if ((thickness or 1) > 1) then
				surface.DrawLine(previousX, previousY + 1, px, py + 1)
			end
		end

		previousX, previousY = px, py
	end

	return previousX, previousY
end

local function ArcBand(cx, cy, inner, outer, from, sweep, color, segments)
	local GC = ix.gratua

	segments = math.max(2, math.floor(segments or UI.GAUGE_SEGMENTS))

	if (math.abs(sweep) < 0.01) then
		return
	end

	local step = sweep / segments

	for index = 0, segments - 1 do
		local a0 = math.rad(from + step * index)
		local a1 = math.rad(from + step * (index + 1))
		local c0, s0 = math.cos(a0), math.sin(a0)
		local c1, s1 = math.cos(a1), math.sin(a1)

		GC.DrawPoly(
			{
				{x = cx + c0 * inner, y = cy + s0 * inner},
				{x = cx + c0 * outer, y = cy + s0 * outer},
				{x = cx + c1 * outer, y = cy + s1 * outer},
				{x = cx + c1 * inner, y = cy + s1 * inner}
			},
			color
		)
	end
end

local AREA = {}

function AREA:Init()
	self.points = {}
	self.sampled = {}
	self.signature = ""
	self.accent = "cyan"
	self.baseline = 0
	self.envelope = nil
	self.showEnvelope = true
	self:SetMouseInputEnabled(false)
end

function AREA:SetSeries(points)
	self.points = istable(points) and points or {}
	self.signature = ""

	return self
end

function AREA:SetBand(lo, hi)
	self.lo, self.hi = lo, hi

	return self
end

function AREA:SetAccent(key)
	self.accent = key or "cyan"

	return self
end

function AREA:SetOverlay(points)
	self.overlay = istable(points) and points or nil

	return self
end

function AREA:SetFormatter(fn)
	self.formatter = fn

	return self
end

function AREA:SetEnvelope(bEnvelope)
	self.showEnvelope = bEnvelope != false

	return self
end

function AREA:Resolve()
	local count = #self.points
	local signature = count.."|"..tostring(self.points[count])

	if (signature != self.signature) then
		self.signature = signature
		self.sampled = PLUGIN:Downsample(self.points, ix.balance.SPARK_POINTS)
		self.envelope = self.showEnvelope and PLUGIN:Envelope(self.points, ix.balance.SPARK_POINTS) or nil
	end

	return self.sampled
end

function AREA:Label(value)
	if (self.formatter) then
		return self.formatter(value)
	end

	return PLUGIN:Compact(value, 1)
end

function AREA:Paint(w, h)
	local GC = ix.gratua
	local points = self:Resolve()

	if (#points < 2) then
		EmptyPlot(w, h)

		return
	end

	local x, y, pw, ph = PlotRect(w, h)
	local accent = PLUGIN:AccentColor(self.accent)
	local lists = {points}

	if (self.envelope) then
		lists[#lists + 1] = self.envelope.low
		lists[#lists + 1] = self.envelope.high
	end

	if (self.overlay) then
		lists[#lists + 1] = self.overlay
	end

	local low, high = ExtentOf(lists, {self.lo, self.hi, self.baseline})

	Grid(x, y, pw, ph, UI.PLOT_GRID)

	if (self.lo and self.hi) then
		local span = high - low
		local top = y + ph - math.Clamp((self.hi - low) / span, 0, 1) * ph
		local bottom = y + ph - math.Clamp((self.lo - low) / span, 0, 1) * ph

		surface.SetDrawColor(GC.WithAlpha(GC.Accent("green").main, UI.PLOT_BAND_ALPHA))
		surface.DrawRect(x, top, pw, math.max(1, bottom - top))

		surface.SetDrawColor(GC.WithAlpha(GC.Accent("green").main, 70))
		surface.DrawRect(x, top, pw, 1)
		surface.DrawRect(x, bottom, pw, 1)
	end

	if (self.envelope) then
		local span = high - low

		for index = 1, #self.envelope.low - 1 do
			local x0 = x + (index - 1) / (#self.envelope.low - 1) * pw
			local x1 = x + index / (#self.envelope.low - 1) * pw
			local topA = y + ph - math.Clamp((self.envelope.high[index] - low) / span, 0, 1) * ph
			local topB = y + ph - math.Clamp((self.envelope.high[index + 1] - low) / span, 0, 1) * ph
			local botA = y + ph - math.Clamp((self.envelope.low[index] - low) / span, 0, 1) * ph
			local botB = y + ph - math.Clamp((self.envelope.low[index + 1] - low) / span, 0, 1) * ph

			GC.DrawPoly(
				{
					{x = x0, y = topA},
					{x = x1, y = topB},
					{x = x1, y = botB},
					{x = x0, y = botA}
				},
				GC.WithAlpha(accent, UI.PLOT_ENVELOPE_ALPHA)
			)
		end
	end

	local fill = AreaPoly(points, x, y, pw, ph, low, high, math.max(low, math.min(high, self.baseline)))
	if (fill) then
		GC.DrawPoly(fill, GC.WithAlpha(accent, UI.PLOT_FILL_ALPHA))
	end

	if (self.overlay) then
		StrokeSeries(self.overlay, x, y, pw, ph, low, high, GC.WithAlpha(GC.Accent("amber").main, 150))
	end

	local lastX, lastY = StrokeSeries(points, x, y, pw, ph, low, high, GC.WithAlpha(accent, 235), 2)
	if (lastX) then
		GC.DrawFilledCircle(lastX, lastY, Scale(3.5), accent, 12)
	end

	local font = GC.GetFont("sub", 10)

	GC.DrawText(
		self:Label(high),
		font,
		x - Scale(4),
		y,
		GC.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		self:Label(low),
		font,
		x - Scale(4),
		y + ph,
		GC.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_BOTTOM
	)

	local cx, cy = CursorAt(self, w, h)

	if (cx and cx >= x and cx <= x + pw) then
		local slot = math.Clamp(math.floor((cx - x) / pw * (#points - 1) + 1.5), 1, #points)
		local value = points[slot]
		local px = x + (slot - 1) / (#points - 1) * pw
		local py = y + ph - math.Clamp((value - low) / (high - low), 0, 1) * ph

		surface.SetDrawColor(GC.WithAlpha(GC.colors.tx, 70))
		surface.DrawRect(px, y, 1, ph)
		GC.DrawFilledCircle(px, py, Scale(3), GC.colors.tx, 12)

		GC.DrawText(
			self:Label(value),
			GC.GetFont("val", 12),
			math.min(px + Scale(6), x + pw),
			y + Scale(2),
			GC.colors.tx,
			(px > x + pw * 0.7) and TEXT_ALIGN_RIGHT or TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end
end

vgui.Register("ixBalanceArea", AREA, "EditablePanel")

local GAUGE = {}

function GAUGE:Init()
	self.score = nil
	self.shown = 0
	self.label = ""
	self.emphasis = false
	self:SetMouseInputEnabled(false)
end

function GAUGE:SetGauge(score, label)
	self.score = isnumber(score) and math.Clamp(score, 0, 100) or nil
	self.label = tostring(label or "")

	return self
end

function GAUGE:SetEmphasis(bEmphasis)
	self.emphasis = bEmphasis == true

	return self
end

function GAUGE:Geometry(w, h)
	local outer = math.min(w * 0.5, h / UI.GAUGE_ASPECT) - Scale(3)

	if (outer < Scale(8)) then
		return nil
	end

	local reference = outer / UnitScale()

	return {
		outer = outer,
		inner = outer - math.max(Scale(4), outer * (self.emphasis and 0.17 or 0.13)),
		cx = w * 0.5,
		cy = (h - outer * UI.GAUGE_ASPECT) * 0.5 + outer,
		valuePx = math.Clamp(reference * (self.emphasis and 0.52 or 0.46), 12, 40),
		labelPx = math.Clamp(reference * 0.17, 8, 13)
	}
end

function GAUGE:Paint(w, h)
	local GC = ix.gratua
	local box = self:Geometry(w, h)
	if (!box) then
		return
	end

	self.shown = GC.Approach(self.shown, self.score or 0)

	local accent = PLUGIN:AccentColor(PLUGIN:ScoreAccent(self.score) or "cyan")

	ArcBand(
		box.cx,
		box.cy,
		box.inner,
		box.outer,
		UI.GAUGE_START,
		UI.GAUGE_SWEEP,
		GC.WithAlpha(GC.colors.lineRest, 45)
	)

	if (self.score) then
		ArcBand(
			box.cx,
			box.cy,
			box.inner,
			box.outer,
			UI.GAUGE_START,
			UI.GAUGE_SWEEP * (self.shown / 100),
			GC.WithAlpha(accent, 235)
		)
	end

	for _, mark in ipairs({UI.SCORE_FAIR, UI.SCORE_GOOD}) do
		local angle = math.rad(UI.GAUGE_START + UI.GAUGE_SWEEP * (mark / 100))
		local c, s = math.cos(angle), math.sin(angle)

		surface.SetDrawColor(GC.WithAlpha(GC.colors.tx, 80))
		surface.DrawLine(
			box.cx + c * box.inner,
			box.cy + s * box.inner,
			box.cx + c * box.outer,
			box.cy + s * box.outer
		)
	end

	local text = self.score and tostring(math.Round(self.score)) or L("balScoreNone")

	GC.DrawText(
		text,
		GC.GetFont("disp", box.valuePx),
		box.cx,
		box.cy,
		self.score and GC.colors.tx or GC.colors.txFaint,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	if (self.label != "") then
		GC.DrawTracked(
			self.label:utf8upper(),
			GC.GetFont("sub", box.labelPx),
			box.cx,
			box.cy + box.outer * 0.46,
			GC.colors.txDim,
			0.14,
			TEXT_ALIGN_CENTER
		)
	end
end

vgui.Register("ixBalanceGauge", GAUGE, "EditablePanel")

local RADAR = {}

function RADAR:Init()
	self.axes = {}
	self.compact = false
	self:SetMouseInputEnabled(false)
end

function RADAR:SetAxes(axes)
	self.axes = istable(axes) and axes or {}

	return self
end

function RADAR:SetCompact(bCompact)
	self.compact = bCompact == true

	return self
end

function RADAR:Radius(w, h, font)
	if (self.compact) then
		return math.min(w, h) * 0.5 - Scale(16)
	end

	local widest = 0

	surface.SetFont(font)

	for _, axis in ipairs(self.axes) do
		widest = math.max(widest, (surface.GetTextSize(tostring(axis.label or ""))))
	end

	return math.min(w * 0.5 - widest * 0.5 - Scale(12), h * 0.5 - Scale(20))
end

function RADAR:Paint(w, h)
	local GC = ix.gratua
	local axes = self.axes
	local count = #axes

	if (count < 3) then
		EmptyPlot(w, h)

		return
	end

	local font = GC.GetFont("sub", 10)
	local cx, cy = w * 0.5, h * 0.5
	local radius = self:Radius(w, h, font)
	local step = 360 / count
	local ringColor = GC.WithAlpha(GC.colors.lineRest, 40)

	if (radius < Scale(18)) then
		EmptyPlot(w, h)

		return
	end

	for ring = 1, UI.RADAR_RINGS do
		local r = radius * ring / UI.RADAR_RINGS
		local verts = {}

		for index = 1, count do
			local angle = math.rad(-90 + step * (index - 1))

			verts[index] = {x = cx + math.cos(angle) * r, y = cy + math.sin(angle) * r}
		end

		GC.StrokeClosed(verts, ringColor, 1)
	end

	surface.SetDrawColor(ringColor)

	for index = 1, count do
		local angle = math.rad(-90 + step * (index - 1))

		surface.DrawLine(cx, cy, cx + math.cos(angle) * radius, cy + math.sin(angle) * radius)
	end

	local shape, accent = {}, PLUGIN:AccentColor("cyan")

	for index, axis in ipairs(axes) do
		local angle = math.rad(-90 + step * (index - 1))
		local fraction = math.Clamp(tonumber(axis.value) or 0, 0, 1)

		shape[index] = {
			x = cx + math.cos(angle) * radius * fraction,
			y = cy + math.sin(angle) * radius * fraction,
			accent = axis.accent
		}
	end

	for index = 1, count do
		local a = shape[index]
		local b = shape[index % count + 1]

		GC.DrawPoly(
			{
				{x = cx, y = cy},
				{x = a.x, y = a.y},
				{x = b.x, y = b.y}
			},
			GC.WithAlpha(accent, 40)
		)
	end

	GC.StrokeClosed(shape, GC.WithAlpha(accent, 210), 1)

	for index, axis in ipairs(axes) do
		local angle = math.rad(-90 + step * (index - 1))
		local lx = cx + math.cos(angle) * (radius + Scale(14))
		local ly = cy + math.sin(angle) * (radius + Scale(14))
		local align = TEXT_ALIGN_CENTER

		if (math.cos(angle) > 0.4) then
			align = TEXT_ALIGN_LEFT
		elseif (math.cos(angle) < -0.4) then
			align = TEXT_ALIGN_RIGHT
		end

		GC.DrawFilledCircle(
			shape[index].x,
			shape[index].y,
			Scale(2.5),
			PLUGIN:AccentColor(axis.accent or "cyan"),
			10
		)

		if (!self.compact) then
			GC.DrawText(tostring(axis.label or ""), font, lx, ly, GC.colors.txDim, align, TEXT_ALIGN_CENTER)
		end
	end
end

vgui.Register("ixBalanceRadar", RADAR, "EditablePanel")

local LEGEND = {}

function LEGEND:Init()
	self.rows = {}
	self:SetMouseInputEnabled(false)
end

function LEGEND:SetRows(rows)
	self.rows = istable(rows) and rows or {}

	return self
end

function LEGEND:Paint(w, h)
	local GC = ix.gratua
	local rows = self.rows

	if (#rows == 0) then
		return
	end

	local rowH = Scale(UI.LEGEND_ROW_H)
	local perColumn = math.max(1, math.floor(h / rowH))
	local columns = math.ceil(#rows / perColumn)
	local columnW = math.floor(w / columns)
	local font = GC.GetFont("cond", 12)
	local valueFont = GC.GetFont("val", 11)

	for index, row in ipairs(rows) do
		local column = math.floor((index - 1) / perColumn)
		local slot = (index - 1) % perColumn
		local x = column * columnW
		local y = slot * rowH
		local accent = PLUGIN:AccentColor(row.accent or "cyan")

		PLUGIN:PaintDot(x + Scale(7), y + rowH * 0.5, row.accent)

		surface.SetFont(valueFont)
		local valueW = surface.GetTextSize(row.text or "")
		local trackW = Scale(34)
		local labelW = columnW - Scale(18) - valueW - trackW - Scale(20)

		GC.DrawText(
			GC.editor.Ellipsize(tostring(row.label or ""), font, labelW),
			font,
			x + Scale(18),
			y + rowH * 0.5,
			GC.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		local trackX = x + columnW - valueW - trackW - Scale(14)

		surface.SetDrawColor(GC.WithAlpha(accent, 40))
		surface.DrawRect(trackX, y + rowH * 0.5 - Scale(2), trackW, Scale(4))

		surface.SetDrawColor(accent)
		surface.DrawRect(
			trackX,
			y + rowH * 0.5 - Scale(2),
			math.max(Scale(1), trackW * math.Clamp(row.value or 0, 0, 1)),
			Scale(4)
		)

		GC.DrawText(
			tostring(row.text or ""),
			valueFont,
			x + columnW - Scale(8),
			y + rowH * 0.5,
			accent,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end
end

vgui.Register("ixBalanceLegend", LEGEND, "EditablePanel")

local BULLET = {}

function BULLET:Init()
	self:SetTall(Scale(34))
	self:SetMouseInputEnabled(false)
end

function BULLET:SetBullet(def, result, formatter)
	self.def = def
	self.result = result
	self.formatter = formatter

	return self
end

function BULLET:Paint(w, h)
	local GC = ix.gratua
	local def, result = self.def, self.result
	if (!def or !def.band or !result or result.v == nil) then
		EmptyPlot(w, h)

		return
	end

	local lo, hi = def.band[1], def.band[2]
	local bounds = result.bounds
	local low, high = ExtentOf({}, {lo, hi, result.v, bounds and bounds[1], bounds and bounds[2]})
	local pad = (high - low) * 0.12

	low, high = low - pad, high + pad

	local span = high - low
	local x, y, pw, ph = PlotRect(w, h, {left = 8, right = 8, top = 12, bottom = 14})

	local function At(value)
		return x + math.Clamp((value - low) / span, 0, 1) * pw
	end

	surface.SetDrawColor(GC.WithAlpha(GC.colors.lineRest, 40))
	surface.DrawRect(x, y + ph * 0.5 - Scale(5), pw, Scale(10))

	local bandX, bandW = At(lo), At(hi) - At(lo)

	surface.SetDrawColor(GC.WithAlpha(GC.Accent("green").main, 60))
	surface.DrawRect(bandX, y + ph * 0.5 - Scale(5), math.max(1, bandW), Scale(10))

	if (bounds and bounds[1] and bounds[2]) then
		local a, b = At(bounds[1]), At(bounds[2])

		surface.SetDrawColor(GC.WithAlpha(GC.colors.tx, 110))
		surface.DrawRect(a, y + ph * 0.5 - 1, math.max(1, b - a), 2)
		surface.DrawRect(a, y + ph * 0.5 - Scale(4), 1, Scale(8))
		surface.DrawRect(b, y + ph * 0.5 - Scale(4), 1, Scale(8))
	end

	local accent = PLUGIN:AccentColor(PLUGIN:BandAccent(result) or "cyan")
	local mark = At(result.v)

	surface.SetDrawColor(accent)
	surface.DrawRect(mark - Scale(1.5), y + ph * 0.5 - Scale(9), Scale(3), Scale(18))

	local font = GC.GetFont("sub", 10)
	local fmt = self.formatter or function(value) return PLUGIN:FormatValue(value, def) end

	GC.DrawText(
		fmt(lo),
		font,
		bandX,
		y + ph + Scale(2),
		GC.colors.txFaint,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		fmt(hi),
		font,
		At(hi),
		y + ph + Scale(2),
		GC.colors.txFaint,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		fmt(result.v),
		GC.GetFont("val", 11),
		mark,
		y - Scale(2),
		accent,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_BOTTOM
	)
end

vgui.Register("ixBalanceBullet", BULLET, "EditablePanel")

local LORENZ = {}

function LORENZ:Init()
	self.curve = nil
	self:SetMouseInputEnabled(false)
end

function LORENZ:SetCurve(curve, gini)
	self.curve = (istable(curve) and #curve > 2) and curve or nil
	self.gini = gini

	return self
end

function LORENZ:Paint(w, h)
	local GC = ix.gratua
	local curve = self.curve

	if (!curve) then
		EmptyPlot(w, h)

		return
	end

	local x, y, pw, ph = PlotRect(w, h, {left = 22, right = 12, top = 10, bottom = 18})
	local size = math.min(pw, ph)

	x = x + (pw - size) * 0.5
	y = y + (ph - size) * 0.5

	Grid(x, y, size, size, UI.PLOT_GRID)

	local n = #curve
	local verts = {{x = x, y = y + size}}

	for index = 1, n do
		verts[#verts + 1] = {
			x = x + (index - 1) / (n - 1) * size,
			y = y + size - math.Clamp(curve[index], 0, 1) * size
		}
	end

	local accent = PLUGIN:AccentColor(PLUGIN:BandAccent({band = "info"}) or "cyan")

	for index = 2, #verts - 1 do
		GC.DrawPoly(
			{
				{x = verts[index].x, y = y + size},
				{x = verts[index].x, y = verts[index].y},
				{x = verts[index + 1].x, y = verts[index + 1].y},
				{x = verts[index + 1].x, y = y + size}
			},
			GC.WithAlpha(accent, 40)
		)
	end

	GC.DrawDiagonalHatch(x, y, size, size, GC.WithAlpha(GC.Accent("amber").main, 18), Scale(10))

	surface.SetDrawColor(GC.WithAlpha(GC.colors.tx, 90))

	for step = 0, 11 do
		local a = step / 12
		local b = math.min(1, (step + 0.5) / 12)

		surface.DrawLine(x + a * size, y + size - a * size, x + b * size, y + size - b * size)
	end

	surface.SetDrawColor(GC.WithAlpha(accent, 235))

	for index = 2, #verts - 1 do
		surface.DrawLine(verts[index].x, verts[index].y, verts[index + 1].x, verts[index + 1].y)
		surface.DrawLine(verts[index].x, verts[index].y + 1, verts[index + 1].x, verts[index + 1].y + 1)
	end

	surface.SetDrawColor(GC.WithAlpha(GC.colors.lineRest, 70))
	surface.DrawRect(x, y + size, size, 1)
	surface.DrawRect(x, y, 1, size)

	local font = GC.GetFont("sub", 10)

	GC.DrawText(
		L("balChartLorenzPop"),
		font,
		x + size,
		y + size + Scale(3),
		GC.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		L("balChartLorenzWealth"),
		font,
		x - Scale(4),
		y,
		GC.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)

	if (self.gini) then
		GC.DrawText(
			L("balChartLorenzGini", PLUGIN:Compact(self.gini * 100, 0)),
			GC.GetFont("val", 12),
			x + Scale(6),
			y + Scale(4),
			GC.Accent("amber").main,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end
end

vgui.Register("ixBalanceLorenz", LORENZ, "EditablePanel")

local STACK = {}

function STACK:Init()
	self.rows = {}
	self:SetMouseInputEnabled(false)
end

function STACK:SetStack(rows)
	self.rows = istable(rows) and rows or {}

	return self
end

function STACK:Paint(w, h)
	local GC = ix.gratua
	local rows = self.rows

	if (#rows == 0) then
		EmptyPlot(w, h)

		return
	end

	local x, y, pw, ph = PlotRect(w, h, {left = 34, right = 8, top = 10, bottom = 26})
	local points = #(rows[1].faucet or {})

	if (points < 2) then
		EmptyPlot(w, h)

		return
	end

	local peak = 0

	for slot = 1, points do
		local up, down = 0, 0

		for _, row in ipairs(rows) do
			up = up + (row.faucet[slot] or 0)
			down = down + (row.sink[slot] or 0)
		end

		peak = math.max(peak, up, down)
	end

	if (peak <= 0) then
		EmptyPlot(w, h)

		return
	end

	local mid = y + ph * 0.5
	local half = ph * 0.5

	surface.SetDrawColor(GC.WithAlpha(GC.colors.lineRest, 50))
	surface.DrawRect(x, mid, pw, 1)

	for direction, sign in pairs({faucet = -1, sink = 1}) do
		local base = {}

		for slot = 1, points do
			base[slot] = 0
		end

		for index, row in ipairs(rows) do
			local color = GC.WithAlpha(PLUGIN:AccentColor(AccentAt(index)), (direction == "faucet") and 170 or 120)
			local series = row[direction] or {}

			for slot = 1, points - 1 do
				local a0 = base[slot]
				local a1 = base[slot + 1]
				local b0 = a0 + (series[slot] or 0)
				local b1 = a1 + (series[slot + 1] or 0)
				local x0 = x + (slot - 1) / (points - 1) * pw
				local x1 = x + slot / (points - 1) * pw

				GC.DrawPoly(
					{
						{x = x0, y = mid + sign * (a0 / peak) * half},
						{x = x1, y = mid + sign * (a1 / peak) * half},
						{x = x1, y = mid + sign * (b1 / peak) * half},
						{x = x0, y = mid + sign * (b0 / peak) * half}
					},
					color
				)

				base[slot] = b0
				base[slot + 1] = b1
			end
		end
	end

	local font = GC.GetFont("sub", 10)

	GC.DrawText(
		PLUGIN:Compact(peak, 0),
		font,
		x - Scale(4),
		y,
		GC.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		L("balChartIn"),
		font,
		x - Scale(4),
		mid - Scale(8),
		GC.WithAlpha(GC.Accent("green").main, 200),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)
	GC.DrawText(
		L("balChartOut"),
		font,
		x - Scale(4),
		mid + Scale(8),
		GC.WithAlpha(GC.Accent("red").main, 200),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)

	local lx = x

	for index, row in ipairs(rows) do
		local label = PLUGIN:SourceLabel(row.key)

		surface.SetDrawColor(PLUGIN:AccentColor(AccentAt(index)))
		surface.DrawRect(lx, y + ph + Scale(8), Scale(8), Scale(8))
		GC.DrawText(
			label,
			font,
			lx + Scale(12),
			y + ph + Scale(12),
			GC.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		surface.SetFont(font)
		lx = lx + Scale(20) + surface.GetTextSize(label)
	end
end

vgui.Register("ixBalanceStack", STACK, "EditablePanel")

local SCATTER = {}

function SCATTER:Init()
	self.points = {}
	self:SetMouseInputEnabled(false)
end

function SCATTER:SetPoints(points, xLabel, yLabel)
	self.points = istable(points) and points or {}
	self.xLabel = xLabel
	self.yLabel = yLabel

	return self
end

function SCATTER:Paint(w, h)
	local GC = ix.gratua
	local points = self.points

	if (#points < 2) then
		EmptyPlot(w, h)

		return
	end

	local xs, ys, sizes = {}, {}, {}

	for index, point in ipairs(points) do
		xs[index] = point.x
		ys[index] = point.y
		sizes[index] = point.size or 1
	end

	local xLow, xHigh = ExtentOf({xs}, {0})
	local yLow, yHigh = ExtentOf({ys}, {0})
	local biggest = 1

	for _, size in ipairs(sizes) do
		biggest = math.max(biggest, size)
	end

	local x, y, pw, ph = PlotRect(w, h, {left = 36, right = 12, top = 12, bottom = 24})

	Grid(x, y, pw, ph, UI.PLOT_GRID)

	local xMedian = PLUGIN:Median(xs)
	local yMedian = PLUGIN:Median(ys)

	surface.SetDrawColor(GC.WithAlpha(GC.colors.tx, 45))

	if (xMedian) then
		surface.DrawRect(x + (xMedian - xLow) / (xHigh - xLow) * pw, y, 1, ph)
	end

	if (yMedian) then
		surface.DrawRect(x, y + ph - (yMedian - yLow) / (yHigh - yLow) * ph, pw, 1)
	end

	local font = GC.GetFont("sub", 10)

	for _, point in ipairs(points) do
		local px = x + (point.x - xLow) / (xHigh - xLow) * pw
		local py = y + ph - (point.y - yLow) / (yHigh - yLow) * ph
		local radius = Scale(3) + Scale(6) * math.sqrt((point.size or 1) / biggest)
		local accent = PLUGIN:AccentColor(point.outlier and "red" or "cyan")

		GC.DrawFilledCircle(px, py, radius, GC.WithAlpha(accent, point.outlier and 200 or 120), 16)

		if (point.outlier) then
			GC.DrawFilledCircle(px, py, radius + Scale(3), GC.WithAlpha(accent, 55), 18)

			GC.DrawText(
				tostring(point.label or ""),
				font,
				px,
				py - radius - Scale(4),
				accent,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_BOTTOM
			)
		end
	end

	GC.DrawText(
		PLUGIN:Compact(yHigh, 1),
		font,
		x - Scale(4),
		y,
		GC.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		PLUGIN:Compact(yLow, 1),
		font,
		x - Scale(4),
		y + ph,
		GC.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_BOTTOM
	)

	GC.DrawText(
		tostring(self.yLabel or ""),
		font,
		x - Scale(4),
		y + ph * 0.5,
		GC.colors.txDim,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)
	GC.DrawText(
		tostring(self.xLabel or ""),
		font,
		x + pw,
		y + ph + Scale(4),
		GC.colors.txDim,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)

	GC.DrawText(
		PLUGIN:Compact(xHigh, 1),
		font,
		x + pw,
		y + ph + Scale(14),
		GC.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		PLUGIN:Compact(xLow, 1),
		font,
		x,
		y + ph + Scale(14),
		GC.colors.txFaint,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
end

vgui.Register("ixBalanceScatter", SCATTER, "EditablePanel")

local HISTO = {}

function HISTO:Init()
	self.histogram = nil
	self:SetMouseInputEnabled(false)
end

function HISTO:SetHistogram(histogram, formatter, accent)
	self.histogram = istable(histogram) and histogram or nil
	self.formatter = formatter
	self.accent = accent or "cyan"

	return self
end

function HISTO:Paint(w, h)
	local GC = ix.gratua
	local histogram = self.histogram

	if (!histogram or (histogram.peak or 0) <= 0) then
		EmptyPlot(w, h)

		return
	end

	local x, y, pw, ph = PlotRect(w, h, {left = 12, right = 12, top = 12, bottom = 22})
	local bins = histogram.bins
	local count = #bins
	local slot = pw / count
	local accent = PLUGIN:AccentColor(self.accent)
	local fmt = self.formatter or function(value) return PLUGIN:Compact(value, 1) end

	for index, value in ipairs(bins) do
		local fraction = value / histogram.peak
		local bh = math.max(value > 0 and 2 or 0, fraction * ph)

		if (bh > 0) then
			surface.SetDrawColor(GC.WithAlpha(accent, 70 + 110 * fraction))
			surface.DrawRect(x + (index - 1) * slot + 1, y + ph - bh, math.max(1, slot - 2), bh)
		end
	end

	surface.SetDrawColor(GC.WithAlpha(GC.colors.lineRest, 70))
	surface.DrawRect(x, y + ph, pw, 1)

	local span = histogram.high - histogram.low

	if (histogram.median and span > 0) then
		local mx = x + math.Clamp((histogram.median - histogram.low) / span, 0, 1) * pw

		surface.SetDrawColor(GC.WithAlpha(GC.Accent("amber").main, 210))
		surface.DrawRect(mx, y, 1, ph)
		GC.DrawText(
			fmt(histogram.median),
			GC.GetFont("val", 11),
			mx,
			y - Scale(1),
			GC.Accent("amber").main,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_BOTTOM
		)
	end

	local font = GC.GetFont("sub", 10)

	GC.DrawText(
		fmt(histogram.low),
		font,
		x,
		y + ph + Scale(3),
		GC.colors.txFaint,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		fmt(histogram.high),
		font,
		x + pw,
		y + ph + Scale(3),
		GC.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		L("balChartSamples", tostring(histogram.n or 0)),
		font,
		x + pw * 0.5,
		y + ph + Scale(3),
		GC.colors.txFaint,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)
end

vgui.Register("ixBalanceHisto", HISTO, "EditablePanel")

local HEAT = {}

function HEAT:Init()
	self.cells = {}
	self:SetMouseInputEnabled(false)
end

function HEAT:SetHeat(cells)
	self.cells = istable(cells) and cells or {}
	self.grid = nil

	return self
end

function HEAT:Resolve()
	if (self.grid) then
		return self.grid
	end

	local rows, order, peak = {}, {}, 0

	for _, cell in ipairs(self.cells) do
		local hour = math.floor(cell.h)
		local day = math.floor(hour / 24)
		local slot = hour % 24
		local row = rows[day]
		if (!row) then
			row = {day = day, slots = {}}
			rows[day] = row
			order[#order + 1] = day
		end

		row.slots[slot] = (row.slots[slot] or 0) + cell.v
		peak = math.max(peak, row.slots[slot])
	end

	table.sort(order)

	local out = {}

	for _, day in ipairs(order) do
		out[#out + 1] = rows[day]
	end

	self.grid = {rows = out, peak = peak}

	return self.grid
end

function HEAT:Paint(w, h)
	local GC = ix.gratua
	local resolved = self:Resolve()
	local rows = resolved.rows

	if (#rows == 0 or resolved.peak <= 0) then
		EmptyPlot(w, h)

		return
	end

	local x, y, pw, ph = PlotRect(w, h, {left = 34, right = 8, top = 14, bottom = 18})
	local cellW = pw / UI.HEAT_COLUMNS
	local cellH = math.min(Scale(14), ph / #rows)
	local accent = PLUGIN:AccentColor("red")
	local cool = PLUGIN:AccentColor("cyan")
	local font = GC.GetFont("sub", 9)

	for rowIndex, row in ipairs(rows) do
		local cy = y + (rowIndex - 1) * cellH

		for slot = 0, UI.HEAT_COLUMNS - 1 do
			local value = row.slots[slot]
			local cx = x + slot * cellW

			if (value and value > 0) then
				local fraction = math.Clamp(value / resolved.peak, 0, 1)

				surface.SetDrawColor(GC.LerpColor(fraction, GC.WithAlpha(cool, 90), GC.WithAlpha(accent, 245)))
			else
				surface.SetDrawColor(GC.WithAlpha(GC.colors.lineRest, 22))
			end
			surface.DrawRect(cx + 1, cy + 1, math.max(1, cellW - 2), math.max(1, cellH - 2))
		end

		GC.DrawText(
			os.date("%m-%d", row.day * 86400 + 43200),
			font,
			x - Scale(4),
			cy + cellH * 0.5,
			GC.colors.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end

	for slot = 0, UI.HEAT_COLUMNS - 1, 6 do
		GC.DrawText(
			string.format("%02i", slot),
			font,
			x + slot * cellW,
			y - Scale(3),
			GC.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_BOTTOM
		)
	end

	GC.DrawText(
		L("balChartHeatPeak", PLUGIN:Compact(resolved.peak, 0)),
		font,
		x + pw,
		y + math.min(ph, #rows * cellH) + Scale(4),
		GC.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
end

vgui.Register("ixBalanceHeat", HEAT, "EditablePanel")

local FALLS = {}

function FALLS:Init()
	self.rows = {}
	self:SetMouseInputEnabled(false)
end

function FALLS:SetFlows(rows)
	self.rows = istable(rows) and rows or {}

	return self
end

function FALLS:Paint(w, h)
	local GC = ix.gratua
	local rows = self.rows

	if (#rows == 0) then
		EmptyPlot(w, h)

		return
	end

	local steps, running, low, high = {}, 0, 0, 0

	for _, row in ipairs(rows) do
		local netFlow = (row.faucet or 0) - (row.sink or 0)

		steps[#steps + 1] = {
			key = row.key,
			from = running,
			to = running + netFlow,
			net = netFlow
		}

		running = running + netFlow
		low = math.min(low, running)
		high = math.max(high, running)
	end

	steps[#steps + 1] = {
		key = nil,
		from = 0,
		to = running,
		net = running,
		total = true
	}

	low, high = SpanOf(math.min(low, 0), math.max(high, 0))

	local x, y, pw, ph = PlotRect(w, h, {left = 40, right = 8, top = 12, bottom = 24})
	local span = high - low
	local slot = pw / #steps

	local function At(value)
		return y + ph - math.Clamp((value - low) / span, 0, 1) * ph
	end

	local zero = At(0)

	surface.SetDrawColor(GC.WithAlpha(GC.colors.lineRest, 60))
	surface.DrawRect(x, zero, pw, 1)

	local font = GC.GetFont("sub", 10)
	local previousY

	for index, step in ipairs(steps) do
		local cx = x + (index - 1) * slot
		local barW = math.max(2, slot - Scale(8))
		local top, bottom = At(math.max(step.from, step.to)), At(math.min(step.from, step.to))
		local accent = step.total and "cyan" or ((step.net >= 0) and "green" or "red")
		local color = PLUGIN:AccentColor(accent)

		if (previousY) then
			surface.SetDrawColor(GC.WithAlpha(GC.colors.txFaint, 90))
			surface.DrawRect(cx - Scale(8), previousY, Scale(8), 1)
		end

		surface.SetDrawColor(GC.WithAlpha(color, step.total and 220 or 170))
		surface.DrawRect(cx, top, barW, math.max(2, bottom - top))

		previousY = At(step.to)

		local label = step.total and L("balChartNet") or PLUGIN:SourceLabel(step.key)

		GC.DrawText(
			label,
			font,
			cx + barW * 0.5,
			y + ph + Scale(4),
			GC.colors.txDim,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_TOP
		)
		GC.DrawText(
			PLUGIN:Compact(step.net, 0),
			font,
			cx + barW * 0.5,
			top - Scale(2),
			color,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_BOTTOM
		)
	end

	GC.DrawText(
		PLUGIN:Compact(high, 0),
		font,
		x - Scale(4),
		y,
		GC.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		PLUGIN:Compact(low, 0),
		font,
		x - Scale(4),
		y + ph,
		GC.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_BOTTOM
	)
end

vgui.Register("ixBalanceWaterfall", FALLS, "EditablePanel")
