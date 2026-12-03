ix.gratua = ix.gratua or {}

local GC = ix.gratua

local function DrawRect(x, y, w, h)
	if (w > 0 and h > 0) then
		surface.DrawRect(x, y, w, h)
	end
end

local function ClipPoly(verts, bounds)
	for i = 1, #bounds do
		local a, b = bounds[i], bounds[i % #bounds + 1]
		local dx, dy = b.x - a.x, b.y - a.y
		local output = {}
		local previous = verts[#verts]
		if (!previous) then return output end

		local previousSide = dx * (previous.y - a.y) - dy * (previous.x - a.x)

		for _, current in ipairs(verts) do
			local currentSide = dx * (current.y - a.y) - dy * (current.x - a.x)

			if ((currentSide >= 0) != (previousSide >= 0)) then
				local frac = previousSide / (previousSide - currentSide)
				output[#output + 1] = {
					x = previous.x + (current.x - previous.x) * frac,
					y = previous.y + (current.y - previous.y) * frac,
					u = 0,
					v = 0
				}
			end

			if (currentSide >= 0) then
				output[#output + 1] = current
			end

			previous, previousSide = current, currentSide
		end

		verts = output
	end

	return verts
end

local function SignedArea(verts)
	local area, n = 0, #verts

	for i = 1, n do
		local p = verts[i]
		local q = verts[i % n + 1]
		area = area + (p.x * q.y - q.x * p.y)
	end

	return area * 0.5
end

function ix.gratua.DrawPoly(verts, color)
	if (#verts < 3) then return end
	if (SignedArea(verts) == 0) then return end

	if (SignedArea(verts) < 0) then
		local rev, n = {}, #verts
		for i = 1, n do
			rev[i] = verts[n - i + 1]
		end

		verts = rev
	end

	draw.NoTexture()
	surface.SetDrawColor(color)
	surface.DrawPoly(verts)
end

function ix.gratua.DrawBevel(ax, ay, bx, by, t, cx, cy, color, bounds)
	local dx, dy = bx - ax, by - ay
	local len = math.sqrt(dx * dx + dy * dy)
	if (len <= 0 or t <= 0) then return end

	dx, dy = dx / len, dy / len
	local nx, ny = -dy, dx
	local mx, my = (ax + bx) * 0.5, (ay + by) * 0.5

	if ((cx - mx) * nx + (cy - my) * ny < 0) then
		nx, ny = -nx, -ny
	end

	local verts = {
		{x = ax, y = ay, u = 0, v = 0},
		{x = bx, y = by, u = 0, v = 0},
		{x = bx + nx * t, y = by + ny * t, u = 0, v = 0},
		{x = ax + nx * t, y = ay + ny * t, u = 0, v = 0}
	}

	GC.DrawPoly(bounds and ClipPoly(verts, bounds) or verts, color)
end

function ix.gratua.StrokeClosed(verts, color, t)
	local n = #verts
	if (n < 3 or t <= 0) then return end

	if (SignedArea(verts) < 0) then
		local reversed = {}
		for i = 1, n do
			reversed[i] = verts[n - i + 1]
		end

		verts = reversed
	end

	local cx, cy = 0, 0
	for i = 1, n do
		cx, cy = cx + verts[i].x, cy + verts[i].y
	end

	cx, cy = cx / n, cy / n

	for i = 1, n do
		local a, b = verts[i], verts[i % n + 1]
		GC.DrawBevel(a.x, a.y, b.x, b.y, t, cx, cy, color, verts)
	end
end

local function NotchActive(n)
	return n != nil and ((n.tl or 0) > 0 or (n.tr or 0) > 0 or (n.br or 0) > 0 or (n.bl or 0) > 0)
end

function ix.gratua.RawNotchedRect(x, y, w, h, color, n)
	GC.DrawPoly(GC.NotchedPoly(x, y, w, h, n), color)
end

function ix.gratua.MaskCutBegin(x, y, w, h, n)
	if (w <= 0 or h <= 0) then return false end
	n = GC.FitNotch(w, h, n)

	if (GC._maskScope or GC._stencilGuard or !NotchActive(n)) then return false end

	ix.gratua._maskScope = true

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
	local tl, tr, br, bl = n.tl or 0, n.tr or 0, n.br or 0, n.bl or 0

	if (tl > 0) then
		GC.DrawPoly({
			{x = x, y = y, u = 0, v = 0},
			{x = x + tl, y = y, u = 0, v = 0},
			{x = x, y = y + tl, u = 0, v = 0}
		}, color_white)
	end

	if (tr > 0) then
		GC.DrawPoly({
			{x = x + w - tr, y = y, u = 0, v = 0},
			{x = x + w, y = y, u = 0, v = 0},
			{x = x + w, y = y + tr, u = 0, v = 0}
		}, color_white)
	end

	if (br > 0) then
		GC.DrawPoly({
			{x = x + w, y = y + h - br, u = 0, v = 0},
			{x = x + w, y = y + h, u = 0, v = 0},
			{x = x + w - br, y = y + h, u = 0, v = 0}
		}, color_white)
	end

	if (bl > 0) then
		GC.DrawPoly({
			{x = x, y = y + h - bl, u = 0, v = 0},
			{x = x + bl, y = y + h, u = 0, v = 0},
			{x = x, y = y + h, u = 0, v = 0}
		}, color_white)
	end

	render.OverrideColorWriteEnable(false, false)

	render.SetStencilCompareFunction(STENCIL_NOTEQUAL)
	render.SetStencilPassOperation(STENCIL_KEEP)

	return true
end

function ix.gratua.MaskCutEnd()
	if (!ix.gratua._maskScope) then return end

	ix.gratua._maskScope = nil
	render.SetStencilEnable(false)
end

function ix.gratua.MaskShapeBegin(x, y, w, h, n)
	if (w <= 0 or h <= 0) then return false end

	if (GC._maskScope or GC._stencilGuard) then return false end

	ix.gratua._stencilGuard = true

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
	GC.RawNotchedRect(x, y, w, h, color_white, n)
	render.OverrideColorWriteEnable(false, false)

	render.SetStencilCompareFunction(STENCIL_EQUAL)
	render.SetStencilPassOperation(STENCIL_KEEP)

	return true
end

function ix.gratua.MaskShapeEnd()
	if (!ix.gratua._stencilGuard) then return end

	ix.gratua._stencilGuard = nil
	render.SetStencilEnable(false)
end

function ix.gratua.DrawNotchedRect(x, y, w, h, color, n)
	if (w <= 0 or h <= 0) then return end

	if (!NotchActive(n) or GC._maskScope) then
		surface.SetDrawColor(color)
		surface.DrawRect(x, y, w, h)

		return
	end

	if (GC._stencilGuard) then
		GC.RawNotchedRect(x, y, w, h, color, n)

		return
	end

	if (GC.MaskCutBegin(x, y, w, h, n)) then
		surface.SetDrawColor(color)
		surface.DrawRect(x, y, w, h)
		GC.MaskCutEnd()
	else
		GC.RawNotchedRect(x, y, w, h, color, n)
	end
end

function ix.gratua.DrawNotchedBorder(x, y, w, h, color, t, n)
	if (w <= 0 or h <= 0) then return end
	t = t or 1
	if (t <= 0) then return end
	t = math.min(math.max(1, math.Round(t)), w * 0.5, h * 0.5)

	n = GC.FitNotch(w, h, n)
	local tl = n and n.tl or 0
	local tr = n and n.tr or 0
	local br = n and n.br or 0
	local bl = n and n.bl or 0

	local lt, lb = math.max(tl, t), math.max(bl, t)
	local rt, rb = math.max(tr, t), math.max(br, t)

	surface.SetDrawColor(color)
	DrawRect(x + tl, y, w - tl - tr, t)
	DrawRect(x + bl, y + h - t, w - bl - br, t)
	DrawRect(x, y + lt, t, h - lt - lb)
	DrawRect(x + w - t, y + rt, t, h - rt - rb)
end

function ix.gratua.DrawChamferOutline(x, y, w, h, color, t, n)
	if (w <= 0 or h <= 0) then return end

	GC.StrokeClosed(GC.NotchedPoly(x, y, w, h, n), color, math.min(t or 1, w * 0.5, h * 0.5))
end

function ix.gratua.DrawNotchedPanel(x, y, w, h, fill, border, t, n)
	if (fill) then
		GC.DrawNotchedRect(x, y, w, h, fill, n)
	end

	if (border and (t or 1) > 0) then
		GC.DrawNotchedBorder(x, y, w, h, border, t or 1, n)
	end
end

local function DrawNotchedLine(x, y, w, h, py, lineH, n)
	local top = math.max(y, py)
	local bottom = math.min(y + h, py + lineH)
	if (bottom <= top) then return end

	local left, right = 0, 0

	if (n) then
		left = math.max(0, n.tl - (top - y), n.bl - (y + h - bottom))
		right = math.max(0, n.tr - (top - y), n.br - (y + h - bottom))
	end

	DrawRect(x + left, top, w - left - right, bottom - top)
end

function ix.gratua.DrawNotchedScanlinesOpts(x, y, w, h, n, opts)
	if (w <= 0 or h <= 0) then return end

	opts = opts or {}

	local gap = math.max(1, opts.gap or GC.Scale(4))
	local thick = opts.thickness or math.max(1, GC.Scale(1))
	local color = opts.color or Color(0, 0, 0, 38)
	local speed = opts.speed or GC.Scale(10)

	n = GC.FitNotch(w, h, n)

	local scroll = (CurTime() * speed) % (gap * 2)
	surface.SetDrawColor(color.r, color.g, color.b, color.a)

	local yy = y - gap * 2 + scroll
	while (yy < y + h) do
		DrawNotchedLine(x, y, w, h, yy, thick, n)
		yy = yy + gap
	end

	if (opts.sweep != false) then
		local sweepColor = opts.sweepColor or GC.WithAlpha(GC.colors.red, 55)
		local period = math.max(0.01, opts.sweepPeriod or 3.6)
		local sy = y + ((CurTime() % period) / period) * h

		surface.SetDrawColor(sweepColor.r, sweepColor.g, sweepColor.b, sweepColor.a)
		DrawNotchedLine(x, y, w, h, sy, math.max(1, GC.Scale(2)), n)
	end
end

function ix.gratua.DrawBracket(px, py, size, t, color, corner)
	if (size <= 0 or t <= 0) then return end
	t = math.min(t, size)

	surface.SetDrawColor(color)

	if (corner == "tl") then
		surface.DrawRect(px, py, size, t)
		surface.DrawRect(px, py, t, size)
	elseif (corner == "tr") then
		surface.DrawRect(px - size, py, size, t)
		surface.DrawRect(px - t, py, t, size)
	elseif (corner == "bl") then
		surface.DrawRect(px, py - t, size, t)
		surface.DrawRect(px, py - size, t, size)
	elseif (corner == "br") then
		surface.DrawRect(px - size, py - t, size, t)
		surface.DrawRect(px - t, py - size, t, size)
	end
end

function ix.gratua.DrawBrackets(x, y, w, h, size, t, color, corners, inset)
	if (w <= 0 or h <= 0) then return end

	corners = corners or "all"
	inset = GC.Clamp(inset or 0, 0, math.min(w, h) * 0.5)
	size = math.min(size, w - inset * 2, h - inset * 2)

	local function Want(tok)
		return corners == "all" or corners:find(tok)
	end

	if (Want("tl")) then
		GC.DrawBracket(x + inset, y + inset, size, t, color, "tl")
	end

	if (Want("tr")) then
		GC.DrawBracket(x + w - inset, y + inset, size, t, color, "tr")
	end

	if (Want("bl")) then
		GC.DrawBracket(x + inset, y + h - inset, size, t, color, "bl")
	end

	if (Want("br")) then
		GC.DrawBracket(x + w - inset, y + h - inset, size, t, color, "br")
	end
end

function ix.gratua.DrawDashedRect(x, y, w, h, color, t, dash, gap)
	if (w <= 0 or h <= 0) then return end

	t = math.min(t or math.max(1, GC.Scale(2)), w, h)
	if (t <= 0) then return end

	dash = math.max(1, dash or GC.Scale(10))
	gap = math.max(0, gap or GC.Scale(8))
	local step = dash + gap

	surface.SetDrawColor(color)

	local px = x
	while (px < x + w) do
		local seg = math.min(dash, x + w - px)
		surface.DrawRect(px, y, seg, t)
		surface.DrawRect(px, y + h - t, seg, t)
		px = px + step
	end

	local py = y
	while (py < y + h) do
		local seg = math.min(dash, y + h - py)
		surface.DrawRect(x, py, t, seg)
		surface.DrawRect(x + w - t, py, t, seg)
		py = py + step
	end
end

function ix.gratua.DrawDotField(x, y, w, h, color, spacing, dotSize)
	if (w <= 0 or h <= 0) then return end

	spacing = math.max(1, spacing or GC.Scale(22))
	dotSize = dotSize or math.max(1, GC.Scale(2))
	if (dotSize <= 0) then return end

	surface.SetDrawColor(color)

	local py = y
	while (py < y + h) do
		local px = x
		while (px < x + w) do
			surface.DrawRect(px, py, math.min(dotSize, x + w - px), math.min(dotSize, y + h - py))
			px = px + spacing
		end
		py = py + spacing
	end
end

function ix.gratua.BuildDotField(w, h, spacing, dotSize, fade)
	spacing = math.max(2, spacing or GC.Scale(22))
	dotSize = math.max(1, math.Round(dotSize or GC.Scale(2)))

	w, h = math.max(0, w), math.max(0, h)

	local field = {w = w, h = h, size = dotSize, dots = {}}
	local dots = field.dots

	local py = 0
	while (py < h) do
		local px = 0
		while (px < w) do
			local alpha = fade and fade(px / w, py / h) or 1
			alpha = GC.Clamp(alpha, 0, 1)

			if (alpha * 255 >= 1) then
				dots[#dots + 1] = {px, py, alpha}
			end

			px = px + spacing
		end
		py = py + spacing
	end

	return field
end

function ix.gratua.DrawBuiltDotField(field, x, y, color)
	if (!field) then
		return
	end

	local r, g, b, a = color.r, color.g, color.b, color.a or 255
	local size = field.size

	for i = 1, #field.dots do
		local dot = field.dots[i]
		surface.SetDrawColor(r, g, b, a * dot[3])
		DrawRect(x + dot[1], y + dot[2], math.min(size, field.w - dot[1]), math.min(size, field.h - dot[2]))
	end
end

function ix.gratua.DrawTickRail(x, y, w, h, color)
	if (w <= 0 or h <= 0) then return end

	surface.SetDrawColor(color)

	local spacing = math.max(2, GC.Scale(9))
	local tickW = math.max(1, GC.Scale(2))
	local i, px = 0, x

	while (px < x + w) do
		local th = (i % 9 == 0) and h or (h * 0.5)
		surface.DrawRect(px, y + h - th, math.min(tickW, x + w - px), th)
		px = px + spacing
		i = i + 1
	end
end

function ix.gratua.DrawTicksRow(x, y, w, h, color, count)
	if (w <= 0 or h <= 0) then return end

	count = math.max(1, math.floor(count or 28))
	surface.SetDrawColor(color)

	local step = w / count
	local tickW = math.min(step, math.max(1, GC.Scale(3)))

	for i = 0, count - 1 do
		local frac = (i % 4 == 0) and 1 or ((i % 2 == 1) and 0.4 or 0.62)
		local th = h * frac
		surface.DrawRect(x + i * step, y + h - th, tickW, th)
	end
end

local tallyMat = ix.util.GetMaterial("gratua/gratua_transparent.png")

function ix.gratua.DrawTally(x, y, w, h, color)
	color = color or GC.colors.red

	local size = math.min(w, h)

	surface.SetDrawColor(color)
	surface.SetMaterial(tallyMat)
	surface.DrawTexturedRect(x + (w - size) * 0.5, y + (h - size) * 0.5, size, size)
end

function ix.gratua.DrawChevron(x, y, w, h, color, style, t)
	style = style or "t"

	if (style == "up") then
		GC.DrawPoly({
			{x = x + w * 0.5, y = y + h * 0.08, u = 0, v = 0},
			{x = x + w,       y = y + h,        u = 0, v = 0},
			{x = x,           y = y + h,        u = 0, v = 0}
		}, color)

		return
	end

	local trap = {
		{x = x + w * 0.18, y = y,     u = 0, v = 0},
		{x = x + w * 0.82, y = y,     u = 0, v = 0},
		{x = x + w,        y = y + h, u = 0, v = 0},
		{x = x,            y = y + h, u = 0, v = 0}
	}

	if (style == "o") then
		GC.StrokeClosed(trap, color, t or math.max(1, GC.Scale(3)))
	else
		GC.DrawPoly(trap, color)
	end
end

function ix.gratua.DrawChevronRow(x, y, count, gap, defaultW, defaultH, color, pattern)
	local px = x
	for i = 0, count - 1 do
		local style, cw, ch = "t", defaultW, defaultH
		if (pattern) then
			local s, pw, ph = pattern(i)
			style = s or style
			cw = pw or cw
			ch = ph or ch
		end
		GC.DrawChevron(px, y + (defaultH - ch), cw, ch, color, style)
		px = px + cw + gap
	end
end

function ix.gratua.DrawMeter(x, y, w, h, total, filled, onColor, offColor, bGlow)
	if (w <= 0 or h <= 0) then return end

	total = math.max(1, math.floor(total or 24))
	filled = math.floor(GC.Clamp(filled or 0, 0, total))
	onColor = onColor or GC.colors.red
	offColor = offColor or GC.colors.redDim

	local gap = math.min(math.max(1, GC.Scale(3)), w / (total * 2))
	local segW = (w - gap * (total - 1)) / total

	if (bGlow and filled > 0) then
		local litW = (segW + gap) * filled - gap
		GC.DrawGlow(x, y, litW, h, GC.WithAlpha(onColor, 150), GC.Scale(10), h * 0.5)
	end

	for i = 1, total do
		local sx = x + (i - 1) * (segW + gap)
		surface.SetDrawColor(i <= filled and onColor or offColor)
		surface.DrawRect(sx, y, segW, h)
	end

	if (filled > 0) then
		GC.DrawGradient(x, y, (segW + gap) * filled - gap, h, Color(255, 255, 255, 20))
	end
end

function ix.gratua.DrawSliderTrack(x, y, w, h, frac, accent, hot)
	if (w <= 0 or h <= 0) then return end

	accent = accent or GC.colors.green
	hot = GC.Clamp(hot or 0, 0, 1)
	frac = GC.Clamp(frac or 0, 0, 1)

	local r = math.min(w, h) * 0.5
	local lineT = math.min(math.max(1, GC.Scale(1.5)), w * 0.5, h * 0.5)
	local fw = w * frac

	if (RNDX) then
		RNDX.Draw(r, x, y, w, h, Color(8, 6, 5, 230))

		if (fw > 0) then
			RNDX.Draw(math.min(r, fw * 0.5), x, y, fw, h, GC.WithAlpha(accent, 235))
		end

		RNDX.DrawOutlined(r, x, y, w, h, GC.WithAlpha(GC.colors.redLine, 110 + 90 * hot), lineT)
	else
		surface.SetDrawColor(8, 6, 5, 230)
		surface.DrawRect(x, y, w, h)

		if (fw > 0) then
			surface.SetDrawColor(accent)
			surface.DrawRect(x, y, fw, h)
		end

		GC.DrawNotchedBorder(x, y, w, h, GC.WithAlpha(GC.colors.redLine, 110 + 90 * hot), lineT)
	end

	if (fw > 0) then
		local glowW = math.min(w, GC.Scale(6))
		local glowX = x + GC.Clamp(fw - glowW * 0.5, 0, w - glowW)
		GC.DrawGlow(glowX, y, glowW, h, GC.WithAlpha(accent, 130 + 90 * hot), GC.Scale(8))
	end

	local size = math.min(w, h + GC.Scale(5) + GC.Scale(8) * hot)
	local cx = x + GC.Clamp(fw, size * 0.5, w - size * 0.5)
	local cy = y + h * 0.5
	local knobX, knobY = cx - size * 0.5, cy - size * 0.5
	local borderColor = GC.WithAlpha(GC.colors.tx, 220)
	GC.DrawNotchedRect(knobX, knobY, size, size, accent)
	GC.DrawNotchedBorder(knobX, knobY, size, size, borderColor, math.max(1, GC.Scale(1)))

	return cx, cy
end

function ix.gratua.DrawBullet(x, y, w, h, color)
	surface.SetDrawColor(color)
	surface.DrawRect(x, y, w, h)
	surface.DrawRect(x, y - h * 0.43, w, h * 0.27)
end

function ix.gratua.DrawTitleRule(x, y, w, color, t)
	if (w <= 0) then return end

	t = math.min(w, t or math.max(1, GC.Scale(3)))
	if (t <= 0) then return end

	surface.SetDrawColor(color)
	surface.DrawRect(x, y, w, t)

	local capH = math.max(t, GC.Scale(13))
	surface.DrawRect(x, y - (capH - t), t, capH)
	surface.DrawRect(x + w - t, y - (capH - t), t, capH)
end

function ix.gratua.GetFontExact(style, px)
	px = math.max(1, math.Round(px))
	local key = "exact_"..style.."_"..px

	if (ix.gratua.fontCache[key]) then
		return ix.gratua.fontCache[key]
	end

	local def = ix.gratua.fontStyles[style] or ix.gratua.fontStyles.cond
	local name = "ixGratuaFontEx_"..style.."_"..px

	surface.CreateFont(name, {
		font = def.font,
		extended = true,
		size = px,
		weight = def.weight,
		antialias = true,
		italic = def.italic or false
	})

	ix.gratua.fontCache[key] = name

	if (style == "aur") then
		ix.gratua.aurFonts[name] = true
	end

	return name
end

function ix.gratua.FontText(text, font, bAuthored)
	if (GC.aurFonts and GC.aurFonts[font]) then
		return GC.AurText(text, bAuthored)
	end

	return text
end

function ix.gratua.DrawText(text, font, x, y, color, ax, ay, bAuthored)
	text = GC.FontText(text, font, bAuthored)

	return draw.SimpleText(text, font, x, y, color, ax or TEXT_ALIGN_LEFT, ay or TEXT_ALIGN_TOP)
end

local glyphCache = {}
local layoutCache = {}

local function GlyphsOf(text)
	local chars = glyphCache[text]
	if (!chars) then
		chars = {}

		for _, code in utf8.codes(text) do
			chars[#chars + 1] = utf8.char(code)
		end

		glyphCache[text] = chars
	end

	return chars
end

local function LayoutOf(text, font, em)
	local byFont = layoutCache[font]
	if (!byFont) then
		byFont = {}
		layoutCache[font] = byFont
	end

	local byEm = byFont[em or 0]
	if (!byEm) then
		byEm = {}
		byFont[em or 0] = byEm
	end

	local layout = byEm[text]
	if (!layout) then
		surface.SetFont(font)

		local chars = GlyphsOf(text)
		local extra = select(2, surface.GetTextSize("W")) * (em or 0)
		local wide = 0

		layout = {chars = chars, advance = {}, extra = extra}

		for i = 1, #chars do
			local advance = surface.GetTextSize(chars[i]) + extra
			layout.advance[i] = advance
			wide = wide + advance
		end

		layout.width = math.max(0, wide - extra)
		byEm[text] = layout
	end

	return layout
end

function ix.gratua.TrackedWidth(text, font, em, bAuthored)
	return LayoutOf(tostring(GC.FontText(text, font, bAuthored)), font, em).width
end

function ix.gratua.DrawTracked(text, font, x, y, color, em, alignX, bAuthored)
	local layout = LayoutOf(tostring(GC.FontText(text, font, bAuthored)), font, em)
	local wide = layout.width

	if (alignX == TEXT_ALIGN_CENTER) then
		x = x - wide * 0.5
	elseif (alignX == TEXT_ALIGN_RIGHT) then
		x = x - wide
	end

	local chars, advance = layout.chars, layout.advance

	for i = 1, #chars do
		draw.SimpleText(chars[i], font, x, y, color, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		x = x + advance[i]
	end

	return wide
end

function ix.gratua.DrawVignette(x, y, w, h, edge, corner, alpha)
	if (w <= 0 or h <= 0) then return end

	alpha = alpha or 190
	edge = math.min(edge or 0, w)
	corner = math.min(corner or 0, w, h)

	if (edge and edge > 0) then
		local band = math.max(1, math.floor(edge / 72))

		for i = 0, edge - 1, band do
			local t = 1 - i / edge
			surface.SetDrawColor(0, 0, 0, alpha * t * t)
			surface.DrawRect(x + i, y, math.min(band + 1, w - i), h)
		end
	end

	if (corner and corner > 0) then
		local band = math.max(1, math.floor(corner / 40))
		local side = math.floor(alpha * 0.55)

		for i = 0, corner - 1, band do
			local t = 1 - i / corner
			local a = side * t * t

			surface.SetDrawColor(0, 0, 0, a)
			local bw = math.min(band + 1, w - i)
			local bh = math.min(band + 1, h - i)
			surface.DrawRect(x + w - i - bw, y, bw, h)
			surface.DrawRect(x, y + i, w, bh)
			surface.DrawRect(x, y + h - i - bh, w, bh)
		end
	end
end

local UTF8_GLYPH = "[%z\1-\127\194-\244][\128-\191]*"

function ix.gratua.WrapText(text, font, maxW)
	surface.SetFont(font)

	local lines, widest = {}, 0
	local lineH = draw.GetFontHeight(font)
	local bWrap = isnumber(maxW) and maxW > 0

	local function Push(line)
		lines[#lines + 1] = line
		widest = math.max(widest, (surface.GetTextSize(line)))
	end

	local function Split(word)
		local cur = ""

		for glyph in word:gmatch(UTF8_GLYPH) do
			if (cur != "" and surface.GetTextSize(cur..glyph) > maxW) then
				Push(cur)
				cur = glyph
			else
				cur = cur..glyph
			end
		end

		return cur
	end

	for paragraph in (string.Trim(tostring(text or "")).."\n"):gmatch("(.-)\r?\n") do
		local cur = ""

		for word in paragraph:gmatch("%S+") do
			local test = (cur == "") and word or (cur.." "..word)

			if (!bWrap or surface.GetTextSize(test) <= maxW) then
				cur = test
			elseif (cur != "") then
				Push(cur)
				cur = (surface.GetTextSize(word) > maxW) and Split(word) or word
			else
				cur = Split(word)
			end
		end

		Push(cur)
	end

	if (#lines == 1 and lines[1] == "") then
		return {}, 0, lineH
	end

	return lines, widest, lineH
end

function ix.gratua.DrawShadowText(text, font, x, y, color, backColor, dist, ax, ay, bAuthored)
	text = GC.FontText(text, font, bAuthored)
	dist = dist or GC.Scale(3)
	ax = ax or TEXT_ALIGN_LEFT
	ay = ay or TEXT_ALIGN_TOP

	draw.SimpleText(text, font, x + dist, y - dist, backColor, ax, ay)

	return draw.SimpleText(text, font, x, y, color, ax, ay)
end

function ix.gratua.DrawGlowText(text, font, blurFont, x, y, color, glowColor, ax, ay, bAuthored)
	text = GC.FontText(text, font, bAuthored)
	glowColor = glowColor or GC.WithAlpha(color, 200)
	ax = ax or TEXT_ALIGN_LEFT
	ay = ay or TEXT_ALIGN_TOP

	if (blurFont) then
		draw.SimpleText(text, blurFont, x, y, glowColor, ax, ay)
	end

	return draw.SimpleText(text, font, x, y, color, ax, ay)
end

local function AurLayout(text, font)
	surface.SetFont(font)
	local _, th = surface.GetTextSize("A")

	local segs = {}
	for _, seg in ipairs(string.Explode("·", text)) do
		seg = string.Trim(seg)
		if (seg != "") then
			segs[#segs + 1] = seg
		end
	end

	local dot = math.max(2, th * 0.14)
	local gap = th * 0.5

	local widths, total = {}, 0
	for i = 1, #segs do
		widths[i] = surface.GetTextSize(segs[i])
		total = total + widths[i]
		if (i < #segs) then
			total = total + gap * 2 + dot
		end
	end

	return segs, widths, total, th, dot, gap
end

function ix.gratua.AurTextSize(text, font, bAuthored)
	text = GC.AurText(text, bAuthored)
	surface.SetFont(font)

	if (!text:find("·", 1, true)) then
		return surface.GetTextSize(text)
	end

	local _, _, total, th = AurLayout(text, font)

	return total, th
end

function ix.gratua.DrawAurText(text, font, x, y, color, ax, ay, bAuthored)
	text = GC.AurText(text, bAuthored)
	ax = ax or TEXT_ALIGN_LEFT
	ay = ay or TEXT_ALIGN_TOP

	if (!text:find("·", 1, true)) then
		return draw.SimpleText(text, font, x, y, color, ax, ay)
	end

	local segs, widths, total, th, dot, gap = AurLayout(text, font)

	local cx = x
	if (ax == TEXT_ALIGN_CENTER) then
		cx = x - total * 0.5
	elseif (ax == TEXT_ALIGN_RIGHT) then
		cx = x - total
	end

	local midY = y
	if (ay == TEXT_ALIGN_TOP) then
		midY = y + th * 0.5
	elseif (ay == TEXT_ALIGN_BOTTOM) then
		midY = y - th * 0.5
	end

	for i = 1, #segs do
		draw.SimpleText(segs[i], font, cx, y, color, TEXT_ALIGN_LEFT, ay)
		cx = cx + widths[i]
		if (i < #segs) then
			cx = cx + gap
			surface.SetDrawColor(color)
			surface.DrawRect(cx, midY - dot * 0.5, dot, dot)
			cx = cx + dot + gap
		end
	end
end

function ix.gratua.DrawScanlines(x, y, w, h, alpha)
	if (w <= 0 or h <= 0) then return end

	alpha = alpha or 36
	surface.SetDrawColor(0, 0, 0, alpha)

	local step = math.max(2, GC.Scale(4))
	local lineH = math.max(1, step * 0.25)
	local py = y

	while (py < y + h) do
		surface.DrawRect(x, py, w, math.min(lineH, y + h - py))
		py = py + step
	end
end

function ix.gratua.DrawFilledCircle(cx, cy, r, color, segs)
	if (GC._mgfxScope and GC.MGFXCircle(cx, cy, r, {fill = color})) then return end

	segs = segs or 48
	local poly = {}
	for i = 0, segs do
		local a = math.rad(i / segs * 360)
		poly[#poly + 1] = {x = cx + math.cos(a) * r, y = cy + math.sin(a) * r, u = 0, v = 0}
	end

	GC.DrawPoly(poly, color)
end

function ix.gratua.DrawRing(cx, cy, r, thickness, color, segs)
	if (r <= 0 or thickness <= 0) then return end

	if (thickness >= r) then
		GC.DrawFilledCircle(cx, cy, r, color, segs)

		return
	end

	if (GC._mgfxScope and GC.MGFXRing(cx, cy, r, thickness, {fill = color})) then return end

	segs = segs or 48
	local inner = r - thickness

	for i = 0, segs - 1 do
		local a1 = math.rad(i / segs * 360)
		local a2 = math.rad((i + 1) / segs * 360)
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

local gradientDown = surface.GetTextureID("vgui/gradient-u")
local gradientUp   = surface.GetTextureID("vgui/gradient-d")

function ix.gratua.DrawGradient(x, y, w, h, color, bUp)
	if (w <= 0 or h <= 0) then return end

	surface.SetDrawColor(color)
	surface.SetTexture(bUp and gradientUp or gradientDown)
	surface.DrawTexturedRect(x, y, w, h)
end

local function RawNotchedGradient(x, y, w, h, color, n, bUp)
	local verts = GC.NotchedPoly(x, y, w, h, n)
	for i = 1, #verts do
		local p = verts[i]
		p.u = (p.x - x) / w
		p.v = (p.y - y) / h
	end

	surface.SetDrawColor(color)
	surface.SetTexture(bUp and gradientUp or gradientDown)
	surface.DrawPoly(verts)
end

function ix.gratua.DrawNotchedGradient(x, y, w, h, color, n, bUp)
	if (w <= 0 or h <= 0) then return end

	if (!NotchActive(n) or GC._maskScope) then
		surface.SetDrawColor(color)
		surface.SetTexture(bUp and gradientUp or gradientDown)
		surface.DrawTexturedRect(x, y, w, h)

		return
	end

	if (GC._stencilGuard) then
		RawNotchedGradient(x, y, w, h, color, n, bUp)

		return
	end

	if (GC.MaskCutBegin(x, y, w, h, n)) then
		surface.SetDrawColor(color)
		surface.SetTexture(bUp and gradientUp or gradientDown)
		surface.DrawTexturedRect(x, y, w, h)
		GC.MaskCutEnd()
	else
		RawNotchedGradient(x, y, w, h, color, n, bUp)
	end
end

function ix.gratua.DrawNotchedScanlines(x, y, w, h, n, alpha)
	if (w <= 0 or h <= 0) then return end

	n = GC.FitNotch(w, h, n)

	surface.SetDrawColor(0, 0, 0, alpha or 24)
	local step = math.max(2, GC.Scale(4))
	local lineH = math.max(1, step * 0.3)
	local py = y

	while (py < y + h) do
		DrawNotchedLine(x, y, w, h, py, lineH, n)
		py = py + step
	end
end

local function NotchToRNDX(n)
	local tl, tr, br, bl = n.tl or 0, n.tr or 0, n.br or 0, n.bl or 0
	local flags = 0

	if (tl <= 0 and RNDX.NO_TL) then
		flags = flags + RNDX.NO_TL
	end

	if (tr <= 0 and RNDX.NO_TR) then
		flags = flags + RNDX.NO_TR
	end

	if (br <= 0 and RNDX.NO_BR) then
		flags = flags + RNDX.NO_BR
	end

	if (bl <= 0 and RNDX.NO_BL) then
		flags = flags + RNDX.NO_BL
	end

	return math.max(tl, tr, br, bl), (flags > 0 and flags or nil)
end

function ix.gratua.DrawGlow(x, y, w, h, color, spread, radius, flags)
	if (!RNDX) then return end
	spread = spread or GC.Scale(22)

	if (istable(radius)) then
		radius, flags = NotchToRNDX(radius)
	end
	radius = tonumber(radius) or 0

	if (istable(flags)) then
		flags = nil
	end

	RNDX.DrawShadows(radius, x, y, w, h, GC.WithAlpha(color, (color.a or 255) * 0.45), spread, nil, flags)
	RNDX.DrawShadows(radius, x, y, w, h, color, spread * 0.5, nil, flags)
end

function ix.gratua.DrawGlowCircle(cx, cy, r, color, spread)
	if (!RNDX) then return end
	GC.DrawGlow(cx - r * 0.5, cy - r * 0.5, r, r, color, spread, r, RNDX.SHAPE_CIRCLE)
end

function ix.gratua.DrawPanelShadow(x, y, w, h, tier, n, bNoAccent)
	if (!RNDX) then return end

	local def = GC.SHADOW[tier == true and "rest" or tier or "rest"]
	if (!def) then return end

	local radius, flags = 0, nil
	if (istable(n)) then
		radius, flags = NotchToRNDX(n)
	end

	local spread = GC.Scale(def.spread)
	local oldClip = DisableClipping(true)
	RNDX.DrawShadows(radius, x, y, w, h, Color(0, 0, 0, def.alpha), spread, nil, flags)

	if (def.accent and def.accent > 0 and !bNoAccent) then
		local rim = GC.colors.redHot
		RNDX.DrawShadows(radius, x, y, w, h, Color(rim.r, rim.g, rim.b, def.accent), spread * 0.7, nil, flags)
	end

	RNDX.DrawShadows(radius, x, y, w, h, Color(0, 0, 0, def.alpha * 0.6), spread * 0.45, nil, flags)
	DisableClipping(oldClip)
end

function ix.gratua.DrawInsetGlow(x, y, w, h, color, spread, n)
	if (!color or spread <= 0) then return 0 end

	local base = color.a or 255
	local layers = GC.Clamp(math.floor(spread / 2), 3, 10)
	local step = spread / layers
	local drawn = 0

	for i = 0, layers - 1 do
		local t = i / layers
		local inset = t * spread
		local a = base * (1 - t) * (1 - t)
		if (a >= 1 and w - inset * 2 > 1 and h - inset * 2 > 1) then
			GC.DrawNotchedBorder(
				x + inset, y + inset, w - inset * 2, h - inset * 2,
				GC.WithAlpha(color, a), math.max(1, step * 1.1), n
			)
			drawn = drawn + 1
		end
	end

	return drawn
end

function ix.gratua.DrawStateGlow(x, y, w, h, color, frac, opts)
	if (!color or (frac or 0) <= 0.01) then return false end
	opts = opts or {}
	local col = GC.WithAlpha(color, (color.a or 255) * frac)
	local drew = false

	if (opts.outer and opts.outer > 0) then
		GC.DrawGlow(x, y, w, h, col, GC.Scale(opts.outer), opts.notch or opts.radius or math.max(w, h) * 0.5, opts.flags)
		drew = true
	end

	if (opts.inset and opts.inset > 0) then
		drew = (GC.DrawInsetGlow(x, y, w, h, col, GC.Scale(opts.inset), opts.notch) > 0) or drew
	end

	return drew
end

function ix.gratua.DrawSurfacePanel(x, y, w, h, opts)
	opts = opts or {}
	local alpha = opts.alpha or 247
	local n = opts.notch
	local sel = GC.Clamp(opts.sel or 0, 0, 1)
	local hot = GC.Clamp(opts.hot or 0, 0, 1)
	local selColor = opts.selColor or GC.colors.red

	if (opts.shadow) then
		GC.DrawPanelShadow(x, y, w, h, opts.shadow, n)
	end

	local scoped = false

	if (GC._mgfxScope and opts.worn) then
		GC.WornChamfer(x, y, w, h, 0, nil, {
			cuts = n or {tl = 0, tr = 0, br = 0, bl = 0},
			fill = GC.WithAlpha(GC.colors.surfaceBot, alpha),
			worn = istable(opts.worn) and opts.worn or nil
		})
	else
		scoped = GC.MaskCutBegin(x, y, w, h, n)
		GC.DrawNotchedRect(x, y, w, h, GC.WithAlpha(GC.colors.surfaceBot, alpha), n)
	end

	GC.DrawNotchedGradient(x, y, w, h, GC.WithAlpha(GC.colors.surfaceTop, alpha * 0.85), n)

	if (opts.ghost) then
		GC.DrawNotchedRect(x, y, w, h, opts.ghost, n)
	end

	if (scoped) then
		GC.MaskCutEnd()
	end

	if (opts.border != false) then
		local t = opts.borderT or math.max(1, GC.Scale(2))
		local border = opts.border or GC.colors.lineRest
		local emph = math.max(sel, hot * 0.6)

		if (emph > 0.01) then
			border = GC.LerpColor(emph, border, selColor)
		end

		if (sel > 0.01) then
			if (opts.glow and opts.glow > 0) then
				GC.DrawStateGlow(x, y, w, h, selColor, sel, {outer = opts.glow, notch = n})
			end

			local o = math.max(1, GC.Scale(3))
			GC.DrawNotchedBorder(
				x - o, y - o, w + o * 2, h + o * 2,
				GC.WithAlpha(selColor, 160 * sel), math.max(1, GC.Scale(1)), n
			)
		end

		GC.DrawNotchedBorder(x, y, w, h, border, t, n)
	end
end

function ix.gratua.DrawHeaderBand(x, y, w, h, accent, opts)
	if (w <= 0 or h <= 0) then return end

	opts = opts or {}
	accent = isstring(accent) and GC.Accent(accent) or (accent or GC.accents.red)

	local ghost = opts.ghost or accent.ghost or GC.WithAlpha(accent.main, 20)
	local notch = GC.FitNotch(w, h, opts.notch)
	GC.DrawNotchedGradient(x, y, w, h, ghost, notch)

	local line = opts.border or accent.dim or accent.main
	if (opts.outline) then
		local oc = istable(opts.outline) and opts.outline or GC.WithAlpha(line, 150)
		GC.DrawChamferOutline(x, y, w, h, oc, math.max(1, GC.Scale(1)), notch)
	end

	local t = math.min(h, opts.borderT or math.max(1, GC.Scale(2)))
	local bl = notch and notch.bl or 0
	local br = notch and notch.br or 0
	surface.SetDrawColor(line)
	DrawRect(x + bl, y + h - t, w - bl - br, t)
end

function ix.gratua.DrawHazardStripes(x, y, w, h, color, seg, gap)
	seg = seg or GC.Scale(18)
	gap = gap or GC.Scale(8)
	surface.SetDrawColor(color)

	local px = x
	while (px < x + w) do
		surface.DrawRect(px, y, math.min(seg, x + w - px), h)
		px = px + seg + gap
	end
end

function ix.gratua.DrawPort(cx, cy, r, accentColor, kind, sel)
	accentColor = accentColor or GC.colors.red

	if (kind == "term") then
		local s = r * 1.7
		draw.NoTexture()
		surface.SetDrawColor(GC.colors.well.r, GC.colors.well.g, GC.colors.well.b, 230)
		surface.DrawTexturedRectRotated(cx, cy, s + GC.Scale(6), s + GC.Scale(6), 45)

		surface.SetDrawColor(GC.colors.red)
		surface.DrawTexturedRectRotated(cx, cy, s, s, 45)

		return
	end

	GC.DrawFilledCircle(cx, cy, r + GC.Scale(3), GC.WithAlpha(GC.colors.well, 230))

	if (kind == "out") then
		GC.DrawFilledCircle(cx, cy, r, accentColor)
	else
		GC.DrawFilledCircle(cx, cy, r, GC.colors.ink)
		GC.DrawRing(cx, cy, r, math.max(1, GC.Scale(2)), accentColor)
	end
end

function ix.gratua.DrawStartChevron(x, y, w, h, label)
	if (w <= 0 or h <= 0) then return end

	local tip = math.min(w * 0.5, h * 0.5, GC.Scale(16))
	local verts = {
		{x = x, y = y, u = 0, v = 0},
		{x = x + w - tip, y = y, u = 0, v = 0},
		{x = x + w, y = y + h * 0.5, u = 0, v = 0},
		{x = x + w - tip, y = y + h, u = 0, v = 0},
		{x = x, y = y + h, u = 0, v = 0}
	}
	GC.DrawPoly(verts, GC.WithAlpha(GC.colors.green, 20))
	GC.StrokeClosed(verts, GC.colors.green, math.max(1, GC.Scale(2)))

	local cx = math.min(w * 0.5, GC.Scale(16))
	local d = math.min(math.max(2, GC.Scale(5)), h / math.sqrt(2), cx * math.sqrt(2),
		(w - cx) * math.sqrt(2))
	draw.NoTexture()
	surface.SetDrawColor(GC.colors.green)
	surface.DrawTexturedRectRotated(x + cx, y + h * 0.5, d, d, 45)

	local labelX = GC.Scale(26)
	local avail = w - tip - labelX
	if (avail <= 0) then return end

	local font = GC.GetFontExact("disp", h * 0.52)
	local text = GC.editor.Ellipsize(label or L("gcStart"), font, avail)
	GC.DrawText(text, font, x + labelX, y + h * 0.5,
		GC.colors.green, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

local mgfxOK

function ix.gratua.HasMGFX()
	if (mgfxOK == nil) then
		mgfxOK = (MGFX != nil and isfunction(MGFX.StartPanel) and isfunction(MGFX.ChamferBoxEx)) or false
	end

	return mgfxOK
end

function ix.gratua.MGFXBegin(panel, w, h)
	if (ix.gratua._mgfxScope or !ix.gratua.HasMGFX() or !IsValid(panel)) then return false end
	MGFX.StartPanel(panel, w or panel:GetWide(), h or panel:GetTall())
	ix.gratua._mgfxScope = true

	return true
end

function ix.gratua.MGFXEnd()
	if (!ix.gratua._mgfxScope) then return end
	ix.gratua._mgfxScope = nil
	MGFX.EndPanel()
end

function ix.gratua.MGFXCuts(notchRef, corners)
	local s = ix.gratua.Scale(notchRef or 12)
	corners = corners or "all"
	local function Cut(c) return (corners == "all" or corners:find(c)) and s or 0 end

	return {tl = Cut("tl"), tr = Cut("tr"), br = Cut("br"), bl = Cut("bl")}
end

function ix.gratua.WornSpec(o)
	o = o or {}

	o.color = o.color or Color(0, 0, 0, 40)
	o.edgeColor = o.edgeColor or ix.gratua.WithAlpha(ix.gratua.colors.red, 60)
	o.fractal = o.fractal or 0.42
	o.grain = o.grain or 0.6
	o.scratches = o.scratches or 0.28
	o.edge = o.edge or 0.5
	o.scale = o.scale or 32
	o.seed = o.seed or "gratua"

	return o
end

function ix.gratua.WornChamfer(x, y, w, h, notchRef, corners, opts)
	if (!ix.gratua._mgfxScope or w <= 0 or h <= 0) then return false end

	opts = opts or {}
	local pattern = opts.pattern
	if (opts.worn != false) then
		pattern = MGFX.WornPattern(ix.gratua.WornSpec(opts.worn))
	end

	MGFX.ChamferBoxEx(x, y, w, h, {
		cuts = GC.FitNotch(w, h, opts.cuts or ix.gratua.MGFXCuts(notchRef, corners)),
		fill = opts.fill,
		stroke = opts.stroke,
		strokeWidth = opts.strokeWidth,
		innerGlow = opts.innerGlow,
		outerGlow = opts.outerGlow,
		pattern = pattern
	})

	return true
end

function ix.gratua.MGFXCircle(cx, cy, r, style)
	if (!ix.gratua._mgfxScope) then return false end
	MGFX.CircleEx(cx, cy, r, style or {})

	return true
end

function ix.gratua.MGFXRing(cx, cy, r, width, style)
	if (!ix.gratua._mgfxScope) then return false end
	MGFX.RingEx(cx, cy, r, width, style or {})

	return true
end

function ix.gratua.MGFXTilt(mx, my, o)
	if (!ix.gratua.HasMGFX() or !isfunction(MGFX.PointerTilt)) then return nil end
	o = o or {}

	return MGFX.PointerTilt(mx, my, {
		origin = "50% 50%",
		perspective = o.perspective or 1500,
		maxRotateX = o.maxRotateX or 3,
		maxRotateY = o.maxRotateY or 4,
		strength = o.strength or 1,
		scale = o.scale or 1,
		steps = o.steps or 10
	})
end

function ix.gratua.MGFXPush(spec, x, y, w, h)
	if (!ix.gratua._mgfxScope or !spec or !isfunction(MGFX.PushTransform)) then return false end
	return MGFX.PushTransform(spec, x, y, w, h)
end

function ix.gratua.MGFXPop()
	if (ix.gratua._mgfxScope and isfunction(MGFX.PopTransform)) then
		MGFX.PopTransform()
	end
end

ix.gratua.FRAME_FX = {
	fisheye = 0.006,
	aberration = 0.015,
	grain = 0.05,
	grainBlend = 3,
	grainSpeed = 2,
	grainVariance = 0.7,
	scanGap = 4,
	scanAlpha = 110,
	sweepAlpha = 5
}

local fxScan = {}

function ix.gratua.HasFrameFX()
	return isfunction(render.DrawMercFisheye) and isfunction(render.DrawMercFilmGrain)
end

function ix.gratua.FrameFX(panel, w, h, notch)
	if (!IsValid(panel) or w < 1 or h < 1 or !GC.HasFrameFX()) then return false end

	local factor = panel:GetAlpha() / 255
	if (factor < 0.01) then return false end

	if (!GC.MaskShapeBegin(0, 0, w, h, notch)) then return false end

	local fx = GC.FRAME_FX
	local accent = GC.colors.redHot

	render.DrawMercFisheye(fx.fisheye * factor)
	render.DrawMercChromaticAberration(fx.aberration * factor, true)

	fxScan.color = GC.WithAlpha(GC.colors.ink, fx.scanAlpha * factor)
	fxScan.gap = GC.Scale(fx.scanGap)
	fxScan.sweepColor = GC.WithAlpha(accent, fx.sweepAlpha * factor)
	GC.DrawNotchedScanlinesOpts(0, 0, w, h, nil, fxScan)

	render.DrawMercFilmGrain(fx.grainBlend, fx.grainSpeed, fx.grain * factor, 0, fx.grainVariance)

	GC.MaskShapeEnd()

	return true
end

local pllFrame, pllNX, pllNY = -1, 0, 0
local pllGX, pllGY, pllIX, pllIY
local pllCurX, pllCurY, pllHave

function ix.gratua.CursorParallax()
	local frame = FrameNumber()
	if (frame != pllFrame) then
		pllFrame = frame

		local gx, gy = gui.MousePos()
		if ((gx != pllGX or gy != pllGY) and (gx != 0 or gy != 0)) then
			pllGX, pllGY = gx, gy
			pllCurX, pllCurY, pllHave = gx, gy, true
		end

		if (input and input.GetCursorPos) then
			local ix, iy = input.GetCursorPos()
			if ((ix != pllIX or iy != pllIY) and (ix != 0 or iy != 0)) then
				pllIX, pllIY = ix, iy
				pllCurX, pllCurY, pllHave = ix, iy, true
			end
		end

		local cx, cy = ScrW() * 0.5, ScrH() * 0.5
		local tnx, tny = 0, 0
		if (pllHave and cx > 0 and cy > 0) then
			tnx = ix.gratua.Clamp((pllCurX - cx) / cx, -1, 1)
			tny = ix.gratua.Clamp((pllCurY - cy) / cy, -1, 1)
		end

		local a = 1 - math.exp(-9 * RealFrameTime())
		pllNX = pllNX + (tnx - pllNX) * a
		pllNY = pllNY + (tny - pllNY) * a
	end

	local cx, cy = ScrW() * 0.5, ScrH() * 0.5

	return pllNX, pllNY, cx + pllNX * cx, cy + pllNY * cy
end

local boundsCvar = CreateClientConVar and CreateClientConVar("gratua_uikit_bounds", "0", false, false)

function ix.gratua.BoundsDebug()
	return boundsCvar != nil and boundsCvar:GetBool() or false
end

function ix.gratua.DrawDiagonalHatch(x, y, w, h, color, spacing)
	if (w <= 0 or h <= 0) then return end

	spacing = math.max(1, spacing or GC.Scale(18))
	local barW = math.max(1, GC.Scale(2)) * math.sqrt(2)
	local bounds = GC.NotchedPoly(x, y, w, h)
	local offset = 0

	while (offset < w + h) do
		GC.DrawPoly(ClipPoly({
			{x = x + offset, y = y, u = 0, v = 0},
			{x = x + offset + barW, y = y, u = 0, v = 0},
			{x = x + offset + barW - h, y = y + h, u = 0, v = 0},
			{x = x + offset - h, y = y + h, u = 0, v = 0}
		}, bounds), color)
		offset = offset + spacing
	end
end

ix.gratua.EDITOR_FX = {
	aberration = 0.006,
	vhs = 0.001,
	bloom = 0.5,
	bloomMul = 0.55,
	grain = 0.035,
	scanGap = 4
}

function ix.gratua.DrawEditorChrome(panel, w, h)
	local fx = GC.EDITOR_FX
	local factor = panel:GetAlpha() / 255

	render.DrawMercChromaticAberration(fx.aberration * factor, true)
	render.DrawMercVHS1(fx.vhs * factor, fx.vhs * factor)

	if (GC.DrawNotchedScanlinesOpts) then
		GC.DrawNotchedScanlinesOpts(0, 0, w, h, false, {
			color = Color(22, 21, 21, 100),
			gap = GC.Scale(fx.scanGap),
			sweepColor = GC.WithAlpha(GC.Accent("red").main, 2)
		})
	end

	local mul = fx.bloomMul * factor
	DrawBloom(fx.bloom, mul, mul, mul, mul, 1, 1, 1, 1)

	render.DrawMercFilmGrain(3, 2, fx.grain * factor, 0, 0.7)
end

function ix.gratua.DrawBloomPass(opts)
	opts = opts or {}

	local octaves = math.max(1, math.floor(opts.octaves or 4))
	local threshold = opts.threshold or 0.65
	local strength = opts.strength or 1
	local size = opts.size or 2
	local passes = opts.passes or 1
	local color = opts.color or color_white

	local r, g, b = color.r / 255, color.g / 255, color.b / 255

	local total = 0

	for i = 1, octaves do
		total = total + 1 / (2 ^ (i - 1))
	end

	for i = 1, octaves do
		local weight = (1 / (2 ^ (i - 1))) / total
		local radius = size * (2 ^ (i - 1))

		DrawBloom(threshold, strength * weight * octaves, radius, radius, passes, 1, r, g, b)
	end
end

local MENU_SCAN_COLOR = Color(22, 21, 21, 100)
local MENU_BLOOM_COLOR = Color(255, 120, 100)

local menuCRTMaterial, menuCRTVersion, menuCRTShader

local function PaintMenuCRT(material, w, h)
	ix.shader.SetParams("crt", material, "ui", {
		texel = 1 / w,
		scanDensity = math.Clamp(2 * h / 5, 16, 2048),
		uvInset = 1 / 64,
		scanGlow = 0.0025,
		grille = 0.5
	})

	render.UpdateScreenEffectTexture()
	material:SetTexture("$basetexture", render.GetScreenEffectTexture())
	surface.SetDrawColor(255, 255, 255, 255)
	surface.SetMaterial(material)
	surface.DrawTexturedRect(0, 0, w, h)
end

function ix.gratua.DrawMenuCRT(w, h)
	local shader = ix.shader
	if (w < 1 or h < 1 or !shader or !shader.IsReady or !shader.IsReady()) then return false end

	if (menuCRTShader != shader or menuCRTVersion != shader.packVersion or !menuCRTMaterial) then
		menuCRTMaterial = shader.BuildMaterial("crt", "color/white", "menuCRT")
		menuCRTVersion, menuCRTShader = shader.packVersion, shader
	end

	local material = menuCRTMaterial
	if (!material) then return false end

	local previousTexture = material:GetTexture("$basetexture")
	local previousColor = surface.GetDrawColor()
	local success, err = pcall(PaintMenuCRT, material, w, h)

	if (previousTexture) then
		material:SetTexture("$basetexture", previousTexture)
	end

	surface.SetDrawColor(previousColor)

	if (!success) then
		ErrorNoHalt(tostring(err).."\n")
	end

	return success
end

function ix.gratua.DrawMenuBackground(w, h)
	local well = GC.colors.well
	surface.SetDrawColor(well.r, well.g, well.b, 242)
	surface.DrawRect(0, 0, w, h)
	GC.DrawScanlines(0, 0, w, h, 22)
end

function ix.gratua.DrawMenuEffects(w, h, factor, vhsX, vhsY)
	factor = math.Clamp(factor or 1, 0, 1)

	if (render.DrawMercFisheye) then
		render.DrawMercFisheye(0.01 * factor)
	end

	if (render.DrawMercChromaticAberration) then
		render.DrawMercChromaticAberration(0.02 * factor, true)
	end

	if (render.DrawMercVHS1) then
		render.DrawMercVHS1((vhsX or 0.001) * factor, (vhsY or 0.001) * factor)
	end

	if (GC.DrawNotchedScanlinesOpts) then
		GC.DrawNotchedScanlinesOpts(0, 0, w, h, false, {
			color = MENU_SCAN_COLOR,
			gap = GC.Scale(4),
			sweepColor = GC.WithAlpha(GC.Accent("red").main, 2)
		})
	end

	GC.DrawBloomPass({
		octaves = 6,
		threshold = 0.655,
		strength = math.sin(CurTime() * 2),
		size = 32,
		color = MENU_BLOOM_COLOR
	})

	if (render.DrawMercFilmGrain) then
		render.DrawMercFilmGrain(3, 2, 0.075 * factor, 0, 0.7)
	end
end
