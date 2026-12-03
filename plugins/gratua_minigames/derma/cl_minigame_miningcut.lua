local GC = ix.gratua

local TAU = math.pi * 2

local CFG = {
	total = 6,
	npts = 46,
	previewRichness = 50,
	coverageDone = 0.98,
	coverageMin = 0.22,
	cleanAcc = 0.88,
	okAcc = 0.58,
	devPenalty = 0.62,
	startTolMult = 1.7,
	sampleMinMove = 0.5,
	seamTime = 6.5,
	seamIntro = 0.32,

	rankSAvg = 0.9,
	rankAAvg = 0.78,
	rankAChips = 1,
	rankBAvg = 0.6,
	failAvg = 0.5,

	tol = 0.04,
	padFrac = 0.06,
	strataStep = 26,
	sparkLife = 0.5,
	sparkLifeBurst = 0.4,
	sparkSize = 1.6,
	sparkSizeBurst = 1.4,
	sparkBurstSpeed = 70,
	sparkBurstCount = 2,
	stampLife = 0.6,
	flashLife = 0.4,
	completeDelay = 0.52,
	loadDelay = 0.36,

	targetW = 8,
	guideW = 2,
	chevW = 1.5,
	chevS = 5,
	cutW = 8,
	startDotR = 7,
	startRingR = 13,
	startRingW = 2,
	startDotIdleR = 5,
	endRingR = 6,
	endRingW = 1.5,
	trailW = 2,
	trailMissW = 2.5,
	headR = 4.5,
	headRingW = 1,
	stampSizeMin = 26,
	stampSizeMax = 38
}

CFG.sfx = {
	fireStart  = "gratua.mg.fireStart",
	fireStop   = "gratua.mg.fireStop",
	fireLoop   = "gratua.mg.fireLoop",
	splineLoop = "gratua.mg.splineLoop",
	gemAppear    = "gratua.mg.gemAppear",
	gemDisappear = "gratua.mg.gemDisappear",
	fill   = "gratua.mg.fill",
	sweet  = "gratua.mg.sweet",
	miss   = "gratua.mg.miss",
	breachGood = "gratua.mg.breachGood",
	breachOk   = "gratua.mg.breachOk",
	breachBad  = "gratua.mg.breachBad"
}

local TOTAL = CFG.total
local NPTS = CFG.npts
local PREVIEW_RICHNESS = CFG.previewRichness

