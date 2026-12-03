local GC
local upper = string.upper

ix.gcReticle = ix.gcReticle or {}

local ARM, THICK         = 8, 1.5
local GAP_HIP, GAP_ADS   = 12, 6
local SPRD_HIP, SPRD_ADS = 32, 13
local SPREAD_REF         = 0.3
local DOT                = 3
local RING_R, RING_T     = 32, 1.5
local BARW, BARH         = 140, 4
local READOUT_GAP        = 6
local ARC_ROT            = -90
local SHADOW_OFF         = 1
local RING_SEGS          = 48
local KICK_GAP           = 11
local SHOCK_DUR          = 0.4
local IMP_R, IMP_T       = 5, 1.25
local IMP_DOT            = 1.5
local IMP_NEAR, IMP_WIDE = 10, 34
local IMP_RANGE          = 16384
local IMP_BLOCK_GAP      = 64
local IMP_LERP           = 15

local A = {
	wep = nil,
	impact = 0,
	ox = nil,
	oy = nil,
	spread = 0,
	ring = 0,
	ammo = 1,
	reload = 0,
	combo = 0,
	lastClip = nil,
	lastCharging = false,
	lastPhase = "idle"
}

local FX = {
	kick = 0,
	hit = 0,
	kill = 0,
	swing = 0,
	shockAt = -1
}

local function Approach(cur, tgt, spd)
	return cur and Lerp(math.Clamp(FrameTime() * spd, 0, 1), cur, tgt) or tgt
end

local function WithAlpha(c, m)
	return Color(c.r, c.g, c.b, math.Clamp((c.a or 255) * m, 0, 255))
end

local function Whiten(c, t)
	return Color(Lerp(t, c.r, 255), Lerp(t, c.g, 255), Lerp(t, c.b, 255), c.a or 255)
end

function ix.gcReticle.OnHit(dmg, head, kill)
	FX.hit = 1
	FX.shockAt = CurTime()
	if (kill or head) then
		FX.kill = 1
	end
end

local function Rects(list, col, mask)
	if (mask) then
		surface.SetDrawColor(255, 255, 255, 255)
		for _, v in ipairs(list) do
			surface.DrawRect(v[1], v[2], v[3], v[4])
		end
		return
	end

	local so = GC.Scale(SHADOW_OFF)
	surface.SetDrawColor(0, 0, 0, 230)
	for _, v in ipairs(list) do
		surface.DrawRect(v[1] + so, v[2] + so, v[3], v[4])
	end

	surface.SetDrawColor(col.r, col.g, col.b, col.a or 255)
	for _, v in ipairs(list) do
		surface.DrawRect(v[1], v[2], v[3], v[4])
	end
end

local function Arms(cx, cy, gap, arm, t, col, mask)
	Rects({
		{cx - gap - arm, cy - gap - arm, arm, t},
		{cx - gap - arm, cy - gap - arm, t, arm},
		{cx + gap, cy - gap - arm, arm, t},
		{cx + gap + arm - t, cy - gap - arm, t, arm},
		{cx - gap - arm, cy + gap + arm - t, arm, t},
		{cx - gap - arm, cy + gap, t, arm},
		{cx + gap, cy + gap + arm - t, arm, t},
		{cx + gap + arm - t, cy + gap, t, arm}
	}, col, mask)
end

local function Dot(cx, cy, d, col, mask)
	local p = {
		{x = cx, y = cy - d},
		{x = cx + d, y = cy},
		{x = cx, y = cy + d},
		{x = cx - d, y = cy}
	}

	draw.NoTexture()
	if (mask) then
		surface.SetDrawColor(255, 255, 255, 255)
		surface.DrawPoly(p)
		return
	end

	local so = GC.Scale(SHADOW_OFF)
	surface.SetDrawColor(0, 0, 0, 230)
	surface.DrawPoly({
		{x = cx + so, y = cy - d + so},
		{x = cx + d + so, y = cy + so},
		{x = cx + so, y = cy + d + so},
		{x = cx - d + so, y = cy + so}
	})

	surface.SetDrawColor(col.r, col.g, col.b, col.a or 255)
	surface.DrawPoly(p)
