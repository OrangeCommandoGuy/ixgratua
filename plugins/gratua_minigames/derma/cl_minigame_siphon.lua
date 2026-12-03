local GC = ix.gratua

local TAU = math.pi * 2

local HEAT_LO = Color(98, 222, 54)
local HEAT_MID = GC.colors.amber
local HEAT_HI = Color(255, 65, 51)

local CFG = {
	CORE0  = 100,
	DRAIN  = 15,
	P_SAFE = 8,
	P_BAD  = 24,
	VENT   = 28,
	VALUE  = 6.5,
	SAFE   = 0.16,

	NEEDLE_FREQ1 = 2.1,
	NEEDLE_FREQ2 = 3.7,
	NEEDLE_FREQ3 = 1.3,
	NEEDLE_AMP_BASE = 0.06,
	NEEDLE_AMP_PRES = 0.32,
	NEEDLE_EASE  = 9,

	RANK_S_MAX = 70,
	RANK_A_MAX = 88,
	QUALITY_PEAK = 0.4,
	RUPTURE_PENALTY = 0.55,

	BAND_MARGIN_FRAC = 0.07,
	BAND_MARGIN_PAD  = 14,
	BAND_W_MAX = 120,
	BAND_W_FRAC = 0.22,

	CORE_RING_MAX = 40,
	CORE_RING_FRAC = 0.09,

	NEEDLE_THICK = 3,
	ARROW_OFF_X1 = 12,
	ARROW_OFF_X2 = 22,
	ARROW_OFF_Y  = 5,

	PART_SIZE = 1.5,

	HP_BORDER = 6,
	HP_PULSE  = 12,

	STRATA_STEP = 26
}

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

local PANEL = {}

local PHASE_TXT = {
	idle = "dlgpWaiting",
	siphon = "mgDrain",
	rupt = "mgRupture",
	done = "storyAdminFinishedCount"
}

