local GC = ix.gratua

local CFG = {
	NBITS = 7,
	NHAZ = 2,

	PULL_R = 92,
	CAP_R = 30,
	HAZ_R = 24,

	TIME = 32,
	VALUE = 70,

	BIT_MARGIN = 20,
	HAZ_MARGIN = 40,
	BIT_VEL = 30,
	HAZ_VEL = 45,

	BOUNCE_INSET = 10,
	PULL_FORCE = 620,
	DAMPING = 0.86,
	HELD_ORBIT = 16,
	HELD_EASE = 12,
	HELD_SPIN = 3,

	STUN = 0.85,
	DISCHARGE_SPEED = 180,

	RANK_S_COL = 16,
	RANK_S_ZAPS = 0,
	RANK_A_COL = 12,
	RANK_A_ZAPS = 1,
	RANK_B_COL = 7,
	QUALITY_DIV = 16,

	FIELD_MARGIN_F = 0.06,
	FIELD_MARGIN_PX = 14,

	COLL_R = 46,
	COLL_OFF = 50,
	COLL_PULSE = 0.1,
	COLL_PULSE_A = 51,

	TETHER_THICK = 1,
	BIT_SIZE = 4,
	HAZ_DIAMOND = 7,
	RETICLE_RING = 15,
	RETICLE_ARM_OUT = 19,
	RETICLE_ARM_IN = 9,
	GRID_STEP = 32,
	STUN_LABEL_OFF = 26
}

local NBITS = CFG.NBITS
local NHAZ = CFG.NHAZ
local PULL_R = CFG.PULL_R
local CAP_R = CFG.CAP_R
local HAZ_R = CFG.HAZ_R
local TIME = CFG.TIME
local VALUE = CFG.VALUE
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

local function Diamond(cx, cy, r, color)
	GC.DrawPoly({
		{x = cx, y = cy - r, u = 0, v = 0},
		{x = cx + r, y = cy, u = 0, v = 0},
		{x = cx, y = cy + r, u = 0, v = 0},
		{x = cx - r, y = cy, u = 0, v = 0}
	}, color)
end

local PANEL = {}

local PHASE_TXT = {
	idle = "dlgpWaiting",
	collect = "mgGathering",
	done = "storyAdminFinishedCount"
}

