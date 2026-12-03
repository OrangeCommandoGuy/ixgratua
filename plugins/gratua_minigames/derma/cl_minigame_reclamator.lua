local GC = ix.gratua

local TAU = math.pi * 2
local HALFPI = math.pi * 0.5

local CFG = {
	chargeMax = 118,
	drainP = 13,
	drainG = 7,
	sweep = 3.1,
	veins = 2,
	good = 0.26,
	perfect = 0.090,
	heatP = 6,
	heatG = 10,
	heatM = 18,
	decay = 8,
	vent = 52,
	time = 21,
	narrow = 0.017,
	ramp = 0.030,

	comboNarrowFloor = 0.62,
	idleSweepSpeed = 0.7,
	jamSweepSpeed = 0.4,

	veinLead = 0.7,
	veinJitter = 0.22,
	calibLead = 1.1,

	calibGoodMul = 1.25,
	calibPerfectMul = 1.4,
	purityLerpLo = 0.7,
	purityLerpHi = 1.35,
	puritySloppy = 0.7,

	comboStampEvery = 5,
	goodCoreFlash = 0.6,
	overloadLossFrac = 0.15,
	overloadHeat = 45,
	jamDuration = 1.6,
	jamDecayMul = 1.2,

	burstLockPerfect = 16,
	burstLockGood = 9,
	burstPerfect = 18,
	burstGood = 7,
	burstOverload = 26,

	glowEaseHit = 8,
	glowEaseLive = 12,
	coreFlashEase = 5,

	stampDur = 0.6,
	flashDur = 0.4,
	floatDur = 1.0,

	veinRadFrac = 0.72,
	ringFracs = {0.4, 0.56, 0.72, 0.9},
	spokeInner = 0.4,
	spokeOuter = 0.9,

	spokes = 12,
	ticks = 60,
	trail = 16,

	corePulsePeriod = 0.36
}

local BASE_PERFECT = 8
local BASE_GOOD = 4
local COMBO_CAP = 12

local HEAT_MID = Color(244, 163, 42)
local HEAT_HI = Color(255, 65, 51)

local function Clamp(v, a, b)
	return (v < a) and a or ((v > b) and b or v)
end

local function AngDiff(a, b)
	local d = (a - b) % TAU
	if (d < -math.pi) then
		d = d + TAU
	end

	if (d > math.pi) then
		d = d - TAU
	end
	return d
end

local function Dist(ax, ay, bx, by)
	return math.sqrt((ax - bx) ^ 2 + (ay - by) ^ 2)
end

local function MixCol(c1, c2, t)
	return Color(Lerp(t, c1.r, c2.r), Lerp(t, c1.g, c2.g), Lerp(t, c1.b, c2.b))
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

local function Arc(cx, cy, r, thick, a0, a1, color, segs)
	segs = segs or 64
	local inner = r - thick
	local span = a1 - a0
	if (math.abs(span) < 1e-5) then return end
	local n = math.max(1, math.ceil(math.abs(span) / TAU * segs))

	for i = 0, n - 1 do
		local t1 = a0 + span * (i / n)
		local t2 = a0 + span * ((i + 1) / n)
		local c1, s1 = math.cos(t1), math.sin(t1)
		local c2, s2 = math.cos(t2), math.sin(t2)
		GC.DrawPoly({
			{x = cx + c1 * r, y = cy + s1 * r, u = 0, v = 0},
			{x = cx + c2 * r, y = cy + s2 * r, u = 0, v = 0},
			{x = cx + c2 * inner, y = cy + s2 * inner, u = 0, v = 0},
			{x = cx + c1 * inner, y = cy + s1 * inner, u = 0, v = 0}
		}, color)
	end
end

local PANEL = {}

local PHASE_TXT = {
	idle = "dlgpWaiting",
	lock = "mgCalibration",
	extract = "mgExtraction",
	jam = "mgOverheat",
	done = "storyAdminFinishedCount"
}

