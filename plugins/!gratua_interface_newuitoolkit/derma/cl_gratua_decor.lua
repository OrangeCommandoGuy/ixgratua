local PANEL = {}

AccessorFunc(PANEL, "color", "Color")

function PANEL:Init()
	self:SetColor(ix.gratua.colors.red)
	self:SetMouseInputEnabled(false)
	self.flicker = false
end

function PANEL:SetFlicker(b)
	self.flicker = b != false
	return self
end

function PANEL:Paint(w, h)
	local color = self:GetColor()

	if (self.flicker) then
		local cyc = (CurTime() % 4.2) / 4.2
		local a = 255
		if (cyc > 0.97) then
			a = (cyc > 0.975 and cyc < 0.985) and 235 or 140
		end

		color = ix.gratua.WithAlpha(color, a)
	end

	ix.gratua.DrawTally(0, 0, w, h, color)
end

vgui.Register("ixGratuaTally", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "color", "Color")
AccessorFunc(PANEL, "spacing", "Spacing")
AccessorFunc(PANEL, "dotSize", "DotSize")

function PANEL:Init()
	self:SetColor(Color(178, 42, 33, 90))
	self:SetSpacing(22)
	self:SetDotSize(2)
	self:SetMouseInputEnabled(false)
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local x1, y1 = self:LocalToScreen(0, 0)

	render.SetScissorRect(x1, y1, x1 + w, y1 + h, true)
	GC.DrawDotField(0, 0, w, h, self:GetColor(), GC.Scale(self:GetSpacing()), math.max(1, GC.Scale(self:GetDotSize())))
	render.SetScissorRect(0, 0, 0, 0, false)
end

vgui.Register("ixGratuaDotField", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "color", "Color")

function PANEL:Init()
	self:SetColor(ix.gratua.WithAlpha(ix.gratua.colors.red, 128))
	self:SetMouseInputEnabled(false)
end

function PANEL:Paint(w, h)
	ix.gratua.DrawTickRail(0, 0, w, h, self:GetColor())
end

vgui.Register("ixGratuaTickRail", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "color", "Color")
AccessorFunc(PANEL, "count", "Count")

function PANEL:Init()
	self:SetColor(ix.gratua.WithAlpha(ix.gratua.colors.red, 178))
	self:SetCount(28)
	self:SetMouseInputEnabled(false)
	self.animated = true
end

function PANEL:SetAnimated(b)
	self.animated = b != false
	return self
end

function PANEL:Paint(w, h)
	local GC = ix.gratua

	if (w <= 0 or h <= 0) then return end

	if (!self.animated) then
		GC.DrawTicksRow(0, 0, w, h, self:GetColor(), self:GetCount())
		return
	end

	local count = math.max(1, math.floor(self:GetCount() or 28))
	local step = w / count
	local tickW = math.min(step, math.max(1, GC.Scale(3)))
	local t = CurTime() * 2.4

	surface.SetDrawColor(self:GetColor())
	for i = 0, count - 1 do
		local frac = 0.28 + 0.52 * math.abs(math.sin(t + i * 0.7))
		if (i % 4 == 0) then
			frac = math.max(frac, 0.9)
		end
		local th = h * frac
		surface.DrawRect(i * step, h - th, tickW, th)
	end
end

vgui.Register("ixGratuaTicks", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "color", "Color")
AccessorFunc(PANEL, "thickness", "Thickness")

function PANEL:Init()
	self:SetColor(ix.gratua.colors.red)
	self:SetThickness(3)
	self:SetMouseInputEnabled(false)
end

function PANEL:Paint(w, h)
	local GC = ix.gratua

	if (w <= 0 or h <= 0) then return end

	local t = math.min(w, h, math.max(1, GC.Scale(self:GetThickness())))
	local capH = math.min(h, GC.Scale(13))

	surface.SetDrawColor(self:GetColor())
	surface.DrawRect(0, h * 0.5 - t * 0.5, w, t)
	surface.DrawRect(0, h * 0.5 - capH * 0.5, t, capH)
	surface.DrawRect(w - t, h * 0.5 - capH * 0.5, t, capH)
