local GC = ix.gratua

local CFG = {
	TOTAL = 3,
	TOL = 0.16,

	KEY_NUDGE = 0.42,

	DRIFT_RATE = 0.6,
	WOBBLE_CALM = 0.05,
	WOBBLE_STORM = 0.13,
	STORM_MIN = 4,
	STORM_MAX = 7,
	STORM_JOLT = 0.16,

	STRENGTH_EASE = 10,
	DL_RATE = 30,
	DL_DRAIN = 9,
	STEADY_THRESH = 0.85,

	CAP_GAIN = 120,
	CAP_HOLD = 0.6,

	RANK_S = 0.7,
	RANK_A = 0.5,
	RANK_B = 0.32,
	FAIL = 0.32,

	SPARK_COUNT = 16,
	SPARK_SPEED = 120,

	FIELD_MARGIN_FRAC = 0.10,
	FIELD_MARGIN_PAD = 18,
	GRID = 8,

	RING_BASE = 14,
	RING_STEP = 12,
	RING_PULSE = 3,

	RETICLE_FAR = 38,
	RETICLE_NEAR = 9,

	ATTUNE_BAR_THICK = 4,

	STAMP_POS = 0.30
}

local TOTAL = CFG.TOTAL
local TOL = CFG.TOL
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

local function Rnd(a, b)
	return a + math.random() * (b - a)
end

local PANEL = {}

local PHASE_TXT = {
	idle = "dlgpWaiting",
	tune = "mgTuning",
	wait = "deadeyeStAcq",
	done = "storyAdminFinishedCount"
}