end

local function Ring(cx, cy, r, thick, col, frac, mask)
	if (mask) then
		local rO, rI = r + thick * 0.5 + 1, r - thick * 0.5 - 1
		local step = math.pi * 2 / RING_SEGS
		draw.NoTexture()
		surface.SetDrawColor(255, 255, 255, 255)
		for i = 0, RING_SEGS - 1 do
			local a0, a1 = i * step, (i + 1) * step
			local c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
			surface.DrawPoly({
				{x = cx + c0 * rO, y = cy + s0 * rO},
				{x = cx + c1 * rO, y = cy + s1 * rO},
				{x = cx + c1 * rI, y = cy + s1 * rI},
				{x = cx + c0 * rI, y = cy + s0 * rI}
			})
		end
		return
	end

	if (!RNDX) then return end
	frac = math.Clamp(frac or 1, 0, 1)
	if (frac <= 0) then return end
	RNDX().Circle(cx, cy, r * 2):Outline(thick):Rotation(ARC_ROT):StartAngle(0):EndAngle(360 * frac):Color(col):Draw()
end

local function Bar(cx, y, w, h, frac, col, fromLeft, mask)
	local x, rad = cx - w * 0.5, h * 0.5
	if (mask) then
		surface.SetDrawColor(255, 255, 255, 255)
		surface.DrawRect(x, y, w, h)
		return
	end

	frac = math.Clamp(frac, 0, 1)

	if (RNDX) then
		RNDX().Rect(x, y, w, h):Rad(rad):Color(WithAlpha(GC.colors.ink, 0.65)):Draw()

		RNDX().Rect(x, y, w, h):Rad(rad):Color(WithAlpha(col, 0.1)):Draw()

		local fw = frac * w
		if (fw > rad) then
			RNDX().Rect(fromLeft and x or (cx - fw * 0.5), y, fw, h):Rad(rad):Color(col):Draw()
		end

		RNDX().Rect(x, y, w, h):Rad(rad):Outline(math.max(1, GC.Scale(1))):Color(WithAlpha(col, 0.5)):Draw()
	else
		surface.SetDrawColor(WithAlpha(col, 0.1))
		surface.DrawRect(x, y, w, h)

		surface.SetDrawColor(col.r, col.g, col.b, col.a or 255)
		surface.DrawRect(fromLeft and x or (cx - frac * w * 0.5), y, frac * w, h)
	end
end

local function ScanPass(x, y, w, h, shapesFn)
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
	shapesFn(true)
	render.OverrideColorWriteEnable(false, false)

	render.SetStencilCompareFunction(STENCIL_EQUAL)
	render.SetStencilPassOperation(STENCIL_KEEP)

	local gap, t = GC.Scale(4), math.max(1, GC.Scale(1))
	local scroll = (CurTime() * GC.Scale(10)) % (gap * 2)
	surface.SetDrawColor(90, 87, 87, 75)
	local yy = y - gap * 2 + scroll
	while (yy < y + h) do
		surface.DrawRect(x, yy, w, t)
		yy = yy + gap
	end

	local sy = y + ((CurTime() % 3.4) / 3.4) * h
	surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 55)
	surface.DrawRect(x, sy, w, math.max(1, GC.Scale(1)))

	render.SetStencilEnable(false)
end

local function Shock(cx, cy, baseR)
	local st = CurTime() - FX.shockAt
	if (st < 0 or st >= SHOCK_DUR or !RNDX) then return end

	local f = st / SHOCK_DUR
	local rr = baseR * (1 + f * 1.7)
	RNDX().Circle(cx, cy, rr * 2):Outline(math.max(1, GC.Scale(2) * (1 - f))):Color(WithAlpha(GC.colors.redHot, (1 - f) * 0.75)):Draw()
