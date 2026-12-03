local GC = ix.gratua

local CFG = {
	cols    = 5,
	rows    = 4,
	midRow  = 3,

	boards  = 3,
	time    = 46,

	boardGain  = 200,
	timeBonus  = 120,
	rankIdeal  = 3 * 6,
	rankSTime  = 14,
	rankATime  = 6,
	qBase      = 0.7,
	qSpan      = 0.3,

	tileMarginFrac = 0.05,
	tileMarginAdd  = 10,
	boardOffset    = 44,

	pipeThickOn  = 6,
	pipeThickOff = 5,
	hubRadOn     = 5,
	hubRadOff    = 4,
	hoverThick   = 2,

	srcOffset  = 22,
	srcLabelUp = 16,

	strataStep = 26
}

local COLS = CFG.cols
local ROWS = CFG.rows
local MID_ROW = CFG.midRow
local BOARDS = CFG.boards
local TIME = CFG.time
local TAU = math.pi * 2

local N = 1
local E = 2
local Sd = 4
local W = 8

local DECOY = {3, 6, 12, 9, 5, 10, 7, 14, 13, 11}

local function Dist(ax, ay, bx, by)
	return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

local function Line(x1, y1, x2, y2, thick, color)
	local dx, dy = x2 - x1, y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)
	if (len < 0.001) then return end

	local nx, ny = -dy / len * thick * 0.5, dx / len * thick * 0.5
	GC.DrawPoly({
		{x = x1 + nx, y = y1 + ny, u = 0, v = 0},
		{x = x2 + nx, y = y2 + ny, u = 0, v = 0},
		{x = x2 - nx, y = y2 - ny, u = 0, v = 0},
		{x = x1 - nx, y = y1 - ny, u = 0, v = 0}
	}, color)
end

local function RotMask(m, r)
	for _ = 1, (r % 4) do
		m = bit.band(bit.bor(bit.lshift(m, 1), bit.rshift(m, 3)), 15)
	end
	return m
end

local function Open(m, d)
	return bit.band(m, d) != 0
end

local PANEL = {}

local PHASE_TXT = {
	idle = "dlgpWaiting",
	route = "mgRouting",
	flow = "dlggFlow",
	done = "storyAdminFinishedCount"
}

function PANEL:Idx(x, y)
	return y * COLS + x + 1
end

function PANEL:Cell(x, y)
	return self.S.cells[self:Idx(x, y)]
end

function PANEL:Eff(c)
	return RotMask(c.base, c.rot)
end

function PANEL:OnBuild()
	self.S = {
		phase = "idle",
		cells = {},
		scrap = 0,
		boards = 0,
		rot = 0,
		t = 0,
		flow = 0,
		mx = -1,
		my = -1,
		pw = {},
		sparks = {}
	}
	self.lastThink = CurTime()

	self.titleP = self.content:Add("EditablePanel")
	self.titleP:Dock(TOP)
	self.titleP:SetTall(GC.Scale(92))
	self.titleP.Paint = function(_, w, h) self:PaintTitle(w, h) end

	self.actionP = self.content:Add("EditablePanel")
	self.actionP:Dock(BOTTOM)
	self.actionP:SetTall(GC.Scale(68))
	self.actionP:DockPadding(0, GC.Scale(6), 0, 0)
	self.actionP.Paint = function(_, w, h) self:PaintAction(w, h) end

	self.yieldP = self.content:Add("EditablePanel")
	self.yieldP:Dock(BOTTOM)
	self.yieldP:SetTall(GC.Scale(84))
	self.yieldP:DockMargin(0, GC.Scale(8), 0, GC.Scale(8))
	self.yieldP.Paint = function(_, w, h) self:PaintYield(w, h) end

	self.cycleP = self.content:Add("EditablePanel")
	self.cycleP:Dock(BOTTOM)
	self.cycleP:SetTall(GC.Scale(46))
	self.cycleP.Paint = function(_, w, h) self:PaintCycle(w, h) end

	self.scope = self.content:Add("EditablePanel")
	self.scope:Dock(FILL)
	self.scope:DockMargin(0, GC.Scale(8), 0, GC.Scale(8))
	self.scope:SetMouseInputEnabled(true)
	self.scope:SetCursor("hand")
	self.scope.Paint = function(_, w, h) self:RenderScope(w, h) end
	self.scope.PaintOver = function(_, w, h) self:RenderFlash(w, h) end
	self.scope.OnMousePressed = function(_, code) self:ScopePressed(code) end
	self.scope.OnCursorMoved = function(_, x, y) self:ScopeMoved(x, y) end

	self.startBtn = self.actionP:Add("ixGratuaButton")
	self.startBtn:SetActiveText(L("mgInitialise"))
	self.startBtn:SetButtonStyle("solid")
	self.startBtn:SetAccent(self.pal.main)
	self.startBtn:SetAccentHot(self.pal.hot)
	self.startBtn:SetTextSizeRef(26)
	self.startBtn:SetNotchRef(16)
	self.startBtn:Dock(FILL)
	self.startBtn.DoClick = function() self:StartRun() end

	local pal = self.pal
	self.C = {
		idleHint   = GC.WithAlpha(pal.mid, 150),
		srcDot     = GC.WithAlpha(pal.main, 230),
		label      = GC.WithAlpha(pal.mid, 200),
		sinkOff    = GC.WithAlpha(GC.colors.amber, 230),
		tileBorder = GC.WithAlpha(pal.mid, 46)
	}

	self:UpdateAction()
