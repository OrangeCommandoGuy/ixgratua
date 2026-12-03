local GC = ix.gratua

local PANEL = {}

local cos, sin, pi = math.cos, math.sin, math.pi
local clamp, floor, sqrt = math.Clamp, math.floor, math.sqrt

local CAM, FOCAL, TILT = 4.2, 3.4, 0.19
local SPIN_PERIOD = 34
local FLICK_RATE, FLICK_DEPTH = 0.10, 0.16
local SCAN_PERIOD, SCAN = 8.5, 0.5

local GRAV = {
	{1920, 120, 1300, 320, 1500, 700, 980, 980, 1},
	{1920, 360, 1400, 460, 1520, 820, 1080, 1080, 1},
	{1780, 0, 1200, 360, 1720, 760, 1180, 1080, 0.7},
	{0, 220, 520, 360, 360, 720, 900, 940, 1},
	{0, 520, 420, 600, 300, 900, 820, 1040, 0.7},
	{1920, 640, 1500, 720, 1560, 940, 1180, 1080, 1},
	{120, 0, 520, 300, 40, 660, 560, 1080, 0.6}
}

local CHATTER_TAGS = {"LINK", "SYNC", "GEOMETRY", "INTEGRITY", "SESSION"}
local NODE_BARS = {6, 11, 7, 16, 9, 5}
local VOID = Color(0, 0, 0, 255)

local function Tri(x)
	local f = x - floor(x)
	return f < 0.5 and f * 2 or 2 - f * 2
end

local function EaseIO(x)
	return x < 0.5 and 2 * x * x or 1 - ((-2 * x + 2) ^ 2) / 2
end

local function RotX(p, a)
	local c, s = cos(a), sin(a)
	return {p[1], p[2] * c - p[3] * s, p[2] * s + p[3] * c}
end

local function RotY(p, a)
	local c, s = cos(a), sin(a)
	return {p[1] * c + p[3] * s, p[2], -p[1] * s + p[3] * c}
end

local function RotZ(p, a)
	local c, s = cos(a), sin(a)
	return {p[1] * c - p[2] * s, p[1] * s + p[2] * c, p[3]}
end

local function LineQuad(x1, y1, x2, y2, t, color)
	local dx, dy = x2 - x1, y2 - y1
	local len = sqrt(dx * dx + dy * dy)
	if (len <= 0) then return end

	local nx, ny = -dy / len * t * 0.5, dx / len * t * 0.5
	GC.DrawPoly({
		{x = x1 - nx, y = y1 - ny, u = 0, v = 0},
		{x = x2 - nx, y = y2 - ny, u = 0, v = 0},
		{x = x2 + nx, y = y2 + ny, u = 0, v = 0},
		{x = x1 + nx, y = y1 + ny, u = 0, v = 0}
	}, color)
end

local gradTex = surface.GetTextureID("vgui/gradient-u")

local function LineQuadFade(x1, y1, x2, y2, t, color, v1, v2)
	local dx, dy = x2 - x1, y2 - y1
	local len = sqrt(dx * dx + dy * dy)
	if (len <= 0) then return end

	local nx, ny = -dy / len * t * 0.5, dx / len * t * 0.5
	surface.SetDrawColor(color.r, color.g, color.b, color.a or 255)
	surface.SetTexture(gradTex)
	surface.DrawPoly({
		{x = x1 - nx, y = y1 - ny, u = 0, v = v1},
		{x = x2 - nx, y = y2 - ny, u = 0.99, v = v2},
		{x = x2 + nx, y = y2 + ny, u = 0.99, v = v2},
		{x = x1 + nx, y = y1 + ny, u = 0, v = v1}
	})
end