end

local function Label(cx, y, text)
	GC.DrawShadowText(
		text,
		GC.GetFont("cond", 9),
		cx,
		y,
		GC.colors.txDim,
		Color(0, 0, 0, 220),
		GC.Scale(2),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)
end

local function Prompt(cx, y, text, col)
	local a = 0.6 + 0.4 * math.abs(math.sin(CurTime() * 6))
	GC.DrawShadowText(
		text,
		GC.GetFont("disp", 14),
		cx,
		y,
		WithAlpha(col, a),
		Color(0, 0, 0, 210),
		GC.Scale(2),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_BOTTOM
	)
end

local function RingPct(cx, cy, r, frac)
	GC.DrawShadowText(
		math.Round(math.Clamp(frac, 0, 1) * 100).."%",
		GC.GetFont("disp", 12),
		cx,
		cy - r - GC.Scale(4),
		GC.colors.red,
		Color(0, 0, 0, 210),
		GC.Scale(2),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_BOTTOM
	)
end

local function Bounds(cx, cy, r, barY)
	local hw = math.max(r, GC.Scale(BARW) * 0.5) + GC.Scale(4)
	local top = cy - r - GC.Scale(4)

	return cx - hw, top, hw * 2, (barY + GC.Scale(BARH) + GC.Scale(3)) - top
end

local function Feel()
	local punch = 1 + 0.20 * FX.hit + 0.40 * FX.kill + 0.12 * FX.swing
	local flash = math.Clamp(0.85 * FX.hit + 0.5 * FX.kill, 0, 1)

	return punch, flash
end

local function MaxReach(wep)
	local sp = wep.spread
	local norm = sp and math.Clamp((sp.x + sp.y) * (1 + (wep.bloomMax or 0)) / SPREAD_REF, 0, 1) or 0
	local gap = GC.Scale(GAP_HIP) + GC.Scale(SPRD_HIP) * norm + GC.Scale(KICK_GAP)

	return math.max(GC.Scale(RING_R), gap + GC.Scale(ARM))
end

function ix.gcReticle.UsesMuzzlePath(wep)
	return (wep.projectile or wep.beam) and true or false
end

function ix.gcReticle.ImpactFade(sep)
	return math.Clamp((sep - IMP_NEAR) / (IMP_WIDE - IMP_NEAR), 0, 1)
end

function ix.gcReticle.SolveImpact(wep, owner)
	local aim = wep.GetAimDir and wep:GetAimDir() or owner:GetAimVector()
	local look = wep.GetAimTrace and wep:GetAimTrace()

	if (!look) then
		local sp = wep:GetShootPos()
		look = util.TraceLine({
			start = sp,
			endpos = sp + aim * IMP_RANGE,
			filter = owner,
			mask = MASK_SHOT
		})
	end

	if (!ix.gcReticle.UsesMuzzlePath(wep) or !wep.GetMuzzlePos) then return look.HitPos, false end

	local muzzle = wep:GetMuzzlePos()
	if ((look.HitPos - muzzle):Dot(aim) < 0) then return look.HitPos, false end

	local path = util.TraceLine({
		start = muzzle,
		endpos = look.HitPos,
		filter = owner,
		mask = MASK_SHOT
	})

	return path.HitPos, path.Hit and path.HitPos:DistToSqr(look.HitPos) > IMP_BLOCK_GAP * IMP_BLOCK_GAP
end