function PANEL:OnBuild()
	self.S = {
		phase = "idle",
		core = CFG.CORE0,
		pres = 0,
		scrap = 0,
		peak = 0,
		siphon = false,
		needle = 0.5,
		target = 0.5,
		noise = 0,
		rupt = false,
		parts = {},
		t = 0,
		sparks = {}
	}
	self.B = {x = 0, top = 0, bot = 0, h = 0, w = 0, cx = 0}
	self.lastThink = CurTime()

	local pal = self.pal
	self.C = {
		idleHint  = GC.WithAlpha(pal.mid, 150),
		ringDim   = GC.WithAlpha(pal.mid, 46),
		arcLit    = GC.WithAlpha(pal.main, 217),
		coreLbl   = GC.WithAlpha(pal.mid, 204),
		coreVal   = GC.WithAlpha(pal.hot, 230),
		bandFrame = GC.WithAlpha(pal.mid, 77),
		safeLbl   = GC.WithAlpha(pal.main, 64),
		siphonLbl = GC.WithAlpha(pal.hot, 204)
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

	self.presP = self.content:Add("EditablePanel")
	self.presP:Dock(BOTTOM)
	self.presP:SetTall(GC.Scale(48))
	self.presP.Paint = function(_, w, h) self:PaintPressure(w, h) end

	self.scope = self.content:Add("EditablePanel")
	self.scope:Dock(FILL)
	self.scope:DockMargin(0, GC.Scale(8), 0, GC.Scale(8))
	self.scope:SetMouseInputEnabled(true)
	self.scope:SetCursor("crosshair")
	self.scope.Paint = function(_, w, h) self:RenderScope(w, h) end
	self.scope.PaintOver = function(_, w, h) self:RenderFlash(w, h) end
	self.scope.PerformLayout = function() self:LayoutBand() end
	self.scope.OnMousePressed = function(_, code) self:ScopePressed(code) end
	self.scope.OnMouseReleased = function() self:ScopeReleased() end

	self.startBtn = self.actionP:Add("ixGratuaButton")
	self.startBtn:SetActiveText(L("mgInitialise"))
	self.startBtn:SetButtonStyle("solid")
	self.startBtn:SetAccent(self.pal.main)
	self.startBtn:SetAccentHot(self.pal.hot)
	self.startBtn:SetTextSizeRef(26)
	self.startBtn:SetNotchRef(16)
	self.startBtn:Dock(FILL)
	self.startBtn.DoClick = function() self:StartSiphon() end

	self:LayoutBand()
	self:UpdateAction()
end

function PANEL:LayoutBand()
	local w, h = self.scope:GetWide(), self.scope:GetTall()
	if (w <= 0 or h <= 0) then return end

	local m = math.min(w, h) * CFG.BAND_MARGIN_FRAC + GC.Scale(CFG.BAND_MARGIN_PAD)
	local bh = h - m * 2
	self.B = {
		x = w * 0.5,
		top = m,
		bot = m + bh,
		h = bh,
		w = math.min(GC.Scale(CFG.BAND_W_MAX), w * CFG.BAND_W_FRAC),
		cx = w * 0.5
	}
end

function PANEL:StartSiphon()
	local S = self.S
	if (S.phase != "idle") then return end

	S.phase = "siphon"
	S.core, S.pres, S.scrap, S.peak = CFG.CORE0, 0, 0, 0
	S.siphon, S.needle, S.target = false, 0.5, 0.5
	S.noise, S.rupt = 0, false
	S.parts = {}
	S.t = 0
	self:UpdateAction()
end

function PANEL:UpdateAction()
	self.startBtn:SetVisible(self.S.phase == "idle")
end

function PANEL:Spark(x, y, vx, vy, life, color, sz)
	self.S.sparks[#self.S.sparks + 1] = {x = x, y = y, vx = vx, vy = vy, life = life, color = color, sz = sz}
end

function PANEL:Update(dt)
	local S = self.S
	if (S.phase != "siphon") then return end
	S.t = S.t + dt

	S.noise = S.noise + dt * (2 + S.pres * 0.05)
	local instab = (math.sin(S.noise * CFG.NEEDLE_FREQ1) * 0.5 + math.sin(S.noise * CFG.NEEDLE_FREQ2 + 1) * 0.3
		+ math.sin(S.noise * CFG.NEEDLE_FREQ3) * 0.2) * (CFG.NEEDLE_AMP_BASE + S.pres / 100 * CFG.NEEDLE_AMP_PRES)
	local want = math.Clamp(S.target + instab, 0.04, 0.96)
	S.needle = Lerp(math.Clamp(dt * CFG.NEEDLE_EASE, 0, 1), S.needle, want)

	local inSafe = math.abs(S.needle - 0.5) < CFG.SAFE

	if (S.siphon and S.core > 0) then
		local d = CFG.DRAIN * (inSafe and 1 or 0.45) * dt
		local got = math.min(d, S.core)
		S.core = S.core - got
		S.scrap = S.scrap + math.Round(got * CFG.VALUE)
		S.pres = math.Clamp(S.pres + (inSafe and CFG.P_SAFE or CFG.P_BAD) * dt, 0, 100)

		if (math.random() < 0.5) then
			local B = self.B
			self:Spark(
				B.cx + (math.random() - 0.5) * B.w * 0.6,
				Lerp(S.needle, B.top, B.bot),
				0, -GC.Scale(40) - math.random() * GC.Scale(40),
				0.7, self.pal.hot, GC.Scale(3)
			)
		end
	else
		S.pres = math.Clamp(S.pres - CFG.VENT * dt, 0, 100)
	end

	S.peak = math.max(S.peak, S.pres)

	if (S.pres >= 100) then
		self:Rupture()
	elseif (S.core <= 0) then
		self:Complete(true)
	end
end

function PANEL:Rupture()
	local S = self.S
	if (S.phase != "siphon") then return end

	S.rupt = true
	S.scrap = math.Round(S.scrap * CFG.RUPTURE_PENALTY)
	self:Stamp(L("mgCoreRupture"), "miss")
	self:Flash("danger")
	S.phase = "rupt"

	local B = self.B
	for _ = 1, 26 do
		local a, sp = math.random() * TAU, math.random() * GC.Scale(160)
		self:Spark(B.cx, Lerp(S.needle, B.top, B.bot), math.cos(a) * sp, math.sin(a) * sp,
			0.6, (math.random() > 0.5) and HEAT_HI or HEAT_MID, GC.Scale(2.4))
	end

	timer.Simple(0.36, function()
		if (IsValid(self)) then
			self:Complete(false)
		end
	end)
end

function PANEL:Complete(win)
	local S = self.S
	if (S.phase == "done") then return end

	S.phase = "done"
	S.siphon = false

	local drained = math.Round((1 - S.core / CFG.CORE0) * 100)

	local rank = "C"
	if (win and S.peak < CFG.RANK_S_MAX) then
		rank = "S"
	elseif (win and S.peak < CFG.RANK_A_MAX) then
		rank = "A"
	elseif (win) then
		rank = "B"
	else
		rank = "F"
	end

	local q = math.Clamp((drained / 100) * (1 - S.peak / 100 * CFG.QUALITY_PEAK), 0, 1)
	if (!win) then
		q = q * 0.4
	end
	q = math.Clamp(q, 0, 1)

	self:Success({quality = q})
	self:UpdateAction()

	self:ShowResult({
		fail = !win,
		title = win and L("mgCoreDrained") or L("mgCoreRuptured"),
		sub = win and "CORE DRAINED · HAUL SECURED" or "CORE RUPTURED · HAUL LOST",
		cap = win and L("mgBatchSecuredInTheHold") or L("mgShellBreachedPartialHaul"),
		bigValue = S.scrap,
		bigLabel = L("mgScrapUnits"),
		rows = {
			{k = L("mgCoreSiphoned"), v = drained.."%", cls = "good"},
			{k = L("mgPeakPressure"), v = math.Round(S.peak).."%"},
			{k = L("mgRupture"), v = S.rupt and L("gcYes") or L("gcNo"), cls = S.rupt and "bad" or "good"},
			{k = L("mgDrainRank"), v = rank, cls = "rank"}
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

function PANEL:Steer(y)
	local B = self.B
	if (B.h <= 0) then return end
	self.S.target = math.Clamp((y - B.top) / B.h, 0, 1)
end

function PANEL:ScopePressed(code)
	if (code != MOUSE_LEFT) then return end

	if (self.S.phase == "idle") then
		self:StartSiphon()
		return
	end

	if (self.S.phase != "siphon") then return end

	self.S.siphon = true
	local _, y = self.device:CursorIn(self.scope)
	self:Steer(y)
	self.scope:MouseCapture(true)
end

function PANEL:ScopeReleased()
	self.S.siphon = false
	self.scope:MouseCapture(false)
end

function PANEL:Think()
	if (!self.S) then return end
	local now = CurTime()
	local dt = math.min(now - (self.lastThink or now), 0.05)
	self.lastThink = now

	local S = self.S

	if (S.phase == "siphon") then
		local x, y = self.device:CursorIn(self.scope)
		self:Steer(y)

		if (S.siphon and !input.IsMouseDown(MOUSE_LEFT)) then
			S.siphon = false
			self.scope:MouseCapture(false)
		end
	end

	self:Update(dt)

	for i = #S.parts, 1, -1 do
		local p = S.parts[i]
		p.life = p.life - dt * 1.6
		if (p.life <= 0) then
			table.remove(S.parts, i)
		else
			p.y = p.y + p.vy * dt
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
	local p, S, B, C = self.pal, self.S, self.B, self.C

	surface.SetDrawColor(p.mid.r, p.mid.g, p.mid.b, 16)
	local yy = B.top
	while (yy < B.bot) do
		surface.DrawRect(B.x - B.w, yy, B.w * 2, 1)
		yy = yy + GC.Scale(CFG.STRATA_STEP)
	end

	if (S.phase == "idle") then
		draw.SimpleText(L("mgPressInitialiseStartDrain"), GC.GetFont("label", 15), w * 0.5, h * 0.5,
			C.idleHint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		self:DrawSparks()
		return
	end

	local pf = S.pres / 100

	local rr = math.min(GC.Scale(CFG.CORE_RING_MAX), w * CFG.CORE_RING_FRAC)
	local rx = B.cx - B.w * 0.5 - GC.Scale(44)
	local ry = h * 0.5
	GC.DrawRing(rx, ry, rr, GC.Scale(6), C.ringDim)
	self:CoreArc(rx, ry, rr, GC.Scale(6), S.core / CFG.CORE0, C.arcLit)
	draw.SimpleText(L("mgCore"), GC.GetFont("label", 10), rx, ry - rr - GC.Scale(12),
		C.coreLbl, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	draw.SimpleText(math.Round(S.core).."%", GC.GetFont("val", 16), rx, ry,
		C.coreVal, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	local bx = B.cx - B.w * 0.5
	GC.DrawNotchedBorder(bx, B.top, B.w, B.h, C.bandFrame, GC.Scale(2))

	local safeTop = B.top + B.h * (0.5 - CFG.SAFE)
	local safeBot = B.top + B.h * (0.5 + CFG.SAFE)
	surface.SetDrawColor(HEAT_HI.r, HEAT_HI.g, HEAT_HI.b, 255 * (0.08 + pf * 0.12))
	surface.DrawRect(bx, B.top, B.w, safeTop - B.top)
	surface.DrawRect(bx, safeBot, B.w, B.bot - safeBot)

	surface.SetDrawColor(p.main.r, p.main.g, p.main.b, 255 * 0.10)
	surface.DrawRect(bx, safeTop, B.w, safeBot - safeTop)
	surface.SetDrawColor(p.main.r, p.main.g, p.main.b, 255 * 0.5)
	surface.DrawRect(bx, safeTop, B.w, 1)
	surface.DrawRect(bx, safeBot, B.w, 1)
	draw.SimpleText(L("mgSafe"), GC.GetFont("label", 11), B.cx, B.top + B.h * 0.5,
		C.safeLbl, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	for _, pt in ipairs(S.parts) do
		surface.SetDrawColor(p.hot.r, p.hot.g, p.hot.b, 255 * math.Clamp(pt.life, 0, 1))
		surface.DrawRect(pt.x - GC.Scale(CFG.PART_SIZE), pt.y - GC.Scale(CFG.PART_SIZE), GC.Scale(3), GC.Scale(3))
	end

	local ny = Lerp(S.needle, B.top, B.bot)
	local inSafe = math.abs(S.needle - 0.5) < CFG.SAFE
	local col = inSafe and (S.siphon and p.hot or p.main) or HEAT_HI
	Line(bx - GC.Scale(CFG.ARROW_OFF_X1), ny, bx + B.w + GC.Scale(CFG.ARROW_OFF_X1), ny, GC.Scale(CFG.NEEDLE_THICK), col)
	GC.DrawPoly({
		{x = bx + B.w + GC.Scale(CFG.ARROW_OFF_X1), y = ny, u = 0, v = 0},
		{x = bx + B.w + GC.Scale(CFG.ARROW_OFF_X2), y = ny - GC.Scale(CFG.ARROW_OFF_Y), u = 0, v = 0},
		{x = bx + B.w + GC.Scale(CFG.ARROW_OFF_X2), y = ny + GC.Scale(CFG.ARROW_OFF_Y), u = 0, v = 0}
	}, col)

	if (S.siphon) then
		draw.SimpleText(L("mgSiphonActive"), GC.GetFont("label", 11), B.cx, B.bot + GC.Scale(16),
			C.siphonLbl, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	if (pf > 0.8) then
		local pulse = 0.4 + math.sin(CurTime() * CFG.HP_PULSE) * 0.3
		GC.DrawNotchedBorder(
			bx - GC.Scale(CFG.HP_BORDER),
			B.top - GC.Scale(CFG.HP_BORDER),
			B.w + GC.Scale(CFG.HP_BORDER * 2),
			B.h + GC.Scale(CFG.HP_BORDER * 2),
			GC.WithAlpha(HEAT_HI, 255 * math.Clamp(pulse, 0, 1)),
			GC.Scale(3)
		)
		draw.SimpleText(L("mgOverload"), GC.GetFont("disp", 12), B.cx, B.top - GC.Scale(16),
			HEAT_HI, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	self:DrawSparks()
	self:DrawStamp(w, h)
end

function PANEL:CoreArc(cx, cy, r, thick, frac, color)
	frac = math.Clamp(frac, 0, 1)
	if (frac <= 0) then return end

	local segs = math.max(1, math.ceil(48 * frac))
	local inner = r - thick
	local a0 = -math.pi / 2

	for i = 0, segs - 1 do
		local t1 = i / 48
		local t2 = math.min((i + 1) / 48, frac)
		local a1 = a0 + TAU * t1
		local a2 = a0 + TAU * t2
		local c1, s1 = math.cos(a1), math.sin(a1)
		local c2, s2 = math.cos(a2), math.sin(a2)

		GC.DrawPoly({
			{x = cx + c1 * r, y = cy + s1 * r, u = 0, v = 0},
			{x = cx + c2 * r, y = cy + s2 * r, u = 0, v = 0},
			{x = cx + c2 * inner, y = cy + s2 * inner, u = 0, v = 0},
			{x = cx + c1 * inner, y = cy + s1 * inner, u = 0, v = 0}
		}, color)
	end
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
		col = HEAT_HI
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

	GC.DrawGlowText(L("mgStabiliser"), GC.GetFont("disp", 48), GC.GetFont("disp", 48, 18), 0, GC.Scale(2),
		p.main, p.glow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	local sy = GC.Scale(56)
	surface.SetDrawColor(p.main)
	draw.NoTexture()
	surface.DrawTexturedRectRotated(GC.Scale(5), sy + GC.Scale(7), GC.Scale(9), GC.Scale(9), 45)

	GC.DrawText(L("mgCore2"), GC.GetFont("label", 15), GC.Scale(14), sy, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetFont(GC.GetFont("label", 15))
	local pw = surface.GetTextSize(L("mgCore2"))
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
		"SIPHON SEQ",
		GC.GetFont("aur", 11),
		w - GC.Scale(72),
		sy + GC.Scale(2),
		GC.WithAlpha(p.mid, 200),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)

	local danger = S.phase == "rupt" or S.pres >= 85
	local warn = S.pres >= 60
	local badge = danger and HEAT_HI or (warn and HEAT_MID or p.main)
	local bs = GC.Scale(56)
	local bx, by = w - bs, 0
	local notch = GC.Notch(GC.Scale(12), "trbl")
	GC.DrawNotchedRect(bx, by, bs, bs, GC.WithAlpha(badge, 14), notch)
	GC.DrawNotchedBorder(bx, by, bs, bs, GC.WithAlpha(badge, 200), GC.Scale(2), notch)
	GC.DrawRing(bx + bs * 0.5, by + bs * 0.5, bs * 0.30, GC.Scale(2), badge)
	Line(bx + bs * 0.5, by + bs * 0.5, bx + bs * 0.5 + bs * 0.16, by + bs * 0.5 - bs * 0.16, GC.Scale(2), badge)
end

function PANEL:PaintPressure(w, h)
	local p, S = self.pal, self.S
	local pct = math.Round(S.pres)

	GC.DrawText(L("mgCorePressure"), GC.GetFont("label", 13), 0, 0, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	GC.DrawAurText(
		"CORE PRESSURE",
		GC.GetFont("aur", 10),
		GC.Scale(150),
		GC.Scale(2),
		GC.WithAlpha(p.mid, 180),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local pctCol = (pct >= 85) and HEAT_HI or ((pct >= 60) and HEAT_MID or GC.colors.tx)
	GC.DrawText(pct.."%", GC.GetFont("disp", 20), w, 0, pctCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	local total = 24
	local fill = math.Round(S.pres / 100 * total)
	local gap = math.max(1, GC.Scale(3))
	local segW = (w - gap * (total - 1)) / total
	local by = GC.Scale(22)
	local bh = GC.Scale(14)
	for i = 1, total do
		local sx = (i - 1) * (segW + gap)
		local lit = i <= fill
		local frac = i / total
		local col
		if (!lit) then
			col = GC.WithAlpha(p.mid, 60)
		elseif (frac > 0.85) then
			col = HEAT_HI
		elseif (frac > 0.6) then
			col = HEAT_MID
		else
			col = HEAT_LO
		end
		surface.SetDrawColor(col)
		surface.DrawRect(sx, by, segW, bh)
	end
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
	Cell(cellW + gap, p.main, L("mgRemainder"), math.max(0, math.Round(S.core)).."%", p.hot, 38)
	Cell((cellW + gap) * 2, GC.colors.txDim, L("mgPeakPress"), math.Round(S.peak).."%", GC.colors.tx, 38)
end

function PANEL:PaintAction(w, h)
	if (self.S.phase != "siphon") then return end

	local p = self.pal
	local chipW, chipH = GC.Scale(46), GC.Scale(26)
	local cy = h * 0.5

	GC.DrawNotchedRect(0, cy - chipH * 0.5, chipW, chipH, p.main, GC.Notch(GC.Scale(6), "trbl"))
	GC.DrawText(L("eventLmb"), GC.GetFont("disp", 15), chipW * 0.5, cy, GC.colors.ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	GC.DrawText(
		L("mgHoldSiphon"),
		GC.GetFont("label", 14),
		chipW + GC.Scale(12),
		cy,
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	local mid = w * 0.52
	GC.DrawNotchedRect(
		mid,
		cy - chipH * 0.5,
		chipW + GC.Scale(14),
		chipH,
		GC.WithAlpha(p.main, 40),
		GC.Notch(GC.Scale(6), "trbl")
	)
	GC.DrawText(
		L("mgMouse"),
		GC.GetFont("disp", 14),
		mid + (chipW + GC.Scale(14)) * 0.5,
		cy,
		p.main,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
	GC.DrawText(
		L("mgStabilSteer"),
		GC.GetFont("label", 14),
		mid + chipW + GC.Scale(26),
		cy,
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixGCMG_Siphon", PANEL, "EditablePanel")