function PANEL:OnBuild()
	self.S = {
		phase = "idle",
		bits = {},
		haz = {},
		reticle = {x = 0, y = 0},
		coll = {x = 0, y = 0, r = 0},
		scrap = 0,
		collected = 0,
		best = 0,
		zaps = 0,
		stun = 0,
		t = 0,
		dep = 0,
		sparks = {}
	}
	self.PA = {x = 0, y = 0, w = 0, h = 0}
	self.lastThink = CurTime()

	local pal = self.pal
	self.C = {
		gridBorder = GC.WithAlpha(pal.mid, 51),
		idleText = GC.WithAlpha(pal.mid, 150),
		collInner = GC.WithAlpha(GC.colors.amber, 76),
		collLabel = GC.WithAlpha(GC.colors.amber, 230),
		tether = GC.WithAlpha(pal.main, 51),
		charged = Color(255, 90, 77)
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

	self.timeP = self.content:Add("EditablePanel")
	self.timeP:Dock(BOTTOM)
	self.timeP:SetTall(GC.Scale(50))
	self.timeP.Paint = function(_, w, h) self:PaintTime(w, h) end

	self.scope = self.content:Add("EditablePanel")
	self.scope:Dock(FILL)
	self.scope:DockMargin(0, GC.Scale(8), 0, GC.Scale(8))
	self.scope:SetMouseInputEnabled(true)
	self.scope:SetCursor("crosshair")
	self.scope.Paint = function(_, w, h) self:RenderScope(w, h) end
	self.scope.PaintOver = function(_, w, h) self:RenderFlash(w, h) end
	self.scope.PerformLayout = function() self:LayoutField() end
	self.scope.OnMousePressed = function(_, code) self:ScopePressed(code) end

	self.startBtn = self.actionP:Add("ixGratuaButton")
	self.startBtn:SetActiveText(L("mgInitialise"))
	self.startBtn:SetButtonStyle("solid")
	self.startBtn:SetAccent(self.pal.main)
	self.startBtn:SetAccentHot(self.pal.hot)
	self.startBtn:SetTextSizeRef(26)
	self.startBtn:SetNotchRef(16)
	self.startBtn:Dock(FILL)
	self.startBtn.DoClick = function() self:StartRun() end

	self:UpdateAction()
end

function PANEL:LayoutField()
	local w, h = self.scope:GetWide(), self.scope:GetTall()
	local m = math.min(w, h) * CFG.FIELD_MARGIN_F + GC.Scale(CFG.FIELD_MARGIN_PX)
	self.PA = {x = m, y = m, w = w - m * 2, h = h - m * 2}
end

function PANEL:SpawnBit()
	local p = self.PA
	return {
		x = math.Rand(p.x + GC.Scale(CFG.BIT_MARGIN), p.x + p.w - GC.Scale(CFG.BIT_MARGIN)),
		y = math.Rand(p.y + GC.Scale(CFG.BIT_MARGIN), p.y + p.h - GC.Scale(CFG.BIT_MARGIN)),
		vx = GC.Scale(math.Rand(-CFG.BIT_VEL, CFG.BIT_VEL)),
		vy = GC.Scale(math.Rand(-CFG.BIT_VEL, CFG.BIT_VEL)),
		state = "free",
		spin = math.Rand(0, TAU)
	}
end

function PANEL:SpawnHaz()
	local p = self.PA
	return {
		x = math.Rand(p.x + GC.Scale(CFG.HAZ_MARGIN), p.x + p.w - GC.Scale(CFG.HAZ_MARGIN)),
		y = math.Rand(p.y + GC.Scale(CFG.HAZ_MARGIN), p.y + p.h - GC.Scale(CFG.HAZ_MARGIN)),
		vx = GC.Scale(math.Rand(-CFG.HAZ_VEL, CFG.HAZ_VEL)),
		vy = GC.Scale(math.Rand(-CFG.HAZ_VEL, CFG.HAZ_VEL))
	}
end

function PANEL:StartRun()
	local S = self.S
	if (S.phase != "idle") then return end

	self:LayoutField()
	local p = self.PA

	S.phase = "collect"
	S.scrap, S.collected, S.best, S.zaps, S.stun, S.t, S.dep = 0, 0, 0, 0, 0, 0, 0
	S.coll = {x = p.x + p.w - GC.Scale(CFG.COLL_OFF), y = p.y + GC.Scale(CFG.COLL_OFF), r = GC.Scale(CFG.COLL_R)}
	S.reticle = {x = p.x + p.w * 0.5, y = p.y + p.h * 0.6}

	S.bits = {}
	for _ = 1, NBITS do S.bits[#S.bits + 1] = self:SpawnBit() end
	S.haz = {}
	for _ = 1, NHAZ do S.haz[#S.haz + 1] = self:SpawnHaz() end

	self:UpdateAction()
end

function PANEL:UpdateAction()
	self.startBtn:SetVisible(self.S.phase == "idle")
end

function PANEL:Bounce(o, p)
	local pad = GC.Scale(CFG.BOUNCE_INSET)
	if (o.x < p.x + pad) then
		o.x = p.x + pad
		o.vx = math.abs(o.vx)
	end

	if (o.x > p.x + p.w - pad) then
		o.x = p.x + p.w - pad
		o.vx = -math.abs(o.vx)
	end

	if (o.y < p.y + pad) then
		o.y = p.y + pad
		o.vy = math.abs(o.vy)
	end

	if (o.y > p.y + p.h - pad) then
		o.y = p.y + p.h - pad
		o.vy = -math.abs(o.vy)
	end
end

function PANEL:Spark(x, y, vx, vy, life, color, sz)
	self.S.sparks[#self.S.sparks + 1] = {x = x, y = y, vx = vx, vy = vy, life = life, color = color, sz = sz}
end

function PANEL:Discharge()
	local S = self.S
	if (S.stun > 0) then return end
	S.zaps = S.zaps + 1
	S.stun = CFG.STUN

	for _, b in ipairs(S.bits) do
		if (b.state == "held") then
			b.state = "free"
			local a = math.Rand(0, TAU)
			b.vx = math.cos(a) * GC.Scale(CFG.DISCHARGE_SPEED)
			b.vy = math.sin(a) * GC.Scale(CFG.DISCHARGE_SPEED)
		end
	end

	for _ = 1, 14 do
		local a, sp = math.random() * TAU, math.random() * GC.Scale(120)
		self:Spark(S.reticle.x, S.reticle.y, math.cos(a) * sp, math.sin(a) * sp, 0.5,
			(math.random() > 0.5) and Color(255, 90, 77) or GC.colors.amber, GC.Scale(1.6))
	end

	self:Stamp(L("mgDischarge"), "miss")
	self:Flash("danger")
end

function PANEL:Update(dt)
	local S = self.S
	if (S.phase != "collect") then return end

	S.t = S.t + dt
	if (S.stun > 0) then
		S.stun = S.stun - dt
	end
	S.dep = math.max(0, S.dep - dt * 3)

	local p, R = self.PA, S.reticle
	local active = S.stun <= 0

	for _, h in ipairs(S.haz) do
		h.x = h.x + h.vx * dt
		h.y = h.y + h.vy * dt
		self:Bounce(h, p)
		if (active and Dist(h.x, h.y, R.x, R.y) < GC.Scale(HAZ_R) + GC.Scale(8)) then
			self:Discharge()
		end
	end

	for _, b in ipairs(S.bits) do
		if (b.state == "free") then
			b.x = b.x + b.vx * dt
			b.y = b.y + b.vy * dt
			self:Bounce(b, p)
			b.spin = b.spin + dt * 2

			local d = Dist(b.x, b.y, R.x, R.y)
			if (active and d < GC.Scale(PULL_R)) then
				local f = (1 - d / GC.Scale(PULL_R)) * GC.Scale(CFG.PULL_FORCE) * dt
				b.vx = b.vx + (R.x - b.x) / d * f
				b.vy = b.vy + (R.y - b.y) / d * f
				b.vx = b.vx * CFG.DAMPING
				b.vy = b.vy * CFG.DAMPING
				if (d < GC.Scale(CAP_R)) then
					b.state = "held"
				end
			end
		elseif (b.state == "held") then
			b.x = Lerp(math.Clamp(dt * CFG.HELD_EASE, 0, 1), b.x, R.x + math.cos(b.spin) * GC.Scale(CFG.HELD_ORBIT))
			b.y = Lerp(math.Clamp(dt * CFG.HELD_EASE, 0, 1), b.y, R.y + math.sin(b.spin) * GC.Scale(CFG.HELD_ORBIT))
			b.spin = b.spin + dt * CFG.HELD_SPIN
		end
	end

	if (Dist(R.x, R.y, S.coll.x, S.coll.y) < S.coll.r) then
		local banked = 0
		for _, b in ipairs(S.bits) do
			if (b.state == "held") then
				b.state = "gone"
				banked = banked + 1
			end
		end

		if (banked > 0) then
			S.scrap = S.scrap + banked * VALUE
			S.collected = S.collected + banked
			S.best = math.max(S.best, banked)
			S.dep = 1
			self:Stamp("+"..(banked * VALUE), "perfect")
			self:Flash("perfect")

			local kept = {}
			for _, b in ipairs(S.bits) do
				if (b.state != "gone") then
					kept[#kept + 1] = b
				end
			end
			S.bits = kept
			while (#S.bits < NBITS) do S.bits[#S.bits + 1] = self:SpawnBit() end
		end
	end

	if (TIME - S.t <= 0) then
		self:Complete()
	end
end

function PANEL:Complete()
	local S = self.S
	if (S.phase == "done") then return end

	S.phase = "done"

	local rank = "C"
	if (S.collected >= CFG.RANK_S_COL and S.zaps == CFG.RANK_S_ZAPS) then
		rank = "S"
	elseif (S.collected >= CFG.RANK_A_COL and S.zaps <= CFG.RANK_A_ZAPS) then
		rank = "A"
	elseif (S.collected >= CFG.RANK_B_COL) then
		rank = "B"
	end

	local fail = S.collected < 5

	local quality = math.Clamp(S.collected / CFG.QUALITY_DIV, 0, 1)

	self:Success({quality = quality})
	self:UpdateAction()

	self:ShowResult({
		fail = fail,
		title = fail and L("mgFieldLost") or L("mgFieldCleared"),
		sub = fail and "FIELD LOST · PARTIAL HAUL" or "DEBRIS COLLECTED · HAUL SECURED",
		cap = fail and L("mgTooLittleGatheredPartialHaul") or L("mgBatchSecuredInTheHold"),
		bigValue = S.scrap,
		bigLabel = L("mgScrapUnits"),
		rows = {
			{k = L("mgFragmentsGathered"), v = S.collected, cls = "good"},
			{k = L("mgBestBatch"), v = S.best, cls = "bad"},
			{k = L("mgDischarges"), v = S.zaps, cls = "bad"},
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
		self:StartRun()
		return
	end

	if (self.S.phase != "collect") then return end

	local x, y = self.device:CursorIn(self.scope)
	self.S.reticle.x, self.S.reticle.y = x, y
end

function PANEL:Think()
	if (!self.S) then return end
	local now = CurTime()
	local dt = math.min(now - (self.lastThink or now), 0.05)
	self.lastThink = now

	local S = self.S

	if (S.phase == "collect" and self.scope:IsHovered()) then
		local x, y = self.device:CursorIn(self.scope)
		S.reticle.x, S.reticle.y = x, y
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

	self:Update(dt)
end

function PANEL:RenderScope(w, h)
	if (!self.S) then return end
	local p, S, PA = self.pal, self.S, self.PA

	surface.SetDrawColor(p.main.r, p.main.g, p.main.b, 13)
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

	GC.DrawNotchedBorder(PA.x, PA.y, PA.w, PA.h, self.C.gridBorder, math.max(1, GC.Scale(1)))

	if (S.phase == "idle") then
		draw.SimpleText(L("mgPressInitialiseStartGathering"), GC.GetFont("label", 15), w * 0.5, h * 0.5,
			self.C.idleText, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
		self:DrawSparks()
		return
	end

	local c, dep = S.coll, S.dep
	GC.DrawRing(
		c.x,
		c.y,
		c.r * (1 + dep * CFG.COLL_PULSE),
		GC.Scale(2),
		GC.WithAlpha(GC.colors.amber, 204 + dep * CFG.COLL_PULSE_A)
	)
	GC.DrawRing(c.x, c.y, c.r * 0.6, math.max(1, GC.Scale(1.5)), self.C.collInner)
	draw.SimpleText(L("mgGathering"), GC.GetFont("label", 11), c.x, c.y, self.C.collLabel,
		TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

	local R = S.reticle
	for _, b in ipairs(S.bits) do
		if (b.state != "gone") then
			local held = b.state == "held"
			local col = held and p.hot or p.main

			if (b.state == "free" and Dist(b.x, b.y, R.x, R.y) < GC.Scale(PULL_R) and S.stun <= 0) then
				Line(R.x, R.y, b.x, b.y, math.max(1, GC.Scale(CFG.TETHER_THICK)), self.C.tether)
			end

			local r = GC.Scale(CFG.BIT_SIZE)
			local ca, sa = math.cos(b.spin), math.sin(b.spin)
			GC.DrawPoly({
				{x = b.x + (-r * ca - -r * sa), y = b.y + (-r * sa + -r * ca), u = 0, v = 0},
				{x = b.x + (r * ca - -r * sa),  y = b.y + (r * sa + -r * ca),  u = 0, v = 0},
				{x = b.x + (r * ca - r * sa),   y = b.y + (r * sa + r * ca),   u = 0, v = 0},
				{x = b.x + (-r * ca - r * sa),  y = b.y + (-r * sa + r * ca),  u = 0, v = 0}
			}, col)
		end
	end

	for _, hz in ipairs(S.haz) do
		Diamond(hz.x, hz.y, GC.Scale(CFG.HAZ_DIAMOND), self.C.charged)
		local pulse = 0.4 + math.sin(CurTime() * 8.33) * 0.2
		GC.DrawRing(hz.x, hz.y, GC.Scale(HAZ_R), math.max(1, GC.Scale(1)), Color(255, 90, 77, 255 * pulse))
	end

	local stunned = S.stun > 0
	local rc = stunned and self.C.charged or p.hot

	GC.DrawRing(R.x, R.y, GC.Scale(PULL_R), math.max(1, GC.Scale(1)), GC.WithAlpha(rc, 128))
	GC.DrawRing(R.x, R.y, GC.Scale(CFG.RETICLE_RING), GC.Scale(2), rc)
	Line(R.x - GC.Scale(CFG.RETICLE_ARM_OUT), R.y, R.x - GC.Scale(CFG.RETICLE_ARM_IN), R.y, math.max(1, GC.Scale(1.5)), rc)
	Line(R.x + GC.Scale(CFG.RETICLE_ARM_IN), R.y, R.x + GC.Scale(CFG.RETICLE_ARM_OUT), R.y, math.max(1, GC.Scale(1.5)), rc)
	Line(R.x, R.y - GC.Scale(CFG.RETICLE_ARM_OUT), R.x, R.y - GC.Scale(CFG.RETICLE_ARM_IN), math.max(1, GC.Scale(1.5)), rc)
	Line(R.x, R.y + GC.Scale(CFG.RETICLE_ARM_IN), R.x, R.y + GC.Scale(CFG.RETICLE_ARM_OUT), math.max(1, GC.Scale(1.5)), rc)
	if (stunned) then
		draw.SimpleText(L("mgDischarge"), GC.GetFont("label", 11), R.x, R.y - GC.Scale(CFG.STUN_LABEL_OFF), self.C.charged,
			TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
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
	end
end

function PANEL:PaintTitle(w, h)
	local p, S = self.pal, self.S

	GC.DrawGlowText(L("mgMagnet"), GC.GetFont("disp", 48), GC.GetFont("disp", 48, 18), 0, GC.Scale(2),
		p.main, p.glow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	local sy = GC.Scale(56)
	surface.SetDrawColor(p.main)
	draw.NoTexture()
	surface.DrawTexturedRectRotated(GC.Scale(5), sy + GC.Scale(7), GC.Scale(9), GC.Scale(9), 45)

	GC.DrawText(L("mgField"), GC.GetFont("label", 15), GC.Scale(14), sy, GC.colors.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	surface.SetFont(GC.GetFont("label", 15))
	local pw = surface.GetTextSize(L("mgField"))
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
		"MAG-GRAPPLE",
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
	local badgeCol = p.main
	if (S.stun > 0) then
		badgeCol = Color(255, 65, 51)
	elseif (S.phase == "collect" and (TIME - S.t) < 8) then
		badgeCol = GC.colors.amber
	end

	GC.DrawNotchedRect(bx, by, bs, bs, GC.WithAlpha(badgeCol, 14), notch)
	GC.DrawNotchedBorder(bx, by, bs, bs, GC.WithAlpha(badgeCol, 90), GC.Scale(2), notch)
	Line(bx + bs * 0.34, by + bs * 0.30, bx + bs * 0.34, by + bs * 0.62, GC.Scale(2.5), badgeCol)
	Line(bx + bs * 0.66, by + bs * 0.30, bx + bs * 0.66, by + bs * 0.62, GC.Scale(2.5), badgeCol)
	GC.DrawRing(bx + bs * 0.5, by + bs * 0.62, bs * 0.18, GC.Scale(2.5), badgeCol)
end

function PANEL:PaintTime(w, h)
	local p, S = self.pal, self.S

	local left = math.Clamp((TIME - S.t) / TIME, 0, 1)
	if (S.phase == "idle") then
		left = 1
	end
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

	local pctCol = (pct < 25) and GC.colors.amber or ((pct < 50) and GC.colors.tx or p.main)
	GC.DrawText(pct.."%", GC.GetFont("disp", 20), w, 0, pctCol, TEXT_ALIGN_RIGHT, TEXT_ALIGN_TOP)

	local onCol = (left < 0.25) and GC.colors.amber or ((left < 0.5) and p.main or p.hot)
	GC.DrawMeter(0, GC.Scale(26), w, GC.Scale(14), 24, math.Round(left * 24), onCol, GC.WithAlpha(p.mid, 60), true)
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
	Cell(cellW + gap, p.main, L("mgGathered"), tostring(S.collected), p.hot, 38)

	local held = 0
	for _, b in ipairs(S.bits) do
		if (b.state == "held") then
			held = held + 1
		end
	end
	Cell((cellW + gap) * 2, GC.colors.txDim, L("mgLocked"), tostring(held), GC.colors.tx, 38)
end

function PANEL:PaintAction(w, h)
	if (self.S.phase != "collect") then return end

	local p = self.pal
	local chipW, chipH = GC.Scale(56), GC.Scale(26)
	local cy = h * 0.5

	GC.DrawNotchedRect(0, cy - chipH * 0.5, chipW, chipH, p.main, GC.Notch(GC.Scale(6), "trbl"))
	GC.DrawText(L("mgMouse"), GC.GetFont("disp", 14), chipW * 0.5, cy, GC.colors.ink, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
	GC.DrawText(
		L("mgHoldTheLockSteer"),
		GC.GetFont("label", 14),
		chipW + GC.Scale(12),
		cy,
		GC.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	GC.DrawText(
		L("mgRedDischarge"),
		GC.GetFont("label", 13),
		w,
		cy,
		GC.WithAlpha(GC.colors.amber, 220),
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)
end

vgui.Register("ixGCMG_Magnet", PANEL, "EditablePanel")