function ix.gcReticle.DrawImpact(wep, owner, cx, cy)
	local pos, blocked = ix.gcReticle.SolveImpact(wep, owner)
	local s = pos:ToScreen()

	local tx, ty = 0, 0
	if (s.visible) then
		tx, ty = s.x - cx, s.y - cy
	end

	A.ox, A.oy = Approach(A.ox, tx, IMP_LERP), Approach(A.oy, ty, IMP_LERP)

	local sep = math.sqrt(A.ox * A.ox + A.oy * A.oy)
	A.impact = Approach(A.impact, s.visible and ix.gcReticle.ImpactFade(sep) or 0, 12)
	if (A.impact <= 0.01) then return end

	local col = blocked and GC.colors.amber or GC.colors.red
	local grow = 0.7 + 0.3 * A.impact
	local ix2, iy2 = cx + A.ox, cy + A.oy
	local r = GC.Scale(IMP_R) * grow
	local tk = math.max(1, GC.Scale(IMP_T))

	if (RNDX) then
		RNDX().Circle(ix2, iy2, (r + tk) * 2):Color(WithAlpha(GC.colors.ink, 0.55 * A.impact)):Draw()
	end

	local so = GC.Scale(SHADOW_OFF)
	Ring(ix2 + so, iy2 + so, r, tk, Color(0, 0, 0, 230 * A.impact), 1)
	Ring(ix2, iy2, r, tk, WithAlpha(col, A.impact), 1)
	Dot(
		ix2,
		iy2,
		GC.Scale(IMP_DOT) * grow,
		WithAlpha(blocked and GC.colors.amber or GC.colors.redHot, A.impact)
	)
end

function ix.gcReticle.DrawRanged(wep, cx, cy)
	local clip = wep.Clip1 and wep:Clip1() or -1
	local size = (wep.Primary and wep.Primary.ClipSize) or -1
	local hasMag = size and size > 0
	local empty = hasMag and clip <= 0
	local low = hasMag and !empty and clip <= math.max(2, math.floor(size * 0.25))

	local reloadEnd = (wep.GetReloadEnd and wep:GetReloadEnd()) or 0
	local reloading = reloadEnd > CurTime() and (wep.reloadTime or 0) > 0
	local reloadFrac = reloading and math.Clamp(1 - (reloadEnd - CurTime()) / wep.reloadTime, 0, 1) or 0

	local aiming = wep.IsAiming and wep:IsAiming()
	local spread = (wep.GetSpread and wep:GetSpread()) or vector_origin
	local charging = wep.charge and wep.GetCharging and wep:GetCharging()
	local chargeFrac = charging and ((wep.GetChargeFrac and wep:GetChargeFrac()) or 0) or 0

	if (A.lastClip and clip >= 0 and clip < A.lastClip and !reloading) then
		FX.kick = math.min(1, FX.kick + 0.85)
	end

	if (A.lastCharging and !charging) then
		FX.shockAt = CurTime()
		FX.kick = 1
	end

	A.lastClip, A.lastCharging = clip, charging

	A.spread = Approach(A.spread, math.Clamp((spread.x + spread.y) / SPREAD_REF, 0, 1), 16)
	A.ammo = Approach(A.ammo, hasMag and clip / size or 0, 10)
	A.reload = reloading and Approach(A.reload, reloadFrac, 18) or 0
	A.ring = Approach(A.ring, chargeFrac, 14)

	local punch, flash = Feel()
	local baseGap = GC.Scale(aiming and GAP_ADS or GAP_HIP) + GC.Scale(aiming and SPRD_ADS or SPRD_HIP) * A.spread
	local gap = (baseGap + GC.Scale(KICK_GAP) * FX.kick) * punch
	local armL = GC.Scale(ARM) * punch
	local tk = math.max(1, GC.Scale(THICK))
	local ringR, ringTk = GC.Scale(RING_R) * punch, math.max(1, GC.Scale(RING_T))
	local dotD = GC.Scale(DOT) * (1 + 0.5 * FX.hit + 0.3 * FX.kill)
	local col, dotCol = Whiten(GC.colors.red, flash), Whiten(GC.colors.redHot, flash)

	local showRing = charging or A.ring > 0.01
	local barY = cy + MaxReach(wep) + GC.Scale(READOUT_GAP) + GC.Scale(11)
	local barFrac = reloading and A.reload or A.ammo
	local barCol = reloading and GC.colors.amber or (low and GC.colors.amber or GC.colors.red)
	local hasBar = reloading or hasMag

	local function Shapes(mask)
		Arms(cx, cy, gap, armL, tk, col, mask)

		Dot(cx, cy, dotD, dotCol, mask)

		if (showRing) then
			Ring(cx, cy, ringR, ringTk, col, mask and 1 or A.ring, mask)
		end

		if (hasBar) then
			Bar(cx, barY, GC.Scale(BARW), GC.Scale(BARH), barFrac, barCol, reloading, mask)
		end
	end

	if (showRing) then
		Ring(cx, cy, ringR, ringTk, WithAlpha(GC.colors.red, 0.16))
	end

	Shapes(false)

	local bx, by, bw, bh = Bounds(cx, cy, math.max(ringR, gap + armL), barY)
	ScanPass(bx, by, bw, bh, Shapes)

	Shock(cx, cy, ringR > 0 and ringR or GC.Scale(RING_R))

	if (showRing) then
		RingPct(cx, cy, ringR, A.ring)
	end

	if (LocalPlayer():GetNetVar("ixStaggered", false)) then
		Prompt(cx, cy - ringR - GC.Scale(22), "STAGGERED", GC.colors.redHot)
	elseif (!reloading and empty) then
		Prompt(cx, cy - ringR - GC.Scale(22), "EMPTY", GC.colors.redHot)
	elseif (!reloading and low) then
		Prompt(cx, cy - ringR - GC.Scale(22), "LOW AMMO", GC.colors.amber)
	end

	if (hasBar) then
		Label(cx, barY - GC.Scale(11), reloading and "RELOAD" or "AMMO")
	end