end

vgui.Register("ixGratuaTitleRule", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "color", "Color")
AccessorFunc(PANEL, "count", "Count")
AccessorFunc(PANEL, "gap", "Gap")
AccessorFunc(PANEL, "chevW", "ChevW")
AccessorFunc(PANEL, "chevH", "ChevH")
AccessorFunc(PANEL, "animated", "Animated", FORCE_BOOL)
AccessorFunc(PANEL, "flightSpeed", "FlightSpeed", FORCE_NUMBER)

function PANEL:Init()
	self:SetColor(ix.gratua.colors.red)
	self:SetCount(6)
	self:SetGap(10)
	self:SetChevW(62)
	self:SetChevH(42)
	self:SetAnimated(true)
	self:SetFlightSpeed(20)
	self:SetMouseInputEnabled(false)

	self.pattern = function(i)
		return (i % 2 == 1) and "o" or "t", nil, (i % 2 == 1) and 26 or 34
	end
end

function PANEL:SetPattern(fn)
	self.pattern = fn
	return self
end

function PANEL:DrawAt(GC, i, px, h, color, gap)
	local style, refW, refH = self.pattern(i)
	local cw = GC.Scale(refW or self:GetChevW())
	local ch = GC.Scale(refH or self:GetChevH())

	if (px + cw > 0 and px < self:GetWide()) then
		GC.DrawChevron(px, h - ch, cw, ch, color, style or "t")
	end

	return cw + gap
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local gap = GC.Scale(self:GetGap())
	local color = self:GetColor()
	local count = self:GetCount()

	if (count < 1) then
		return
	end

	if (!self:GetAnimated()) then
		local px = 0

		for i = 0, count - 1 do
			px = px + self:DrawAt(GC, i, px, h, color, gap)
		end

		return
	end

	local tileW = 0
	for i = 0, count - 1 do
		local _, refW = self.pattern(i)
		tileW = tileW + GC.Scale(refW or self:GetChevW()) + gap
	end

	if (tileW <= 0) then
		return
	end

	local scroll = (CurTime() * GC.Scale(self:GetFlightSpeed())) % tileW
	local px, i = -scroll, 0

	while (px < w) do
		px = px + self:DrawAt(GC, i % count, px, h, color, gap)
		i = i + 1
	end
end

vgui.Register("ixGratuaChevrons", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "color", "Color")

function PANEL:Init()
	self:SetColor(ix.gratua.colors.red)
	self:SetMouseInputEnabled(false)
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local inset = GC.Scale(42)

	GC.DrawNotchedPanel(
		inset,
		inset,
		w - inset * 2,
		h - inset * 2,
		Color(11, 8, 7, 128),
		self:GetColor(),
		GC.Scale(3),
		GC.Notch(GC.Scale(40), "trbl")
	)

	local off = GC.Scale(30)
	local size = GC.Scale(54)
	local t = GC.Scale(5)
	local color = self:GetColor()

	GC.DrawBracket(off, off, size, t, color, "tl")
	GC.DrawBracket(w - off, off, size, t, color, "tr")
	GC.DrawBracket(off, h - off, size, t, color, "bl")
	GC.DrawBracket(w - off, h - off, size, t, color, "br")
end

vgui.Register("ixGratuaHudFrame", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "color", "Color")

function PANEL:Init()
	self:SetColor(ix.gratua.colors.red)
	self:SetMouseInputEnabled(false)
end

