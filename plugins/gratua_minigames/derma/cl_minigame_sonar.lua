local GC = ix.gratua

local CFG = {
	NCACHE   = 5,
	COST     = 28,
	RECHARGE = 24,
	EXTRACT_R = 26,
	TIME     = 34,

	CACHE_SEP    = 54,
	SPAWN_MARGIN = 30,

	REVEAL_THRESHOLD = 0.2,
	REVEAL_DECAY     = 0.30,

	RANK_S_PINGS = 3,
	RANK_A_PINGS = 5,
	RANK_B_FOUND = 4,

	EXTRACT_GAIN   = 110,
	EXTRACT_BASE_W = 0.55,
	EXTRACT_REV_W  = 0.45,

	EXTRACT_SPARKS    = 8,
	EXTRACT_SPARK_SP  = 90,
	PING_SPARKS       = 3,
	PING_SPARK_SP     = 60,

	FIELD_MARGIN_F = 0.07,
	FIELD_MARGIN_P = 16,
	GRID_STEP      = 34,
	MAXR_FACTOR    = 0.82,
	PING_EXPAND    = 1.25,

	WAVE_THICK_OUTER = 2,
	WAVE_THICK_INNER = 1,
	CACHE_GLOW = 12,
	DIAMOND    = 5,
	CURSOR_ARM = 10
}

local NCACHE = CFG.NCACHE
local COST = CFG.COST
local RECHARGE = CFG.RECHARGE
local EXTRACT_R = CFG.EXTRACT_R
local TIME = CFG.TIME
local TAU = math.pi * 2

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

local function Ring(cx, cy, r, thick, color, segs)
	if (r <= 0) then return end
	GC.DrawRing(cx, cy, r, thick, color, segs or 64)
end

local function Diamond(cx, cy, r, fill, stroke, thick)
	local poly = {
		{x = cx, y = cy - r, u = 0, v = 0},
		{x = cx + r, y = cy, u = 0, v = 0},
		{x = cx, y = cy + r, u = 0, v = 0},
		{x = cx - r, y = cy, u = 0, v = 0}
	}
	if (fill) then
		GC.DrawPoly(poly, fill)
	end

	if (stroke) then
		thick = thick or math.max(1, GC.Scale(1.5))
		Line(cx, cy - r, cx + r, cy, thick, stroke)
		Line(cx + r, cy, cx, cy + r, thick, stroke)
		Line(cx, cy + r, cx - r, cy, thick, stroke)
		Line(cx - r, cy, cx, cy - r, thick, stroke)
	end
end

local PANEL = {}

local PHASE_TXT = {
	idle = "dlgpWaiting",
	survey = "gcSearchLbl",
	wait = "mgGathering",
	done = "storyAdminFinishedCount"
}

function PANEL:OnBuild()
	self.S = {
		phase = "idle",
		caches = {},
		pings = {},
		energy = 100,
		pingN = 0,
		scrap = 0,
		found = 0,
		t = 0,
		cursor = nil,
		sparks = {}
	}
	self.PA = {x = 0, y = 0, w = 0, h = 0}
	self.lastThink = CurTime()

	local pal = self.pal
	self.C = {
		fieldBorder = GC.WithAlpha(pal.mid, 56),
		idleHint    = GC.WithAlpha(pal.mid, 150),
		cacheGone   = GC.WithAlpha(pal.mid, 128),
		counter     = GC.WithAlpha(pal.mid, 178)
	}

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

	self.energyP = self.content:Add("EditablePanel")
	self.energyP:Dock(BOTTOM)
	self.energyP:SetTall(GC.Scale(72))
	self.energyP.Paint = function(_, w, h) self:PaintEnergy(w, h) end

	self.scope = self.content:Add("EditablePanel")
	self.scope:Dock(FILL)
	self.scope:DockMargin(0, GC.Scale(8), 0, GC.Scale(8))
	self.scope:SetMouseInputEnabled(true)
	self.scope:SetCursor("crosshair")
	self.scope.Paint = function(_, w, h) self:RenderScope(w, h) end
	self.scope.PaintOver = function(_, w, h) self:RenderFlash(w, h) end
	self.scope.PerformLayout = function() self:LayoutScope() end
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
	self.startBtn.DoClick = function() self:StartSurvey() end

	self:LayoutScope()
	self:UpdateAction()