function PANEL:OnBuild()
	self.S = {
		phase = "idle",
		cur = {x = 0.5, y = 0.5},
		tgt = {x = 0.5, y = 0.5},
		base = {x = 0.5, y = 0.5},
		drift = 0,
		dl = 0,
		captured = 0,
		scrap = 0,
		strength = 0,
		steadyAcc = 0,
		steadyN = 0,
		holdAcc = 0,
		holdN = 0,
		storm = 0,
		stormNext = 0,
		sigStart = 0,
		fastest = nil,
		fa = 0,
		pa = 0,
		t = 0,
		sparks = {}
	}
	self.PA = {x = 0, y = 0, w = 0, h = 0}
	self.lastThink = CurTime()

	local pal = self.pal
	self.C = {
		gridFrame = GC.WithAlpha(pal.mid, 64),
		axisLabel = GC.WithAlpha(pal.mid, 220),
		idleHint = GC.WithAlpha(pal.mid, 150),
		stormText = Color(255, 90, 77, 204)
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

	self.accP = self.content:Add("EditablePanel")
	self.accP:Dock(BOTTOM)
	self.accP:SetTall(GC.Scale(72))
	self.accP.Paint = function(_, w, h) self:PaintAcc(w, h) end

	self.scope = self.content:Add("EditablePanel")
	self.scope:Dock(FILL)
	self.scope:DockMargin(0, GC.Scale(8), 0, GC.Scale(8))
	self.scope:SetMouseInputEnabled(true)
	self.scope:SetCursor("crosshair")
	self.scope.Paint = function(_, w, h) self:RenderScope(w, h) end
	self.scope.PaintOver = function(_, w, h) self:RenderFlash(w, h) end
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
	self.startBtn.DoClick = function() self:StartTune() end

	self:SetKeyboardInputEnabled(true)
	self:UpdateAction()
end

function PANEL:FieldRect()
	local w, h = self.scope:GetWide(), self.scope:GetTall()
	local m = math.min(w, h) * CFG.FIELD_MARGIN_FRAC + GC.Scale(CFG.FIELD_MARGIN_PAD)

	return {x = m, y = m, w = w - m * 2, h = h - m * 2}
end

function PANEL:NewTarget()
	local S = self.S
	S.base = {x = Rnd(0.18, 0.82), y = Rnd(0.18, 0.82)}
	S.tgt = {x = S.base.x, y = S.base.y}
	S.drift = Rnd(0, TAU)
	S.dl = 0
	S.sigStart = S.t
	S.holdAcc = 0
	S.holdN = 0
	S.stormNext = S.t + Rnd(3.5, 6)
end

function PANEL:StartTune()
	local S = self.S
	if (S.phase != "idle") then return end

	S.phase = "tune"
	S.cur = {x = 0.5, y = 0.5}
	S.captured = 0
	S.scrap = 0
	S.steadyAcc = 0
	S.steadyN = 0
	S.fastest = nil
	S.storm = 0
	S.t = 0
	self:NewTarget()
	self:UpdateAction()
end

function PANEL:UpdateAction()
	self.startBtn:SetVisible(self.S.phase == "idle")
end

function PANEL:AttuneAxes()
	local S = self.S
	local dx = math.abs(S.cur.x - S.tgt.x)
	local dy = math.abs(S.cur.y - S.tgt.y)
	local f = math.Clamp(1 - dx / TOL, 0, 1)
	local p = math.Clamp(1 - dy / TOL, 0, 1)

	return f, p, f * p
end

function PANEL:Spark(x, y, vx, vy, life, color, sz)
	self.S.sparks[#self.S.sparks + 1] = {x = x, y = y, vx = vx, vy = vy, life = life, color = color, sz = sz}
end

function PANEL:Update(dt)
	local S = self.S
	if (S.phase != "tune") then return end

	S.t = S.t + dt

	local sp = CFG.KEY_NUDGE * dt
	if (input.IsKeyDown(KEY_A)) then
		S.cur.x = S.cur.x - sp
	end

	if (input.IsKeyDown(KEY_D)) then
		S.cur.x = S.cur.x + sp
	end

	if (input.IsKeyDown(KEY_W)) then
		S.cur.y = S.cur.y - sp
	end

	if (input.IsKeyDown(KEY_S)) then
		S.cur.y = S.cur.y + sp
	end
	S.cur.x = math.Clamp(S.cur.x, 0, 1)
	S.cur.y = math.Clamp(S.cur.y, 0, 1)

	S.drift = S.drift + dt * CFG.DRIFT_RATE
	local wob = CFG.WOBBLE_CALM
	if (S.t >= S.stormNext) then
		S.storm = 1.1
		S.stormNext = S.t + Rnd(CFG.STORM_MIN, CFG.STORM_MAX)
		S.base.x = math.Clamp(S.base.x + Rnd(-CFG.STORM_JOLT, CFG.STORM_JOLT), 0.16, 0.84)
		S.base.y = math.Clamp(S.base.y + Rnd(-CFG.STORM_JOLT, CFG.STORM_JOLT), 0.16, 0.84)
	end

	if (S.storm > 0) then
		S.storm = S.storm - dt
		wob = CFG.WOBBLE_STORM
	end
	S.tgt.x = math.Clamp(S.base.x + math.sin(S.drift) * wob, 0.05, 0.95)
	S.tgt.y = math.Clamp(S.base.y + math.cos(S.drift * 0.8) * wob, 0.05, 0.95)

	local f, p, s = self:AttuneAxes()
	S.strength = Lerp(math.Clamp(dt * CFG.STRENGTH_EASE, 0, 1), S.strength, s)
	S.fa = f
	S.pa = p

	if (s > 0.4) then
		S.dl = math.Clamp(S.dl + s * CFG.DL_RATE * dt, 0, 100)
	else
		S.dl = math.Clamp(S.dl - CFG.DL_DRAIN * dt, 0, 100)
	end

	S.holdN = S.holdN + 1
	if (s > CFG.STEADY_THRESH) then
		S.holdAcc = S.holdAcc + 1
	end
	S.steadyN = S.steadyN + 1
	if (s > CFG.STEADY_THRESH) then
		S.steadyAcc = S.steadyAcc + 1
	end

	if (S.dl >= 100) then
		self:CaptureSignal()
	end
end

function PANEL:CaptureSignal()
	local S = self.S
	local hold = (S.holdN > 0) and (S.holdAcc / S.holdN) or 0
	local time = S.t - S.sigStart
	local gain = math.Round(CFG.CAP_GAIN * (1 + hold * CFG.CAP_HOLD))
	S.scrap = S.scrap + gain
	S.captured = S.captured + 1
	if (S.fastest == nil or time < S.fastest) then
		S.fastest = time
	end

	self:Stamp(L("mgSignalLockedS", gain), "perfect")
	self:Flash("perfect")

	local fr = self:FieldRect()
	local cx = fr.x + S.tgt.x * fr.w
	local cy = fr.y + S.tgt.y * fr.h
	for _ = 1, CFG.SPARK_COUNT do
		local a, vsp = math.random() * TAU, math.random() * GC.Scale(CFG.SPARK_SPEED)
		self:Spark(cx, cy, math.cos(a) * vsp, math.sin(a) * vsp, 0.6,
			(math.random() > 0.5) and self.pal.hot or GC.colors.amber, GC.Scale(1.6))
	end

	if (S.captured >= TOTAL) then
		S.phase = "wait"
		timer.Simple(0.52, function()
			if (IsValid(self)) then
				self:Complete()
			end
		end)
	else
		self:NewTarget()
	end
end

function PANEL:Complete()
	local S = self.S
	if (S.phase == "done") then return end

	S.phase = "done"

	local steady = (S.steadyN > 0) and (S.steadyAcc / S.steadyN) or 0

	local rank = "C"
	if (steady >= CFG.RANK_S) then
		rank = "S"
	elseif (steady >= CFG.RANK_A) then
		rank = "A"
	elseif (steady >= CFG.RANK_B) then
		rank = "B"
	end

	local fail = steady < CFG.FAIL

	self:Success({quality = steady})
	self:UpdateAction()

	self:ShowResult({
		fail = fail,
		title = fail and L("mgAirwavesLost") or L("mgAirwavesCleared"),
		sub = fail and "SIGNALS LOST · PARTIAL DATA" or "SIGNALS CAPTURED · DATA SECURED",
		cap = fail and L("mgWeakLockPartialData") or L("mgDataSecuredInTheHold"),
		bigValue = S.scrap,
		bigLabel = L("mgScrapUnits"),
		rows = {
			{k = L("mgSignalsLocked"), v = S.captured.."/"..TOTAL, cls = "good"},
			{k = L("mgAverageStability"), v = math.Round(steady * 100).."%"},
			{k = L("mgFastestLock"), v = (S.fastest != nil) and (L("mgSs", string.format("%.1f", S.fastest))) or "—", cls = "bad"},
			{k = L("mgAirwavesRank"), v = rank, cls = "rank"}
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

function PANEL:SetFromPointer()
	local fr = self:FieldRect()
	local x, y = self.device:CursorIn(self.scope)
	self.S.cur.x = math.Clamp((x - fr.x) / fr.w, 0, 1)
	self.S.cur.y = math.Clamp((y - fr.y) / fr.h, 0, 1)
end

function PANEL:ScopePressed(code)
	if (code != MOUSE_LEFT) then return end

	if (self.S.phase == "idle") then
		self:StartTune()
		return
	end

	if (self.S.phase != "tune") then return end

	self.dragging = true
	self:SetFromPointer()
	self.scope:MouseCapture(true)
end

function PANEL:ScopeReleased()
	self.dragging = false
	self.scope:MouseCapture(false)
end

function PANEL:Think()
	if (!self.S) then return end
	local now = CurTime()
	local dt = math.min(now - (self.lastThink or now), 0.05)
	self.lastThink = now

	local S = self.S

	if (self.dragging and S.phase == "tune") then
		if (input.IsMouseDown(MOUSE_LEFT)) then
			self:SetFromPointer()
		else
			self.dragging = false
			self.scope:MouseCapture(false)
		end
	end

	self:Update(dt)

	for i = #S.sparks, 1, -1 do
		local sp = S.sparks[i]
		sp.life = sp.life - dt * 2
		if (sp.life <= 0) then
			table.remove(S.sparks, i)
		else
			sp.x = sp.x + sp.vx * dt
			sp.y = sp.y + sp.vy * dt
			sp.vx = sp.vx * 0.9
			sp.vy = sp.vy * 0.9
		end
	end
end

function PANEL:RenderScope(w, h)
	if (!self.S) then return end
	local p, S = self.pal, self.S
	local fr = self:FieldRect()

	GC.DrawNotchedBorder(fr.x, fr.y, fr.w, fr.h, self.C.gridFrame, math.max(1, GC.Scale(1)), nil)
	surface.SetDrawColor(p.main.r, p.main.g, p.main.b, 15)
	for i = 1, CFG.GRID - 1 do
		local gx = fr.x + fr.w * i / CFG.GRID
		surface.DrawRect(gx, fr.y, 1, fr.h)
		local gy = fr.y + fr.h * i / CFG.GRID
		surface.DrawRect(fr.x, gy, fr.w, 1)
	end

	GC.DrawText(L("mgFrequencyFreq"), GC.GetFont("label", 10), fr.x, fr.y + fr.h + GC.Scale(6),
		self.C.axisLabel, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	GC.DrawText(L("mgPolarity"), GC.GetFont("label", 10), fr.x - GC.Scale(8), fr.y,
		self.C.axisLabel, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	if (S.phase == "idle") then
		draw.SimpleText(L("mgPressInitialiseStartSearch"), GC.GetFont("label", 15), w * 0.5, h * 0.5,
			self.C.idleHint, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		self:DrawSparks()
		return
	end

	local Tx = fr.x + S.tgt.x * fr.w
	local Ty = fr.y + S.tgt.y * fr.h
	local Cx = fr.x + S.cur.x * fr.w
	local Cy = fr.y + S.cur.y * fr.h
	local str = S.strength
	local now = CurTime()

	local rev = math.Clamp(str * 1.3, 0.06, 1)
	local jx, jy = 0, 0
	if (S.storm > 0) then
		jx, jy = Rnd(-2, 2), Rnd(-2, 2)
	end
	for i = 0, 2 do
		local rr = GC.Scale(CFG.RING_BASE + i * CFG.RING_STEP) + math.sin(now / 0.3 + i) * GC.Scale(CFG.RING_PULSE)
		GC.DrawRing(Tx + jx, Ty + jy, rr, math.max(1, GC.Scale(1.5)), GC.WithAlpha(p.hot, 255 * rev * (0.5 - i * 0.13)))
	end
	GC.DrawFilledCircle(Tx + jx, Ty + jy, GC.Scale(3.5), GC.WithAlpha(p.hot, 255 * rev))

	if (str > 0.55) then
		Line(Cx, Cy, Tx, Ty, math.max(1, GC.Scale(1)), GC.WithAlpha(p.main, 255 * math.Clamp((str - 0.55) * 1.4, 0, 1)))
	end

	local conv = Lerp(str, GC.Scale(CFG.RETICLE_FAR), GC.Scale(CFG.RETICLE_NEAR))
	local col = (str > 0.85) and p.hot or ((str > 0.4) and p.main or p.mid)
	GC.DrawRing(Cx, Cy, conv, math.max(1, GC.Scale(2)), GC.WithAlpha(col, 230))
	Line(Cx - GC.Scale(13), Cy, Cx + GC.Scale(13), Cy, math.max(1, GC.Scale(2)), GC.WithAlpha(col, 230))
	Line(Cx, Cy - GC.Scale(13), Cx, Cy + GC.Scale(13), math.max(1, GC.Scale(2)), GC.WithAlpha(col, 230))
	GC.DrawFilledCircle(Cx, Cy, GC.Scale(2.5), col)

	surface.SetDrawColor(p.main.r, p.main.g, p.main.b, 179)
	surface.DrawRect(fr.x, fr.y + fr.h + GC.Scale(4), fr.w * (S.fa or 0), GC.Scale(CFG.ATTUNE_BAR_THICK))
	surface.DrawRect(fr.x - GC.Scale(8), fr.y + fr.h - fr.h * (S.pa or 0), GC.Scale(CFG.ATTUNE_BAR_THICK), fr.h * (S.pa or 0))

	if (S.storm > 0) then
		surface.SetDrawColor(255, 90, 77, 13 * math.random())
		surface.DrawRect(fr.x, fr.y, fr.w, fr.h)
		draw.SimpleText(L("mgInterferenceStorm"), GC.GetFont("label", 11), w * 0.5, fr.y + GC.Scale(16),
			self.C.stormText, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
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
	draw.SimpleText(self.stampText or "", GC.GetFont("disp", size), w * 0.5, h * CFG.STAMP_POS,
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

	GC.DrawGlowText(L("mgDamper"), GC.GetFont("disp", 48), GC.GetFont("disp", 48, 18), 0, GC.Scale(2),
		p.main, p.glow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	local sy = GC.Scale(56)
	surface.SetDrawColor(p.main)
	draw.NoTexture()
	surface.DrawTexturedRectRotated(GC.Scale(5), sy + GC.Scale(7), GC.Scale(9), GC.Scale(9), 45)

	GC.DrawText(L("mgAirwaves"), GC.GetFont("label", 15), GC.Scale(14), sy, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetFont(GC.GetFont("label", 15))
	local pw = surface.GetTextSize(L("mgAirwaves"))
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
		"ATTUNE SEQ",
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
	local warn = S.storm > 0
	local bcol = warn and GC.colors.amber or p.main
	GC.DrawNotchedRect(bx, by, bs, bs, GC.WithAlpha(bcol, 14), notch)
	GC.DrawNotchedBorder(bx, by, bs, bs, warn and GC.WithAlpha(GC.colors.amber, 130) or p.line, GC.Scale(2), notch)
	local wx, wy = bx + bs * 0.16, by + bs * 0.5
	local span = bs * 0.68
	Line(wx, wy, wx + span * 0.18, wy, math.max(1, GC.Scale(2)), bcol)
	Line(wx + span * 0.18, wy, wx + span * 0.30, wy - bs * 0.20, math.max(1, GC.Scale(2)), bcol)
	Line(wx + span * 0.30, wy - bs * 0.20, wx + span * 0.54, wy + bs * 0.20, math.max(1, GC.Scale(2)), bcol)
	Line(wx + span * 0.54, wy + bs * 0.20, wx + span * 0.66, wy - bs * 0.10, math.max(1, GC.Scale(2)), bcol)
	Line(wx + span * 0.66, wy - bs * 0.10, wx + span, wy, math.max(1, GC.Scale(2)), bcol)
end

function PANEL:PaintAcc(w, h)
	local p, S = self.pal, self.S

	local pct = math.Round(S.strength * 100)

	GC.DrawText(L("mgSignal"), GC.GetFont("label", 13), 0, 0, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	GC.DrawAurText(
		"SIGNAL LOCK",
		GC.GetFont("aur", 10),
		GC.Scale(86),
		GC.Scale(2),
		GC.WithAlpha(p.mid, 180),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	local pctCol = (pct < 40) and GC.colors.amber or ((pct < 85) and GC.colors.tx or p.hot)
	GC.DrawText(pct.."%", GC.GetFont("disp", 20), w, 0, pctCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	local onCol = (S.strength < 0.4) and GC.colors.amber or ((S.strength < 0.85) and p.main or p.hot)
	GC.DrawMeter(0, GC.Scale(22), w, GC.Scale(14), 24, math.Round(S.strength * 24), onCol, GC.WithAlpha(p.mid, 60), true)

	local dy = GC.Scale(46)
	GC.DrawText(L("mgLoadingDownload"), GC.GetFont("label", 11), 0, dy, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	local barX = GC.Scale(170)
	local barW = w - barX - GC.Scale(54)
	local barY = dy + GC.Scale(2)
	local barH = GC.Scale(10)
	GC.DrawNotchedBorder(barX, barY, barW, barH, p.line, math.max(1, GC.Scale(1)), nil)
	if (S.dl > 0) then
		surface.SetDrawColor(p.main)
		surface.DrawRect(barX + 1, barY + 1, (barW - 2) * (S.dl / 100), barH - 2)
	end
	GC.DrawText(math.Round(S.dl).."%", GC.GetFont("val", 12), w, dy, GC.colors.txDim, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)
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
	Cell(cellW + gap, p.main, L("mgSignals"), S.captured.."/"..TOTAL, p.hot, 38)

	local steady = (S.steadyN > 0) and (S.steadyAcc / S.steadyN) or 0
	local steadyText = (S.steadyN > 0) and (math.Round(steady * 100).."%") or "—"
	Cell((cellW + gap) * 2, GC.colors.txDim, L("mgStabil"), steadyText, GC.colors.tx, 38)
end

function PANEL:PaintAction(w, h)
	if (self.S.phase == "idle") then return end

	local p = self.pal
	local chipW, chipH = GC.Scale(58), GC.Scale(26)
	local cy = h * 0.5

	GC.DrawNotchedRect(0, cy - chipH * 0.5, chipW, chipH, p.main, GC.Notch(GC.Scale(6), "trbl"))
	GC.DrawText(L("mgMouse"), GC.GetFont("disp", 14), chipW * 0.5, cy, GC.colors.ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	GC.DrawText(
		L("mgTuningTune"),
		GC.GetFont("label", 14),
		chipW + GC.Scale(12),
		cy,
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	local chip2X = chipW + GC.Scale(12)
	surface.SetFont(GC.GetFont("label", 14))
	chip2X = chip2X + surface.GetTextSize(L("mgTuningTune")) + GC.Scale(18)
	GC.DrawNotchedRect(chip2X, cy - chipH * 0.5, chipW, chipH, GC.WithAlpha(p.main, 40), GC.Notch(GC.Scale(6), "trbl"))
	GC.DrawNotchedBorder(
		chip2X,
		cy - chipH * 0.5,
		chipW,
		chipH,
		p.line,
		math.max(1, GC.Scale(1)),
		GC.Notch(GC.Scale(6), "trbl")
	)
	GC.DrawText("WASD", GC.GetFont("disp", 14), chip2X + chipW * 0.5, cy, p.main, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	GC.DrawText(
		L("mgFine"),
		GC.GetFont("label", 14),
		chip2X + chipW + GC.Scale(12),
		cy,
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixGCMG_Attune", PANEL, "EditablePanel")
