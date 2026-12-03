local GC

ix.scope = ix.scope or {}

local TYPES = {
	mildot = {
		frame = "round",
		accent = "red",
		module = "«JAI'GALAAR»",
		mode = "OPTICAL",
		mag = 6
	},
	ballistic = {
		frame = "rect",
		accent = "red",
		module = "«KAD»",
		mode = "BDC SOLVE",
		mag = 12
	},
	holo = {
		frame = "round",
		accent = "red",
		module = "«BUY'CE»",
		mode = "PROJECTED",
		mag = 4
	},
	thermal = {
		frame = "rect",
		accent = "cyan",
		module = "«JAHAAL»",
		mode = "WHITE-HOT",
		mag = 8
	}
}

local function WithAlpha(c, m)
	return Color(c.r, c.g, c.b, math.Clamp((c.a or 255) * m, 0, 255))
end

local function Approach(cur, tgt, spd)
	return Lerp(math.Clamp(FrameTime() * spd, 0, 1), cur, tgt)
end

local function MagFrom(wide, scope)
	wide, scope = wide or 67.5, math.max(scope or 30, 1)

	return math.tan(math.rad(wide) * 0.5) / math.tan(math.rad(scope) * 0.5)
end

local M = {
	wep = nil,
	disp = {x = 0, y = 0},
	lastAng = nil
}

local function Accent(key)
	if (key == "cyan") then
		return {
			base = GC.colors.cyan,
			hot = Color(111, 230, 244),
			line = GC.colors.cyanDim,
			glow = WithAlpha(GC.colors.cyan, 0.55)
		}
	end

	return {
		base = GC.colors.red,
		hot = GC.colors.redHot,
		line = GC.colors.redLine,
		glow = GC.colors.redGlow
	}
end

local function PolyCircle(cx, cy, r, n)
	local v, step = {}, math.pi * 2 / n
	for i = 0, n - 1 do
		v[i + 1] = {x = cx + math.cos(i * step) * r, y = cy + math.sin(i * step) * r}
	end

	return v
end

local function PolyChamfer(cx, cy, hw, hh, ch)
	local l, t, rr, b = cx - hw, cy - hh, cx + hw, cy + hh

	return {
		{x = l + ch, y = t},
		{x = rr - ch, y = t},
		{x = rr, y = t + ch},
		{x = rr, y = b - ch},
		{x = rr - ch, y = b},
		{x = l + ch, y = b},
		{x = l, y = b - ch},
		{x = l, y = t + ch}
	}
end

local function FillPoly(v, col)
	draw.NoTexture()
	surface.SetDrawColor(col.r, col.g, col.b, col.a or 255)
	surface.DrawPoly(v)
end

local function DrawRect(x, y, w, h, col)
	surface.SetDrawColor(0, 0, 0, 120)
	surface.DrawRect(x - 1, y - 1, w + 2, h + 2)

	surface.SetDrawColor(col.r, col.g, col.b, col.a or 255)
	surface.DrawRect(x, y, w, h)
end

local function Diamond(cx, cy, d, col)
	FillPoly({
		{x = cx, y = cy - d},
		{x = cx + d, y = cy},
		{x = cx, y = cy + d},
		{x = cx - d, y = cy}
	}, col)
end

local function AimDot(cx, cy, s, acc)
	Diamond(cx, cy, 5 * s, acc.hot)
end

local function Surround(verts)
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
	FillPoly(verts, color_white)
	render.OverrideColorWriteEnable(false, false)

	render.SetStencilCompareFunction(STENCIL_NOTEQUAL)
	render.SetStencilPassOperation(STENCIL_KEEP)

	surface.SetDrawColor(5, 4, 4, 255)
	surface.DrawRect(0, 0, ScrW(), ScrH())

	render.SetStencilEnable(false)
end

local function ClipOptic(verts, fn)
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
	FillPoly(verts, color_white)
	render.OverrideColorWriteEnable(false, false)

	render.SetStencilCompareFunction(STENCIL_EQUAL)
	render.SetStencilPassOperation(STENCIL_KEEP)
	fn()
	render.SetStencilEnable(false)
end