function PANEL:OnBuild()
	self.S = {
		phase = "idle",
		charge = CFG.chargeMax,
		heat = 0,
		scrap = 0,
		combo = 1,
		bestCombo = 1,
		purity = 1,
		veins = {},
		sweep = -HALFPI,
		venting = false,
		jamUntil = 0,
		started = 0,
		timeLeft = CFG.time,
		counts = {perfect = 0, good = 0, miss = 0, overload = 0},
		particles = {},
		coreFlash = 0,
		floats = {}
	}
	self.lastThink = CurTime()
	self.CX, self.CY, self.R = 0, 0, 0

	local p = self.pal
	self.C = {
		ringMid    = GC.WithAlpha(p.mid, 46),
		spokeMid   = GC.WithAlpha(p.mid, 31),
		tickMajor  = GC.WithAlpha(p.mid, 128),
		tickMinor  = GC.WithAlpha(p.mid, 64),
		timeArcBg  = GC.WithAlpha(p.mid, 41),
		trackMid   = GC.WithAlpha(p.mid, 26),
		crossMid   = GC.WithAlpha(p.mid, 77),
		coreSubMid = GC.WithAlpha(p.mid, 200),
		idleMid    = GC.WithAlpha(p.mid, 150),
		timeArcLow = GC.WithAlpha(HEAT_HI, 230)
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

	self.heatP = self.content:Add("EditablePanel")
	self.heatP:Dock(BOTTOM)
	self.heatP:SetTall(GC.Scale(58))
	self.heatP.Paint = function(_, w, h) self:PaintHeat(w, h) end

	self.scope = self.content:Add("EditablePanel")
	self.scope:Dock(FILL)
	self.scope:DockMargin(0, GC.Scale(8), 0, GC.Scale(8))
	self.scope:SetMouseInputEnabled(true)
	self.scope:SetCursor("crosshair")
	self.scope.Paint = function(_, w, h) self:RenderScope(w, h) end
	self.scope.PaintOver = function(_, w, h) self:RenderFlash(w, h) end
	self.scope.OnMousePressed = function(_, code) self:ScopePressed(code) end

	self.startBtn = self.actionP:Add("ixGratuaButton")
	self.startBtn:SetActiveText(L("mgInitialise"))
	self.startBtn:SetButtonStyle("solid")
	self.startBtn:SetAccent(self.pal.main)
	self.startBtn:SetAccentHot(self.pal.hot)
	self.startBtn:SetTextSizeRef(26)
	self.startBtn:SetNotchRef(16)
	self.startBtn:Dock(FILL)
	self.startBtn.DoClick = function() self:StartGame() end

	self.bankBtn = self.actionP:Add("ixGratuaButton")
	self.bankBtn:SetActiveText(L("mgExtract"))
	self.bankBtn:SetButtonStyle("ghost")
	self.bankBtn:SetAccent(self.pal.main)
	self.bankBtn:SetAccentHot(self.pal.hot)
	self.bankBtn:SetTextSizeRef(18)
	self.bankBtn:Dock(RIGHT)
	self.bankBtn:SetWide(GC.Scale(140))
	self.bankBtn.DoClick = function()
		if (self.S.phase == "extract") then
			self:Complete(true, true)
		end
	end

	self:UpdateAction()
end

function PANEL:Geom(w, h)
	self.CX = w * 0.5
	self.CY = h * 0.5
	self.R = math.min(w, h) * 0.5 - GC.Scale(14)
end

function PANEL:ComboNarrowFactor()
	return Clamp(1 - (self.S.combo - 1) * CFG.narrow, CFG.comboNarrowFloor, 1)
end

function PANEL:CurSweepSpeed()
	return CFG.sweep + (self.S.combo - 1) * CFG.ramp
end

function PANEL:MakeVeins(n)
	local S = self.S
	local nf = self:ComboNarrowFactor()
	local good, perfect = CFG.good * nf, CFG.perfect * nf
	local out = {}

	local span = TAU / n
	local start = S.sweep + CFG.veinLead
	for i = 0, n - 1 do
		local ang = start + span * i + math.Rand(-span * CFG.veinJitter, span * CFG.veinJitter)
		out[#out + 1] = {ang = ang, good = good, perfect = perfect, hit = false, glow = 0, lock = false}
	end

	return out
end

function PANEL:LiveVeins()
	local live = {}
	for _, v in ipairs(self.S.veins) do
		if (!v.hit) then
			live[#live + 1] = v
		end
	end

	return live
end

function PANEL:StartGame()
	local S = self.S
	if (S.phase != "idle" and S.phase != "done") then return end

	S.phase = "lock"
	S.charge = CFG.chargeMax
	S.heat = 0
	S.scrap = 0
	S.combo = 1
	S.bestCombo = 1
	S.purity = 1
	S.sweep = -HALFPI
	S.venting = false
	S.jamUntil = 0
	S.timeLeft = CFG.time
	S.counts = {perfect = 0, good = 0, miss = 0, overload = 0}
	S.particles = {}
	S.floats = {}
	S.coreFlash = 0

	local good, perfect = CFG.good * CFG.calibGoodMul, CFG.perfect * CFG.calibPerfectMul
	S.veins = {{
		ang = S.sweep + CFG.calibLead,
		good = good,
		perfect = perfect,
		hit = false,
		glow = 0,
		lock = true
	}}

	self:UpdateAction()
end

function PANEL:BeginExtract()
	local S = self.S
	S.phase = "extract"
	S.started = CurTime()
	S.veins = self:MakeVeins(CFG.veins)
end

function PANEL:Pulse()
	local S = self.S
	if (S.phase == "idle" or S.phase == "done") then
		self:StartGame()
		return
	end

	if (S.phase == "jam") then return end
	if (S.venting) then return end

	local live = self:LiveVeins()
	local best, bestD = nil, 1e9
	for _, v in ipairs(live) do
		local d = math.abs(AngDiff(S.sweep, v.ang))
		if (d < bestD) then
			bestD = d
			best = v
		end
	end

	if (S.phase == "lock") then
		if (best and bestD <= best.good) then
			local acc = 1 - Clamp((bestD - best.perfect) / math.max(0.0001, best.good - best.perfect), 0, 1)
			S.purity = math.Round(Lerp(acc, CFG.purityLerpLo, CFG.purityLerpHi) * 100) / 100
			best.hit = true
			self:Burst(
				best.ang,
				self.R * CFG.veinRadFrac,
				(bestD <= best.perfect) and CFG.burstLockPerfect or CFG.burstLockGood,
				self.pal.hot,
				false
			)
			self:Flash("perfect")
			self:SpawnFloat(L("mgLockS", string.format("%.2f", S.purity)), best.ang, "perfect")
		else
			S.purity = CFG.puritySloppy
			self:SpawnFloat("×"..string.format("%.2f", S.purity), S.sweep, "miss")
		end
		self:BeginExtract()
		return
	end

	if (best and bestD <= best.perfect) then
		best.hit = true
		S.combo = S.combo + 1
		S.bestCombo = math.max(S.bestCombo, S.combo)
		local gain = math.Round(BASE_PERFECT * math.min(S.combo, COMBO_CAP) * S.purity)
		S.scrap = S.scrap + gain
		S.charge = math.max(0, S.charge - CFG.drainP)
		S.heat = Clamp(S.heat + CFG.heatP, 0, 100)
		S.counts.perfect = S.counts.perfect + 1
		S.coreFlash = 1
		self:Burst(best.ang, self.R * CFG.veinRadFrac, CFG.burstPerfect, self.pal.hot, false)
		self:Flash("perfect")
		self:SpawnFloat("+"..gain, best.ang, "perfect")
		if (S.combo > 1 and S.combo % CFG.comboStampEvery == 0) then
			self:Stamp(L("mgStreakS", S.combo), "perfect")
		end
	elseif (best and bestD <= best.good) then
		best.hit = true
		S.combo = S.combo + 1
		S.bestCombo = math.max(S.bestCombo, S.combo)
		local gain = math.Round(BASE_GOOD * S.purity)
		S.scrap = S.scrap + gain
		S.charge = math.max(0, S.charge - CFG.drainG)
		S.heat = Clamp(S.heat + CFG.heatG, 0, 100)
		S.counts.good = S.counts.good + 1
		S.coreFlash = CFG.goodCoreFlash
		self:Burst(best.ang, self.R * CFG.veinRadFrac, CFG.burstGood, self.pal.main, false)
		self:Flash("good")
		self:SpawnFloat("+"..gain, best.ang, "")
	else
		S.combo = 1
		S.heat = Clamp(S.heat + CFG.heatM, 0, 100)
		S.counts.miss = S.counts.miss + 1
		self:Flash("danger")
		self:Stamp(L("storyOpsCheckFail"), "miss")
		self:SpawnFloat(L("storyOpsCheckFail"), S.sweep, "miss")
	end

	if (#self:LiveVeins() == 0 and S.phase == "extract") then
		S.veins = self:MakeVeins(CFG.veins)
	end

	if (S.heat >= 100) then
		self:Overload()
	end

	if (S.charge <= 0) then
		self:Complete(true, false)
	end
end

function PANEL:Overload()
	local S = self.S
	S.phase = "jam"
	S.counts.overload = S.counts.overload + 1
	local lost = math.Round(S.scrap * CFG.overloadLossFrac)
	S.scrap = math.max(0, S.scrap - lost)
	S.combo = 1
	S.heat = CFG.overloadHeat
	S.jamUntil = CurTime() + CFG.jamDuration
	S.venting = false
	self:Flash("danger")
	self:Stamp(L("mgOverheatS", lost), "miss")
	self:Burst(0, 0, CFG.burstOverload, HEAT_HI, true)
end

function PANEL:Complete(success, banked)
	local S = self.S
	if (S.phase == "done") then return end

	S.phase = "done"
	S.venting = false

	local tot = S.counts.perfect + S.counts.good + S.counts.miss
	local pr = (tot > 0) and (S.counts.perfect / tot) or 0
	local rank = "C"
	if (pr >= 0.8 and S.counts.overload == 0 and S.counts.miss <= 1) then
		rank = "S"
	elseif (pr >= 0.6 and S.counts.overload <= 1) then
		rank = "A"
	elseif (pr >= 0.4) then
		rank = "B"
	end

	local quality = Clamp(pr * Clamp(S.purity, 0, CFG.purityLerpHi) / CFG.purityLerpHi, 0, 1)

	local title, sub, cap
	if (banked) then
		title = L("mgBatchExtracted")
		sub = "HAUL BANKED · TOOL SAFE"
		cap = L("mgScrapSecuredNodeAbandoned")
	elseif (success) then
		title = L("mgNodeDepleted")
		sub = "NODE DEPLETED · HAUL SECURED"
		cap = L("mgBatchSecuredInTheHold")
	else
		title = L("mgTimeIsUp")
		sub = "CYCLE TIMEOUT · PARTIAL HAUL"
		cap = L("mgNodeNotFinishedPartialHaul")
	end

	self:Success({quality = quality})
	self:UpdateAction()

	self:ShowResult({
		fail = !success,
		title = title,
		sub = sub,
		cap = cap,
		bigValue = S.scrap,
		bigLabel = L("mgScrapUnits"),
		rows = {
			{k = L("mgPrecisePulses"), v = S.counts.perfect, cls = "good"},
			{k = L("trGaugeZone"), v = S.counts.good},
			{k = L("mgFaults"), v = S.counts.miss, cls = "bad"},
			{k = L("mgOverheats"), v = S.counts.overload, cls = "bad"},
			{k = L("mgBestStreak"), v = "×"..S.bestCombo},
			{k = L("mgGatheringRank"), v = rank, cls = "rank"}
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

function PANEL:UpdateAction()
	local idle = self.S.phase == "idle"
	local playing = self.S.phase == "lock" or self.S.phase == "extract" or self.S.phase == "jam"

	self.startBtn:SetVisible(idle)
	self.bankBtn:SetVisible(playing)
end

function PANEL:VentStart()
	if (self.S.phase == "extract") then
		self.S.venting = true
	end
end

function PANEL:VentStop()
	self.S.venting = false
end

function PANEL:Burst(ang, rad, n, color, fromCenter)
	local S = self.S
	local x = fromCenter and self.CX or (self.CX + math.cos(ang) * rad)
	local y = fromCenter and self.CY or (self.CY + math.sin(ang) * rad)

	for _ = 1, n do
		local a = fromCenter and (math.random() * TAU) or (ang + math.Rand(-0.9, 0.9))
		local sp = math.Rand(GC.Scale(40), GC.Scale(200)) * (fromCenter and 1.4 or 1)
		S.particles[#S.particles + 1] = {
			x = x,
			y = y,
			vx = math.cos(a) * sp,
			vy = math.sin(a) * sp,
			life = 1,
			col = color,
			size = math.Rand(GC.Scale(1.5), GC.Scale(3.5))
		}
	end

	if (#S.particles > 240) then
		while (#S.particles > 240) do table.remove(S.particles, 1) end
	end
end

function PANEL:SpawnFloat(text, ang, cls)
	local r = self.R * CFG.veinRadFrac
	self.S.floats[#self.S.floats + 1] = {
		text = text,
		cls = cls,
		x = self.CX + math.cos(ang) * r,
		y = self.CY + math.sin(ang) * r,
		until_ = CurTime() + CFG.floatDur
	}
end

function PANEL:Stamp(text, cls)
	self.stampText = text
	self.stampCls = cls
	self.stampUntil = CurTime() + CFG.stampDur
end

function PANEL:Flash(kind)
	self.flashKind = kind
	self.flashUntil = CurTime() + CFG.flashDur
end

function PANEL:ScopePressed(code)
	if (code == MOUSE_LEFT) then
		self:Pulse()
	elseif (code == MOUSE_RIGHT) then
		self:VentStart()
	end
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_SPACE) then
		local S = self.S
		if (S.phase == "done") then
			self:StartGame()
		else
			self:Pulse()
		end
	elseif (key == KEY_V) then
		self:VentStart()
	end
end

function PANEL:OnKeyCodeReleased(key)
	if (key == KEY_V or key == MOUSE_RIGHT) then
		self:VentStop()
	end
end

function PANEL:Think()
	if (!self.S) then return end
	local now = CurTime()
	local dt = math.min(now - (self.lastThink or now), 0.05)
	self.lastThink = now

	local S = self.S

	if (S.venting and !input.IsKeyDown(KEY_V) and !input.IsMouseDown(MOUSE_RIGHT)) then
		S.venting = false
	end

	local spd = (S.phase == "idle") and CFG.idleSweepSpeed or ((S.phase == "jam") and CFG.jamSweepSpeed or self:CurSweepSpeed())
	S.sweep = (S.sweep + spd * dt) % TAU

	if (S.phase == "extract") then
		if (S.venting) then
			S.heat = Clamp(S.heat - CFG.vent * dt, 0, 100)
		else
			S.heat = Clamp(S.heat - CFG.decay * dt, 0, 100)
		end

		S.timeLeft = math.max(0, CFG.time - (now - S.started))
		if (S.timeLeft <= 0) then
			self:Complete(false, false)
		end
	elseif (S.phase == "jam") then
		S.heat = Clamp(S.heat - CFG.decay * CFG.jamDecayMul * dt, 0, 100)

		if (now >= S.jamUntil) then
			S.phase = "extract"
			S.started = S.started + CFG.jamDuration
		end
	end

	for _, v in ipairs(S.veins) do
		if (v.hit) then
			v.glow = Lerp(Clamp(dt * CFG.glowEaseHit, 0, 1), v.glow, 0)
		else
			local d = math.abs(AngDiff(S.sweep, v.ang))
			local target = (d <= v.perfect) and 1 or ((d <= v.good) and 0.55 or 0)
			v.glow = Lerp(Clamp(dt * CFG.glowEaseLive, 0, 1), v.glow, target)
		end
	end

	for i = #S.particles, 1, -1 do
		local p = S.particles[i]
		p.life = p.life - dt * 1.7
		if (p.life <= 0) then
			table.remove(S.particles, i)
		else
			p.x = p.x + p.vx * dt
			p.y = p.y + p.vy * dt
			p.vx = p.vx * 0.94
			p.vy = p.vy * 0.94
		end
	end

	for i = #S.floats, 1, -1 do
		if (now >= S.floats[i].until_) then
			table.remove(S.floats, i)
		end
	end

	S.coreFlash = Lerp(Clamp(dt * CFG.coreFlashEase, 0, 1), S.coreFlash, 0)
end

function PANEL:ScopeColor()
	local p = self.pal
	local h = self.S.heat / 100
	if (h < 0.55) then
		return p.main, p.hot, p.mid
	elseif (h < 0.9) then
		local t = (h - 0.55) / 0.35
		return MixCol(p.main, HEAT_MID, t), MixCol(p.hot, HEAT_MID, t), p.mid
	end

	local t = Clamp((h - 0.9) / 0.1, 0, 1)
	return MixCol(HEAT_MID, HEAT_HI, t), MixCol(HEAT_MID, HEAT_HI, t), p.mid
end

function PANEL:RenderScope(w, h)
	if (!self.S) then return end
	local p, S = self.pal, self.S
	self:Geom(w, h)
	local CX, CY, R = self.CX, self.CY, self.R
	if (R <= 0) then return end

	local baseC, hotC = self:ScopeColor()

	for _, rr in ipairs(CFG.ringFracs) do
		GC.DrawRing(CX, CY, R * rr, math.max(1, GC.Scale(1)), self.C.ringMid)
	end
	for i = 0, CFG.spokes - 1 do
		local a = i / CFG.spokes * TAU
		Line(CX + math.cos(a) * R * CFG.spokeInner, CY + math.sin(a) * R * CFG.spokeInner,
			CX + math.cos(a) * R * CFG.spokeOuter, CY + math.sin(a) * R * CFG.spokeOuter, math.max(1, GC.Scale(1)), self.C.spokeMid)
	end

	for i = 0, CFG.ticks - 1 do
		local a = i / CFG.ticks * TAU - HALFPI
		local major = (i % 5 == 0)
		local r0 = R * (major and 0.86 or 0.89)
		local r1 = R * 0.93
		Line(CX + math.cos(a) * r0, CY + math.sin(a) * r0,
			CX + math.cos(a) * r1, CY + math.sin(a) * r1,
			major and GC.Scale(2) or math.max(1, GC.Scale(1)), major and self.C.tickMajor or self.C.tickMinor)
	end

	if (S.phase == "extract" or S.phase == "jam") then
		local frac = Clamp(S.timeLeft / CFG.time, 0, 1)
		local low = frac < 0.3
		Arc(CX, CY, R * 0.965, GC.Scale(3), 0, TAU, self.C.timeArcBg)
		Arc(CX, CY, R * 0.965, GC.Scale(3), -HALFPI, -HALFPI + TAU * frac,
			low and self.C.timeArcLow or GC.WithAlpha(baseC, 140))
	end

	local vr = R * CFG.veinRadFrac
	Arc(CX, CY, vr + GC.Scale(8), GC.Scale(16), 0, TAU, self.C.trackMid)

	for _, v in ipairs(S.veins) do
		local a0 = v.ang
		local dim = v.hit and 0.10 or 1

		Arc(
			CX,
			CY,
			vr + GC.Scale(8),
			GC.Scale(16),
			a0 - v.good,
			a0 + v.good,
			GC.WithAlpha(baseC, 255 * (0.34 + v.glow * 0.5) * dim)
		)
		Arc(
			CX,
			CY,
			vr + GC.Scale(8) + GC.Scale(8),
			math.max(1, GC.Scale(1.5)),
			a0 - v.good,
			a0 + v.good,
			GC.WithAlpha(baseC, 255 * (0.6 + v.glow * 0.4) * dim)
		)
		Arc(
			CX,
			CY,
			vr + GC.Scale(8) - GC.Scale(8),
			math.max(1, GC.Scale(1.5)),
			a0 - v.good,
			a0 + v.good,
			GC.WithAlpha(baseC, 255 * (0.6 + v.glow * 0.4) * dim)
		)

		Arc(
			CX,
			CY,
			vr + GC.Scale(8),
			GC.Scale(16),
			a0 - v.perfect,
			a0 + v.perfect,
			GC.WithAlpha(hotC, 255 * (0.78 + v.glow * 0.22) * dim)
		)

		for _, e in ipairs({-v.good, v.good}) do
			Line(CX + math.cos(a0 + e) * (vr - GC.Scale(10)), CY + math.sin(a0 + e) * (vr - GC.Scale(10)),
				CX + math.cos(a0 + e) * (vr + GC.Scale(10)), CY + math.sin(a0 + e) * (vr + GC.Scale(10)),
				GC.Scale(2), GC.WithAlpha(hotC, 255 * 0.7 * dim))
		end

		if (!v.hit) then
			GC.DrawFilledCircle(CX + math.cos(a0) * vr, CY + math.sin(a0) * vr, GC.Scale(3), GC.WithAlpha(hotC, 242))
		end
	end

	local trailN = CFG.trail
	for i = trailN, 1, -1 do
		local a = S.sweep - i * 0.05
		local al = (1 - i / trailN) * 0.4
		Line(CX, CY, CX + math.cos(a) * R * 0.9, CY + math.sin(a) * R * 0.9, GC.Scale(2), GC.WithAlpha(hotC, 255 * al * 0.4))
	end
	Line(CX, CY, CX + math.cos(S.sweep) * R * 0.9, CY + math.sin(S.sweep) * R * 0.9, GC.Scale(2.5), GC.WithAlpha(hotC, 242))
	GC.DrawFilledCircle(CX + math.cos(S.sweep) * R * 0.9, CY + math.sin(S.sweep) * R * 0.9, GC.Scale(3.5), hotC)

	local cr = R * 0.5
	local cf = Clamp(S.charge / CFG.chargeMax, 0, 1)
	Arc(CX, CY, cr, GC.Scale(7), 0, TAU, self.C.ringMid)
	Arc(CX, CY, cr, GC.Scale(7), -HALFPI, -HALFPI + TAU * cf, GC.WithAlpha(baseC, 216))

	local pulse = 1 + math.sin(CurTime() * (1 / CFG.corePulsePeriod)) * 0.04 + S.coreFlash * 0.12
	local coreR = R * 0.4 * pulse
	GC.DrawFilledCircle(CX, CY, coreR, GC.WithAlpha(baseC, 255 * (0.06 + S.coreFlash * 0.2)))
	GC.DrawFilledCircle(CX, CY, coreR * 0.6, GC.WithAlpha(hotC, 255 * (0.18 + S.coreFlash * 0.3)))
	GC.DrawRing(CX, CY, coreR, math.max(1, GC.Scale(1.5)), GC.WithAlpha(baseC, 255 * (0.4 + S.coreFlash * 0.4)))
	Line(CX - coreR * 0.5, CY, CX + coreR * 0.5, CY, math.max(1, GC.Scale(1)), self.C.crossMid)
	Line(CX, CY - coreR * 0.5, CX, CY + coreR * 0.5, math.max(1, GC.Scale(1)), self.C.crossMid)

	local sub = (S.phase == "jam") and "CORE OVERLOAD" or ((S.phase == "lock") and "CALIBRATING" or "NODE INTEGRITY")
	GC.DrawText(
		L("mgNodeRemainder"),
		GC.GetFont("label", 11),
		CX,
		CY - GC.Scale(34),
		GC.colors.txDim,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
	GC.DrawGlowText(math.Round(S.charge / CFG.chargeMax * 100).."%", GC.GetFont("disp", 30), GC.GetFont("disp", 30, 12),
		CX, CY, baseC, GC.WithAlpha(hotC, 150), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	GC.DrawAurText(sub, GC.GetFont("aur", 10), CX, CY + GC.Scale(26), self.C.coreSubMid, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	for _, pt in ipairs(S.particles) do
		surface.SetDrawColor(pt.col.r, pt.col.g, pt.col.b, 255 * Clamp(pt.life, 0, 1))
		surface.DrawRect(pt.x - pt.size * 0.5, pt.y - pt.size * 0.5, pt.size, pt.size)
	end

	for _, f in ipairs(S.floats) do
		local frac = Clamp((f.until_ - CurTime()) / CFG.floatDur, 0, 1)
		local col = GC.colors.tx
		if (f.cls == "perfect") then
			col = self.pal.hot
		elseif (f.cls == "miss") then
			col = GC.colors.amber
		end
		GC.DrawText(f.text, GC.GetFont("val", 14), f.x, f.y - (1 - frac) * GC.Scale(22),
			GC.WithAlpha(col, 255 * frac), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	if (S.phase == "idle") then
		draw.SimpleText(L("mgPressInitialiseStartGathering"), GC.GetFont("label", 15), CX, CY + R * 0.78,
			self.C.idleMid, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	end

	self:DrawStamp(w, h)
end

function PANEL:DrawStamp(w, h)
	if (!self.stampUntil or CurTime() > self.stampUntil) then return end

	local frac = (self.stampUntil - CurTime()) / CFG.stampDur
	local col = GC.colors.tx
	if (self.stampCls == "perfect") then
		col = self.pal.hot
	elseif (self.stampCls == "miss") then
		col = GC.colors.amber
	end

	local size = Lerp(Clamp(frac * 1.4, 0, 1), 26, 38)
	draw.SimpleText(self.stampText or "", GC.GetFont("disp", size), w * 0.5, h * 0.22,
		GC.WithAlpha(col, 255 * Clamp(frac * 2, 0, 1)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

function PANEL:RenderFlash(w, h)
	if (!self.flashUntil or CurTime() > self.flashUntil) then return end

	local frac = (self.flashUntil - CurTime()) / CFG.flashDur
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

	GC.DrawGlowText(L("mgScrapGathering"), GC.GetFont("disp", 44), GC.GetFont("disp", 44, 18), 0, GC.Scale(2),
		p.main, p.glow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	local sy = GC.Scale(54)
	surface.SetDrawColor(p.main)
	draw.NoTexture()
	surface.DrawTexturedRectRotated(GC.Scale(5), sy + GC.Scale(7), GC.Scale(9), GC.Scale(9), 45)

	GC.DrawText(L("mgNode"), GC.GetFont("label", 15), GC.Scale(14), sy, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetFont(GC.GetFont("label", 15))
	local pw = surface.GetTextSize(L("mgNode"))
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
		"RECLAIM SEQ",
		GC.GetFont("aur", 11),
		w - GC.Scale(72),
		sy + GC.Scale(2),
		GC.WithAlpha(p.mid, 200),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)

	local hp = math.Round(S.heat)
	local badge = p.main
	if (S.phase == "jam" or hp >= 85) then
		badge = HEAT_HI
	elseif (hp >= 60) then
		badge = HEAT_MID
	end

	local bs = GC.Scale(56)
	local bx, by = w - bs, 0
	local notch = GC.Notch(GC.Scale(12), "trbl")
	GC.DrawNotchedRect(bx, by, bs, bs, GC.WithAlpha(badge, 14), notch)
	GC.DrawNotchedBorder(bx, by, bs, bs, GC.WithAlpha(badge, 90), GC.Scale(2), notch)
	GC.DrawRing(bx + bs * 0.5, by + bs * 0.5, bs * 0.30, math.max(1, GC.Scale(2)), badge)
	Line(bx + bs * 0.5, by + bs * 0.5, bx + bs * 0.5, by + bs * 0.5 - bs * 0.18, GC.Scale(2), badge)
	Line(bx + bs * 0.5, by + bs * 0.5, bx + bs * 0.5 + bs * 0.12, by + bs * 0.5 + bs * 0.06, GC.Scale(2), badge)
end

function PANEL:PaintHeat(w, h)
	local p, S = self.pal, self.S
	local hp = math.Round(S.heat)

	GC.DrawText(L("mgCoreHeat"), GC.GetFont("label", 13), 0, 0, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	GC.DrawAurText(
		"CORE HEAT",
		GC.GetFont("aur", 10),
		GC.Scale(130),
		GC.Scale(2),
		GC.WithAlpha(p.mid, 180),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local pctCol = (hp >= 85) and HEAT_HI or ((hp >= 60) and HEAT_MID or p.main)
	GC.DrawText(hp.."%", GC.GetFont("disp", 20), w, 0, pctCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	local total = 20
	local fillN = math.Round(S.heat / 100 * total)
	local gap = math.max(1, GC.Scale(3))
	local segW = (w - gap * (total - 1)) / total
	local segY = GC.Scale(22)
	local segH = GC.Scale(12)
	for i = 1, total do
		local frac = i / total
		local col = GC.WithAlpha(p.mid, 60)
		if (i <= fillN) then
			if (frac > 0.85) then
				col = HEAT_HI
			elseif (frac > 0.6) then
				col = HEAT_MID
			else
				col = p.main
			end
		end
		surface.SetDrawColor(col)
		surface.DrawRect((i - 1) * (segW + gap), segY, segW, segH)
	end

	local fy = GC.Scale(40)
	local ventCol = S.venting and p.hot or GC.colors.txFaint
	local chipW, chipH = GC.Scale(26), GC.Scale(18)
	GC.DrawNotchedRect(0, fy, chipW, chipH, S.venting and p.main or GC.WithAlpha(p.main, 60), GC.Notch(GC.Scale(5), "trbl"))
	GC.DrawText("V", GC.GetFont("disp", 13), chipW * 0.5, fy + chipH * 0.5, GC.colors.ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	GC.DrawText(
		L("mgBleedOffHold"),
		GC.GetFont("label", 12),
		chipW + GC.Scale(8),
		fy + chipH * 0.5,
		ventCol,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	GC.DrawAurText(
		"VENT TO COOL",
		GC.GetFont("aur", 9),
		w,
		fy + chipH * 0.5,
		GC.WithAlpha(p.mid, 160),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)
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
	Cell(cellW + gap, p.main, L("hmStreakLabel"), "×"..S.combo, p.hot, 38)

	local purText = (S.purity != 1 or S.phase == "extract" or S.phase == "jam" or S.phase == "done")
		and (string.format("%.2f", S.purity).."×") or "—"
	Cell((cellW + gap) * 2, GC.colors.txDim, L("mgPurity"), purText, GC.colors.tx, 34)
end

function PANEL:PaintAction(w, h)
	if (self.S.phase == "idle") then return end

	local p = self.pal
	local chipW, chipH = GC.Scale(46), GC.Scale(26)
	local cy = h * 0.5

	GC.DrawNotchedRect(0, cy - chipH * 0.5, chipW, chipH, p.main, GC.Notch(GC.Scale(6), "trbl"))
	GC.DrawText(L("eventLmb"), GC.GetFont("disp", 15), chipW * 0.5, cy, GC.colors.ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	GC.DrawText(
		L("mgPulseOnTheVeinPulse"),
		GC.GetFont("label", 14),
		chipW + GC.Scale(12),
		cy,
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixGCMG_Reclamator", PANEL, "EditablePanel")