local function EllipsePoly(cx, cy, rx, ry, segs)
	local poly = {}

	for i = 0, segs do
		local a = math.rad(i / segs * 360)
		poly[#poly + 1] = {x = cx + math.cos(a) * rx, y = cy + math.sin(a) * ry, u = 0, v = 0}
	end

	return poly
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = self:GetColor()

	local u = math.min(w / 540, h / 150)
	local oy = (h - 150 * u) * 0.5
	local function Map(dx, dy) return dx * u, oy + dy * u end

	local ringT = math.max(1, 3 * u)

	for _, cx in ipairs({54, 112, 170, 228, 286}) do
		local px, py = Map(cx, 75)
		GC.DrawRing(px, py, 54 * u, ringT, c, 44)
	end

	local dcx, dcy = Map(440, 75)
	local discR = 72 * u
	local breathe = 1 + math.sin(CurTime() * 1.2) * 0.012
	discR = discR * breathe
	GC.DrawGlowCircle(dcx, dcy, discR * 1.04, GC.WithAlpha(c, 60), discR * 0.5)
	GC.DrawFilledCircle(dcx, dcy, discR, c, 56)

	local sx, sy = self:LocalToScreen(0, 0)
	render.SetScissorRect(sx + dcx - discR, sy + dcy - discR, sx + dcx + discR, sy + dcy + discR, true)

	local drift = math.sin(CurTime() * 0.55) * 5 * u
	local stripeH = 7 * u

	surface.SetDrawColor(GC.colors.ink)

	for _, dy in ipairs({-48, -30, -12, 12, 30, 48}) do
		surface.DrawRect(dcx - discR, dcy + (dy + drift) * u - stripeH * 0.5, discR * 2, stripeH)
	end

	render.SetScissorRect(0, 0, 0, 0, false)

	local squeeze = 0.5 + math.abs(math.sin(CurTime() * 0.35)) * 0.5
	GC.StrokeClosed(
		EllipsePoly(dcx, dcy, discR * 0.28 * squeeze + discR * 0.06, discR * 0.72, 40),
		c,
		math.max(1, 4 * u)
	)
end

vgui.Register("ixGratuaLogo", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "color", "Color")
AccessorFunc(PANEL, "curveCount", "CurveCount")

function PANEL:Init()
	self:SetColor(ix.gratua.colors.red)
	self:SetCurveCount(5)
	self:SetMouseInputEnabled(false)
	self.seedOffset = (FrameNumber() or 0) % 7
end

local function Bezier(p0, p1, p2, p3, t)
	local mt = 1 - t
	local a, b, c, d = mt * mt * mt, 3 * mt * mt * t, 3 * mt * t * t, t * t * t

	return p0.x * a + p1.x * b + p2.x * c + p3.x * d,
		p0.y * a + p1.y * b + p2.y * c + p3.y * d
end

function PANEL:BuildCurves(w, h)
	self.curves = {}
	self.builtW, self.builtH = w, h

	local defs = {
		{
			{x = w, y = h * 0.11},
			{x = w * 0.59, y = h * 0.24},
			{x = w * 0.84, y = h * 0.52},
			{x = w * 0.45, y = h * 0.70}
		},
		{
			{x = w, y = h * 0.28},
			{x = w * 0.69, y = h * 0.39},
			{x = w * 0.77, y = h * 0.67},
			{x = w * 0.52, y = h}
		},
		{
			{x = w, y = h * 0.04},
			{x = w * 0.50, y = h * 0.33},
			{x = w * 0.92, y = h * 0.65},
			{x = w * 0.59, y = h}
		},
		{
			{x = w, y = h * 0.48},
			{x = w * 0.76, y = h * 0.56},
			{x = w * 0.82, y = h * 0.80},
			{x = w * 0.64, y = h}
		},
		{
			{x = w * 0.88, y = 0},
			{x = w * 0.64, y = h * 0.28},
			{x = w, y = h * 0.59},
			{x = w * 0.74, y = h}
		}
	}

	for i = 1, math.min(self:GetCurveCount(), #defs) do
		local d = defs[i]
		local pts = {}

		for s = 0, 36 do
			local px, py = Bezier(d[1], d[2], d[3], d[4], s / 36)
			pts[#pts + 1] = {x = px, y = py}
		end

		self.curves[#self.curves + 1] = {pts = pts, phase = i * 1.37}
	end
end

function PANEL:Paint(w, h)
	local GC = ix.gratua

	if (!self.curves or self.builtW != w or self.builtH != h) then
		self:BuildCurves(w, h)
	end

	local nx, ny = GC.CursorParallax()
	local ox, oy = nx * GC.Scale(14), ny * GC.Scale(10)
	local barT = math.max(1, GC.Scale(2.6))
	local base = self:GetColor()

	draw.NoTexture()

	for ci, curve in ipairs(self.curves) do
		local pulse = 0.5 + 0.2 * math.sin(CurTime() * 0.4 + curve.phase)
		surface.SetDrawColor(base.r, base.g, base.b, 255 * pulse * 0.62)

		local pts = curve.pts
		local depth = 0.6 + (ci % 3) * 0.2

		for i = 1, #pts - 1 do
			local ax, ay = pts[i].x + ox * depth, pts[i].y + oy * depth
			local bx, by = pts[i + 1].x + ox * depth, pts[i + 1].y + oy * depth
			local dx, dy = bx - ax, by - ay
			local len = math.sqrt(dx * dx + dy * dy)

			if (len > 0.5) then
				surface.DrawTexturedRectRotated(
					(ax + bx) * 0.5,
					(ay + by) * 0.5,
					len + barT,
					barT,
					-math.deg(math.atan2(dy, dx))
				)
			end
		end
	end
end

vgui.Register("ixGratuaGravityWell", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "color", "Color")

function PANEL:Init()
	self:SetColor(ix.gratua.colors.red)
	self:SetMouseInputEnabled(false)
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local color = self:GetColor()

	if (w <= 0 or h <= 0) then return end

	local chevW = GC.Scale(52)
	local chevGap = GC.Scale(9)
	local rowW = 6 * (chevW + chevGap)
	local stripGap = GC.Scale(30)
	local rowH = GC.Scale(38)
	local step = GC.Scale(56)
	local fit = math.min(1, w / (rowW + stripGap + step), h / rowH)

	chevW = chevW * fit
	chevGap = chevGap * fit
	step = step * fit

	GC.DrawChevronRow(0, h - rowH * fit, 6, chevGap, chevW, GC.Scale(34) * fit, color, function(i)
		local outline = (i % 2 == 1)
		return outline and "o" or "t", chevW, GC.Scale(outline and 26 or 34) * fit
	end)

	local stripX = (rowW + stripGap) * fit
	local stripH = GC.Scale(16) * fit
	surface.SetDrawColor(color)
	surface.DrawRect(stripX, h - stripH, w - stripX, stripH)

	local toothH = GC.Scale(11) * fit
	local toothW = math.min(w - stripX, math.max(1, GC.Scale(2) * fit))
	local px = stripX

	while (px < w) do
		surface.DrawRect(px, h - stripH - toothH, math.min(toothW, w - px), toothH)
		px = px + step
	end
end

vgui.Register("ixGratuaRailComb", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "color", "Color")
AccessorFunc(PANEL, "animated", "Animated", FORCE_BOOL)
AccessorFunc(PANEL, "waveSpeed", "WaveSpeed", FORCE_NUMBER)

local SCAN_HEIGHTS = {4, 7, 5, 22, 6, 4, 9, 6, 30, 5, 7, 4, 14, 6, 5, 8}

function PANEL:Init()
	self:SetColor(ix.gratua.colors.red)
	self:SetAnimated(true)
	self:SetWaveSpeed(2.6)
	self:SetMouseInputEnabled(false)
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local color = self:GetColor()
	local barW = math.max(1, GC.Scale(3))
	local step = barW + GC.Scale(6)
	local n = #SCAN_HEIGHTS
	local i, x = 0, 0
	local bAnim = self:GetAnimated()
	local t = SysTime() * self:GetWaveSpeed()

	while (x < w) do
		local v = SCAN_HEIGHTS[(i % n) + 1]
		local bh = v / 34 * h
		local a = (i % 9 == 0) and 255 or ((i % 3 == 0) and 178 or 102)

		if (bAnim) then
			bh = bh * (0.45 + 0.55 * (0.5 + 0.5 * math.sin(t + i * 0.45)))
		end

		surface.SetDrawColor(color.r, color.g, color.b, a)
		surface.DrawRect(x, h - bh, math.min(barW, w - x), bh)

		x = x + step
		i = i + 1
	end
end

vgui.Register("ixGratuaScanrail", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "color", "Color")
AccessorFunc(PANEL, "count", "Count")

function PANEL:Init()
	self:SetColor(ix.gratua.colors.red)
	self:SetCount(60)
	self:SetMouseInputEnabled(false)
	self.marks = {
		{0.01, "L-00"},
		{0.33, "L-17"},
		{0.66, "L-34"},
		{0.92, "L-50"}
	}
end

function PANEL:SetMarks(marks)
	self.marks = marks
	return self
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = self:GetColor()

	if (w <= 0 or h <= 0) then return end

	local labelH = math.min(GC.Scale(15), h * 0.5)
	local body = h - labelH
	local barH = math.min(GC.Scale(13), body * 0.6)

	GC.DrawPoly({
		{x = 0, y = labelH + barH * 0.35, u = 0, v = 0},
		{x = w, y = labelH,              u = 0, v = 0},
		{x = w, y = labelH + barH,       u = 0, v = 0},
		{x = 0, y = labelH + barH,       u = 0, v = 0}
	}, GC.WithAlpha(c, 235))

	local count = math.max(2, math.floor(self:GetCount()))
	local tickW = math.min(w, math.max(1, GC.Scale(2)))

	for i = 0, count - 1 do
		local big = (i % 10 == 0)
		local th = big and body or ((i % 5 == 0) and body * 0.62 or body * 0.4)
		local x = i / (count - 1) * (w - tickW)
		surface.SetDrawColor(GC.WithAlpha(c, big and 230 or 120))
		surface.DrawRect(x, h - th, tickW, th)
	end

	local font = GC.GetFont("aur", 12)
	local labelColor = GC.WithAlpha(GC.colors.redMid, 180)

	for i = 1, #self.marks do
		local m = self.marks[i]
		GC.DrawAurText(m[2], font, m[1] * w, 0, labelColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end
end

vgui.Register("ixGratuaRuler", PANEL, "Panel")

PANEL = {}

function PANEL:Init()
	local GC = ix.gratua

	self:SetMouseInputEnabled(false)

	self.tally = self:Add("ixGratuaTally")
	self.tally:SetFlicker(true)

	self.title = self:Add("ixGratuaLabel")
	self.title:SetPreset("dispGlow")
	self.title:SetTextSize(30)
	self.title:SetText(L("gcBrandName"))

	self.sub = self:Add("ixGratuaLabel")
	self.sub:SetPreset("aur")
	self.sub:SetTextSize(12)
	self.sub:SetText("CLAN ORDO TERMINAL")

	self.dots = self:Add("ixGratuaDotField")
end

function PANEL:SetTitle(text)
	self.title:SetText(text)
	self:InvalidateLayout()
	return self
end

function PANEL:SetSubtitle(text)
	self.sub:SetText(text)
	self:InvalidateLayout()
	return self
end

function PANEL:SetColor(color)
	self.tally:SetColor(color)
	return self
end

function PANEL:PerformLayout(w, h)
	local ss = ix.gratua.Scale
	local tallyW = ss(78)

	self.tally:SetPos(0, ss(2))
	self.tally:SetSize(tallyW, ss(72))

	local cx = tallyW + ss(20)
	self.title:SizeToContents()
	self.title:SetPos(cx, 0)

	self.sub:SizeToContents()
	self.sub:SetPos(cx, ss(36))

	self.dots:SetPos(cx, ss(52))
	self.dots:SetSize(ss(240), ss(20))
end

vgui.Register("ixGratuaSigil", PANEL, "Panel")