local function BezelRound(cx, cy, R, acc)
	if (RNDX) then
		RNDX().Circle(cx, cy, R * 2)
			:Outline(GC.Scale(40))
			:Color(Color(4, 2, 2, 235))
			:Shadow(GC.Scale(34), GC.Scale(34))
			:Draw()

		RNDX().Circle(cx, cy, R * 2):Outline(math.max(1, GC.Scale(2))):Color(WithAlpha(acc.base, 0.85)):Draw()
	end

	local n = 48
	for i = 0, n - 1 do
		local a = i / n * math.pi * 2
		local maj = i % 4 == 0
		local c, s2 = math.cos(a), math.sin(a)
		local i0, i1 = R + GC.Scale(6), R + GC.Scale(maj and 17 or 9)
		surface.SetDrawColor(acc.base.r, acc.base.g, acc.base.b, maj and 230 or 110)
		surface.DrawLine(cx + c * i0, cy + s2 * i0, cx + c * i1, cy + s2 * i1)
	end
end

local function FrameRect(cx, cy, hw, hh, ch, acc)
	if (RNDX) then
		RNDX().Rect(cx - hw, cy - hh, hw * 2, hh * 2)
			:Rad(ch)
			:Outline(GC.Scale(30))
			:Color(Color(4, 2, 2, 210))
			:Shadow(GC.Scale(24), GC.Scale(24))
			:Draw()
	end

	local v = PolyChamfer(cx, cy, hw, hh, ch)
	surface.SetDrawColor(acc.base.r, acc.base.g, acc.base.b, 235)
	for i = 1, #v do
		local a, b = v[i], v[i % #v + 1]
		surface.DrawLine(a.x, a.y, b.x, b.y)
	end

	local bl, t = GC.Scale(54), math.max(2, GC.Scale(4))
	DrawRect(cx - hw, cy - hh, bl, t, acc.base)
	DrawRect(cx - hw, cy - hh, t, bl, acc.base)
	DrawRect(cx + hw - bl, cy - hh, bl, t, acc.base)
	DrawRect(cx + hw - t, cy - hh, t, bl, acc.base)
	DrawRect(cx - hw, cy + hh - t, bl, t, acc.base)
	DrawRect(cx - hw, cy + hh - bl, t, bl, acc.base)
	DrawRect(cx + hw - bl, cy + hh - t, bl, t, acc.base)
	DrawRect(cx + hw - t, cy + hh - bl, t, bl, acc.base)
end

local function RetMildot(cx, cy, R, s, acc)
	local thin = WithAlpha(acc.base, 0.6)
	DrawRect(cx - 0.75 * s, cy - R, 1.5 * s, R * 2, thin)
	DrawRect(cx - R, cy - 0.75 * s, R * 2, 1.5 * s, thin)

	local gap, pw = 84 * s, 4 * s
	DrawRect(cx - pw * 0.5, cy - R, pw, R - gap, acc.base)
	DrawRect(cx - pw * 0.5, cy + gap, pw, R - gap, acc.base)
	DrawRect(cx - R, cy - pw * 0.5, R - gap, pw, acc.base)
	DrawRect(cx + gap, cy - pw * 0.5, R - gap, pw, acc.base)

	local sp, dr = 42 * s, 2.2 * s
	for k = 1, 4 do
		local o = k * sp
		Diamond(cx, cy - o, dr, acc.base)
		Diamond(cx, cy + o, dr, acc.base)
		Diamond(cx - o, cy, dr, acc.base)
		Diamond(cx + o, cy, dr, acc.base)
	end

	AimDot(cx, cy, s, acc)
end

local function RetBallistic(cx, cy, R, s, acc)
	local gap = 70 * s
	DrawRect(cx - 1.5 * s, cy - R, 3 * s, R - gap, acc.base)
	DrawRect(cx - R, cy - 1.5 * s, R - gap, 3 * s, acc.base)

	for k = -5, 5 do
		if (k != 0) then
			local x = cx + k * 35 * s
			DrawRect(x - s, cy - 5 * s, 2 * s, 10 * s, WithAlpha(acc.base, 0.5))
		end
	end

	local widths = {150, 124, 100, 78, 58, 40}
	for i, w in ipairs(widths) do
		local y = cy + 46 * s * i
		DrawRect(cx - w * 0.5 * s, y - 1.2 * s, w * s, 2.5 * s, WithAlpha(acc.base, 0.78))

		Diamond(cx, y, 4.5 * s, acc.base)
	end

	AimDot(cx, cy, s, acc)
end

local function RetHolo(cx, cy, R, s, acc)
	local fl = (math.sin(CurTime() * 30) > 0.94) and 0.6 or 1
	local pulse = 0.7 + 0.3 * math.abs(math.sin(CurTime() * 2.4))
	local col = WithAlpha(acc.base, fl)
	local ringR = 94 * s

	if (RNDX) then
		RNDX().Circle(cx, cy, ringR * 2):Outline(math.max(1, GC.Scale(2))):Color(WithAlpha(col, 0.85)):Draw()
	end

	for _, d in ipairs({{0, -1}, {0, 1}, {-1, 0}, {1, 0}}) do
		local tx, ty = cx + d[1] * ringR, cy + d[2] * ringR
		DrawRect(
			tx - (d[2] != 0 and s or 0) - (d[1] != 0 and 0 or s),
			ty - (d[1] != 0 and s or 0) - (d[2] != 0 and 0 or s),
			d[2] != 0 and 2 * s or 14 * s,
			d[1] != 0 and 2 * s or 14 * s,
			col
		)
	end

	local function Chev(yy, w, h, c)
		local hwc = w * 0.5
		FillPoly({
			{x = cx, y = yy + h * 0.5},
			{x = cx - hwc, y = yy - h * 0.26},
			{x = cx - hwc * 0.7, y = yy - h * 0.38},
			{x = cx, y = yy + h * 0.08},
			{x = cx + hwc * 0.7, y = yy - h * 0.38},
			{x = cx + hwc, y = yy - h * 0.26}
		}, c)
	end

	Chev(cy, 56 * s, 32 * s, WithAlpha(acc.hot, fl))
	Chev(cy + 58 * s, 42 * s, 24 * s, WithAlpha(acc.base, 0.42 * fl))
	Chev(cy + 104 * s, 30 * s, 18 * s, WithAlpha(acc.base, 0.3 * fl))
	DrawRect(cx - s, cy + 140 * s, 2 * s, 46 * s, WithAlpha(acc.base, 0.5 * fl))
	AimDot(cx, cy, s * (0.9 + 0.2 * pulse), acc)
end

local function RetThermal(cx, cy, R, s, acc)
	local thin = WithAlpha(acc.base, 0.55)
	local g = 30 * s
	DrawRect(cx - s, cy - R, 2 * s, R - g, thin)
	DrawRect(cx - s, cy + g, 2 * s, R - g, thin)
	DrawRect(cx - R, cy - s, R - g, 2 * s, thin)
	DrawRect(cx + g, cy - s, R - g, 2 * s, thin)

	for k = 1, 3 do
		DrawRect(cx - 8 * s, cy - k * 50 * s, 16 * s, 2 * s, WithAlpha(acc.base, 0.4))
		DrawRect(cx - 8 * s, cy + k * 50 * s, 16 * s, 2 * s, WithAlpha(acc.base, 0.4))
	end

	local bx, t = 60 * s, math.max(2, 2 * s)
	DrawRect(cx - bx, cy - bx, 22 * s, t, acc.base)
	DrawRect(cx - bx, cy - bx, t, 22 * s, acc.base)
	DrawRect(cx + bx - 22 * s, cy - bx, 22 * s, t, acc.base)
	DrawRect(cx + bx - t, cy - bx, t, 22 * s, acc.base)
	DrawRect(cx - bx, cy + bx - t, 22 * s, t, acc.base)
	DrawRect(cx - bx, cy + bx - 22 * s, t, 22 * s, acc.base)
	DrawRect(cx + bx - 22 * s, cy + bx - t, 22 * s, t, acc.base)
	DrawRect(cx + bx - t, cy + bx - 22 * s, t, 22 * s, acc.base)

	AimDot(cx, cy, s, acc)
end

local RETS = {
	mildot = RetMildot,
	ballistic = RetBallistic,
	holo = RetHolo,
	thermal = RetThermal
}

local function ThermalTint(verts)
	ClipOptic(verts, function()
		surface.SetDrawColor(4, 16, 19, 120)
		surface.DrawRect(0, 0, ScrW(), ScrH())

		surface.SetDrawColor(47, 195, 214, 26)
		surface.DrawRect(0, 0, ScrW(), ScrH())

		local h = ScrH()
		local sy = (CurTime() * 260) % (h + 240) - 200
		surface.SetDrawColor(111, 230, 244, 28)
		surface.DrawRect(0, sy, ScrW(), 140 * (h / 1080))

		surface.SetDrawColor(111, 230, 244, 60)
		surface.DrawRect(0, sy + 140 * (h / 1080) - 2, ScrW(), 2)
	end)
end

local function Chrome(wep, cfg, acc, mag)
	local W, H = ScrW(), ScrH()
	local pad = GC.Scale(60)

	local cs, ct = GC.Scale(58), math.max(2, GC.Scale(3))
	DrawRect(pad, pad, cs, ct, WithAlpha(acc.base, 0.85))
	DrawRect(pad, pad, ct, cs, WithAlpha(acc.base, 0.85))
	DrawRect(W - pad - cs, pad, cs, ct, WithAlpha(acc.base, 0.85))
	DrawRect(W - pad - ct, pad, ct, cs, WithAlpha(acc.base, 0.85))
	DrawRect(pad, H - pad - ct, cs, ct, WithAlpha(acc.base, 0.85))
	DrawRect(pad, H - pad - cs, ct, cs, WithAlpha(acc.base, 0.85))
	DrawRect(W - pad - cs, H - pad - ct, cs, ct, WithAlpha(acc.base, 0.85))
	DrawRect(W - pad - ct, H - pad - cs, ct, cs, WithAlpha(acc.base, 0.85))

	local magR = math.Round(mag * 10) / 10
	local magTxt = (magR == math.floor(magR)) and tostring(math.floor(magR)) or tostring(magR)
	GC.DrawGlowText(
		"×"..magTxt,
		GC.GetFont("disp", 50),
		GC.GetFont("disp", 50, 8),
		W - pad - GC.Scale(20),
		pad + GC.Scale(6),
		acc.base,
		acc.glow,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)

	local mw = GC.GetFont("cond", 14)
	surface.SetFont(mw)
	local tw = surface.GetTextSize(cfg.mode)
	if (RNDX) then
		RNDX().Rect(
			W - pad - GC.Scale(20) - tw - GC.Scale(20),
			pad + GC.Scale(58),
			tw + GC.Scale(20),
			GC.Scale(22)
		):Rad(GC.Scale(2)):Color(WithAlpha(acc.base, 0.14)):Draw()
	end

	GC.DrawText(cfg.mode, mw, W - pad - GC.Scale(30), pad + GC.Scale(69), acc.base, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

	local clip = wep.Clip1 and wep:Clip1() or 0
	local size = (wep.Primary and wep.Primary.ClipSize) or 0
	if (size and size > 0) then
		local xR = W - pad - GC.Scale(8)
		local pw, ph, gp = GC.Scale(11), GC.Scale(26), GC.Scale(5)
		local pipY = H - pad - cs - GC.Scale(14) - ph
		local total = pw * size + gp * (size - 1)
		local x0 = xR - total
		for i = 1, size do
			local spent = i > clip
			surface.SetDrawColor(
				spent and 60 or acc.base.r,
				spent and 25 or acc.base.g,
				spent and 22 or acc.base.b,
				spent and 110 or 255
			)
			surface.DrawRect(x0 + (i - 1) * (pw + gp), pipY, pw, ph)
		end
	end
end

local breathDisp

local function BreathMeter(cx, cy, base, acc)
	local lp = LocalPlayer()
	local stm = math.Clamp((lp.GetLocalVar and lp:GetLocalVar("stm", 100)) or 100, 0, 100) / 100
	local steady = lp.ixSwaySteady or 0

	if (!breathDisp or math.abs(breathDisp - stm) > 0.34) then
		breathDisp = stm
	else
		breathDisp = Approach(breathDisp, stm, 6)
	end

	if (steady < 0.02 and breathDisp > 0.999) then return end

	local w, h = base * 0.42, math.max(2, GC.Scale(4))
	local x, y = cx - w * 0.5, cy + base * 0.82
	surface.SetDrawColor(0, 0, 0, 150)
	surface.DrawRect(x - 1, y - 1, w + 2, h + 2)

	surface.SetDrawColor(acc.base.r, acc.base.g, acc.base.b, 45)
	surface.DrawRect(x, y, w, h)

	surface.SetDrawColor(acc.hot.r, acc.hot.g, acc.hot.b, 80 + 150 * steady)
	surface.DrawRect(x, y, w * breathDisp, h)

	if (steady > 0.03) then
		surface.SetDrawColor(acc.hot.r, acc.hot.g, acc.hot.b, 255)
		surface.DrawRect(x + math.max(0, w * breathDisp - GC.Scale(2)), y - GC.Scale(1), GC.Scale(2), h + GC.Scale(2))
	end
end

local function ChargeBar(cx, cy, base, acc, wep)
	if (!(wep.charge and wep.GetCharging and wep:GetCharging())) then return end
	local frac = math.Clamp((wep.GetChargeFrac and wep:GetChargeFrac()) or 0, 0, 1)

	local w, h = base * 0.5, math.max(2, GC.Scale(6))
	local x, y = cx - w * 0.5, cy - base * 0.7
	surface.SetDrawColor(0, 0, 0, 160)
	surface.DrawRect(x - 1, y - 1, w + 2, h + 2)

	surface.SetDrawColor(acc.base.r, acc.base.g, acc.base.b, 50)
	surface.DrawRect(x, y, w, h)

	local full = frac >= 0.999
	local c = full and acc.hot or acc.base
	local a = full and (200 + 55 * math.abs(math.sin(CurTime() * 10))) or 255
	surface.SetDrawColor(c.r, c.g, c.b, a)
	surface.DrawRect(x, y, w * frac, h)

	local minF = wep.charge.minFrac
	if (minF and minF > 0 and minF < 1) then
		surface.SetDrawColor(235, 235, 235, 180)
		surface.DrawRect(x + w * minF - GC.Scale(1), y - GC.Scale(2), GC.Scale(2), h + GC.Scale(4))
	end
end

function ix.scope.Draw(wep)
	if (!ix.gratua or !IsValid(wep) or !IsValid(LocalPlayer())) then return end
	GC = ix.gratua

	if (M.wep != wep) then
		M.wep, M.lastAng = wep, nil
		M.disp.x, M.disp.y = 0, 0
	end

	local aiming = wep.IsAiming and wep:IsAiming()
	local scoped = wep.viewScoped and aiming and true or false
	local cover = wep.scopeCover or 0
	local blinking = cover > 0.002 and (aiming or (CurTime() - (wep.scopeBlinkAt or 0) < 0.6))

	local lp = LocalPlayer()
	local camAng = lp.camAng
	local ang = camAng and Angle(camAng.p, camAng.y, camAng.r) or lp:EyeAngles()
	local lastAng = M.lastAng
	M.lastAng = ang

	if (!scoped and !blinking) then return end

	if (scoped) then
		local cfg = TYPES[wep.scopeType or "mildot"] or TYPES.mildot
		local acc = Accent(cfg.accent)
		local round = cfg.frame == "round"
		local cx, cy = ScrW() * 0.5, ScrH() * 0.5
		local R = ScrH() * 0.40
		local hw, hh = ScrW() * 0.31, ScrH() * 0.36
		local ch = GC.Scale(38)
		local base = round and R or hh
		local s = base / 390
		local verts = round and PolyCircle(cx, cy, R, 96) or PolyChamfer(cx, cy, hw, hh, ch)

		if (lastAng) then
			local ft = math.max(FrameTime(), 0.001)
			local vy = math.AngleDifference(ang.y, lastAng.y) / ft
			local vp = (ang.p - lastAng.p) / ft
			local maxD = R * 0.07
			M.disp.x = Approach(M.disp.x, math.Clamp(-vy * 0.0016 * R, -maxD, maxD), 7)
			M.disp.y = Approach(M.disp.y, math.Clamp(vp * 0.0016 * R, -maxD, maxD), 7)
		end

		Surround(verts)

		if (cfg.accent == "cyan") then
			ThermalTint(verts)
		end

		if (round) then
			BezelRound(cx, cy, R, acc)
		else
			FrameRect(cx, cy, hw, hh, ch, acc)
		end

		local rx, ry = cx + M.disp.x, cy + M.disp.y
		ClipOptic(verts, function()
			local fn = RETS[wep.scopeType] or RetMildot
			fn(rx, ry, base, s, acc)
		end)

		Chrome(wep, cfg, acc, wep.ScopeMag or MagFrom(wep.scopeWideFOV, wep.scopeFOV))

		BreathMeter(cx, cy, base, acc)

		ChargeBar(cx, cy, base, acc, wep)

		render.DrawMercFisheye(0.01)
		render.DrawMercChromaticAberration(0.02, true)
		render.DrawMercVHS1(0.001, 0.001)

		if (GC.DrawNotchedScanlinesOpts) then
			GC.DrawNotchedScanlinesOpts(0, 0, ScrW(), ScrH(), false, {
				color = Color(22, 21, 21, 100),
				gap = GC.Scale(4),
				sweepColor = GC.WithAlpha(GC.Accent("red").main, 2)
			})
		end

		render.DrawMercFilmGrain(3, 2, 0.075, 0, 0.7)
	end

	if (blinking) then
		surface.SetDrawColor(0, 0, 0, math.Clamp(cover * 255, 0, 255))
		surface.DrawRect(0, 0, ScrW(), ScrH())
	end
end