local GENS = {
	function(u) return {x = 0.06 + 0.88 * u, y = 0.5 + 0.16 * math.sin(u * 0.9 + 0.3)} end,
	function(u) return {x = 0.09 + 0.82 * u, y = 0.84 - 0.66 * u} end,
	function(u) return {x = 0.10 + 0.80 * u, y = 0.62 - math.sin(u * math.pi) * 0.44} end,
	function(u) return {x = 0.10 + 0.80 * u, y = 0.50 + 0.30 * math.sin(u * math.pi * 2)} end,
	function(u) return {x = 0.10 + 0.80 * u, y = 0.50 + 0.22 * math.sin(u * math.pi * 3.2)} end,
	function(u)
		local y = (u < 0.5) and (0.26 + 1.12 * u) or (0.82 - 1.12 * (u - 0.5))
		return {x = 0.10 + 0.80 * u, y = y}
	end,
	function(u)
		local a = math.pi * (0.85 - 1.7 * u)
		return {x = 0.50 + 0.40 * math.cos(a), y = 0.5 + 0.40 * math.sin(a)}
	end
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

local function Resample(fine, n)
	local segs, total = {}, 0
	for i = 2, #fine do
		local d = Dist(fine[i].x, fine[i].y, fine[i - 1].x, fine[i - 1].y)
		segs[i - 1] = d
		total = total + d
	end

	local out = {{x = fine[1].x, y = fine[1].y}}
	local acc, i = 0, 1
	for k = 1, n - 1 do
		local want = k * total / n
		while ((acc + (segs[i] or 0)) < want and i < #fine - 1) do
			acc = acc + segs[i]
			i = i + 1
		end
		local denom = (segs[i] and segs[i] != 0) and segs[i] or 1
		local f = math.Clamp((want - acc) / denom, 0, 1)
		out[#out + 1] = {x = Lerp(f, fine[i].x, fine[i + 1].x), y = Lerp(f, fine[i].y, fine[i + 1].y)}
	end

	out[#out + 1] = {x = fine[#fine].x, y = fine[#fine].y}
	return out
end

local PANEL = {}

local PHASE_TXT = {
	idle = "dlgpWaiting",
	cut = "mgCut2",
	done = "storyAdminFinishedCount"
}

function PANEL:OnBuild()
	self.S = {
		phase = "idle",
		idx = 0,
		norm = {},
		target = {},
		covered = {},
		devs = {},
		drawing = false,
		trail = {},
		frontier = 0,
		accs = {},
		dots = {},
		combo = 1,
		best = 1,
		chips = 0,
		sparks = {}
	}
	self.PA = {x = 0, y = 0, w = 0, h = 0}
	self.TOL = 30
	self.lastThink = CurTime()

	self.onLine = false
	self.cutLevel = 0

	self.diff = (self.mData and self.mData.ResolveDifficulty) and self.mData:ResolveDifficulty(self.context) or 1
	self.seamTime = CFG.seamTime / self.diff
	self.bQuiet = (self.mData and self.mData.ResolveResultStyle)
		and self.mData:ResolveResultStyle(self.context) == "quiet" or false
	self.showStreak = !self.bQuiet and (!self.mData or self.mData:ShouldShowStreak())

	self.C = {
		targetDim = GC.WithAlpha(self.pal.main, 46),
		guide     = GC.WithAlpha(self.pal.hot, 80),
		chev      = GC.WithAlpha(self.pal.hot, 130),
		startLbl  = GC.WithAlpha(self.pal.hot, 230),
		endRing   = GC.WithAlpha(self.pal.mid, 180),
		trailIn   = GC.WithAlpha(self.pal.hot, 130),
		trailMiss = Color(255, 90, 77, 180),
		headRing  = GC.WithAlpha(self.pal.hot, 110),

		hint      = GC.WithAlpha(self.pal.mid, 150),
		aurMid    = GC.WithAlpha(self.pal.mid, 200),
		badgeFill = GC.WithAlpha(self.pal.main, 14),
		accAur    = GC.WithAlpha(self.pal.mid, 180),
		meterOff  = GC.WithAlpha(self.pal.mid, 60),
		dotEmpty  = GC.WithAlpha(self.pal.mid, 90),
		dotActive = GC.WithAlpha(self.pal.main, 180),
		cellFill  = GC.WithAlpha(self.pal.main, 10)
	}

	local ctx = self.context or {}
	self.haulRichness = tonumber(ctx.richness) or PREVIEW_RICHNESS
	self.haulMult = tonumber(ctx.mult) or 1
	self.haulFloor = tonumber(ctx.floor)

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

	self.accP = self.content:Add("EditablePanel")
	self.accP:Dock(BOTTOM)
	self.accP:SetTall(GC.Scale(60))
	self.accP.Paint = function(_, w, h) self:PaintAcc(w, h) end

	self.scope = self.content:Add("EditablePanel")
	self.scope:Dock(FILL)
	self.scope:DockMargin(0, GC.Scale(8), 0, GC.Scale(8))
	self.scope:SetMouseInputEnabled(true)
	self.scope:SetCursor("crosshair")
	self.scope.Paint = function(_, w, h) self:RenderScope(w, h) end
	self.scope.PaintOver = function(_, w, h) self:RenderFlash(w, h) end
	self.scope.PerformLayout = function()
		if (#self.S.norm > 0) then
			self:LayoutTarget()
		end
	end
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
	self.startBtn.DoClick = function() self:StartCut() end

	self.retryBtn = self.actionP:Add("ixGratuaButton")
	self.retryBtn:SetActiveText(L("shaderResetScope"))
	self.retryBtn:SetButtonStyle("ghost")
	self.retryBtn:SetAccent(self.pal.main)
	self.retryBtn:SetAccentHot(self.pal.hot)
	self.retryBtn:SetTextSizeRef(18)
	self.retryBtn:Dock(RIGHT)
	self.retryBtn:SetWide(GC.Scale(120))
	self.retryBtn.DoClick = function()
		if (self.S.phase == "cut") then
			self.S.drawing = false
			self:LoadSeam()
		end
	end

	self:UpdateAction()
end

function PANEL:MakeSeam()
	local gen = GENS[math.random(1, #GENS)]

	local fine = {}
	for i = 0, 160 do
		fine[#fine + 1] = gen(i / 160)
	end

	local pts = Resample(fine, NPTS)

	if (math.random() < 0.5) then
		for _, p in ipairs(pts) do p.x = 1 - p.x end
	end

	if (math.random() < 0.4) then
		for _, p in ipairs(pts) do p.y = 1 - p.y end
	end

	if (math.random() < 0.3) then
		local r = {}
		for i = #pts, 1, -1 do r[#r + 1] = pts[i] end
		pts = r
	end

	for _, p in ipairs(pts) do
		p.x = math.Clamp(p.x, 0.05, 0.95)
		p.y = math.Clamp(p.y, 0.07, 0.93)
	end

	return pts
end

function PANEL:LayoutTarget()
	local w, h = self.scope:GetWide(), self.scope:GetTall()
	local padX, padY = w * CFG.padFrac, h * CFG.padFrac
	self.PA = {x = padX, y = padY, w = w - padX * 2, h = h - padY * 2}
	self.TOL = h * CFG.tol / (self.diff or 1)

	local PA, t = self.PA, {}
	for i, p in ipairs(self.S.norm) do
		t[i] = {x = PA.x + p.x * PA.w, y = PA.y + p.y * PA.h}
	end

	self.S.target = t
end

function PANEL:LoadSeam()
	local S = self.S
	S.norm = self:MakeSeam()
	self:LayoutTarget()

	ix.minigame.Sound(CFG.sfx.gemAppear)

	S.covered, S.devs = {}, {}
	for i = 1, NPTS + 1 do
		S.covered[i] = false
		S.devs[i] = false
	end
	S.trail = {}
	S.drawing = false
	S.frontier = 0

	S.seamEnd = CurTime() + self.seamTime
	S.seamIn = CurTime()
end

function PANEL:StartCut()
	local S = self.S
	if (S.phase != "idle") then return end

	S.phase = "cut"
	S.idx, S.combo, S.best, S.chips = 0, 1, 1, 0
	S.accs, S.dots = {}, {}
	self:LoadSeam()
	self:UpdateAction()
end

function PANEL:UpdateAction()
	local idle = self.S.phase == "idle"
	local cut = self.S.phase == "cut"

	self.startBtn:SetVisible(idle)
	self.retryBtn:SetVisible(cut)
end

function PANEL:LiveCoverage()
	local c = 0
	for i = 1, NPTS + 1 do
		if (self.S.covered[i]) then
			c = c + 1
		end
	end

	return c / (NPTS + 1)
end

function PANEL:LiveAccuracy()
	local S = self.S
	local cov, ds, dn = 0, 0, 0
	for i = 1, NPTS + 1 do
		if (S.covered[i]) then
			cov = cov + 1
			if (S.devs[i]) then
				ds = ds + S.devs[i]
				dn = dn + 1
			end
		end
	end

	local coverage = cov / (NPTS + 1)
	local avgDev = (dn > 0) and (ds / dn) or 0
	return math.Clamp(coverage * (1 - math.Clamp(avgDev / self.TOL, 0, 1) * CFG.devPenalty), 0, 1)
end

function PANEL:AvgSoFar()
	local sum = 0
	for _, a in ipairs(self.S.accs) do sum = sum + a end
	return (#self.S.accs > 0) and (sum / #self.S.accs) or 0
end

function PANEL:Haul(q)
	return ix.minigame.score.Haul(q, self.haulRichness, self.haulMult, self.haulFloor)
end

function PANEL:Spark(x, y, vx, vy, life, color, sz)
	self.S.sparks[#self.S.sparks + 1] = {x = x, y = y, vx = vx, vy = vy, life = life, color = color, sz = sz}
end

function PANEL:SignalCut(level)
	if (level == self.cutLevel) then return end
	self.cutLevel = level

	local host = self.device and IsValid(self.device.host) and self.device.host
	netstream.Start("ixGCMG_Cut", level, IsValid(host) and host.mgTarget or NULL)
end

function PANEL:SignalCutPos(x, y)
	local now = CurTime()
	if (now < (self.nextCutPos or 0)) then return end
	self.nextCutPos = now + 0.08

	local w, h = self.scope:GetWide(), self.scope:GetTall()
	if (w <= 0 or h <= 0) then return end

	local u = math.Clamp(x / w, 0, 1)
	local v = math.Clamp(y / h, 0, 1)
	local progress = (self.S.idx + self:LiveCoverage()) / TOTAL

	netstream.Start("ixGCMG_CutPos", u, v, math.Clamp(progress, 0, 1))
end

function PANEL:SetFiring(on)
	if (on) then
		self:SignalCut(self.onLine and 2 or 1)
	else
		self.onLine = false
		self:SignalCut(0)
	end
end

function PANEL:BeginStroke(x, y)
	local S = self.S
	local s = S.target[1]
	if (Dist(s.x, s.y, x, y) > self.TOL * CFG.startTolMult) then
		self:Stamp(L("mgSteerFromTheMark"), "miss")
		ix.minigame.Sound(CFG.sfx.miss)
		return
	end

	for i = 1, NPTS + 1 do
		S.covered[i] = false
		S.devs[i] = false
	end
	S.trail = {}
	S.frontier = 0
	S.drawing = true

	ix.minigame.Sound(CFG.sfx.fireStart)
	self:SetFiring(true)
	self:SampleAt(x, y)
end

function PANEL:SampleAt(x, y)
	local S = self.S
	local best, bd = -1, 1e9
	for i = 1, NPTS + 1 do
		local d = Dist(S.target[i].x, S.target[i].y, x, y)
		if (d < bd) then
			bd = d
			best = i
		end
	end

	local within = bd <= self.TOL
	if (within) then
		S.covered[best] = true
		S.devs[best] = (S.devs[best] == false) and bd or math.min(S.devs[best], bd)
		if (best > S.frontier) then
			S.frontier = best
		end
	elseif (#S.trail % 3 == 0) then
		self:Spark(x, y, 0, 0, CFG.sparkLife, self.pal.main, GC.Scale(CFG.sparkSize))
	end

	S.trail[#S.trail + 1] = {x = x, y = y, within = within}
	self.onLine = within

	self:SignalCutPos(x, y)

	for _ = 1, CFG.sparkBurstCount do
		local a, sp = math.random() * TAU, math.random() * GC.Scale(CFG.sparkBurstSpeed)
		self:Spark(x, y, math.cos(a) * sp, math.sin(a) * sp, CFG.sparkLifeBurst,
			(math.random() > 0.5) and self.pal.hot or GC.colors.amber, GC.Scale(CFG.sparkSizeBurst))
	end

	if (self:LiveCoverage() >= CFG.coverageDone) then
		self:FinishStroke()
	end
end

function PANEL:FinishStroke()
	local S = self.S
	if (!S.drawing) then return end
	S.drawing = false

	self:SetFiring(false)
	ix.minigame.Sound(CFG.sfx.fireStop)

	if (self:LiveCoverage() < CFG.coverageMin) then
		self:Stamp(L("mgFollowTheSeam"), "miss")
		ix.minigame.Sound(CFG.sfx.miss)

		for i = 1, NPTS + 1 do
			S.covered[i] = false
			S.devs[i] = false
		end
		S.trail = {}
		return
	end

	self:ScoreSeam(self:LiveAccuracy(), false)
end

function PANEL:TimeoutSeam()
	local S = self.S
	if (S.phase != "cut" or !S.seamEnd) then return end

	if (S.drawing and self:LiveCoverage() >= CFG.coverageMin) then
		self:FinishStroke()
		return
	end

	if (S.drawing) then
		S.drawing = false
		self:SetFiring(false)
		ix.minigame.Sound(CFG.sfx.fireStop)
	end

	self:ScoreSeam(0, true)
end

function PANEL:ScoreSeam(acc, bTimeout)
	local S = self.S
	local pct = math.Round(acc * 100)

	if (self.bQuiet and (bTimeout or acc < CFG.okAcc)) then
		S.chips = S.chips + 1
		S.combo = 1

		self:Stamp(bTimeout and L("mgTimeIsUpRetry") or (L("mgChipRetryS", pct)), "miss")
		self:Flash("danger")
		ix.minigame.Sound(CFG.sfx.gemDisappear)
		self:RetrySeam()

		return
	end

	S.accs[#S.accs + 1] = acc

	if (!bTimeout and acc >= CFG.cleanAcc) then
		S.dots[S.idx + 1] = "clean"
		S.combo = S.combo + 1
		S.best = math.max(S.best, S.combo)
		self:Stamp(L("mgCleanS", pct), "perfect")
		self:Flash("perfect")
		ix.minigame.Sound(CFG.sfx.fill)
		ix.minigame.Sound(CFG.sfx.sweet)
	elseif (!bTimeout and acc >= CFG.okAcc) then
		S.dots[S.idx + 1] = "ok"
		self:Stamp(pct.."%", "")
		self:Flash("good")
		ix.minigame.Sound(CFG.sfx.fill)
	else
		S.dots[S.idx + 1] = "chip"
		S.chips = S.chips + 1
		S.combo = 1
		self:Stamp(bTimeout and L("mgTimeIsUp") or (L("mgChipS", pct)), "miss")
		self:Flash("danger")
		ix.minigame.Sound(CFG.sfx.gemDisappear)
	end

	self:AdvanceSeam()
end

function PANEL:RetrySeam()
	local S = self.S
	S.seamEnd = nil

	if (ix.minigame.ReportStep) then
		ix.minigame.ReportStep(S.idx, TOTAL)
	end

	timer.Simple(CFG.loadDelay, function()
		if (IsValid(self)) then
			self:LoadSeam()
		end
	end)
end

function PANEL:AdvanceSeam()
	local S = self.S
	S.idx = S.idx + 1
	S.seamEnd = nil

	if (ix.minigame.ReportStep) then
		ix.minigame.ReportStep(S.idx, TOTAL)
	end

	if (S.idx >= TOTAL) then
		timer.Simple(CFG.completeDelay, function()
			if (IsValid(self)) then
				self:Complete()
			end
		end)
	else
		timer.Simple(CFG.loadDelay, function()
			if (IsValid(self)) then
				self:LoadSeam()
			end
		end)
	end
end

function PANEL:Complete()
	local S = self.S
	if (S.phase == "done") then return end

	S.phase = "done"

	local sum = 0
	for _, a in ipairs(S.accs) do sum = sum + a end
	local avg = (#S.accs > 0) and (sum / #S.accs) or 0

	local clean = 0
	for _, d in ipairs(S.dots) do
		if (d == "clean") then
			clean = clean + 1
		end
	end

	local rank = "C"
	if (avg >= CFG.rankSAvg and S.chips == 0) then
		rank = "S"
	elseif (avg >= CFG.rankAAvg and S.chips <= CFG.rankAChips) then
		rank = "A"
	elseif (avg >= CFG.rankBAvg) then
		rank = "B"
	end

	local fail = avg < CFG.failAvg

	if (rank == "S" or rank == "A") then
		ix.minigame.Sound(CFG.sfx.breachGood)
	elseif (rank == "B") then
		ix.minigame.Sound(CFG.sfx.breachOk)
	else
		ix.minigame.Sound(CFG.sfx.breachBad)
	end

	local haul = self:Haul(avg)

	self:Success({quality = avg})
	self:UpdateAction()

	if (self.bQuiet) then
		self:ShowResult({
			fail = fail,
			title = fail and L("mgCutFailed") or L("mgPassageOpened"),
			sub = fail and "CUT ABORTED" or "BARRIER BREACHED",
			rows = {
				{k = L("mgAverageAccuracy"), v = math.Round(avg * 100).."%"},
				{k = L("mgRetries"), v = S.chips, cls = "bad"}
			},
			button = {
				label = L("codexClose"),
				onClick = function()
					if (IsValid(self)) then
						self:Close()
					end
				end
			}
		})

		return
	end

	self:ShowResult({
		fail = fail,
		title = fail and L("mgVeinShattered") or L("mgVeinOpened"),
		sub = fail and "SEAM FRACTURED · PARTIAL HAUL" or "SEAM WORKED · HAUL SECURED",
		cap = fail and L("mgTooManyChipsPartialHaul") or L("mgBatchSecuredInTheHold"),
		bigValue = haul,
		bigLabel = L("mgRecyclables"),
		rows = {
			{k = L("mgCleanSeams"), v = clean, cls = "good"},
			{k = L("mgAverageAccuracy"), v = math.Round(avg * 100).."%"},
			{k = L("mgChips"), v = S.chips, cls = "bad"},
			{k = L("mgBestStreak"), v = "×"..S.best},
			{k = L("mgCutRank"), v = rank, cls = "rank"}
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
	self.stampUntil = CurTime() + CFG.stampLife
end

function PANEL:Flash(kind)
	self.flashKind = kind
	self.flashUntil = CurTime() + CFG.flashLife
end

function PANEL:ScopePressed(code)
	if (code != MOUSE_LEFT) then return end

	if (self.S.phase == "idle") then
		self:StartCut()
		return
	end

	if (self.S.phase != "cut") then return end

	local x, y = self.device:CursorIn(self.scope)
	self:BeginStroke(x, y)
	self.scope:MouseCapture(true)
end

function PANEL:ScopeReleased()
	if (self.S.drawing) then
		self:FinishStroke()
	end

	self.scope:MouseCapture(false)
end

function PANEL:Think()
	if (!self.S) then return end
	local now = CurTime()
	local dt = math.min(now - (self.lastThink or now), 0.05)
	self.lastThink = now

	local S = self.S

	if (S.phase == "cut" and S.seamEnd and now >= S.seamEnd) then
		self:TimeoutSeam()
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

	if (S.drawing) then
		if (input.IsMouseDown(MOUSE_LEFT)) then
			local x, y = self.device:CursorIn(self.scope)
			if (!self.lastSampleX or Dist(self.lastSampleX, self.lastSampleY, x, y) > CFG.sampleMinMove) then
				self.lastSampleX, self.lastSampleY = x, y
				self:SampleAt(x, y)
			end
		else
			self:FinishStroke()
		end
	end

	if (S.drawing) then
		local host = self.device and IsValid(self.device.host) and self.device.host
		if (host and host:GetNWInt("gcCutLevel", 0) <= 0) then
			self.cutLevel = -1
		end

		self:SignalCut(self.onLine and 2 or 1)
	end
end

function PANEL:RenderScope(w, h)
	if (!self.S) then return end
	local p, S, PA = self.pal, self.S, self.PA

	surface.SetDrawColor(p.mid.r, p.mid.g, p.mid.b, 16)
	local yy = PA.y
	while (yy < PA.y + PA.h) do
		surface.DrawRect(PA.x, yy, PA.w, 1)
		yy = yy + GC.Scale(CFG.strataStep)
	end

	if (S.phase == "cut" and S.seamEnd) then
		local frac = math.Clamp((S.seamEnd - CurTime()) / math.max(0.01, self.seamTime or 1), 0, 1)
		local barCol = (frac > 0.5) and p.main or (frac > 0.22 and GC.colors.amber or Color(255, 74, 60))
		local a = (frac <= 0.22) and (170 + math.sin(CurTime() * 16) * 85) or 220
		local by, bh = PA.y - GC.Scale(9), GC.Scale(4)

		surface.SetDrawColor(GC.WithAlpha(p.mid, 40))
		surface.DrawRect(PA.x, by, PA.w, bh)
		surface.SetDrawColor(GC.WithAlpha(barCol, a))
		surface.DrawRect(PA.x, by, PA.w * frac, bh)
	end

	if (#S.target == 0) then
		draw.SimpleText(L("mgPressInitialiseStartCut"), GC.GetFont("label", 15), w * 0.5, h * 0.5,
			self.C.hint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		self:DrawSparks()
		return
	end

	local target = S.target
	local last = #target

	local intro = S.seamIn and math.Clamp((CurTime() - S.seamIn) / CFG.seamIntro, 0, 1) or 1
	local dimCol   = (intro < 1) and GC.WithAlpha(self.pal.main, 46 * intro) or self.C.targetDim
	local guideCol = (intro < 1) and GC.WithAlpha(self.pal.hot, 80 * intro) or self.C.guide
	local chevCol  = (intro < 1) and GC.WithAlpha(self.pal.hot, 130 * intro) or self.C.chev

	for i = 2, last do
		Line(target[i - 1].x, target[i - 1].y, target[i].x, target[i].y, GC.Scale(CFG.targetW), dimCol)
	end
	for i = 2, last do
		Line(target[i - 1].x, target[i - 1].y, target[i].x, target[i].y, GC.Scale(CFG.guideW), guideCol)
	end

	for _, f in ipairs({0.2, 0.5, 0.8}) do
		local i = math.floor(f * NPTS) + 1
		local a, b = target[i], target[math.min(i + 1, last)]
		local dx, dy = b.x - a.x, b.y - a.y
		local len = math.sqrt(dx * dx + dy * dy)
		if (len > 0.01) then
			dx, dy = dx / len, dy / len
			local s = GC.Scale(CFG.chevS)
			Line(a.x - dx * s - dy * s, a.y - dy * s + dx * s, a.x + dx * s, a.y + dy * s, GC.Scale(CFG.chevW), chevCol)
			Line(a.x - dx * s + dy * s, a.y - dy * s - dx * s, a.x + dx * s, a.y + dy * s, GC.Scale(CFG.chevW), chevCol)
		end
	end

	for i = 2, last do
		if (S.covered[i] and S.covered[i - 1]) then
			Line(target[i - 1].x, target[i - 1].y, target[i].x, target[i].y, GC.Scale(CFG.cutW), p.main)
		end
	end

	local s, e = target[1], target[last]
	if (!S.drawing and S.phase == "cut") then
		local pu = 0.6 + math.sin(CurTime() * 4) * 0.4
		GC.DrawFilledCircle(s.x, s.y, GC.Scale(CFG.startDotR), GC.WithAlpha(p.hot, 255 * pu))
		GC.DrawRing(s.x, s.y, GC.Scale(CFG.startRingR), GC.Scale(CFG.startRingW), GC.WithAlpha(p.hot, 160 * pu))
		draw.SimpleText(L("gcStart"), GC.GetFont("label", 11), s.x + GC.Scale(18), s.y, self.C.startLbl,
			TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	else
		GC.DrawFilledCircle(s.x, s.y, GC.Scale(CFG.startDotIdleR), p.main)
	end

	GC.DrawRing(e.x, e.y, GC.Scale(CFG.endRingR), GC.Scale(CFG.endRingW), self.C.endRing)

	if (intro < 1) then
		local r = Lerp(intro, GC.Scale(CFG.startRingR), GC.Scale(CFG.startRingR) * 4)
		GC.DrawRing(s.x, s.y, r, GC.Scale(CFG.startRingW), GC.WithAlpha(p.hot, 210 * (1 - intro)))
	end

	for i = 2, #S.trail do
		local a, b = S.trail[i - 1], S.trail[i]
		local col = b.within and self.C.trailIn or self.C.trailMiss
		Line(a.x, a.y, b.x, b.y, b.within and GC.Scale(CFG.trailW) or GC.Scale(CFG.trailMissW), col)
	end

	if (S.drawing and #S.trail > 0) then
		local hd = S.trail[#S.trail]
		GC.DrawFilledCircle(hd.x, hd.y, GC.Scale(CFG.headR), p.hot)
		GC.DrawRing(hd.x, hd.y, self.TOL, GC.Scale(CFG.headRingW), self.C.headRing)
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

	local frac = (self.stampUntil - CurTime()) / CFG.stampLife
	local col = GC.colors.tx
	if (self.stampCls == "perfect") then
		col = self.pal.hot
	elseif (self.stampCls == "miss") then
		col = GC.colors.amber
	end

	local size = Lerp(math.Clamp(frac * 1.4, 0, 1), CFG.stampSizeMin, CFG.stampSizeMax)
	draw.SimpleText(self.stampText or "", GC.GetFont("disp", size), w * 0.5, h * 0.30,
		GC.WithAlpha(col, 255 * math.Clamp(frac * 2, 0, 1)), TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

function PANEL:RenderFlash(w, h)
	if (!self.flashUntil or CurTime() > self.flashUntil) then return end

	local frac = (self.flashUntil - CurTime()) / CFG.flashLife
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

	GC.DrawGlowText(L("mgCutter"), GC.GetFont("disp", 48), GC.GetFont("disp", 48, 18), 0, GC.Scale(2),
		p.main, p.glow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	local sy = GC.Scale(56)
	surface.SetDrawColor(p.main)
	draw.NoTexture()
	surface.DrawTexturedRectRotated(GC.Scale(5), sy + GC.Scale(7), GC.Scale(9), GC.Scale(9), 45)

	GC.DrawText(L("mgSeam"), GC.GetFont("label", 15), GC.Scale(14), sy, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetFont(GC.GetFont("label", 15))
	local pw = surface.GetTextSize(L("mgSeam"))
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
		"SEAM CUT",
		GC.GetFont("aur", 11),
		w - GC.Scale(72),
		sy + GC.Scale(2),
		self.C.aurMid,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)

	local bs = GC.Scale(56)
	local bx, by = w - bs, 0
	local notch = GC.Notch(GC.Scale(12), "trbl")
	GC.DrawNotchedRect(bx, by, bs, bs, self.C.badgeFill, notch)
	GC.DrawNotchedBorder(bx, by, bs, bs, p.line, GC.Scale(2), notch)
	Line(bx + bs * 0.3, by + bs * 0.7, bx + bs * 0.7, by + bs * 0.3, GC.Scale(2.5), p.main)
	GC.DrawFilledCircle(bx + bs * 0.32, by + bs * 0.68, GC.Scale(2.6), p.main)
end

function PANEL:PaintAcc(w, h)
	local p, S = self.pal, self.S

	local live = S.drawing and self:LiveAccuracy() or (#S.accs > 0 and S.accs[#S.accs] or 0)
	local pct = math.Round(live * 100)

	GC.DrawText(L("mgCutAccuracy"), GC.GetFont("label", 13), 0, 0, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	GC.DrawAurText(
		"CUT ACCURACY",
		GC.GetFont("aur", 10),
		GC.Scale(150),
		GC.Scale(2),
		self.C.accAur,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local pctCol = (pct < 55) and GC.colors.amber or ((pct < 85) and GC.colors.tx or p.hot)
	GC.DrawText(pct.."%", GC.GetFont("disp", 20), w, 0, pctCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	local onCol = (live < 0.55) and GC.colors.amber or ((live < 0.85) and p.main or p.hot)
	GC.DrawMeter(0, GC.Scale(22), w, GC.Scale(14), 24, math.Round(live * 24), onCol, self.C.meterOff, true)

	local dy = GC.Scale(44)
	GC.DrawText(L("mgSeams"), GC.GetFont("label", 11), 0, dy, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	local dotX = GC.Scale(120)
	local dotR = GC.Scale(4)
	local gap = GC.Scale(16)
	for i = 1, TOTAL do
		local cx = dotX + (i - 1) * gap
		local d = S.dots[i]
		local col = self.C.dotEmpty
		if (d == "clean") then
			col = p.hot
		elseif (d == "ok") then
			col = p.main
		elseif (d == "chip") then
			col = GC.colors.amber
		elseif (i == S.idx + 1 and S.phase == "cut") then
			col = self.C.dotActive
		end
		GC.DrawFilledCircle(cx, dy + GC.Scale(5), dotR, col)
	end

	GC.DrawText(
		math.min(S.idx, TOTAL).."/"..TOTAL,
		GC.GetFont("val", 12),
		w,
		dy,
		GC.colors.txDim,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)
end

function PANEL:PaintYield(w, h)
	local p, S = self.pal, self.S
	local gap = GC.Scale(12)
	local n = self.bQuiet and 2 or (self.showStreak and 3 or 2)
	local cellW = (w - gap * (n - 1)) / n
	local notch = GC.Notch(GC.Scale(9), "tr")

	local function Cell(x, kColor, k, kAur, vText, vColor, vSize)
		GC.DrawNotchedRect(x, 0, cellW, h, self.C.cellFill, notch)
		GC.DrawNotchedBorder(x, 0, cellW, h, p.line, math.max(1, GC.Scale(1)), notch)

		surface.SetDrawColor(kColor)
		draw.NoTexture()
		surface.DrawTexturedRectRotated(x + GC.Scale(14), GC.Scale(16), GC.Scale(7), GC.Scale(7), 45)
		GC.DrawText(k, GC.GetFont("label", 11), x + GC.Scale(22), GC.Scale(11), kColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

		GC.DrawGlowText(vText, GC.GetFont("disp", vSize or 40), GC.GetFont("disp", vSize or 40, 12),
			x + GC.Scale(14), GC.Scale(30), vColor, GC.WithAlpha(vColor, 120), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end

	local col = 0
	local function NextX()
		local x = col * (cellW + gap)
		col = col + 1

		return x
	end

	if (self.bQuiet) then
		Cell(NextX(), p.main, L("mgCut"), nil, math.min(S.idx, TOTAL).."/"..TOTAL, p.hot, 40)
	else
		Cell(NextX(), GC.colors.amber, L("mgRecyclablesRaw"), nil, tostring(self:Haul(self:AvgSoFar())), GC.colors.amber, 46)

		if (self.showStreak) then
			Cell(NextX(), p.main, L("hmStreakLabel"), nil, "×"..S.combo, p.hot, 38)
		end
	end

	local avgText = (#S.accs > 0) and (math.Round(self:AvgSoFar() * 100).."%") or "—"
	Cell(NextX(), GC.colors.txDim, L("mgAvg"), nil, avgText, GC.colors.tx, 38)
end

function PANEL:PaintAction(w, h)
	if (self.S.phase != "cut") then return end

	local p = self.pal
	local chipW, chipH = GC.Scale(46), GC.Scale(26)
	local cy = h * 0.5

	GC.DrawNotchedRect(0, cy - chipH * 0.5, chipW, chipH, p.main, GC.Notch(GC.Scale(6), "trbl"))
	GC.DrawText(L("eventLmb"), GC.GetFont("disp", 15), chipW * 0.5, cy, GC.colors.ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	GC.DrawText(
		L("mgTraceTheSeamDragTo"),
		GC.GetFont("label", 14),
		chipW + GC.Scale(12),
		cy,
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixGCMG_MiningCut", PANEL, "EditablePanel")
