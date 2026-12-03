ix.codex = ix.codex or {}

local GC = ix.gratua
local roman = {"I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"}

local FADE_BOTTOM = Material("vgui/gradient-d")
local FADE_LEFT = Material("vgui/gradient-l")

function ix.codex.Ring(cx, cy, r, t, color)
	if (RNDX) then
		RNDX.DrawCircleOutlined(cx, cy, r * 2, color, t)
	else
		GC.DrawRing(cx, cy, r, t, color)
	end
end

function ix.codex.Disc(cx, cy, r, color)
	if (RNDX) then
		RNDX.DrawCircle(cx, cy, r * 2, color)
	else
		GC.DrawFilledCircle(cx, cy, r, color)
	end
end

local function Diamond(cx, cy, s, color)
	GC.DrawPoly({
		{x = cx, y = cy - s, u = 0, v = 0},
		{x = cx + s, y = cy, u = 0, v = 0},
		{x = cx, y = cy + s, u = 0, v = 0},
		{x = cx - s, y = cy, u = 0, v = 0}
	}, color)
end

function ix.codex.DrawEmblem(key, cx, cy, size, color)
	local t = math.max(1, GC.Scale(1.5))

	if (key == "ring") then
		ix.codex.Ring(cx, cy, size, t, color)
		ix.codex.Disc(cx, cy, size * 0.28, color)
	elseif (key == "eye") then
		ix.codex.Ring(cx, cy, size, t, color)
		ix.codex.Disc(cx, cy, size * 0.4, color)
	elseif (key == "crosshair") then
		ix.codex.Ring(cx, cy, size, t, color)
		surface.SetDrawColor(color)
		surface.DrawRect(cx - t * 0.5, cy - size, t, size * 2)
		surface.DrawRect(cx - size, cy - t * 0.5, size * 2, t)
	elseif (key == "crest") then
		GC.DrawPoly({
			{x = cx, y = cy - size, u = 0, v = 0}, {x = cx + size, y = cy - size * 0.3, u = 0, v = 0},
			{x = cx, y = cy + size, u = 0, v = 0}, {x = cx - size, y = cy - size * 0.3, u = 0, v = 0}
		}, color)
	elseif (key == "tally") then
		GC.DrawTally(cx - size, cy - size * 0.75, size * 2, size * 1.5, color)
	elseif (key == "reticle") then
		ix.codex.Ring(cx, cy, size, t, color)
		ix.codex.Ring(cx, cy, size * 0.46, t, color)
		surface.SetDrawColor(color)
		local tick = size * 0.5
		surface.DrawRect(cx - t * 0.5, cy - size - tick, t, tick)
		surface.DrawRect(cx - t * 0.5, cy + size, t, tick)
		surface.DrawRect(cx - size - tick, cy - t * 0.5, tick, t)
		surface.DrawRect(cx + size, cy - t * 0.5, tick, t)
	elseif (key == "shield") then
		GC.DrawPoly({
			{x = cx - size * 0.85, y = cy - size * 0.8, u = 0, v = 0}, {x = cx + size * 0.85, y = cy - size * 0.8, u = 0, v = 0},
			{x = cx + size * 0.85, y = cy - size * 0.05, u = 0, v = 0}, {x = cx, y = cy + size, u = 0, v = 0},
			{x = cx - size * 0.85, y = cy - size * 0.05, u = 0, v = 0}
		}, color)
	elseif (key == "star") then
		GC.DrawPoly({
			{x = cx, y = cy - size, u = 0, v = 0}, {x = cx + size * 0.26, y = cy, u = 0, v = 0},
			{x = cx, y = cy + size, u = 0, v = 0}, {x = cx - size * 0.26, y = cy, u = 0, v = 0}
		}, color)
		GC.DrawPoly({
			{x = cx - size, y = cy, u = 0, v = 0}, {x = cx, y = cy - size * 0.26, u = 0, v = 0},
			{x = cx + size, y = cy, u = 0, v = 0}, {x = cx, y = cy + size * 0.26, u = 0, v = 0}
		}, color)
	elseif (key == "hex") then
		local pts = {}
		for i = 0, 5 do
			local a = math.rad(i * 60 + 30)
			pts[#pts + 1] = {x = cx + math.cos(a) * size, y = cy + math.sin(a) * size, u = 0, v = 0}
		end
		GC.DrawPoly(pts, color)
	elseif (key == "triangle") then
		GC.DrawPoly({
			{x = cx, y = cy - size, u = 0, v = 0},
			{x = cx + size * 0.92, y = cy + size * 0.72, u = 0, v = 0},
			{x = cx - size * 0.92, y = cy + size * 0.72, u = 0, v = 0}
		}, color)
	elseif (key == "chevron") then
		local th = size * 0.46
		GC.DrawPoly({
			{x = cx, y = cy - size, u = 0, v = 0}, {x = cx, y = cy - size + th, u = 0, v = 0},
			{x = cx - size + th * 0.7, y = cy + size, u = 0, v = 0}, {x = cx - size, y = cy + size, u = 0, v = 0}
		}, color)
		GC.DrawPoly({
			{x = cx, y = cy - size, u = 0, v = 0}, {x = cx + size, y = cy + size, u = 0, v = 0},
			{x = cx + size - th * 0.7, y = cy + size, u = 0, v = 0}, {x = cx, y = cy - size + th, u = 0, v = 0}
		}, color)
	elseif (key == "sun") then
		ix.codex.Disc(cx, cy, size * 0.42, color)
		local r0, r1, hw = size * 0.62, size * 1.05, size * 0.08
		for i = 0, 7 do
			local a = math.rad(i * 45)
			local dx, dy = math.cos(a), math.sin(a)
			local px, py = -dy * hw, dx * hw
			GC.DrawPoly({
				{x = cx + dx * r0 + px, y = cy + dy * r0 + py, u = 0, v = 0},
				{x = cx + dx * r1 + px, y = cy + dy * r1 + py, u = 0, v = 0},
				{x = cx + dx * r1 - px, y = cy + dy * r1 - py, u = 0, v = 0},
				{x = cx + dx * r0 - px, y = cy + dy * r0 - py, u = 0, v = 0}
			}, color)
		end
	elseif (key == "orbit") then
		ix.codex.Ring(cx, cy, size, t, color)
		ix.codex.Disc(cx, cy, size * 0.32, color)
		ix.codex.Disc(cx + size * 0.707, cy - size * 0.707, size * 0.18, color)
	elseif (key == "bars") then
		surface.SetDrawColor(color)
		local n, gap = 4, size * 0.16
		local bw = (size * 2 - gap * (n - 1)) / n
		for i = 0, n - 1 do
			local bh = size * 0.5 + (i / (n - 1)) * size * 1.5
			surface.DrawRect(cx - size + i * (bw + gap), cy + size - bh, bw, bh)
		end
	else
		Diamond(cx, cy, size, color)
	end
end

local function ShownBlocks(entry)
	local out = {}
	local blocks = entry.GetBlocks and entry:GetBlocks() or (entry.blocks or {})
	for _, b in ipairs(blocks) do
		if (ix.codex.IsBlockShown(b)) then
			out[#out + 1] = b
		end
	end

	return out
end

local function AccentOf(entry)
	return GC.Accent(entry.GetAccent and entry:GetAccent() or (entry.accent or "red"))
end

local function Introduce(p, delay)
	if (!IsValid(p)) then return p end

	local oldThink = p.Think
	p.introAt = CurTime() + (delay or 0)
	p:SetAlpha(0)
	p.Think = function(s)
		if (oldThink) then
			oldThink(s)
		end
		local f = math.Clamp((CurTime() - (s.introAt or 0)) / 0.22, 0, 1)
		s:SetAlpha((f * f * (3 - 2 * f)) * 255)
		if (f >= 1) then
			s.Think = oldThink
		end
	end

	return p
end
ix.codex.Introduce = Introduce

local function RichPanel(parent, text, opts)
	local sizePx = opts.sizePx or 19
	local font = GC.GetFont("body", sizePx)
	local state = ix.codex.RichText(text)

	local p = parent:Add("EditablePanel")
	p:Dock(TOP)
	p:DockMargin(0, 0, GC.Scale(8), GC.Scale(opts.marginB or 16))
	p.PerformLayout = function(self, w)
		local ops, cap, contentH, lineH = ix.codex.RichOps(state, font, math.min(w, GC.Scale(sizePx * 33)), {
			paragraphs = opts.paragraphs,
			paraGap = opts.paraGap,
			dropCap = opts.dropCap,
			capFont = GC.GetFont("disp", 52),
			capRise = GC.Scale(8),
			capGap = GC.Scale(12),
			minLineH = GC.Scale(sizePx * 1.5)
		})

		self.richOps, self.richCap, self.richLineH = ops, cap, lineH
		local tall = math.ceil(math.max(opts.minLine and lineH or 0, contentH + (opts.extra or 0)))
		if (math.abs(self:GetTall() - tall) > 1) then
			self:SetTall(tall)
		end
	end
	p.Paint = function(self)
		if (!self.richOps) then return end
		local cap = self.richCap
		if (cap) then
			GC.DrawText(cap.ch, cap.font, 0, cap.y, opts.accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		end
		ix.codex.PaintRich(self.richOps, font, opts.color, opts.accent, self.richHot, 0, self.richLineH)
	end

	if (state.rich) then
		ix.codex.AttachRichHover(p, opts.accent)
	end

	p:InvalidateLayout(true)

	return p
end

local function Prose(parent, text, color, sizePx, marginBottom, accent)
	if (!text or text == "") then return end

	return RichPanel(parent, text, {
		sizePx = sizePx or 19,
		color = color,
		accent = accent or color,
		paragraphs = false,
		paraGap = 0,
		extra = GC.Scale(2),
		marginB = marginBottom or 14
	})
end

local function NoteBlock(parent, text, color, accent, dropCap)
	text = string.gsub(tostring(text or ""), "\\n", "\n")
	if (string.Trim(ix.codex.StripRich(text)) == "") then return end

	return RichPanel(parent, text, {
		color = color,
		accent = accent,
		dropCap = dropCap,
		minLine = true
	})
end

local function RedactBlock(parent, block, accent)
	local lens = istable(block.mask) and block.mask or ix.codex.WordLengths(block.text)

	local p = parent:Add("EditablePanel")
	p:Dock(TOP)
	p:DockMargin(0, 0, GC.Scale(8), GC.Scale(16))
	p.PerformLayout = function(self, w)
		local bh = GC.Scale(15)
		local gap = GC.Scale(7)
		local lineH = bh + GC.Scale(9)
		local x, y = 0, GC.Scale(2)
		local bars = {}

		for _, len in ipairs(lens) do
			local bw = math.Clamp(len, 1, 12) * GC.Scale(11)
			if (x + bw > w) then
				x = 0
				y = y + lineH
			end
			bars[#bars + 1] = {x = x, y = y, w = bw, h = bh}
			x = x + bw + gap
		end

		self.bars = bars
		self.tagY = y + lineH
		local tall = self.tagY + GC.Scale(20)
		if (math.abs(self:GetTall() - tall) > 1) then
			self:SetTall(tall)
		end
	end
	p.Paint = function(self)
		if (!self.bars) then return end

		surface.SetDrawColor(GC.WithAlpha(GC.colors.redDim, 150))
		for _, bar in ipairs(self.bars) do
			surface.DrawRect(bar.x, bar.y, bar.w, bar.h)
		end

		GC.DrawText(L("codexRedactedTag"), GC.GetFont("label", 12), 0, self.tagY, GC.colors.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end
	p:InvalidateLayout(true)

	return p
end

function ix.codex.DrawImageFit(panel, x, y, w, h, mat, opts)
	if (!mat or mat:IsError()) then return false end
	opts = opts or {}

	local iw, ih = mat:GetInt("$realwidth"), mat:GetInt("$realheight")
	if (!iw or iw <= 0 or !ih or ih <= 0) then
		iw, ih = mat:Width(), mat:Height()
	end

	if (iw <= 0 or ih <= 0) then return false end

	local sx, sy = panel:LocalToScreen(x, y)
	render.SetScissorRect(sx, sy, sx + w, sy + h, true)
	local base = opts.contain and math.min(w / iw, h / ih) or math.max(w / iw, h / ih)
	local s = base * math.Clamp(opts.scale or 1, 0.05, 12)
	local dw, dh = iw * s, ih * s
	local dx = x + (w - dw) * 0.5 + (opts.offX or 0) * w
	local dy = y + (h - dh) * 0.5 + (opts.offY or 0) * h
	surface.SetDrawColor(255, 255, 255, opts.alpha or 255)
	surface.SetMaterial(mat)
	surface.DrawTexturedRect(dx, dy, dw, dh)
	render.SetScissorRect(0, 0, 0, 0, false)

	return true
end

function ix.codex.IsImageURL(s)
	return isstring(s) and s:match("^https?://") != nil
end
local isURL = ix.codex.IsImageURL

local function ArtHTML(url, scale, offX, offY)
	url = tostring(url or ""):gsub("[\"'<>]", "")
	local bg = GC.colors.bg2
	local posX = math.Clamp(50 - (tonumber(offX) or 0) * 50, 0, 100)
	local posY = math.Clamp(50 - (tonumber(offY) or 0) * 50, 0, 100)
	local s = math.Clamp(tonumber(scale) or 1, 0.05, 12)
	return string.format(
		"<!DOCTYPE html><html><head><meta charset=\"utf-8\"><style>"..
		"html,body{margin:0;padding:0;overflow:hidden;width:100%%;height:100%%;background:rgb(%d,%d,%d);}"..
		"img{display:block;width:100%%;height:100%%;object-fit:cover;object-position:%0.2f%% %0.2f%%;"..
		"transform:scale(%0.4f);transform-origin:%0.2f%% %0.2f%%;}"..
		"</style></head><body><img src=\"%s\"></body></html>",
		bg.r,
		bg.g,
		bg.b,
		posX,
		posY,
		s,
		posX,
		posY,
		url
	)
end
ix.codex.ArtHTML = ArtHTML

local function DrawArtBase(panel, w, h, mat, opts)
	surface.SetDrawColor(GC.colors.bg2)
	surface.DrawRect(0, 0, w, h)

	if (opts.url) then return true end

	local hasImage = ix.codex.DrawImageFit(
		panel,
		0,
		0,
		w,
		h,
		mat,
		{scale = opts.imageScale, offX = opts.imageX, offY = opts.imageY, alpha = 225}
	)

	if (!hasImage) then
		local x1, y1 = panel:LocalToScreen(0, 0)
		render.SetScissorRect(x1, y1, x1 + w, y1 + h, true)
		GC.DrawDiagonalHatch(0, 0, w, h, GC.WithAlpha(GC.colors.ink, 120))
		render.SetScissorRect(0, 0, 0, 0, false)

		if (opts.placeholder and opts.placeholder != "") then
			GC.DrawText(
				tostring(opts.placeholder):utf8upper(),
				GC.GetFont("sub", 14),
				w * 0.5,
				h * 0.5,
				GC.colors.txFaint,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
		end
	end

	return hasImage
end

local function DrawArtOverlay(panel, w, h, accent, hasImage, opts)
	if (hasImage) then
		surface.SetDrawColor(GC.WithAlpha(accent.main, 26))
		local sx = 0
		while (sx < w) do
			surface.DrawRect(sx, 0, math.max(1, GC.Scale(2)), h)
			sx = sx + GC.Scale(40)
		end

		local ink = GC.colors.ink
		surface.SetDrawColor(ink.r, ink.g, ink.b, 248)
		surface.SetMaterial(FADE_BOTTOM)
		surface.DrawTexturedRect(0, 0, w, h)

		surface.SetDrawColor(ink.r, ink.g, ink.b, 120)
		surface.SetMaterial(FADE_LEFT)
		surface.DrawTexturedRect(0, 0, w, h)
	end

	GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(accent.main, 200), math.max(1, GC.Scale(2)))

	if (opts.emblemMat and !opts.emblemMat:IsError()) then
		local es = GC.Scale(58)
		ix.codex.DrawImageFit(panel, w - GC.Scale(22) - es, h * 0.5 - es * 0.5, es, es, opts.emblemMat,
			{
				contain = true,
				scale = opts.emblemScale,
				offX = opts.emblemX,
				offY = opts.emblemY
			})
	elseif (opts.emblem) then
		ix.codex.DrawEmblem(opts.emblem, w - GC.Scale(46), h * 0.5, GC.Scale(28), GC.WithAlpha(accent.main, 220))
	end

	if (hasImage and opts.caption and opts.caption != "") then
		local cap = tostring(opts.caption):utf8upper()
		local capFont = GC.GetFont("sub", 13)
		surface.SetFont(capFont)
		local cw, chh = surface.GetTextSize(cap)
		local cx = GC.Scale(16)
		local cyTop = h - chh - GC.Scale(14)
		surface.SetDrawColor(GC.WithAlpha(GC.colors.ink, 220))
		surface.DrawRect(0, cyTop - GC.Scale(5), cx + cw + GC.Scale(14), chh + GC.Scale(10))
		GC.DrawText(cap, capFont, cx, cyTop, GC.colors.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end
end

local BANNER_RATIO = 0.2

local function BuildArt(parent, opts)
	opts = opts or {}
	local ratio = opts.ratio or BANNER_RATIO
	local accent = opts.accent or GC.Accent("red")
	opts.url = isURL(opts.image)
	local mat = (!opts.url and isstring(opts.image) and opts.image != "") and ix.util.GetMaterial(opts.image) or nil

	local panel = parent:Add("EditablePanel")
	panel:Dock(TOP)
	panel:DockMargin(opts.marginL or 0, opts.marginT or 0, opts.marginR or GC.Scale(8), opts.marginB or GC.Scale(2))
	panel:SetTall(GC.Scale(120))

	if (opts.url) then
		local html = panel:Add("DHTML")
		html:Dock(FILL)
		html:SetMouseInputEnabled(false)
		html:SetKeyboardInputEnabled(false)
		html:SetHTML(ArtHTML(opts.image, opts.imageScale, opts.imageX, opts.imageY))
		panel.html = html
	end

	panel.PerformLayout = function(self, pw)
		local target = math.floor(pw * ratio)
		if (self:GetTall() != target) then
			self:SetTall(target)
			local p = self:GetParent()
			if (IsValid(p)) then
				p:InvalidateLayout()
			end
		end
	end

	panel.Paint = function(self, pw, ph) self._hasImage = DrawArtBase(self, pw, ph, mat, opts) end
	panel.PaintOver = function(self, pw, ph) DrawArtOverlay(self, pw, ph, accent, self._hasImage, opts) end

	return panel
end

function ix.codex.BuildReader(parent, entry)
	local accent = AccentOf(entry)
	local acc = accent.main
	local cat = ix.codex.GetCategory(entry.GetCategory and entry:GetCategory() or entry.category)
	local catName = (cat and cat.name) or "—"
	local shown = ShownBlocks(entry)

	local title = entry.GetTitle and entry:GetTitle() or tostring(entry.title or "—")
	local tag = entry.GetTag and entry:GetTag() or (entry.tag or "")
	local subtitle = entry.GetSubtitle and entry:GetSubtitle() or (entry.subtitle or "")
	local emblem = entry.GetEmblem and entry:GetEmblem() or entry.emblem

	local img = entry.GetImage and entry:GetImage() or entry.image
	local embImg = entry.emblemImage
	local embMat = (isstring(embImg) and embImg != "" and !isURL(embImg)) and ix.util.GetMaterial(embImg) or nil
	BuildArt(parent, {
		image = img,
		accent = accent,
		imageScale = entry.imageScale,
		imageX = entry.imageX,
		imageY = entry.imageY,
		emblem = emblem,
		emblemMat = embMat,
		emblemScale = entry.emblemScale,
		emblemX = entry.emblemX,
		emblemY = entry.emblemY
	})

	local titleP = parent:Add("EditablePanel")
	titleP:Dock(TOP)
	titleP:DockMargin(0, GC.Scale(14), GC.Scale(8), GC.Scale(18))
	titleP.PerformLayout = function(self)
		surface.SetFont(GC.GetFont("disp", 40))
		local _, th = surface.GetTextSize("A")
		self.titleY = GC.Scale(22)
		self.aurY = self.titleY + th + GC.Scale(6)
		self.ruleY = self.aurY + (subtitle != "" and GC.Scale(20) or 0)
		local tall = self.ruleY + GC.Scale(8)
		if (math.abs(self:GetTall() - tall) > 1) then
			self:SetTall(tall)
		end
	end
	titleP.Paint = function(self, w)
		if (!self.ruleY) then return end

		GC.DrawText((catName.." · "..tag):utf8upper(), GC.GetFont("label", 14), 0, 0, acc, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		GC.DrawGlowText(
			title:utf8upper(),
			GC.GetFont("disp", 40),
			GC.GetFont("disp", 40, 6),
			0,
			self.titleY,
			GC.colors.tx,
			accent.glow,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		if (subtitle != "") then
			GC.DrawAurText(
				subtitle:utf8upper(),
				GC.GetFont("aur", 13),
				0,
				self.aurY,
				GC.WithAlpha(acc, 160),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP,
				true
			)
		end

		surface.SetDrawColor(acc)
		surface.DrawRect(0, self.ruleY + GC.Scale(2), w, math.max(1, GC.Scale(3)))
	end
	titleP:InvalidateLayout(true)

	local facts = {}
	for _, b in ipairs(shown) do
		if (b.type == "fact") then
			facts[#facts + 1] = b
		end
	end

	if (#facts > 0) then
		local grid = parent:Add("EditablePanel")
		grid:Dock(TOP)
		grid:DockMargin(0, 0, GC.Scale(8), GC.Scale(18))
		for _, b in ipairs(facts) do
			local chip = grid:Add("EditablePanel")
			chip.fact = b
			chip.Paint = function(self, w, h)
				local inset = GC.Scale(18)
				local nn = GC.Notch(GC.Scale(10), "tr")
				GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(acc, 8), nn)
				GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.bg2, 230), nn)
				GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(acc, 180), math.max(1, GC.Scale(1)), nn)

				GC.DrawText(
					tostring(b.key or ""):utf8upper(),
					GC.GetFont("cond", 12),
					inset,
					GC.Scale(11),
					GC.colors.txDim,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_TOP
				)
				GC.DrawText(
					tostring(b.value or ""),
					GC.GetFont("disp", 21),
					inset,
					GC.Scale(29),
					acc,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_TOP
				)
			end
		end
		grid.PerformLayout = function(self, w)
			local gap = GC.Scale(12)
			local minW = GC.Scale(160)
			local pad = GC.Scale(18) * 2
			local x, y, rowH = 0, 0, GC.Scale(62)
			for _, chip in ipairs(self:GetChildren()) do
				surface.SetFont(GC.GetFont("disp", 21))
				local vw = surface.GetTextSize(tostring(chip.fact.value or "")) + pad
				surface.SetFont(GC.GetFont("cond", 12))
				local kw = surface.GetTextSize(tostring(chip.fact.key or ""):utf8upper()) + pad
				local cw = math.max(minW, vw, kw)
				if (x + cw > w and x > 0) then
					x = 0
					y = y + rowH + gap
				end
				chip:SetPos(x, y)
				chip:SetSize(cw, rowH)
				x = x + cw + gap
			end
			self:SetTall(y + rowH)
		end
		grid:InvalidateLayout(true)
	end

	local firstNote = true
	for _, b in ipairs(shown) do
		if (b.type == "section") then
			local sec = parent:Add("EditablePanel")
			sec:Dock(TOP)
			sec:DockMargin(0, GC.Scale(6), GC.Scale(8), GC.Scale(14))
			sec.Paint = function(self, w, h)
				local txt = tostring(b.text or ""):utf8upper()
				GC.DrawText(txt, GC.GetFont("label", 18), 0, h * 0.5, acc, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
				surface.SetFont(GC.GetFont("label", 18))
				local tw = surface.GetTextSize(txt)
				surface.SetDrawColor(GC.WithAlpha(acc, 100))
				surface.DrawRect(tw + GC.Scale(16), h * 0.5, w - tw - GC.Scale(16), math.max(1, GC.Scale(2)))
			end
			sec:SetTall(GC.Scale(34))
		elseif (b.type == "note") then
			NoteBlock(parent, b.text, acc, acc, firstNote)
			firstNote = false
		elseif (b.type == "quote") then
			local q = parent:Add("EditablePanel")
			q:Dock(TOP)
			q:DockMargin(0, GC.Scale(4), GC.Scale(8), GC.Scale(20))
			local qfont = GC.GetFont("body", 21)
			local qx = GC.Scale(22)
			local qstate = ix.codex.RichText(b.text)
			q.PerformLayout = function(self, w)
				local ops, _, contentH, lineH = ix.codex.RichOps(qstate, qfont, math.min(w - qx, GC.Scale(21 * 33)), {
					paragraphs = false,
					paraGap = 0,
					y = GC.Scale(14),
					minLineH = GC.Scale(21 * 1.5)
				})

				self.richOps, self.richLineH, self.richX = ops, lineH, qx
				local y = contentH
				if (b.source and b.source != "") then
					self.srcY = y + GC.Scale(8)
					y = self.srcY + GC.Scale(20)
				else
					self.srcY = nil
				end

				local tall = math.ceil(y + GC.Scale(4))
				if (math.abs(self:GetTall() - tall) > 1) then
					self:SetTall(tall)
				end
			end
			q.Paint = function(self, w, h)
				if (!self.richOps) then return end

				surface.SetDrawColor(acc)
				surface.DrawRect(0, 0, math.max(1, GC.Scale(4)), h)

				GC.DrawText("“", GC.GetFont("disp", 40), qx, -GC.Scale(6), GC.WithAlpha(acc, 90), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
				ix.codex.PaintRich(self.richOps, qfont, GC.colors.tx, acc, self.richHot, qx, self.richLineH)
				if (self.srcY) then
					GC.DrawText(
						("— "..b.source):utf8upper(),
						GC.GetFont("label", 13),
						qx,
						self.srcY,
						acc,
						TEXT_ALIGN_LEFT,
						TEXT_ALIGN_TOP
					)
				end
			end

			if (qstate.rich) then
				ix.codex.AttachRichHover(q, acc)
			end
			q:InvalidateLayout(true)
		elseif (b.type == "image") then
			BuildArt(parent, {
				image = b.image,
				accent = accent,
				placeholder = b.caption,
				caption = b.caption,
				imageScale = b.imageScale,
				imageX = b.imageX,
				imageY = b.imageY,
				marginT = GC.Scale(2),
				marginB = GC.Scale(16)
			})
		elseif (b.type == "redact") then
			if (b.reveal) then
				local p = Prose(parent, tostring(b.text or ""), GC.colors.tx, 19, 6, acc)
				if (IsValid(p)) then
					local oldPaint = p.Paint
					p.Paint = function(self, w)
						oldPaint(self, w)
						GC.DrawText(
							L("codexDeclassified"),
							GC.GetFont("label", 11),
							w,
							0,
							GC.colors.green,
							TEXT_ALIGN_RIGHT,
							TEXT_ALIGN_TOP
						)
					end
				end
			else
				RedactBlock(parent, b, accent)
			end
		elseif (b.type == "link") then
			local target = ix.codex.Get(b.target)
			local labelText = (b.label and b.label != "") and b.label or (target and target:GetTitle() or b.target)
			local linkAcc = target and GC.Accent(target:GetAccent()).main or acc
			local link = parent:Add("EditablePanel")
			link:Dock(TOP)
			link:SetTall(GC.Scale(46))
			link:DockMargin(0, GC.Scale(2), GC.Scale(8), GC.Scale(16))
			link:SetMouseInputEnabled(true)
			if (target) then
				link:SetCursor("hand")
			end
			link._g = 0
			link.Paint = function(self, w, h)
				self._g = GC.Approach(self._g, (target and self:IsHovered()) and 1 or 0)
				GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(linkAcc, 14 + 16 * self._g), GC.Notch(GC.Scale(11), "tr"))
				GC.DrawNotchedBorder(
					0,
					0,
					w,
					h,
					GC.WithAlpha(linkAcc, 160),
					math.max(1, GC.Scale(1)),
					GC.Notch(GC.Scale(11), "tr")
				)

				GC.DrawText("▸", GC.GetFont("disp", 20), GC.Scale(18), h * 0.5, linkAcc, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

				local capFont = GC.GetFont("aur", 10)
				local cap = GC.AurText("→ CODEX")
				surface.SetFont(capFont)
				local capW = surface.GetTextSize(cap)
				GC.DrawText(
					cap,
					capFont,
					w - GC.Scale(18),
					h * 0.5,
					GC.WithAlpha(linkAcc, 180),
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_CENTER,
					true
				)

				local labX = GC.Scale(44)
				local labMax = w - labX - capW - GC.Scale(28)
				GC.DrawText(
					GC.editor.Ellipsize(tostring(labelText):utf8upper(), GC.GetFont("label", 16), labMax),
					GC.GetFont("label", 16),
					labX,
					h * 0.5,
					GC.colors.tx,
					TEXT_ALIGN_LEFT,
					TEXT_ALIGN_CENTER
				)
			end
			link.OnMousePressed = function()
				if (!target) then return end
				GC.PlayPress()
				if (link.DoOpen) then
					link:DoOpen(target)
				end
			end
		end
	end

	if (#shown == 0) then
		Prose(parent, L("codexEmptyReader"), GC.WithAlpha(GC.colors.txFaint, 220), 18)
	end
end

do
	local PANEL = {}

	AccessorFunc(PANEL, "bActive", "Active", FORCE_BOOL)

	function PANEL:Init()
		self:SetMouseInputEnabled(true)
		self:SetCursor("hand")
		self:SetTall(GC.Scale(76))
		self._g = 0
		self._a = 0
	end

	function PANEL:SetCategory(cat, index)
		self.cat = cat
		self.index = index
	end

	function PANEL:Paint(w, h)
		local c = GC.colors
		local cat = self.cat
		if (!cat) then return end

		local active = self:GetActive()
		self._g = GC.Approach(self._g, (self:IsHovered() or active) and 1 or 0)
		self._a = GC.Approach(self._a, active and 1 or 0, GC.PRESS_SPEED)
		local af = self._a or 0
		local n = GC.Notch(GC.Scale(14), "tr")

		local bar = GC.Scale(6)
		local slide = GC.Scale(5)
		local ox = bar + slide * self._g * (1 - af)
		local bw = w - bar - slide

		GC.DrawNotchedRect(ox, 0, bw, h, GC.WithAlpha(c.bg2, 235), n)
		GC.DrawNotchedRect(ox, 0, bw, h, GC.WithAlpha(c.red, 12 * self._g + 14 * af), n)
		if (af > 0.02) then
			GC.DrawInsetGlow(ox, 0, bw, h, GC.WithAlpha(c.red, 26 * af), GC.Scale(24), n)
			surface.SetDrawColor(GC.WithAlpha(c.red, 255 * math.min(1, af * 2)))
			surface.DrawRect(0, h * 0.5 * (1 - af), bar, h * af)
		end
		GC.DrawNotchedBorder(
			ox,
			0,
			bw,
			h,
			GC.LerpColor(math.max(self._g, af), c.redLine, c.red),
			math.max(1, GC.Scale(2)),
			n
		)

		GC.DrawText(
			roman[self.index] or "•",
			GC.GetFont("disp", 26),
			ox + GC.Scale(36),
			h * 0.5,
			(af > 0.5 or self._g > 0.5) and c.red or c.redDim,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
		local tx = ox + GC.Scale(70)
		GC.DrawText(
			(cat.name or cat.id):utf8upper(),
			GC.GetFont("disp", 26),
			tx,
			h * 0.5 - GC.Scale(14),
			GC.LerpColor(af, c.txDim, c.redHot),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		if (cat.aur) then
			GC.DrawAurText(
				cat.aur,
				GC.GetFont("aur", 10),
				tx,
				h * 0.5 + GC.Scale(12),
				GC.WithAlpha(c.redMid, 153),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
		end

		local count = ix.codex and #ix.codex.GetByCategory(cat.id) or 0
		GC.DrawText(
			tostring(count),
			GC.GetFont("label", 15),
			ox + bw - GC.Scale(16),
			h * 0.5,
			c.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end

	function PANEL:OnCursorEntered()
		ix.gratua.PlayHover()
	end
	function PANEL:OnMousePressed()
		ix.gratua.PlayPress()
		if (self.DoClick) then
			self:DoClick(self)
		end
	end

	vgui.Register("ixCodexCat", PANEL, "EditablePanel")
end

do
	local PANEL = {}

	function PANEL:Init()
		self:SetMouseInputEnabled(true)
		self:SetCursor("hand")
		self._g = 0
	end

	function PANEL:SetEntry(entry)
		self.entry = entry
	end

	function PANEL:Paint(w, h)
		local c = GC.colors
		local entry = self.entry
		if (!entry) then return end

		local accent = GC.Accent(entry:GetAccent()).main
		self._g = GC.Approach(self._g, self:IsHovered() and 1 or 0)
		local n = GC.Notch(GC.Scale(16), "tr")

		GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(c.bg2, 180), n)
		GC.DrawNotchedGradient(0, 0, w, h, GC.WithAlpha(c.ink, 150), n)
		if (self._g > 0.01) then
			GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(accent, 20 * self._g), n)
		end
		GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(c.red, 120 + 135 * self._g), math.max(1, GC.Scale(1)), n)

		local emX, emY, emS = GC.Scale(14), h * 0.5, GC.Scale(42)
		GC.DrawNotchedRect(emX, emY - emS * 0.5, emS, emS, c.bg2, GC.Notch(GC.Scale(6), "all"))
		GC.DrawNotchedBorder(
			emX,
			emY - emS * 0.5,
			emS,
			emS,
			GC.WithAlpha(accent, 120),
			math.max(1, GC.Scale(1)),
			GC.Notch(GC.Scale(6), "all")
		)
		local embImg = entry.emblemImage
		local embMat = (isstring(embImg) and embImg != "") and ix.util.GetMaterial(embImg) or nil
		if (!ix.codex.DrawImageFit(
			self,
			emX + GC.Scale(4),
			emY - emS * 0.5 + GC.Scale(4),
			emS - GC.Scale(8),
			emS - GC.Scale(8),
			embMat,
			{
				contain = true,
				scale = entry.emblemScale,
				offX = entry.emblemX,
				offY = entry.emblemY
			}
		)) then
			ix.codex.DrawEmblem(entry:GetEmblem(), emX + emS * 0.5, emY, GC.Scale(11), accent)
		end

		local tx = emX + emS + GC.Scale(16)
		local titleFont = GC.GetFont("disp", 24)
		local title = GC.WrapText(entry:GetTitle():utf8upper(), titleFont, w - tx - GC.Scale(96))[1] or entry:GetTitle()
		GC.DrawText(title, titleFont, tx, emY - GC.Scale(22), c.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		local sub = entry:GetSummary()
		if (sub != "") then
			local line = GC.WrapText(sub, GC.GetFont("cond", 14), w - tx - GC.Scale(96))[1] or sub
			GC.DrawText(line:utf8upper(), GC.GetFont("cond", 14), tx, emY + GC.Scale(4), c.txDim, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		end

		GC.DrawText(
			"›",
			GC.GetFont("disp", 22),
			w - GC.Scale(16),
			emY,
			GC.WithAlpha(accent, 140 + 115 * self._g),
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
		local tag = entry:GetTag()
		if (tag != "") then
			GC.DrawText(
				tag:utf8upper(),
				GC.GetFont("label", 11),
				w - GC.Scale(36),
				emY,
				accent,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
		end
	end

	function PANEL:OnCursorEntered()
		ix.gratua.PlayHover()
	end
	function PANEL:OnMousePressed()
		ix.gratua.PlayPress()
		if (self.DoClick) then
			self:DoClick(self)
		end
	end

	vgui.Register("ixCodexCard", PANEL, "EditablePanel")
end

function ix.codex.PopulateTab(box, head)
	if (!GC) then return end

	local body = box:Add("EditablePanel")
	body:Dock(FILL)

	local rail = body:Add("EditablePanel")
	rail:Dock(LEFT)
	rail:SetWide(GC.Scale(288 + 24))
	GC.DockMargin(rail, 0, 0, 28, 0)
	rail.Paint = function(_, w, h)
		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(w - math.max(1, GC.Scale(2)), 0, math.max(1, GC.Scale(2)), h)
	end

	local catList = rail:Add("ixGratuaScroll")
	catList:Dock(FILL)
	GC.DockMargin(catList, 0, 0, 24, 0)

	local right = body:Add("EditablePanel")
	right:Dock(FILL)

	local selectedCat, activeCatBtn
	local mode, currentEntry = "grid", nil
	local ShowGrid

	local function RefreshHead()
		if (IsValid(head)) then
			local total = table.Count(ix.codex.GetAll())
			head:SetData(L("codexTitle"), "LORE ARCHIVE · UNLOCKED LOGS", L("codexUnlocked", total, total))
		end
	end

	local function ShowReader(entry)
		mode, currentEntry = "reader", entry
		right:Clear()

		local back = right:Add("EditablePanel")
		back:Dock(TOP)
		back:SetTall(GC.Scale(34))
		back:DockMargin(0, 0, 0, GC.Scale(12))
		back:SetMouseInputEnabled(true)
		back:SetCursor("hand")
		back._g = 0
		back.Paint = function(self, w, h)
			self._g = GC.Approach(self._g, self:IsHovered() and 1 or 0)
			local n = GC.Notch(GC.Scale(8), "tr")
			GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.ink, 150 + 60 * self._g), n)
			GC.DrawNotchedBorder(0, 0, w, h, GC.colors.redLine, math.max(1, GC.Scale(1)), n)
			GC.DrawText(
				L("codexBack"),
				GC.GetFont("label", 14),
				GC.Scale(14),
				h * 0.5,
				GC.WithAlpha(GC.colors.red, 200 + 55 * self._g),
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
		end
		back.OnCursorEntered = function() GC.PlayHover() end
		back.OnMousePressed = function()
			GC.PlayPress()
			ShowGrid()
		end

		local reader = right:Add("ixGratuaScroll")
		reader:Dock(FILL)
		ix.codex.BuildReader(reader, entry)

		Introduce(back, 0)
		for i, child in ipairs(reader:GetCanvas():GetChildren()) do
			child.DoOpen = function(_, target) ShowReader(target) end
			Introduce(child, math.min(0.05 + (i - 1) * 0.045, 0.5))
		end
	end

	function ShowGrid()
		mode, currentEntry = "grid", nil
		right:Clear()

		local scroll = right:Add("ixGratuaScroll")
		scroll:Dock(FILL)

		local entries = selectedCat and ix.codex.GetByCategory(selectedCat) or {}

		if (#entries == 0) then
			local empty = scroll:Add("ixGratuaLabel")
			empty:SetPreset("body")
			empty:SetTextSize(20)
			empty:SetText(L("codexEmptyCategory"))
			empty:Dock(TOP)
			empty:DockMargin(0, GC.Scale(10), 0, 0)
			Introduce(empty, 0.05)

			return
		end

		local grid = scroll:Add("EditablePanel")
		grid:Dock(TOP)
		grid.PerformLayout = function(self, w)
			local kids = self:GetChildren()
			local gap = GC.Scale(13)
			local cols = 2
			local cw = (w - gap * (cols - 1)) / cols
			local ch = GC.Scale(80.5)
			for i, kid in ipairs(kids) do
				local col = (i - 1) % cols
				local rowi = math.floor((i - 1) / cols)
				kid:SetPos(col * (cw + gap), rowi * (ch + gap))
				kid:SetSize(cw, ch)
			end
			local rows = math.ceil(#kids / cols)
			self:SetTall(rows > 0 and (rows * ch + (rows - 1) * gap) or 0)
		end

		for i, entry in ipairs(entries) do
			local card = grid:Add("ixCodexCard")
			card:SetEntry(entry)
			card.DoClick = function() ShowReader(entry) end
			Introduce(card, math.min((i - 1) * 0.035, 0.4))
		end

		grid:InvalidateLayout(true)
	end

	local function RebuildCats()
		catList:Clear()
		activeCatBtn = nil
		local list = ix.codex.GetCategories()

		local stillValid = false
		for _, cat in ipairs(list) do
			if (cat.id == selectedCat) then
				stillValid = true
				break
			end
		end

		if (!stillValid) then
			selectedCat = list[1] and list[1].id or nil
		end

		for i, cat in ipairs(list) do
			local btn = catList:Add("ixCodexCat")
			btn:SetCategory(cat, i)
			btn:Dock(TOP)
			GC.DockMargin(btn, 0, 0, 0, 6)
			Introduce(btn, math.min((i - 1) * 0.025, 0.25))
			btn.DoClick = function(self)
				if (selectedCat == cat.id) then return end
				selectedCat = cat.id
				if (IsValid(activeCatBtn)) then
					activeCatBtn:SetActive(false)
				end
				activeCatBtn = self
				self:SetActive(true)
				ShowGrid()
			end
			btn:SetActive(cat.id == selectedCat)
			if (cat.id == selectedCat) then
				activeCatBtn = btn
			end
		end

		catList:InvalidateLayout(true)
	end

	local function RebuildAll()
		RefreshHead()
		RebuildCats()
		if (mode == "reader" and currentEntry and ix.codex.Get(currentEntry:GetID())) then
			ShowReader(ix.codex.Get(currentEntry:GetID()))
		else
			ShowGrid()
		end
	end

	RebuildAll()

	local rebuildKey = "ixCodexTabRebuild_"..tostring(body)
	hook.Add("CodexUpdated", body, function()
		if (!IsValid(body)) then return end
		timer.Create(rebuildKey, 0.15, 1, function()
			if (IsValid(body)) then
				RebuildAll()
			end
		end)
	end)
	body.OnRemove = function() timer.Remove(rebuildKey) end
end
