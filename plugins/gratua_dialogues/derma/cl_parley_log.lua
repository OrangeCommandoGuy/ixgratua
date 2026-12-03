local GC = ix.gratua
local PC = ix.dialogues.ParleyColor
local PANEL = {}

local function Up(s) return tostring(s or ""):utf8upper() end

local PAD_L = 18
local PAD_R = 6

local GRAD_L = surface.GetTextureID("vgui/gradient-l")

local function BodyFont(px) return GC.GetFont("body", px) end

local function CondFont(px) return GC.GetFont("cond", px) end

local function DispFont(px) return GC.GetFont("disp", px) end

local function AurFont(px)  return GC.GetFont("aur", px) end

local function LineHeight(font)
	surface.SetFont(font)
	local _, h = surface.GetTextSize("Wg")

	return h
end

local TYPE_BLIP_MIN = 0.06

local function PlayTypeBlip(path)
	local ply = LocalPlayer()
	if (IsValid(ply) and isstring(path) and path != "") then
		ply:EmitSound(path, 75, math.random(95, 106), 0.5)
	end
end

local function PlayHit(path)
	if (isstring(path) and path != "") then
		surface.PlaySound(path)
	end
end

function PANEL:Init()
	self.kind = "speaker"
	self.data = {}
	self.revealStart = CurTime()
	self:SetMouseInputEnabled(false)
	self:Dock(TOP)
	self:DockMargin(0, 0, 0, GC.Scale(28))
	self:SetAlpha(0)
	self:AlphaTo(255, 0.42)
end

function PANEL:Setup(kind, data)
	self.kind = kind or "speaker"
	self.data = data or {}
	self.wrapW = -1
	self.revealStart = CurTime()
	self:InvalidateLayout(true)

	return self
end

function PANEL:IsRevealing()
	return (self.revealTotal or 0) > 0 and (CurTime() - (self.revealStart or 0)) < self.revealTotal
end

function PANEL:RevealFraction()
	local total = self.revealTotal or 0
	if (total <= 0) then return nil end

	return math.Clamp((CurTime() - (self.revealStart or 0)) / total, 0, 1)
end

function PANEL:FinishReveal()
	self.revealStart = CurTime() - (self.revealTotal or 0) - 1
end