end

function PANEL:LayoutScope()
	local w, h = self.scope:GetWide(), self.scope:GetTall()
	local m = math.min(w, h) * CFG.FIELD_MARGIN_F + GC.Scale(CFG.FIELD_MARGIN_P)
	self.PA = {x = m, y = m, w = w - m * 2, h = h - m * 2}
end

function PANEL:MaxR()
	local w, h = self.scope:GetWide(), self.scope:GetTall()
	return math.sqrt(w * w + h * h) * CFG.MAXR_FACTOR
end

function PANEL:Place()
	local p = self.PA
	local S = self.S
	S.caches = {}

	local tries = 0
	while (#S.caches < NCACHE and tries < 400) do
		tries = tries + 1
		local x = math.Rand(p.x + GC.Scale(CFG.SPAWN_MARGIN), p.x + p.w - GC.Scale(CFG.SPAWN_MARGIN))
		local y = math.Rand(p.y + GC.Scale(CFG.SPAWN_MARGIN), p.y + p.h - GC.Scale(CFG.SPAWN_MARGIN))

		local ok = true
		for _, c in ipairs(S.caches) do
			if (Dist(c.x, c.y, x, y) <= GC.Scale(CFG.CACHE_SEP)) then
				ok = false

				break
			end
		end

		if (ok) then
			S.caches[#S.caches + 1] = {x = x, y = y, reveal = 0, extracted = false}
		end
	end
end

function PANEL:StartSurvey()
	local S = self.S
	if (S.phase != "idle" and S.phase != "done") then return end

	self:LayoutScope()
	S.phase = "survey"
	S.pings = {}
	S.energy = 100
	S.pingN = 0
	S.scrap = 0
	S.found = 0
	S.t = 0
	S.cursor = nil
	self:Place()
	self:UpdateAction()
end

function PANEL:UpdateAction()
	self.startBtn:SetVisible(self.S.phase == "idle")
end

function PANEL:Spark(x, y, vx, vy, life, color, sz)
	self.S.sparks[#self.S.sparks + 1] = {x = x, y = y, vx = vx, vy = vy, life = life, color = color, sz = sz}
end

function PANEL:PingAt(x, y)
	local S = self.S
	if (S.energy < COST) then
		self:Stamp(L("mgNoPower"), "miss")
		return
	end

	S.energy = S.energy - COST
	S.pingN = S.pingN + 1
	S.pings[#S.pings + 1] = {x = x, y = y, r = 0}

	for _ = 1, CFG.PING_SPARKS do
		local a, sp = math.random() * TAU, math.random() * GC.Scale(CFG.PING_SPARK_SP)
		self:Spark(x, y, math.cos(a) * sp, math.sin(a) * sp, 0.4, self.pal.main, GC.Scale(1.4))
	end
end

function PANEL:TryExtract(x, y)
	local S = self.S
	local hit, hd = nil, 1e9
	for _, c in ipairs(S.caches) do
		if (!c.extracted and c.reveal >= CFG.REVEAL_THRESHOLD) then
			local d = Dist(c.x, c.y, x, y)
			if (d < GC.Scale(EXTRACT_R) and d < hd) then
				hd = d
				hit = c
			end
		end
	end

	if (hit) then
		hit.extracted = true
		local gain = math.Round(CFG.EXTRACT_GAIN * (CFG.EXTRACT_BASE_W + CFG.EXTRACT_REV_W * hit.reveal))
		S.scrap = S.scrap + gain
		S.found = S.found + 1

		self:Stamp("+"..gain, "perfect")
		self:Flash("perfect")

		for _ = 1, CFG.EXTRACT_SPARKS do
			local a, sp = math.random() * TAU, math.random() * GC.Scale(CFG.EXTRACT_SPARK_SP)
			self:Spark(hit.x, hit.y, math.cos(a) * sp, math.sin(a) * sp, 0.5,
				(math.random() > 0.5) and self.pal.hot or GC.colors.amber, GC.Scale(1.6))
		end

		if (S.found >= NCACHE) then
			S.phase = "wait"
			timer.Simple(0.5, function()
				if (IsValid(self)) then
					self:Complete()
				end
			end)
		end

		return true
	end

	return false
end

function PANEL:Complete()
	local S = self.S
	if (S.phase == "done") then return end

	S.phase = "done"

	local eff = (S.pingN > 0) and math.Clamp(S.found / S.pingN, 0, 1) or 0

	local rank = "C"
	if (S.found == NCACHE and S.pingN <= CFG.RANK_S_PINGS) then
		rank = "S"
	elseif (S.found == NCACHE and S.pingN <= CFG.RANK_A_PINGS) then
		rank = "A"
	elseif (S.found >= CFG.RANK_B_FOUND) then
		rank = "B"
	end

	local fail = S.found < 3

	self:Success({quality = eff})
	self:UpdateAction()

	self:ShowResult({
		fail = fail,
		title = fail and L("mgPlotLost") or L("mgPlotWorkedOut"),
		sub = fail and "SECTOR LOST · PARTIAL HAUL" or "CACHES RECOVERED · HAUL SECURED",
		cap = fail and L("mgCachesSankIntoTheGround") or L("mgBatchSecuredInTheHold"),
		bigValue = S.scrap,
		bigLabel = L("mgScrapUnits"),
		rows = {
			{k = L("mgCachesFound"), v = S.found.."/"..NCACHE, cls = "good"},
			{k = L("mgPingsSpent"), v = S.pingN},
			{k = L("mgEfficiency"), v = math.Round(eff * 100).."%", cls = "bad"},
			{k = L("mgSearchRank"), v = rank, cls = "rank"}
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

function PANEL:Stamp(text, cls)
	self.stampText = text
	self.stampCls = cls
	self.stampUntil = CurTime() + 0.6
end

function PANEL:Flash(kind)
	self.flashKind = kind
	self.flashUntil = CurTime() + 0.4
end

function PANEL:ScopePressed(code)
	if (code != MOUSE_LEFT) then return end

	if (self.S.phase == "idle") then
		self:StartSurvey()
		return
	end

	if (self.S.phase != "survey") then return end

	local x, y = self.device:CursorIn(self.scope)
	self.S.cursor = {x, y}

	if (!self:TryExtract(x, y)) then
		self:PingAt(x, y)
	end
end

function PANEL:ScopeMoved(x, y)
	if (self.S.phase == "survey") then
		self.S.cursor = {x, y}
	end
end

function PANEL:Think()
	if (!self.S) then return end
	local now = CurTime()
	local dt = math.min(now - (self.lastThink or now), 0.05)
	self.lastThink = now

	local S = self.S

	for i = #S.sparks, 1, -1 do
		local pp = S.sparks[i]
		pp.life = pp.life - dt * 2
		if (pp.life <= 0) then
			table.remove(S.sparks, i)
		else
			pp.x = pp.x + pp.vx * dt
			pp.y = pp.y + pp.vy * dt
			pp.vx = pp.vx * 0.9
			pp.vy = pp.vy * 0.9
		end
	end

	if (S.phase != "survey") then return end

	S.t = S.t + dt
	S.energy = math.Clamp(S.energy + RECHARGE * dt, 0, 100)

	local mr = self:MaxR()
	for i = #S.pings, 1, -1 do
		local pg = S.pings[i]
		pg.r = pg.r + mr / CFG.PING_EXPAND * dt

		for _, c in ipairs(S.caches) do
			if (!c.extracted and math.abs(pg.r - Dist(c.x, c.y, pg.x, pg.y)) < GC.Scale(10)) then
				c.reveal = 1
			end
		end

		if (pg.r > mr) then
			table.remove(S.pings, i)
		end
	end

	for _, c in ipairs(S.caches) do
		if (!c.extracted and c.reveal > 0) then
			c.reveal = math.Clamp(c.reveal - dt * CFG.REVEAL_DECAY, 0, 1)
		end
	end

	if (TIME - S.t <= 0) then
		self:Complete()
	end
end

function PANEL:RenderScope(w, h)
	if (!self.S) then return end
	local p, S, PA = self.pal, self.S, self.PA

	surface.SetDrawColor(p.main.r, p.main.g, p.main.b, 16)
	local step = GC.Scale(CFG.GRID_STEP)
	local gx = PA.x
	while (gx <= PA.x + PA.w) do
		surface.DrawRect(gx, PA.y, 1, PA.h)
		gx = gx + step
	end

	local gy = PA.y
	while (gy <= PA.y + PA.h) do
		surface.DrawRect(PA.x, gy, PA.w, 1)
		gy = gy + step
	end

	GC.DrawNotchedBorder(PA.x, PA.y, PA.w, PA.h, self.C.fieldBorder, math.max(1, GC.Scale(1)), nil)

	if (S.phase == "idle") then
		draw.SimpleText(L("mgPressInitialiseStartSearch"), GC.GetFont("label", 15), w * 0.5, h * 0.5,
			self.C.idleHint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		self:DrawSparks()
		return
	end

	local mr = self:MaxR()

	for _, pg in ipairs(S.pings) do
		local a = math.Clamp(1 - pg.r / mr, 0, 1)
		Ring(pg.x, pg.y, pg.r, math.max(1, GC.Scale(CFG.WAVE_THICK_OUTER)), GC.WithAlpha(p.main, 255 * a * 0.7))
		Ring(pg.x, pg.y, pg.r * 0.7, math.max(1, GC.Scale(CFG.WAVE_THICK_INNER)), GC.WithAlpha(p.hot, 255 * a * 0.4))
		GC.DrawFilledCircle(pg.x, pg.y, GC.Scale(2), GC.WithAlpha(p.main, 255 * a * 0.5))
	end

	for _, c in ipairs(S.caches) do
		if (c.extracted) then
			Diamond(c.x, c.y, GC.Scale(CFG.DIAMOND), nil, self.C.cacheGone, math.max(1, GC.Scale(1.5)))
			Ring(c.x, c.y, GC.Scale(11), math.max(1, GC.Scale(1.5)), self.C.cacheGone)
		elseif (c.reveal > 0) then
			local a = c.reveal
			GC.DrawGlowCircle(c.x, c.y, GC.Scale(CFG.CACHE_GLOW) * a, GC.WithAlpha(p.hot, 255 * a))
			Diamond(c.x, c.y, GC.Scale(CFG.DIAMOND), GC.WithAlpha(p.hot, 255 * a), nil)
			local bs = GC.Scale(10)
			GC.DrawNotchedBorder(
				c.x - bs,
				c.y - bs,
				bs * 2,
				bs * 2,
				GC.WithAlpha(p.hot, 255 * a * 0.9),
				math.max(1, GC.Scale(1.5)),
				nil
			)
			if (a > 0.5) then
				draw.SimpleText(L("mgCache"), GC.GetFont("label", 10), c.x + GC.Scale(14), c.y, GC.WithAlpha(p.hot, 255 * a),
					TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
			end
		end
	end

	if (S.cursor) then
		local cx, cy = S.cursor[1], S.cursor[2]
		local r = GC.Scale(CFG.CURSOR_ARM)
		surface.SetDrawColor(p.main.r, p.main.g, p.main.b, 128)
		surface.DrawRect(cx - r, cy, r * 2, 1)
		surface.DrawRect(cx, cy - r, 1, r * 2)
	end

	draw.SimpleText(L("mgSSCaches", S.found, NCACHE), GC.GetFont("label", 11), PA.x + GC.Scale(6), PA.y + GC.Scale(14),
		self.C.counter, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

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

	GC.DrawGlowText(L("mgSonar"), GC.GetFont("disp", 48), GC.GetFont("disp", 48, 18), 0, GC.Scale(2),
		p.main, p.glow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	local sy = GC.Scale(56)
	surface.SetDrawColor(p.main)
	draw.NoTexture()
	surface.DrawTexturedRectRotated(GC.Scale(5), sy + GC.Scale(7), GC.Scale(9), GC.Scale(9), 45)

	GC.DrawText(L("mgGround"), GC.GetFont("label", 15), GC.Scale(14), sy, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetFont(GC.GetFont("label", 15))
	local pw = surface.GetTextSize(L("mgGround"))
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
		"ECHO SURVEY",
		GC.GetFont("aur", 11),
		w - GC.Scale(72),
		sy + GC.Scale(2),
		GC.WithAlpha(p.mid, 200),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)

	local warn = (S.phase == "survey" and (TIME - S.t) < 8)
	local badge = warn and GC.colors.amber or p.main
	local bs = GC.Scale(56)
	local bx, by = w - bs, 0
	local notch = GC.Notch(GC.Scale(12), "trbl")
	GC.DrawNotchedRect(bx, by, bs, bs, GC.WithAlpha(badge, 14), notch)
	GC.DrawNotchedBorder(bx, by, bs, bs, GC.WithAlpha(badge, 90), GC.Scale(2), notch)
	GC.DrawRing(bx + bs * 0.5, by + bs * 0.5, GC.Scale(13), GC.Scale(2), GC.WithAlpha(badge, 200))
	GC.DrawFilledCircle(bx + bs * 0.5, by + bs * 0.5, GC.Scale(3.5), badge)
end

function PANEL:PaintEnergy(w, h)
	local p, S = self.pal, self.S

	local e = math.Round(S.energy)
	local lo = e < COST

	GC.DrawText(L("mgPingEnergy"), GC.GetFont("label", 13), 0, 0, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	GC.DrawAurText(
		"PING ENERGY",
		GC.GetFont("aur", 10),
		GC.Scale(150),
		GC.Scale(2),
		GC.WithAlpha(p.mid, 180),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local pctCol = lo and GC.colors.amber or p.hot
	GC.DrawText(e.."%", GC.GetFont("disp", 20), w, 0, pctCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	local fill = math.Round(S.energy / 100 * 24)
	local onCol = lo and GC.colors.amber or p.main
	GC.DrawMeter(0, GC.Scale(22), w, GC.Scale(14), 24, fill, onCol, GC.WithAlpha(p.mid, 60), true)

	local cy = GC.Scale(46)
	GC.DrawText(L("mgCycleTime"), GC.GetFont("label", 11), 0, cy, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	local barX = GC.Scale(120)
	local barW = w - barX
	local barH = GC.Scale(12)
	local frac = math.Clamp((TIME - S.t) / TIME, 0, 1)
	surface.SetDrawColor(0, 0, 0, 120)
	surface.DrawRect(barX, cy, barW, barH)
	local timeCol = (frac < 0.25) and GC.colors.amber or p.main
	surface.SetDrawColor(timeCol)
	surface.DrawRect(barX, cy, barW * frac, barH)
	GC.DrawNotchedBorder(barX, cy, barW, barH, GC.WithAlpha(p.line, 200), math.max(1, GC.Scale(1)), nil)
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
	Cell(cellW + gap, p.main, L("mgCaches"), S.found.."/"..NCACHE, p.hot, 38)
	Cell((cellW + gap) * 2, GC.colors.txDim, L("mgPings"), tostring(S.pingN), GC.colors.tx, 38)
end

function PANEL:PaintAction(w, h)
	if (self.S.phase != "survey") then return end

	local p = self.pal
	local chipW, chipH = GC.Scale(46), GC.Scale(26)
	local cy = h * 0.5

	GC.DrawNotchedRect(0, cy - chipH * 0.5, chipW, chipH, p.main, GC.Notch(GC.Scale(6), "trbl"))
	GC.DrawText(L("eventLmb"), GC.GetFont("disp", 15), chipW * 0.5, cy, GC.colors.ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	GC.DrawText(
		L("mgPingSweep"),
		GC.GetFont("label", 14),
		chipW + GC.Scale(12),
		cy,
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	local x2 = w * 0.5 + GC.Scale(10)
	GC.DrawNotchedRect(x2, cy - chipH * 0.5, chipW + GC.Scale(8), chipH, GC.WithAlpha(p.hot, 40), GC.Notch(GC.Scale(6), "trbl"))
	GC.DrawText(
		L("mgClick"),
		GC.GetFont("disp", 15),
		x2 + (chipW + GC.Scale(8)) * 0.5,
		cy,
		p.hot,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
	GC.DrawText(
		L("mgTakeExtract"),
		GC.GetFont("label", 14),
		x2 + chipW + GC.Scale(20),
		cy,
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixGCMG_Sonar", PANEL, "EditablePanel")