end

function ix.gcReticle.DrawMelee(wep, cx, cy)
	if (ix.meleeHUD) then
		ix.meleeHUD.Get():Draw(wep, cx, cy, FX.hit, FX.kill)
	end
end

function ix.gcReticle.Draw(wep)
	if (!ix.gratua or !IsValid(wep) or !IsValid(LocalPlayer())) then return end
	if (hook.Run("ShouldDrawWeaponHUD", LocalPlayer()) == false) then return end
	GC = ix.gratua

	if (!ix.gcReticle._wrapped and ix.hitmarker and ix.hitmarker.Hit) then
		ix.gcReticle._wrapped = true
		local oHit, oKill = ix.hitmarker.Hit, ix.hitmarker.Kill
		ix.hitmarker.Hit = function(dmg, head, ...)
			ix.gcReticle.OnHit(dmg, head, false)

			return oHit(dmg, head, ...)
		end

		if (oKill) then
			ix.hitmarker.Kill = function(dmg, head, ...)
				ix.gcReticle.OnHit(dmg, head, true)

				return oKill(dmg, head, ...)
			end
		end
	end

	local owner = wep:GetOwner()
	if (!IsValid(owner)) then return end

	if (A.wep != wep) then
		A.wep, A.impact, A.spread, A.ring, A.ammo, A.reload, A.combo = wep, 0, 0, 0, 1, 0, 0
		A.ox, A.oy = nil, nil
		A.lastClip, A.lastCharging, A.lastPhase = nil, false, "idle"
		FX.kick, FX.hit, FX.kill, FX.swing, FX.shockAt = 0, 0, 0, 0, -1
	end

	FX.kick = Approach(FX.kick, 0, 11)
	FX.hit = Approach(FX.hit, 0, 9)
	FX.kill = Approach(FX.kill, 0, 6)
	FX.swing = Approach(FX.swing, 0, 8)

	local cx, cy = ScrW() * 0.5, ScrH() * 0.5

	if (wep.gratuaMelee) then
		ix.gcReticle.DrawMelee(wep, cx, cy)
	else
		ix.gcReticle.DrawRanged(wep, cx, cy)
		ix.gcReticle.DrawImpact(wep, owner, cx, cy)
	end
end