function PANEL:Think()
	if (!self.lines or !self:IsRevealing() or !ix.dialogues.RevealedCount) then return end

	local count = ix.dialogues.RevealedCount(self.lines, CurTime() - (self.revealStart or 0))

	if (count > (self.lastRevealed or 0)) then
		self.lastRevealed = count
		local glyph = ix.dialogues.GlyphAt and ix.dialogues.GlyphAt(self.lines, count)
		local bSpace = (glyph and glyph:find("^%s")) and true or false
		if (!bSpace and CurTime() - (self.lastBlip or 0) >= TYPE_BLIP_MIN) then
			self.lastBlip = CurTime()
			local override = ix.dialogues.GlyphTypeSound and ix.dialogues.GlyphTypeSound(self.lines, count)
			PlayTypeBlip(override or self.data.typeSound or ix.dialogues.DEFAULT_TYPE_SOUND)
		end
	end

	local markers = self.hitMarkers
	if (markers) then
		local cursor = self.hitCursor or 0

		while (cursor < #markers and markers[cursor + 1].at <= count) do
			cursor = cursor + 1
			PlayHit(markers[cursor].sound)
		end

		self.hitCursor = cursor
	end
end

function PANEL:Wrap(text, font, maxW)
	return ix.dialogues.WrapMarkup(text, font, maxW)
end

function PANEL:PerformLayout(w)
	if (w <= 0 or self.wrapW == w) then return end
	self.wrapW = w

	local height = GC.Scale(2)
	local kind = self.kind

	if (kind == "fact") then
		local rows = istable(self.data.rows) and self.data.rows or {}
		height = GC.Scale(14) + LineHeight(CondFont(14)) + GC.Scale(9)
		height = height + (#rows * (LineHeight(CondFont(16)) + GC.Scale(8)))
		height = height + GC.Scale(15)
		self.revealTotal = 0.5 + #rows * 0.25
	elseif (kind == "sys") then
		height = LineHeight(CondFont(18)) + GC.Scale(22)
		self.revealTotal = 0.45
	else
		local bodyPx = (kind == "speaker") and 26 or (kind == "you") and 24 or 22
		local font = BodyFont(bodyPx)
		local innerW = w - GC.Scale(PAD_L + PAD_R)
		if (kind == "voice") then
			innerW = w - GC.Scale(PAD_L + 14)
		end

		self.lines = self:Wrap(self.data.text or self.data.tx, font, innerW)
		self.bodyFontName = font
		self.bodyLineH = LineHeight(font)
		self.revealTotal = ix.dialogues.RevealDuration and ix.dialogues.RevealDuration(self.lines) or 0
		self.hitMarkers = ix.dialogues.HitMarkers and ix.dialogues.HitMarkers(self.lines) or nil
		self.hitCursor = 0

		if (self.data.instant or kind == "you") then
			self.revealTotal = 0
			self.hitMarkers = nil
		end

		local headH = LineHeight(CondFont(kind == "voice" and 16 or 18)) + GC.Scale(8)
		local pad = (kind == "voice") and GC.Scale(13) * 2 or 0
		height = headH + (#self.lines * self.bodyLineH) + pad + GC.Scale(2)
	end

	self:SetTall(math.ceil(height))
end

local function PaintHeader(label, labelColor, caption, x, y, labelPx, capColor)
	GC.DrawText(label, CondFont(labelPx), x, y, labelColor, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	if (caption and caption != "") then
		surface.SetFont(CondFont(labelPx))
		local lw = surface.GetTextSize(label)
		GC.DrawText(
			caption,
			AurFont(11),
			x + lw + GC.Scale(10),
			y + GC.Scale(2),
			capColor or GC.WithAlpha(labelColor, 150),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end
end

local function PaintBody(self, x, y, color)
	local font = self.bodyFontName or BodyFont(26)
	local lh = self.bodyLineH or LineHeight(font)

	local total = self.revealTotal or 0
	local budget = math.huge
	if (total > 0) then
		local elapsed = CurTime() - (self.revealStart or 0)
		if (elapsed < total) then
			budget = elapsed
		end
	end

	for _, line in ipairs(self.lines or {}) do
		budget = ix.dialogues.DrawMarkupLine(line, font, x, y, color, budget)
		y = y + lh
	end
end

function PANEL:Paint(w, h)
	local kind, d = self.kind, self.data

	if (kind == "speaker") then
		local accent = PC(d.color, GC.colors.purple)
		surface.SetDrawColor(accent.r, accent.g, accent.b, 235)
		surface.DrawRect(0, GC.Scale(4), GC.Scale(4), h - GC.Scale(8))

		local x = GC.Scale(PAD_L)
		PaintHeader(Up(d.name or ""), accent, d.aur, x, 0, 18)
		PaintBody(self, x, LineHeight(CondFont(18)) + GC.Scale(8), GC.colors.tx)

	elseif (kind == "you") then
		surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 235)
		surface.DrawRect(0, GC.Scale(4), GC.Scale(4), h - GC.Scale(8))

		local x = GC.Scale(PAD_L)
		local label = (d.name and d.name != "") and Up(d.name) or L("dlgpYou")

		PaintHeader(
			label.."  "..L("dlgpSpeaksFor"),
			GC.colors.red,
			"PARTY VOICE",
			x,
			0,
			18,
			GC.colors.txFaint
		)
		PaintBody(self, x, LineHeight(CondFont(18)) + GC.Scale(8), GC.colors.txDim)

	elseif (kind == "voice") then
		local c = PC(d.color, GC.colors.red)
		surface.SetDrawColor(c.r, c.g, c.b, 23)
		surface.SetTexture(GRAD_L)
		surface.DrawTexturedRect(0, 0, w, h)
		surface.SetDrawColor(c.r, c.g, c.b, 235)
		surface.DrawRect(0, 0, GC.Scale(3), h)

		local x = GC.Scale(PAD_L)
		local y = GC.Scale(13)
		GC.DrawText(Up(d.sk or ""), CondFont(16), x, y, c, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		surface.SetFont(CondFont(16))
		local sw = surface.GetTextSize(Up(d.sk or ""))
		local aurText = GC.AurText(d.aur, d.authoredAur == true)
		GC.DrawText(
			aurText,
			AurFont(10),
			x + sw + GC.Scale(10),
			y + GC.Scale(2),
			GC.WithAlpha(c, 180),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP,
			true
		)

		surface.SetFont(AurFont(10))
		local aw = surface.GetTextSize(aurText)
		GC.DrawText(
			"· "..ix.dialogues.AttrRu(d.attr),
			CondFont(11),
			x + sw + GC.Scale(14) + aw,
			y + GC.Scale(2),
			GC.WithAlpha(c, 180),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)

		if (istable(d.roll)) then
			local rollText = d.roll.die..(d.roll.modifier != 0 and ("+"..d.roll.modifier) or "")
				.." / "..d.roll.dc
			local rollTone = d.roll.crit and GC.colors.amber or GC.WithAlpha(c, 150)

			GC.DrawText(
				rollText,
				AurFont(10),
				w - GC.Scale(8),
				y + GC.Scale(2),
				rollTone,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_TOP
			)
		elseif (d.res == "pass" or d.res == "fail") then
			local tag = L(d.res == "pass" and "dlgpSuccess" or "dlgpFailure")
			local tc = d.res == "pass" and GC.colors.green or GC.colors.txFaint
			GC.DrawText(
				tag,
				CondFont(11),
				w - GC.Scale(8),
				y + GC.Scale(2),
				tc,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_TOP
			)
		end

		PaintBody(self, x, y + LineHeight(CondFont(16)) + GC.Scale(8), GC.LerpColor(0.42, GC.colors.tx, c))

	elseif (kind == "fact") then
		local n = GC.Notch(GC.Scale(12), "tr")
		GC.DrawNotchedPanel(0, 0, w, h, GC.WithAlpha(GC.colors.cyan, 12), GC.colors.cyanDim, GC.Scale(1), n)

		local x = GC.Scale(16)
		local y = GC.Scale(14)
		local ds = GC.Scale(8)
		GC.DrawGlowCircle(x + ds / 2, y + ds / 2, ds * 1.6, GC.WithAlpha(GC.colors.cyan, 77), GC.Scale(5))
		GC.DrawPoly({
			{x = x + ds / 2, y = y},
			{x = x + ds, y = y + ds / 2},
			{x = x + ds / 2, y = y + ds},
			{x = x, y = y + ds / 2}
		}, GC.colors.cyan)
		GC.DrawText(
			Up(d.title or ""),
			CondFont(14),
			x + ds + GC.Scale(10),
			y - GC.Scale(1),
			GC.colors.cyan,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		if (d.aur and d.aur != "") then
			GC.DrawText(
				Up(d.aur),
				AurFont(10),
				w - GC.Scale(14),
				y,
				GC.WithAlpha(GC.colors.cyan, 180),
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_TOP,
				true
			)
		end

		local ry = y + LineHeight(CondFont(14)) + GC.Scale(9)
		local rh = LineHeight(CondFont(16)) + GC.Scale(8)
		local keyFont = GC.GetFont("label", 17)

		for _, row in ipairs(istable(d.rows) and d.rows or {}) do
			local key = Up(tostring(row[1] or ""))
			local val = Up(tostring(row[2] or ""))
			GC.DrawText(key, keyFont, x, ry, GC.colors.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
			GC.DrawText(
				val,
				CondFont(13),
				w - GC.Scale(14),
				ry + GC.Scale(3),
				GC.colors.txDim,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_TOP
			)

			surface.SetFont(keyFont)
			local kw = surface.GetTextSize(key)
			surface.SetFont(CondFont(13))
			local vw = surface.GetTextSize(val)
			local lx = x + kw + GC.Scale(8)
			local rEnd = w - GC.Scale(14) - vw - GC.Scale(8)
			if (rEnd > lx) then
				surface.SetDrawColor(GC.colors.cyan.r, GC.colors.cyan.g, GC.colors.cyan.b, 45)
				local dot, step = GC.Scale(2), GC.Scale(6)
				local dy = ry + GC.Scale(8)

				while (lx < rEnd) do
					surface.DrawRect(lx, dy, dot, dot)
					lx = lx + step
				end
			end

			ry = ry + rh
		end

	elseif (kind == "sys") then
		local c = d.color or GC.colors.red
		surface.SetDrawColor(c.r, c.g, c.b, 26)
		surface.DrawRect(0, 0, w, GC.Scale(1))
		surface.DrawRect(0, h - GC.Scale(1), w, GC.Scale(1))

		local cx = w * 0.5
		surface.SetFont(CondFont(18))
		local tw = surface.GetTextSize(Up(d.text or ""))
		local dsz = GC.Scale(10)
		local dLeft = cx - tw / 2 - GC.Scale(18)
		GC.DrawGlowCircle(dLeft + dsz / 2, h / 2, dsz * 1.6, GC.WithAlpha(c, 100), GC.Scale(5))
		GC.DrawPoly({
			{x = dLeft, y = h / 2},
			{x = dLeft + dsz / 2, y = h / 2 - dsz / 2},
			{x = dLeft + dsz, y = h / 2},
			{x = dLeft + dsz / 2, y = h / 2 + dsz / 2}
		}, c)
		GC.DrawText(
			Up(d.text or ""),
			CondFont(18),
			cx - GC.Scale(2),
			h / 2,
			c,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
		if (d.aur and d.aur != "") then
			GC.DrawText(
				d.aur,
				AurFont(11),
				w - GC.Scale(4),
				h / 2,
				GC.WithAlpha(c, 180),
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
		end
	end
end

vgui.Register("ixParleyEntry", PANEL, "Panel")