end

function PANEL:GenBoard()
	local S = self.S

	S.cells = {}
	for _ = 1, COLS * ROWS do
		S.cells[#S.cells + 1] = {
			base = DECOY[math.random(1, #DECOY)],
			rot = math.random(0, 3),
			path = false
		}
	end

	local x, y = 0, MID_ROW - 1
	local path = {{0, y}}
	for c = 0, COLS - 2 do
		local ny = (c == COLS - 2) and (MID_ROW - 1) or math.random(0, ROWS - 1)
		while (y != ny) do
			y = y + ((ny > y) and 1 or -1)
			path[#path + 1] = {x, y}
		end
		x = x + 1
		path[#path + 1] = {x, y}
	end

	local function DirTo(a, b)
		local dx, dy = b[1] - a[1], b[2] - a[2]

		if (dy == -1) then
			return N
		elseif (dy == 1) then
			return Sd
		elseif (dx == 1) then
			return E
		else
			return W
		end
	end

	for i = 1, #path do
		local cur = path[i]
		local c = self:Cell(cur[1], cur[2])
		local m = c.path and self:Eff(c) or 0
		if (i > 1) then
			m = bit.bor(m, DirTo(cur, path[i - 1]))
		end

		if (i < #path) then
			m = bit.bor(m, DirTo(cur, path[i + 1]))
		end
		c.base = m
		c.path = true
		c.rot = (1 + math.random(0, 2)) % 4
	end

	local srcC = self:Cell(0, MID_ROW - 1)
	srcC.base = bit.bor(srcC.base, W)

	local sinkC = self:Cell(COLS - 1, MID_ROW - 1)
	sinkC.base = bit.bor(sinkC.base, E)

	for _, p in ipairs(path) do
		local c = self:Cell(p[1], p[2])
		c.rot = (1 + math.random(0, 2)) % 4
	end

	S.flow = 0
end

function PANEL:Powered()
	local S = self.S
	local pw = {}
	for i = 1, COLS * ROWS do pw[i] = false end
	local q = {}

	if (Open(self:Eff(self:Cell(0, MID_ROW - 1)), W)) then
		pw[self:Idx(0, MID_ROW - 1)] = true
		q[#q + 1] = {0, MID_ROW - 1}
	end

	while (#q > 0) do
		local node = q[#q]
		q[#q] = nil
		local x, y = node[1], node[2]
		local m = self:Eff(self:Cell(x, y))

		local function TryNb(nx, ny, outDir, inDir)
			if (nx < 0 or ny < 0 or nx >= COLS or ny >= ROWS) then return end
			if (Open(m, outDir) and Open(self:Eff(self:Cell(nx, ny)), inDir) and !pw[self:Idx(nx, ny)]) then
				pw[self:Idx(nx, ny)] = true
				q[#q + 1] = {nx, ny}
			end
		end

		TryNb(x, y - 1, N, Sd)
		TryNb(x + 1, y, E, W)
		TryNb(x, y + 1, Sd, N)
		TryNb(x - 1, y, W, E)
	end

	S.pw = pw

	return pw[self:Idx(COLS - 1, MID_ROW - 1)] and Open(self:Eff(self:Cell(COLS - 1, MID_ROW - 1)), E)
end

function PANEL:Geo()
	local cw, ch = self.scope:GetWide(), self.scope:GetTall()
	local m = math.min(cw, ch) * CFG.tileMarginFrac + GC.Scale(CFG.tileMarginAdd)
	local aw = cw - m * 2 - GC.Scale(CFG.boardOffset)
	local ah = ch - m * 2
	local ts = math.min(aw / COLS, ah / ROWS)
	local gw, gh = ts * COLS, ts * ROWS
	local ox, oy = (cw - gw) / 2, (ch - gh) / 2

	return ts, ox, oy, gw, gh
end

function PANEL:StartRun()
	local S = self.S
	if (S.phase != "idle") then return end

	S.phase = "route"
	S.scrap, S.boards, S.rot, S.t = 0, 0, 0, 0
	self:GenBoard()
	self:Powered()
	self:UpdateAction()
end

function PANEL:UpdateAction()
	self.startBtn:SetVisible(self.S.phase == "idle")
end

function PANEL:Spark(x, y, vx, vy, life, color, sz)
	self.S.sparks[#self.S.sparks + 1] = {x = x, y = y, vx = vx, vy = vy, life = life, color = color, sz = sz}
end

function PANEL:RotateAt(x, y)
	if (x < 0 or y < 0 or x >= COLS or y >= ROWS) then return end
	local S = self.S
	local c = self:Cell(x, y)
	c.rot = (c.rot + 1) % 4
	S.rot = S.rot + 1

	local ts, ox, oy = self:Geo()
	local cx, cy = ox + (x + 0.5) * ts, oy + (y + 0.5) * ts
	for _ = 1, 3 do
		local a, sp = math.random() * TAU, math.random() * GC.Scale(60)
		self:Spark(cx, cy, math.cos(a) * sp, math.sin(a) * sp, 0.4,
			(math.random() > 0.5) and self.pal.hot or GC.colors.amber, GC.Scale(1.4))
	end

	if (self:Powered()) then
		self:BoardSolved()
	end
end

function PANEL:BoardSolved()
	local S = self.S
	S.phase = "flow"
	S.flow = 0

	local tb = math.max(0, math.Round((1 - (S.t / TIME)) * CFG.timeBonus))
	local gain = CFG.boardGain + tb
	S.scrap = S.scrap + gain
	S.boards = S.boards + 1

	self:Stamp(L("mgPoweredS", gain), "perfect")
	self:Flash("perfect")

	self.flowStart = CurTime()
end

function PANEL:Complete()
	local S = self.S
	if (S.phase == "done") then return end

	S.phase = "done"

	local left = math.max(0, TIME - S.t)

	local rank = "C"
	local ideal = CFG.rankIdeal
	if (S.boards >= BOARDS and S.rot <= ideal and left > CFG.rankSTime) then
		rank = "S"
	elseif (S.boards >= BOARDS and left > CFG.rankATime) then
		rank = "A"
	elseif (S.boards >= 2) then
		rank = "B"
	end

	local fail = S.boards < BOARDS

	local q = math.Clamp(S.boards / BOARDS, 0, 1)
	if (!fail) then
		q = math.Clamp(CFG.qBase + CFG.qSpan * (left / TIME), 0, 1)
	end

	self:Success({quality = q})
	self:UpdateAction()

	self:ShowResult({
		fail = fail,
		title = fail and L("mgGridDead") or L("mgGridPowered"),
		sub = fail and "GRID OFFLINE · PARTIAL HAUL" or "CIRCUITS ROUTED · HAUL SECURED",
		cap = fail and L("mgCycleExpiredPartialHaul") or L("mgBatchSecuredInTheHold"),
		bigValue = S.scrap,
		bigLabel = L("mgScrapUnits"),
		rows = {
			{k = L("mgCircuitsRouted"), v = S.boards.."/"..BOARDS, cls = "good"},
			{k = L("mgTotalRotations"), v = S.rot},
			{k = L("mgTimeLeft"), v = L("mgSs", string.format("%.1f", left)), cls = "bad"},
			{k = L("mgRoutingRank"), v = rank, cls = "rank"}
		},
		button = {
			label = L("mgTakeClose"),
			onClick = function()
				if (IsValid(self)) then
					self:Close()
				end
			end
		}
	})
end

function PANEL:Update(dt)
	local S = self.S
	if (S.phase != "route" and S.phase != "flow") then return end
	S.t = S.t + dt
	if (S.phase == "route" and (TIME - S.t) <= 0) then
		self:Complete()
	end
end

function PANEL:Stamp(text, cls)
	self.stampText = text
	self.stampCls = cls
	self.stampUntil = CurTime() + 0.6
end

function PANEL:Flash(kind)
	self.flashKind = kind
	self.flashUntil = CurTime() + 0.4
end

function PANEL:TileAt(x, y)
	local ts, ox, oy = self:Geo()
	return math.floor((x - ox) / ts), math.floor((y - oy) / ts)
end

function PANEL:ScopePressed(code)
	if (code != MOUSE_LEFT) then return end

	if (self.S.phase == "idle") then
		self:StartRun()
		return
	end

	if (self.S.phase != "route") then return end

	local mx, my = self.device:CursorIn(self.scope)
	local x, y = self:TileAt(mx, my)
	self:RotateAt(x, y)
end

function PANEL:ScopeMoved(x, y)
	if (self.S.phase == "route") then
		self.S.mx, self.S.my = self:TileAt(x, y)
	end
end

function PANEL:Think()
	if (!self.S) then return end
	local now = CurTime()
	local dt = math.min(now - (self.lastThink or now), 0.05)
	self.lastThink = now

	local S = self.S

	self:Update(dt)

	if (S.phase == "flow" and self.flowStart) then
		S.flow = math.min(1, S.flow + dt * (1 / 0.3))
		if (S.flow >= 1) then
			self.flowStart = nil
			if (S.boards >= BOARDS) then
				self:Complete()
			else
				S.phase = "route"
				self:GenBoard()
				self:Powered()
			end
		end
	end

	for i = #S.sparks, 1, -1 do
		local p = S.sparks[i]
		p.life = p.life - dt * 2
		if (p.life <= 0) then
			table.remove(S.sparks, i)
		else
			p.x = p.x + p.vx * dt
			p.y = p.y + p.vy * dt
			p.vx = p.vx * 0.9
			p.vy = p.vy * 0.9
		end
	end
end

function PANEL:RenderScope(w, h)
	if (!self.S) then return end
	local p, S, C = self.pal, self.S, self.C

	surface.SetDrawColor(p.mid.r, p.mid.g, p.mid.b, 16)
	local yy = 0
	while (yy < h) do
		surface.DrawRect(0, yy, w, 1)
		yy = yy + GC.Scale(CFG.strataStep)
	end

	if (S.phase == "idle") then
		draw.SimpleText(L("mgPressInitialiseRouteTheGrid"), GC.GetFont("label", 15), w * 0.5, h * 0.5,
			C.idleHint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		self:DrawSparks()
		return
	end

	local ts, ox, oy = self:Geo()
	local pw = S.pw or {}

	local sy = oy + (MID_ROW - 1 + 0.5) * ts
	GC.DrawFilledCircle(ox - GC.Scale(CFG.srcOffset), sy, GC.Scale(7), C.srcDot)
	draw.SimpleText(L("mgInput"), GC.GetFont("label", 9), ox - GC.Scale(CFG.srcOffset), sy - GC.Scale(CFG.srcLabelUp),
		C.label, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	local sinkOn = (S.phase == "flow")
		or (pw[self:Idx(COLS - 1, MID_ROW - 1)]
			and Open(self:Eff(self:Cell(COLS - 1, MID_ROW - 1)), E))
	GC.DrawFilledCircle(ox + ts * COLS + GC.Scale(CFG.srcOffset), sy, GC.Scale(7), sinkOn and p.hot or C.sinkOff)
	draw.SimpleText(
		L("mgOutput"),
		GC.GetFont("label", 9),
		ox + ts * COLS + GC.Scale(CFG.srcOffset),
		sy - GC.Scale(CFG.srcLabelUp),
		sinkOn and GC.WithAlpha(p.hot, 230) or C.label,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	for gy = 0, ROWS - 1 do
		for gx = 0, COLS - 1 do
			local c = self:Cell(gx, gy)
			local m = self:Eff(c)
			local cx, cy = ox + (gx + 0.5) * ts, oy + (gy + 0.5) * ts
			local on = pw[self:Idx(gx, gy)]

			GC.DrawNotchedBorder(ox + gx * ts + GC.Scale(3), oy + gy * ts + GC.Scale(3),
				ts - GC.Scale(6), ts - GC.Scale(6), C.tileBorder, 1)

			local col = on and p.hot or (c.path and p.mid or p.dim)
			local pipeCol = GC.WithAlpha(col, on and 242 or 128)
			local thick = on and GC.Scale(CFG.pipeThickOn) or GC.Scale(CFG.pipeThickOff)
			local half = ts * 0.5 - GC.Scale(3)
			if (Open(m, N)) then
				Line(cx, cy, cx, cy - half, thick, pipeCol)
			end

			if (Open(m, E)) then
				Line(cx, cy, cx + half, cy, thick, pipeCol)
			end

			if (Open(m, Sd)) then
				Line(cx, cy, cx, cy + half, thick, pipeCol)
			end

			if (Open(m, W)) then
				Line(cx, cy, cx - half, cy, thick, pipeCol)
			end

			GC.DrawFilledCircle(cx, cy, on and GC.Scale(CFG.hubRadOn) or GC.Scale(CFG.hubRadOff),
				on and p.hot or GC.WithAlpha(col, 178))

			if (gx == S.mx and gy == S.my and S.phase == "route") then
				GC.DrawNotchedBorder(ox + gx * ts + GC.Scale(3), oy + gy * ts + GC.Scale(3),
					ts - GC.Scale(6), ts - GC.Scale(6), GC.WithAlpha(p.hot, 153), GC.Scale(CFG.hoverThick))
			end
		end
	end

	self:DrawSparks()
	self:DrawStamp(w, h)
end

function PANEL:DrawSparks()
	for _, p in ipairs(self.S.sparks) do
		surface.SetDrawColor(p.color.r, p.color.g, p.color.b, 255 * math.Clamp(p.life * 2, 0, 1))
		surface.DrawRect(p.x - p.sz * 0.5, p.y - p.sz * 0.5, p.sz, p.sz)
	end
end

function PANEL:DrawStamp(w, h)
	if (!self.stampUntil or CurTime() > self.stampUntil) then return end

	local frac = (self.stampUntil - CurTime()) / 0.6
	local col = GC.colors.tx
	if (self.stampCls == "perfect") then
		col = self.pal.hot
	elseif (self.stampCls == "miss") then
		col = GC.colors.amber
	end

	local size = Lerp(math.Clamp(frac * 1.4, 0, 1), 26, 38)
	draw.SimpleText(self.stampText or "", GC.GetFont("disp", size), w * 0.5, h * 0.30,
		GC.WithAlpha(col, 255 * math.Clamp(frac * 2, 0, 1)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

function PANEL:RenderFlash(w, h)
	if (!self.flashUntil or CurTime() > self.flashUntil) then return end

	local frac = (self.flashUntil - CurTime()) / 0.4
	if (self.flashKind == "perfect") then
		surface.SetDrawColor(GC.WithAlpha(self.pal.hot, 50 * frac))
		surface.DrawRect(0, 0, w, h)
	elseif (self.flashKind == "danger") then
		surface.SetDrawColor(255, 65, 51, 70 * frac)
		surface.DrawRect(0, 0, w, h)
	elseif (self.flashKind == "good") then
		surface.SetDrawColor(GC.WithAlpha(self.pal.main, 26 * frac))
		surface.DrawRect(0, 0, w, h)
	end
end

function PANEL:PaintTitle(w, h)
	local p, S = self.pal, self.S

	GC.DrawGlowText(L("mgTrace"), GC.GetFont("disp", 48), GC.GetFont("disp", 48, 18), 0, GC.Scale(2),
		p.main, p.glow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	local sy = GC.Scale(56)
	surface.SetDrawColor(p.main)
	draw.NoTexture()
	surface.DrawTexturedRectRotated(GC.Scale(5), sy + GC.Scale(7), GC.Scale(9), GC.Scale(9), 45)

	GC.DrawText(L("mgGrid"), GC.GetFont("label", 15), GC.Scale(14), sy, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetFont(GC.GetFont("label", 15))
	local pw = surface.GetTextSize(L("mgGrid"))
	GC.DrawText(
		PHASE_TXT[S.phase] and L(PHASE_TXT[S.phase]) or "",
		GC.GetFont("label", 15),
		GC.Scale(14) + pw,
		sy,
		p.main,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	GC.DrawAurText(
		"ROUTE FLOW",
		GC.GetFont("aur", 11),
		w - GC.Scale(72),
		sy + GC.Scale(2),
		GC.WithAlpha(p.mid, 200),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)

	local bs = GC.Scale(56)
	local bx, by = w - bs, 0
	local notch = GC.Notch(GC.Scale(12), "trbl")
	GC.DrawNotchedRect(bx, by, bs, bs, GC.WithAlpha(p.main, 14), notch)
	GC.DrawNotchedBorder(bx, by, bs, bs, p.line, GC.Scale(2), notch)
	Line(bx + bs * 0.18, by + bs * 0.5, bx + bs * 0.42, by + bs * 0.5, GC.Scale(2.5), p.main)
	Line(bx + bs * 0.58, by + bs * 0.5, bx + bs * 0.82, by + bs * 0.5, GC.Scale(2.5), p.main)
	Line(bx + bs * 0.5, by + bs * 0.18, bx + bs * 0.5, by + bs * 0.42, GC.Scale(2.5), p.main)
	Line(bx + bs * 0.5, by + bs * 0.58, bx + bs * 0.5, by + bs * 0.82, GC.Scale(2.5), p.main)
	GC.DrawFilledCircle(bx + bs * 0.5, by + bs * 0.5, GC.Scale(2.6), p.main)
end

function PANEL:PaintCycle(w, h)
	local p, S = self.pal, self.S

	local left = math.Clamp((TIME - S.t) / TIME, 0, 1)
	local pct = math.Round(left * 100)

	GC.DrawText(L("mgCycle"), GC.GetFont("label", 13), 0, 0, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	GC.DrawAurText(
		"TIME",
		GC.GetFont("aur", 10),
		GC.Scale(70),
		GC.Scale(2),
		GC.WithAlpha(p.mid, 180),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local pctCol = (pct < 25) and GC.colors.amber or ((pct < 50) and GC.colors.tx or p.hot)
	GC.DrawText(pct.."%", GC.GetFont("disp", 20), w, 0, pctCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	local onCol = (left < 0.25) and GC.colors.amber or ((left < 0.5) and p.main or p.hot)
	GC.DrawMeter(0, GC.Scale(24), w, GC.Scale(14), 24, math.Round(left * 24), onCol, GC.WithAlpha(p.mid, 60), true)
end

function PANEL:PaintYield(w, h)
	local p, S = self.pal, self.S
	local gap = GC.Scale(12)
	local cellW = (w - gap * 2) / 3
	local notch = GC.Notch(GC.Scale(9), "tr")

	local function Cell(x, kColor, k, vText, vColor, vSize)
		GC.DrawNotchedRect(x, 0, cellW, h, GC.WithAlpha(p.main, 10), notch)
		GC.DrawNotchedBorder(x, 0, cellW, h, p.line, math.max(1, GC.Scale(1)), notch)

		surface.SetDrawColor(kColor)
		draw.NoTexture()
		surface.DrawTexturedRectRotated(x + GC.Scale(14), GC.Scale(16), GC.Scale(7), GC.Scale(7), 45)
		GC.DrawText(k, GC.GetFont("label", 11), x + GC.Scale(22), GC.Scale(11), kColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

		GC.DrawGlowText(vText, GC.GetFont("disp", vSize or 40), GC.GetFont("disp", vSize or 40, 12),
			x + GC.Scale(14), GC.Scale(30), vColor, GC.WithAlpha(vColor, 120), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end

	Cell(0, GC.colors.amber, L("mgScrap"), tostring(S.scrap), GC.colors.amber, 46)
	Cell(cellW + gap, p.main, L("mgCircuits"), S.boards.."/"..BOARDS, p.hot, 38)
	Cell((cellW + gap) * 2, GC.colors.txDim, L("mgRotations"), tostring(S.rot), GC.colors.tx, 38)
end

function PANEL:PaintAction(w, h)
	if (self.S.phase != "route") then return end

	local p = self.pal
	local chipW, chipH = GC.Scale(46), GC.Scale(26)
	local cy = h * 0.5

	GC.DrawNotchedRect(0, cy - chipH * 0.5, chipW, chipH, p.main, GC.Notch(GC.Scale(6), "trbl"))
	GC.DrawText(L("eventLmb"), GC.GetFont("disp", 15), chipW * 0.5, cy, GC.colors.ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	GC.DrawText(
		L("mgRotateNodeRotate"),
		GC.GetFont("label", 14),
		chipW + GC.Scale(12),
		cy,
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixGCMG_Trace", PANEL, "EditablePanel")
