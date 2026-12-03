ix.bar = ix.bar or {}

local GC = ix.gratua

local BAR_SCALE = 0.65

local function Ss(px) return GC.Scale(px * BAR_SCALE) end

local function DrawSpinner(cx, cy, r, color, a)
	local rot = CurTime() * 5
	local n = 9

	draw.NoTexture()
	for i = 0, n - 1 do
		local ang = rot + (i / n) * math.pi * 2
		local frac = i / (n - 1)
		surface.SetDrawColor(color.r, color.g, color.b, math.Clamp((40 + frac * 215) * a, 0, 255))
		surface.DrawTexturedRectRotated(
			cx + math.cos(ang) * r * 0.7,
			cy + math.sin(ang) * r * 0.7,
			r * 0.6,
			math.max(1, Ss(2)),
			-math.deg(ang)
		)
	end
end

local SHADOW_DIST = 2

local function DrawTextShadow(text, font, x, y, ax, ay, a, drawFn)
	drawFn = drawFn or draw.SimpleText

	drawFn(
		text,
		font,
		x + SHADOW_DIST,
		y + SHADOW_DIST,
		Color(0, 0, 0, math.Clamp(255 * a, 0, 255)),
		ax,
		ay
	)
end

local function DrawSegments(x, y, w, h, color, a)
	if (w <= 1) then return end

	local step = Ss(18)
	local lineW = math.max(1, Ss(2))
	local phase = (CurTime() * Ss(34)) % step
	surface.SetDrawColor(color.r, color.g, color.b, math.Clamp(38 * a, 0, 255))

	local px = x - phase + step
	while (px < x + w - lineW) do
		surface.DrawRect(px, y, lineW, h)
		px = px + step
	end
end