local function DrawRadialFade(cx, cy, irx, iry, orx, ory, color, segs)
	segs = segs or 48
	surface.SetDrawColor(color.r, color.g, color.b, color.a or 255)

	local core = {}
	for i = 0, segs - 1 do
		local a = i / segs * pi * 2
		core[#core + 1] = {x = cx + cos(a) * irx, y = cy + sin(a) * iry, u = 0, v = 0}
	end

	draw.NoTexture()
	surface.DrawPoly(core)

	surface.SetTexture(gradTex)
	for i = 0, segs - 1 do
		local a0 = i / segs * pi * 2
		local a1 = (i + 1) / segs * pi * 2
		local c0, s0, c1, s1 = cos(a0), sin(a0), cos(a1), sin(a1)
		surface.DrawPoly({
			{x = cx + c0 * irx, y = cy + s0 * iry, u = 0, v = 0},
			{x = cx + c0 * orx, y = cy + s0 * ory, u = 0, v = 1},
			{x = cx + c1 * orx, y = cy + s1 * ory, u = 0.99, v = 1},
			{x = cx + c1 * irx, y = cy + s1 * iry, u = 0.99, v = 0}
		})
	end
end

local function DrawDiamond(cx, cy, size, color)
	draw.NoTexture()
	surface.SetDrawColor(color.r, color.g, color.b, color.a or 255)
	surface.DrawTexturedRectRotated(cx, cy, size, size, 45)
end

local function EllipseArc(cx, cy, rx, ry, t, color, segs)
	segs = segs or 48
	local px, py
	for i = 0, segs do
		local a = i / segs * pi * 2
		local x, y = cx + cos(a) * rx, cy + sin(a) * ry
		if (px) then
			LineQuad(px, py, x, y, t, color)
		end
		px, py = x, y
	end
end

local function PushNotchStencil(x, y, w, h, n)
	ix.gratua._stencilGuard = true

	render.ClearStencil()
	render.SetStencilEnable(true)
	render.SetStencilWriteMask(0xFF)
	render.SetStencilTestMask(0xFF)
	render.SetStencilReferenceValue(1)
	render.SetStencilCompareFunction(STENCIL_ALWAYS)
	render.SetStencilPassOperation(STENCIL_REPLACE)
	render.SetStencilFailOperation(STENCIL_KEEP)
	render.SetStencilZFailOperation(STENCIL_KEEP)

	render.OverrideColorWriteEnable(true, false)
	ix.gratua.DrawNotchedRect(x, y, w, h, color_white, n)
	render.OverrideColorWriteEnable(false, false)

	render.SetStencilCompareFunction(STENCIL_EQUAL)
	render.SetStencilPassOperation(STENCIL_KEEP)
end

local function PopStencil()
	ix.gratua._stencilGuard = nil
	render.SetStencilEnable(false)
end

local function Bezier(b, t)
	local mt = 1 - t
	local a1, a2, a3, a4 = mt ^ 3, 3 * mt * mt * t, 3 * mt * t * t, t ^ 3
	return b[1] * a1 + b[3] * a2 + b[5] * a3 + b[7] * a4,
		b[2] * a1 + b[4] * a2 + b[6] * a3 + b[8] * a4
end

local RING_R = 0.98
local RING_SEGS = 46
local RING_ORIS = {
	{rx = 0, rz = 0, spin = 0.16},
	{rx = 1.15, rz = 0.55, spin = -0.22},
	{rx = -0.75, rz = 1.25, spin = 0.19}
}
local OCTA_BASE = {{0, 1, 0}, {0, -1, 0}, {1, 0, 0}, {-1, 0, 0}, {0, 0, 1}, {0, 0, -1}}

local function GenRelic()
	local pts, edges, nodes, rings = {}, {}, {}, {}

	for _, o in ipairs(RING_ORIS) do
		local start = #pts
		rings[#rings + 1] = {
			start = start,
			spin = o.spin,
			cx1 = cos(o.rx),
			sx1 = sin(o.rx),
			cz = cos(o.rz),
			sz = sin(o.rz)
		}
		for i = 1, RING_SEGS do
			pts[#pts + 1] = {0, 0, 0}
		end
		for i = 0, RING_SEGS - 1 do
			edges[#edges + 1] = {a = start + i + 1, b = start + ((i + 1) % RING_SEGS) + 1, hot = false}
		end
	end

	for k = 0, 2 do
		nodes[#nodes + 1] = {orbit = k, pulse = false, r = 5}
	end

	local c = #pts
	for i = 1, 6 do
		pts[c + i] = {0, 0, 0}
	end

	for _, e in ipairs({{1, 3}, {1, 4}, {1, 5}, {1, 6}, {2, 3}, {2, 4}, {2, 5}, {2, 6}, {3, 5}, {5, 4}, {4, 6}, {6, 3}}) do
		edges[#edges + 1] = {a = c + e[1], b = c + e[2], hot = true}
	end

	nodes[#nodes + 1] = {i = c + 1, pulse = true, r = 7}

	return pts, edges, nodes, rings, c
end

local function EdgeFar(a, b)
	return a.d > b.d
end

function PANEL:Init()
	if (ix.gui.loading) then
		ix.gui.loading:Remove()
	end
	ix.gui.loading = self

	self:SetSize(ScrW(), ScrH())
	self:SetAlpha(0)
	self:AlphaTo(255, 0.6)
	self:MakePopup()
	self:SetCursor("hand")

	self.state = "loading"
	self.startAt = CurTime()
	self.chatterIdx = 1
	self.chatterAt = CurTime()
	self.flickVal, self.flickUntil = 1, 0
end

function PANEL:Build(opts)
	if (isstring(opts)) then
		opts = {accent = opts}
	end
	opts = istable(opts) and opts or {}

	self.accentKey = opts.accent or "red"
	self.session = opts.session or "ACT I"

	local pts, edges, nodes, rings, octaStart = GenRelic()
	self.pts, self.nodes, self.rings, self.octaStart = pts, nodes, rings, octaStart
	self.rotBuf = {}
	for i = 1, #pts do
		self.rotBuf[i] = {0, 0, 0}
	end

	self.normEdges, self.hotEdges = {}, {}
	for _, e in ipairs(edges) do
		local list = e.hot and self.hotEdges or self.normEdges
		list[#list + 1] = e
	end

	self.chatter = {}
	for i = 1, 5 do
		self.chatter[i] = {L("loadChatter"..i), CHATTER_TAGS[i]}
	end
end

function PANEL:RefMap()
	local w, h = self:GetSize()
	local sc = math.min(w / 1920, h / 1080)
	return sc, (w - 1920 * sc) * 0.5, (h - 1080 * sc) * 0.5
end

function PANEL:SetReady()
	if (self.state != "loading") then return end
	self.state = "ready"
	self.readyAt = CurTime()
end

function PANEL:Continue()
	if (self.state != "ready") then return end
	self.state = "entering"
	self.enterAt = CurTime()

	ix.gratua.PlayPress()
	netstream.Start("ixLoadDone")
	self:AlphaTo(0, 0.5, 0.25, function() self:Remove() end)
end

function PANEL:OnMousePressed()
	self:Continue()
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE or key == KEY_TAB) then return end
	self:Continue()
end

function PANEL:OnRemove()
	if (ix.gui.loading == self) then
		ix.gui.loading = nil
	end
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(0, 0, 0, 255)
	surface.DrawRect(0, 0, w, h)

	if (!GC or !self.pts) then return end

	local c = GC.colors
	local acc = GC.Accent(self.accentKey or "red")
	local acMain = acc.main
	local acHot = GC.LerpColor(0.35, acMain, color_white)
	local t = CurTime() - self.startAt

	local sc, ox, oy = self:RefMap()
	local function X(rx)
		return ox + rx * sc
	end

	local function Y(ry)
		return oy + ry * sc
	end

	local function S(rp)
		return rp * sc
	end

	local nx, ny = GC.CursorParallax()

	self:PaintGrav(t, X, Y, S, acMain, nx * S(24), ny * S(16))

	DrawRadialFade(X(960) + nx * S(9), Y(480) + ny * S(7), S(490), S(410), S(760), S(640), VOID, 48)

	if (RNDX) then
		local pulse = 0.7 + 0.3 * math.abs(sin(t * pi / 6.5))
		GC.DrawGlow(X(370) + nx * S(18), Y(-93) + ny * S(12), S(1180), S(1180), GC.WithAlpha(acMain, 12 * pulse), S(320))
	end

	self:PaintHolo(t, X, Y, S, acMain, acHot, c, nx * S(9), ny * S(7))

	local rollY = -260 + ((t % 9) / 9) * 1340
	GC.DrawGradient(X(0), Y(rollY), S(1920), S(110), GC.WithAlpha(acMain, 10), true)
	GC.DrawGradient(X(0), Y(rollY + 110), S(1920), S(110), GC.WithAlpha(acMain, 10), false)

	GC.DrawScanlines(0, 0, w, h, 22)

	local fgx, fgy = -nx * S(5), -ny * S(4)
	local function FX(rx)
		return X(rx) + fgx
	end

	local function FY(ry)
		return Y(ry) + fgy
	end

	GC.DrawBrackets(
		X(40) + fgx,
		Y(40) + fgy,
		S(1840),
		S(1000),
		S(48),
		math.max(1, S(3)),
		GC.WithAlpha(acMain, 97),
		"all",
		0
	)

	self:PaintBrand(FX, FY, S, acMain, c)

	self:PaintSession(t, FX, FY, S, acMain, acc, c)

	self:PaintFooter(t, FX, FY, S, acMain, c)

	if (self.state == "loading") then
		self:PaintSpool(t, 1, 0, FX, FY, S, acMain, acHot, acc, c)
	else
		local rt = CurTime() - (self.readyAt or 0)
		local spoolA = 1 - clamp(rt / 0.45, 0, 1)
		if (spoolA > 0) then
			self:PaintSpool(t, spoolA, 10 * (1 - spoolA), FX, FY, S, acMain, acHot, acc, c)
		end

		local f = clamp((rt - 0.34) / 0.55, 0, 1)
		local ease = 1 - (1 - f) ^ 2
		if (self.state == "entering") then
			ease = ease * (1 - clamp((CurTime() - self.enterAt) / 0.3, 0, 1))
		end

		if (ease > 0) then
			self:PaintReady(t, ease, FX, FY, S, acMain, acc, c)
		end
	end

	if (self.state == "entering") then
		local f = clamp((CurTime() - self.enterAt) / 0.62, 0, 1)
		local a = f < 0.2 and f / 0.2 or math.max(0, 1 - (f - 0.2) / 0.8)
		if (RNDX and a > 0) then
			GC.DrawGlow(X(460), Y(40), S(1000), S(1000), GC.WithAlpha(acMain, 45 * a), S(340))
		end

		surface.SetDrawColor(acMain.r, acMain.g, acMain.b, 16 * a)
		surface.DrawRect(0, 0, w, h)
	end
end

function PANEL:PaintGrav(t, X, Y, S, acMain, pox, poy)
	local f = EaseIO(Tri(t / 136))
	local dx, dy = -16 * f, 12 * f
	local scale = 1.03 + 0.04 * f
	local thick = math.max(1, S(2))
	local acHot = GC.LerpColor(0.35, acMain, color_white)

	for gi, b in ipairs(GRAV) do
		local col = GC.WithAlpha(acMain, 40 * b[9])
		local function Map(bt)
			local bx, by = Bezier(b, bt)
			return X((bx - 960) * scale + 960 + dx) + pox, Y((by - 540) * scale + 540 + dy) + poy
		end

		local px, py
		for i = 0, 34 do
			local x, y = Map(i / 34)
			if (px) then
				LineQuad(px, py, x, y, thick, col)
			end
			px, py = x, y
		end

		local gt = (t * 0.05 + gi * 0.37) % 1
		local gCol = GC.WithAlpha(acHot, 150 * b[9])
		local gThick = math.max(1, S(2.6))
		px, py = nil, nil
		for j = -3, 3 do
			local x, y = Map(clamp(gt + j * 0.011, 0, 1))
			if (px) then
				local v1 = math.abs((j - 1) / 3)
				local v2 = math.abs(j / 3)
				LineQuadFade(px, py, x, y, gThick, gCol, v1, v2)
			end
			px, py = x, y
		end
	end
end

function PANEL:PaintBase(t, cx, cyB, S, acMain, acHot, gAlpha)
	local thick = math.max(1, S(1.4))
	for k, rr in ipairs({0.10, 0.19, 0.30, 0.42}) do
		local rx = rr * S(1060)
		EllipseArc(cx, cyB, rx, rx * 0.26, thick, ix.gratua.WithAlpha(acMain, 255 * gAlpha * (0.34 - k * 0.04)), 42)
	end

	local orx = 0.42 * S(1060)
	local ory = orx * 0.26
	for i = 0, 47 do
		local a = i / 48 * pi * 2
		local big = i % 6 == 0
		local r0 = big and 0.96 or 0.985
		LineQuad(
			cx + cos(a) * orx * r0,
			cyB + sin(a) * ory * r0,
			cx + cos(a) * orx,
			cyB + sin(a) * ory,
			math.max(1, S(big and 1.8 or 1)),
			ix.gratua.WithAlpha(acMain, 255 * gAlpha * (big and 0.42 or 0.24))
		)
	end

	local sw = t * 0.5
	LineQuadFade(
		cx,
		cyB,
		cx + cos(sw) * orx,
		cyB + sin(sw) * ory,
		math.max(1, S(2)),
		ix.gratua.WithAlpha(acHot, 128 * gAlpha),
		0,
		1
	)

	local ef = (t / 2.8) % 1
	EllipseArc(
		cx,
		cyB,
		ef * orx,
		ef * ory,
		math.max(1, S(1.6)),
		ix.gratua.WithAlpha(acHot, 90 * gAlpha * (1 - ef)),
		36
	)

	local es = S(6)
	local pulse = 0.7 + 0.25 * sin(t * 2)
	DrawDiamond(cx, cyB, es * 2.6, ix.gratua.WithAlpha(acHot, 60 * gAlpha * pulse))
	DrawDiamond(cx, cyB, es, ix.gratua.WithAlpha(acHot, 255 * gAlpha * pulse))
end

function PANEL:PaintHolo(t, X, Y, S, acMain, acHot, c, pox, poy)
	local dt = FrameTime()
	local cx, cy, cyBase = X(960) + pox, Y(391) + poy, Y(725) + poy
	local PX = S(1060) * 0.315

	if (t > self.flickUntil and math.Rand(0, 1) < FLICK_RATE * dt) then
		self.flickUntil = t + math.Rand(0.05, 0.18)
		self.flickVal = 1 - FLICK_DEPTH * math.Rand(0.5, 1)
	end

	if (t > self.flickUntil) then
		self.flickVal = Lerp(clamp(dt * 10, 0, 1), self.flickVal, 1)
	end

	local gAlpha = self.flickVal * (1 - 0.03 * sin(t * 6.3))

	self:PaintBase(t, cx, cyBase, S, acMain, acHot, gAlpha)

	for _, ring in ipairs(self.rings) do
		local spin = t * ring.spin
		for i = 0, RING_SEGS - 1 do
			local th = i / RING_SEGS * pi * 2 + spin
			local bx, by = cos(th) * RING_R, sin(th) * RING_R
			local ry = by * ring.cx1
			local p = self.pts[ring.start + i + 1]
			p[1] = bx * ring.cz - ry * ring.sz
			p[2] = bx * ring.sz + ry * ring.cz
			p[3] = by * ring.sx1
		end
	end

	local octaScale = 0.30 * (1 + 0.08 * sin(t * 1.7))
	for i, b in ipairs(OCTA_BASE) do
		local p = RotZ(RotY({b[1] * octaScale, b[2] * octaScale, b[3] * octaScale}, t * 0.4), t * 0.23)
		local o = self.pts[self.octaStart + i]
		o[1], o[2], o[3] = p[1], p[2], p[3]
	end

	local yaw = t * pi * 2 / SPIN_PERIOD
	local buf = self.rotBuf
	local minD, maxD = math.huge, -math.huge

	for i, pt in ipairs(self.pts) do
		local p = RotX(RotY(pt, yaw), TILT)
		local depth = CAM - p[3]
		local s = FOCAL / depth
		local o = buf[i]
		o[1] = cx + p[1] * s * PX
		o[2] = cy - p[2] * s * PX
		o[3] = depth
		if (depth < minD) then
			minD = depth
		end
		if (depth > maxD) then
			maxD = depth
		end
	end

	local dRange = math.max(0.001, maxD - minD)
	local ratio = FOCAL / CAM
	local objTop, objBot = cy - 1.25 * PX * ratio, cy + 1.15 * PX * ratio
	local scanY = Lerp((t % SCAN_PERIOD) / SCAN_PERIOD, objBot, objTop)
	local scanBand = S(46)

	for _, e in ipairs(self.normEdges) do
		e.d = (buf[e.a][3] + buf[e.b][3]) * 0.5
	end
	table.sort(self.normEdges, EdgeFar)

	local thick = math.max(1, S(1.35))
	for _, e in ipairs(self.normEdges) do
		local p, q = buf[e.a], buf[e.b]
		local a = Lerp(clamp((e.d - minD) / dRange, 0, 1), 1, 0.14) * gAlpha
		local near = 1 - clamp(math.abs((p[2] + q[2]) * 0.5 - scanY) / scanBand, 0, 1)
		local col = near > 0.05 and acHot or acMain
		a = clamp(a + near * 0.5 * (0.4 + SCAN * 0.6), 0, 1)
		LineQuad(p[1], p[2], q[1], q[2], thick, ix.gratua.WithAlpha(col, 255 * a))
	end

	local halfW = PX * 0.62
	local scanCol = ix.gratua.WithAlpha(acHot, 255 * gAlpha * (0.34 + SCAN * 0.3))
	local scanT = math.max(1, S(1.6))
	LineQuadFade(cx - halfW, scanY, cx, scanY, scanT, scanCol, 1, 0)
	LineQuadFade(cx, scanY, cx + halfW, scanY, scanT, scanCol, 0, 1)

	local hotThick = math.max(1, S(2.5))
	for _, e in ipairs(self.hotEdges) do
		local p, q = buf[e.a], buf[e.b]
		local a = clamp(Lerp(clamp(((p[3] + q[3]) * 0.5 - minD) / dRange, 0, 1), 1, 0.14) * gAlpha * 1.15, 0, 1)
		LineQuad(p[1], p[2], q[1], q[2], hotThick * 2.6, ix.gratua.WithAlpha(acHot, 60 * a))
		LineQuad(p[1], p[2], q[1], q[2], hotThick, ix.gratua.WithAlpha(acHot, 255 * a))
	end

	for _, n in ipairs(self.nodes) do
		local sx, sy, dep
		if (n.i) then
			sx, sy, dep = buf[n.i][1], buf[n.i][2], buf[n.i][3]
		else
			local th = n.orbit / 3 * pi * 2 + t * 0.35
			local p = RotX(RotY({cos(th) * RING_R, sin(th) * RING_R, 0}, yaw), TILT)
			dep = CAM - p[3]
			local s = FOCAL / dep
			sx, sy = cx + p[1] * s * PX, cy - p[2] * s * PX
		end

		local pulse = n.pulse and (0.7 + 0.3 * sin(t * 3)) or 1
		local depA = Lerp(clamp((dep - minD) / dRange, 0, 1), 1, 0.14)
		local r = S(n.r) * (0.85 + 0.4 * (1 - clamp((dep - minD) / dRange, 0, 1)))
		DrawDiamond(sx, sy, r * 4.4, ix.gratua.WithAlpha(acHot, 45 * depA * gAlpha * pulse))
		DrawDiamond(sx, sy, r * 2, ix.gratua.WithAlpha(acHot, 255 * depA * gAlpha * pulse))
	end
end

function PANEL:PaintBrand(X, Y, S, acMain, c)
	local bx, by = 64, 52

	ix.gratua.DrawRing(X(bx + 20), Y(by + 26), S(17), math.max(1, S(2.4)), acMain, 32)
	ix.gratua.DrawRing(X(bx + 41), Y(by + 26), S(17), math.max(1, S(2.4)), acMain, 32)
	ix.gratua.DrawFilledCircle(X(bx + 90), Y(by + 26), S(24), acMain)

	surface.SetDrawColor(c.ink)
	for _, sy in ipairs({9.5, 16.5, 23.5, 30.5, 37.5}) do
		surface.DrawRect(X(bx + 66), Y(by + sy), S(48), math.max(1, S(2.8)))
	end
	EllipseArc(X(bx + 90), Y(by + 26), S(7), S(17), math.max(1, S(2.2)), acMain, 26)

	ix.gratua.DrawText("GRA'TUA CUUN", ix.gratua.GetFont("disp", 32), X(204), Y(48), acMain, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	ix.gratua.DrawAurText(
		"CRY'ESH NAASADE · CHAPTER ONE",
		ix.gratua.GetFont("aur", 13),
		X(204),
		Y(87),
		ix.gratua.WithAlpha(acMain, 153),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
end

function PANEL:PaintSession(t, X, Y, S, acMain, acc, c)
	local rx = X(1856)
	local font = ix.gratua.GetFont("cond", 17)
	local session = self.session or "UNSPECIFIED"

	surface.SetFont(font)
	local vw = surface.GetTextSize(session)
	ix.gratua.DrawText(session, font, rx, Y(56), c.tx, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	local label = L("loadSession")
	local lw = surface.GetTextSize(label)
	ix.gratua.DrawText(label, font, rx - vw - S(8), Y(56), c.txDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	local pulse = 0.45 + 0.55 * math.abs(sin(t * 1.75))
	DrawDiamond(rx - vw - lw - S(23), Y(66), S(9), ix.gratua.WithAlpha(acMain, 255 * pulse))

	ix.gratua.DrawAurText(
		"BUILD "..(Schema and Schema.version or "1.4.2").." · STABLE",
		ix.gratua.GetFont("aur", 13),
		rx,
		Y(82),
		ix.gratua.WithAlpha(acMain, 140),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
end

function PANEL:PaintFooter(t, X, Y, S, acMain, c)
	ix.gratua.DrawAurText(
		"NU KYR'ADYC · NU KYRAMUD · NU TRACINYA",
		ix.gratua.GetFont("aur", 15),
		X(64),
		Y(1014),
		ix.gratua.WithAlpha(acMain, 107),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local font = ix.gratua.GetFont("cond", 15)
	local label = L("loadNode")
	surface.SetFont(font)
	local lw = surface.GetTextSize(label)
	ix.gratua.DrawText(label, font, X(1856), Y(1019), c.txDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	surface.SetDrawColor(ix.gratua.WithAlpha(acMain, 153))
	local bx = X(1856) - lw - S(12) - S(37)
	for i, bh in ipairs(NODE_BARS) do
		local live = bh * (0.65 + 0.35 * math.abs(sin(t * 2.1 + i * 1.3)))
		surface.DrawRect(bx + (i - 1) * S(7), Y(1035) - S(live), math.max(1, S(2)), S(live))
	end
end

function PANEL:PaintSpool(t, alpha, offY, X, Y, S, acMain, acHot, acc, c)
	local a255 = 255 * alpha

	local titleFont = GC.GetFont("disp", 32)
	local title = L("loadTitle")
	surface.SetFont(titleFont)
	local tw = surface.GetTextSize(title)
	local aurFont = GC.GetFont("aur", 15)
	local aw = GC.AurTextSize("LOADING", aurFont)
	local total = S(26) + S(18) + tw + S(18) + aw
	local left = X(960) - total * 0.5
	local headY = Y(878 + offY)

	local rcx, rcy = left + S(13), headY
	GC.DrawRing(rcx, rcy, S(10.5), math.max(1, S(2)), GC.WithAlpha(acc.dim, a255), 26)
	local a0 = math.rad((t * 220) % 360)
	for i = 0, 7 do
		local f0, f1 = a0 + i / 8 * pi * 0.5, a0 + (i + 1) / 8 * pi * 0.5
		LineQuad(
			rcx + cos(f0) * S(10.5),
			rcy + sin(f0) * S(10.5),
			rcx + cos(f1) * S(10.5),
			rcy + sin(f1) * S(10.5),
			math.max(1, S(2.6)),
			GC.WithAlpha(acMain, a255)
		)
	end

	GC.DrawGlowText(
		title,
		titleFont,
		GC.GetFont("disp", 32, 6),
		left + S(44),
		headY - S(16),
		GC.WithAlpha(acMain, a255),
		GC.WithAlpha(acc.glow, 140 * alpha),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	GC.DrawAurText(
		"LOADING",
		aurFont,
		left + S(44) + tw + S(18),
		headY - S(7),
		GC.WithAlpha(acMain, 140 * alpha),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local trX, trY, trW, trH = X(650), Y(910 + offY), S(620), S(16)
	local n = GC.Notch(S(10), "tr bl")

	PushNotchStencil(trX, trY, trW, trH, n)
	GC.DrawNotchedRect(trX, trY, trW, trH, GC.WithAlpha(acMain, 26 * alpha), n)

	local shuttleW = trW * 0.26
	local sx = trX + EaseIO(Tri(t / 1.9)) * (trW - shuttleW)
	for i = 0, 11 do
		local f0 = i / 12
		local fa = sin((f0 + 1 / 24) * pi)
		local col = GC.LerpColor(math.max(0, 1 - math.abs(f0 + 1 / 24 - 0.5) * 3.6), acMain, acHot)
		surface.SetDrawColor(col.r, col.g, col.b, 230 * fa * alpha)
		surface.DrawRect(sx + shuttleW * f0, trY, shuttleW / 12 + 1, trH)
	end

	surface.SetDrawColor(GC.WithAlpha(c.ink, 230 * alpha))
	local segX = trX + S(3)
	while (segX < trX + trW - S(3)) do
		surface.DrawRect(segX + S(24), trY + S(3), S(3), trH - S(6))
		segX = segX + S(27)
	end
	PopStencil()

	GC.DrawNotchedBorder(trX, trY, trW, trH, GC.WithAlpha(acc.dim, a255), math.max(1, S(2)), n)

	if (self.state == "loading" and t - self.chatterAt > 1.9) then
		self.chatterAt = t
		self.chatterIdx = self.chatterIdx % 5 + 1
	end

	local subA = clamp((t - self.chatterAt) / 0.16, 0, 1) * alpha
	local pair = self.chatter[self.chatterIdx]
	local subFont = GC.GetFont("cond", 15)
	surface.SetFont(subFont)
	local mw = surface.GetTextSize(pair[1].." ")
	local tagW = surface.GetTextSize("· "..pair[2])
	local subX = X(960) - (mw + tagW) * 0.5
	GC.DrawText(
		pair[1].." ",
		subFont,
		subX,
		Y(946 + offY),
		GC.WithAlpha(c.txFaint, 255 * subA),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	GC.DrawText(
		"· "..pair[2],
		subFont,
		subX + mw,
		Y(946 + offY),
		GC.WithAlpha(acMain, 217 * subA),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
end

function PANEL:PaintReady(t, ease, X, Y, S, acMain, acc, c)
	local a255 = 255 * ease
	local offY = 14 * (1 - ease)

	local badgeFont = ix.gratua.GetFont("cond", 15)
	local badge = L("loadReadyBadge")
	surface.SetFont(badgeFont)
	local bw = surface.GetTextSize(badge)
	local bx = X(960) - (bw + S(19)) * 0.5
	local pulse = 0.45 + 0.55 * math.abs(sin(t * 2))
	DrawDiamond(bx + S(4.5), Y(852 + offY) + S(8), S(9), ix.gratua.WithAlpha(color_white, a255 * pulse))
	ix.gratua.DrawText(
		badge,
		badgeFont,
		bx + S(19),
		Y(852 + offY),
		ix.gratua.WithAlpha(c.tx, a255),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local ktFont = ix.gratua.GetFont("disp", 34)
	local s1, sEm, s2 = L("loadPress1").." ", L("loadPressEm"), " "..L("loadPress2")
	surface.SetFont(ktFont)
	local w1, wEm, w2 = surface.GetTextSize(s1), surface.GetTextSize(sEm), surface.GetTextSize(s2)
	local textW = w1 + wEm + w2

	local plateW = S(16) + S(14) + S(16) + textW + S(30)
	local plateH = S(60)
	local px, py = X(960) - plateW * 0.5, Y(882 + offY)
	local kp = 0.5 + 0.5 * sin(t * pi * 2 / 2.1)
	local n = ix.gratua.Notch(S(16), "tr bl")

	ix.gratua.DrawNotchedRect(px, py, plateW, plateH, ix.gratua.WithAlpha(acMain, 26 * ease), n)

	ix.gratua.DrawInsetGlow(px, py, plateW, plateH, ix.gratua.WithAlpha(acMain, 30 * kp * ease), S(22), n)

	local borderColor = ix.gratua.LerpColor(kp, acc.dim, acMain)
	ix.gratua.DrawNotchedBorder(px, py, plateW, plateH, ix.gratua.WithAlpha(borderColor, a255), math.max(1, S(2)), n)

	DrawDiamond(px + S(16) + S(7), py + plateH * 0.5, S(14), ix.gratua.WithAlpha(acMain, a255))
	local tx = px + S(16) + S(14) + S(16)
	local ty = py + plateH * 0.5
	ix.gratua.DrawText(s1, ktFont, tx, ty, ix.gratua.WithAlpha(c.tx, a255), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	ix.gratua.DrawText(sEm, ktFont, tx + w1, ty, ix.gratua.WithAlpha(acMain, a255), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	ix.gratua.DrawText(s2, ktFont, tx + w1 + wEm, ty, ix.gratua.WithAlpha(c.tx, a255), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	ix.gratua.DrawAurText(
		"PRESS ANY KEY",
		ix.gratua.GetFont("aur", 16),
		X(960),
		Y(960 + offY),
		ix.gratua.WithAlpha(acMain, 153 * ease),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)
end

PANEL.curMul = 0
PANEL.wishMul = 3
PANEL.nextVarChange = 0

PANEL.vhsX = 0.001
PANEL.vhsY = 0.001
PANEL.videoGlitch = 0.04

function PANEL:PaintOver(w, h)
	local GC = ix.gratua
	local factor = (self:GetAlpha() / 255)

	render.DrawMercFisheye(-0.05 * factor)
	render.DrawMercChromaticAberration(0.02 * factor, true)
	render.DrawMercVHS1(self.vhsX * factor, self.vhsY * factor)

	if (GC.DrawNotchedScanlinesOpts) then
		GC.DrawNotchedScanlinesOpts(0, 0, w, h, false, {
			color = Color(22, 21, 21, 100),
			gap = GC.Scale(4),
			sweepColor = GC.WithAlpha(GC.Accent("red").main, 2)
		})
	end

	if (self.nextVarChange < CurTime()) then
		self.wishMul = math.random(1, 3)
		self.nextVarChange = CurTime() + 0.2
	end

	self.curMul = GC.Approach(self.curMul, self.wishMul, 3)

	DrawBloom(0.65, self.curMul * factor, self.curMul * factor, self.curMul * factor, self.curMul * factor, 1, 1, 1, 1)

	render.DrawMercFilmGrain(3, 2, 0.1 * factor, 0, 0.7)
end

vgui.Register("ixLoadingScreen", PANEL, "EditablePanel")