function ix.bar.DrawAction()
	if (!GC) then return end

	local start, finish = ix.bar.actionStart, ix.bar.actionEnd
	if (!finish or finish <= 0) then return end

	local curTime = CurTime()
	local total = finish - start
	local frac, alpha

	if (curTime < finish) then
		frac = (total > 0) and math.Clamp((curTime - start) / total, 0, 1) or 1
		alpha = math.Clamp((curTime - start) / 0.15, 0, 1) * 255
	else
		local since = curTime - finish
		if (since > 0.5) then return end
		frac = 1
		alpha = (1 - since / 0.5) * 255
	end

	if (alpha < 2) then return end
	local a = alpha / 255

	local function Ca(c, mul)
		return Color(c.r, c.g, c.b, math.Clamp((c.a or 255) * a * (mul or 1), 0, 255))
	end

	local scrW, scrH = ScrW(), ScrH()
	local W = math.Clamp(scrW * 0.42 * BAR_SCALE, Ss(560), Ss(980))
	local topH, barH, subH, gap = Ss(56), Ss(40), Ss(24), Ss(12)
	local totalH = topH + gap + barH + gap + subH

	local x = math.Round((scrW - W) * 0.5)
	local y = math.Round(scrH * 0.72 - totalH * 0.5)

	local text = ix.bar.actionText or ""
	local pct = math.Round(frac * 100)
	local remaining = math.max(0, finish - curTime)

	local padX, padY = Ss(22), Ss(14)
	local bx, byy, bw, bh = x - padX, y - padY, W + padX * 2, totalH + padY * 2
	local bn = GC.Notch(Ss(14), "tr bl")

	local titleFont = GC.GetFont("disp", 38 * BAR_SCALE)
	local by0 = y + topH + gap
	local spinR = Ss(11)
	DrawSpinner(x + spinR, y + Ss(22), spinR, GC.colors.red, a)
	GC.DrawGlowCircle(x + spinR, y + Ss(22), Ss(16), Ca(GC.colors.red, 0.5), Ss(10))

	local titleX = x + Ss(34)
	DrawTextShadow(text, titleFont, titleX, y,
		TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, a)
	GC.DrawGlowText(text, titleFont, GC.GetFont("disp", 38 * BAR_SCALE, 6), titleX, y,
		Ca(GC.colors.red), Ca(GC.colors.redGlow), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	surface.SetFont(titleFont)
	local _, titleH = surface.GetTextSize("A")
	local aurText, aurFont = GC.Codeify(text, 48), GC.GetFont("aur", 13 * BAR_SCALE)
	local aurY = y + titleH + Ss(2)
	DrawTextShadow(aurText, aurFont, titleX, aurY,
		TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP, a, GC.DrawAurText)
	GC.DrawAurText(aurText, aurFont, titleX, aurY,
		Ca(GC.colors.redMid, 0.85), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

	local pctFont = GC.GetFont("disp", 44 * BAR_SCALE)
	local pctY = y + topH * 0.5 - Ss(6)
	DrawTextShadow(pct.."%", pctFont, x + W, pctY,
		TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, a)
	GC.DrawGlowText(pct.."%", pctFont, GC.GetFont("disp", 44 * BAR_SCALE, 8),
		x + W, pctY, Ca(GC.colors.red), Ca(GC.colors.redGlow),
		TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)

	local by = y + topH + gap

	surface.SetDrawColor(Ca(GC.colors.ink, 0.45))
	surface.DrawRect(x, by, W, barH)
	surface.SetDrawColor(Ca(GC.colors.red, 0.10))
	surface.DrawRect(x, by, W, barH)
	GC.DrawGradient(x, by, W, barH, Ca(GC.colors.ink, 0.4), false)
	GC.DrawInsetGlow(x, by, W, barH, Ca(GC.colors.ink, 0.5), Ss(3))

	local fillW = math.max(Ss(3), frac * W)
	GC.DrawGlow(x, by, fillW, barH, Ca(GC.colors.redHot, 0.55), Ss(18))
	surface.SetDrawColor(Ca(GC.colors.red))
	surface.DrawRect(x, by, fillW, barH)
	GC.DrawGradient(x, by, fillW, barH, Ca(GC.colors.redHot, 0.35), true)
	GC.DrawGradient(x, by, fillW, barH, Ca(GC.colors.ink, 0.38), false)
	DrawSegments(x, by, fillW, barH, GC.colors.redHot, a)

	local headW = math.max(1, Ss(3))
	local pulse = 0.7 + 0.3 * math.abs(math.sin(curTime * 6))
	GC.DrawGlow(x + fillW - headW, by, headW, barH, Ca(GC.colors.redHot, 0.8 * pulse), Ss(14))
	surface.SetDrawColor(Ca(GC.colors.redHot, pulse))
	surface.DrawRect(x + fillW - headW, by, headW, barH)

	GC.DrawNotchedBorder(x, by, W, barH, Ca(GC.colors.redLine), math.max(1, Ss(1)))
	GC.DrawBrackets(x, by, W, barH, Ss(18), math.max(1, Ss(2)), Ca(GC.colors.red), "all", Ss(-2))

	local sy = by + barH + gap + subH * 0.5
	local kFont = GC.GetFont("label", 16 * BAR_SCALE)

	DrawTextShadow(L("gcStatus"), kFont, x, sy,
		TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, a)
	GC.DrawText(L("gcStatus"), kFont, x, sy, Ca(GC.colors.red), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	surface.SetFont(kFont)
	local kw = surface.GetTextSize(L("gcStatus"))

	local dots = ("."):rep(1 + math.floor(curTime * 2) % 3)
	local runText, runX = L("gcRunning")..dots, x + kw + Ss(14)
	DrawTextShadow(runText, GC.GetFont("val", 16 * BAR_SCALE), runX, sy,
		TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, a)
	GC.DrawText(runText, GC.GetFont("val", 16 * BAR_SCALE), runX, sy,
		Ca(GC.colors.txDim), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	local remText = L("gcRemaining", remaining)
	DrawTextShadow(remText, GC.GetFont("val", 14 * BAR_SCALE), x + W, sy,
		TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER, a)
	GC.DrawText(remText, GC.GetFont("val", 14 * BAR_SCALE), x + W, sy,
		Ca(GC.colors.redMid), TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
end
