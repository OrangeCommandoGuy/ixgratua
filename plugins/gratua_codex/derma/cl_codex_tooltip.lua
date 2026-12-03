ix.codex = ix.codex or {}

local GC = ix.gratua
local hexColors = {}

function ix.codex.TipColor(clr, fallback)
	fallback = fallback or GC.colors.red
	if (!isstring(clr) or clr == "") then return fallback end

	local hex = string.match(clr, "^#(%x%x%x%x%x%x)$")

	if (hex) then
		local cached = hexColors[hex]

		if (!cached) then
			cached = Color(
				tonumber(string.sub(hex, 1, 2), 16),
				tonumber(string.sub(hex, 3, 4), 16),
				tonumber(string.sub(hex, 5, 6), 16)
			)
			hexColors[hex] = cached
		end

		return cached
	end

	local accent = GC.accents[clr]
	return accent and accent.main or fallback
end

function ix.codex.RichText(text)
	local plain, spans = ix.codex.ParseRich(text)
	return {plain = plain, spans = spans, rich = #spans > 0}
end

local function Measure(text)
	return (surface.GetTextSize(text))
end

function ix.codex.RichOps(state, font, maxW, opts)
	opts = opts or {}

	surface.SetFont(font)
	local _, lineH = surface.GetTextSize("Ag")
	lineH = math.max(lineH, opts.minLineH or 0)

	local plain, spans = state.plain, state.spans
	local ranges = (opts.paragraphs != false) and ix.codex.ParagraphRanges(plain) or {{s = 1, e = #plain}}
	local paraGap = opts.paraGap or lineH * 0.35
	local blankGap = opts.blankGap or lineH * 0.45
	local capRise = opts.capRise or 0
	local ops, cap = {}, nil
	local y = opts.y or 0

	for index, range in ipairs(ranges) do
		local from, to = ix.codex.TrimRange(plain, range.s, range.e)

		if (to < from) then
			y = y + blankGap
		else
			local indent, capLines = 0, 0

			if (opts.dropCap and opts.capFont and index == 1) then
				local capChar = string.match(string.sub(plain, from, to), "[\1-\127\194-\244][\128-\191]*")
					or string.sub(plain, from, from)

				surface.SetFont(opts.capFont)
				local capW, capH = surface.GetTextSize(capChar)
				cap = {ch = capChar, font = opts.capFont, y = y - capRise}
				indent = capW + (opts.capGap or 0)
				capLines = math.max(1, math.floor((capH - capRise) / lineH))
				surface.SetFont(font)

				from = ix.codex.TrimRange(plain, math.min(from + #capChar, to + 1), to)
			end

			local sliced = ix.codex.SliceSpans(spans, from, to)

			for _, line in ipairs(ix.codex.WrapRich(string.sub(plain, from, to), sliced, Measure, maxW, indent, capLines)) do
				ops[#ops + 1] = {
					x = line.indent,
					y = y,
					text = line.text,
					runs = line.runs,
					plain = #line.runs < 2 and !(line.runs[1] and line.runs[1].span)
				}
				y = y + lineH
			end
		end

		y = y + paraGap
	end

	return ops, cap, y, lineH
end

function ix.codex.PaintRich(ops, font, color, accent, hot, x0, lineH)
	x0 = x0 or 0
	local thickness = math.max(1, GC.Scale(1))

	for _, op in ipairs(ops) do
		local baseX = x0 + op.x

		if (op.plain) then
			GC.DrawText(op.text, font, baseX, op.y, color, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
		else
			for _, run in ipairs(op.runs) do
				local span = run.span

				if (span) then
					local tint = ix.codex.TipColor(span.clr, accent)
					local live = span == hot

					GC.DrawText(
						run.text,
						font,
						baseX + run.x,
						op.y,
						GC.WithAlpha(tint, live and 255 or 230),
						TEXT_ALIGN_LEFT,
						TEXT_ALIGN_TOP
					)
					surface.SetDrawColor(GC.WithAlpha(tint, live and 215 or 95))
					surface.DrawRect(baseX + run.x, op.y + lineH * 0.84, run.w, thickness)
				else
					GC.DrawText(run.text, font, baseX + run.x, op.y, color, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
				end
			end
		end
	end
end

function ix.codex.RichHitTest(ops, mx, my, lineH)
	for _, op in ipairs(ops) do
		if (my >= op.y and my < op.y + lineH) then
			for _, run in ipairs(op.runs) do
				if (run.span and mx >= op.x + run.x and mx < op.x + run.x + run.w) then return run.span end
			end

			return nil
		end
	end
end

function ix.codex.ShowTip(owner, span, accent)
	ix.codex.HideTip()

	local tip = vgui.Create("ixCodexTip")
	if (!IsValid(tip)) then return end

	tip.owner = owner
	tip:SetSpan(span, accent)
	ix.codex.tip = tip

	return tip
end

function ix.codex.HideTip(owner)
	local tip = ix.codex.tip
	if (!IsValid(tip)) then return end
	if (owner and tip.owner != owner) then return end

	tip:Remove()
	ix.codex.tip = nil
end

function ix.codex.AttachRichHover(panel, accent)
	panel:SetMouseInputEnabled(true)

	panel.Think = function(self)
		local hot

		if (self.richOps and self:IsHovered()) then
			local mx, my = self:CursorPos()
			hot = ix.codex.RichHitTest(self.richOps, mx - (self.richX or 0), my, self.richLineH or 0)
		end

		if (hot != self.richHot) then
			self.richHot = hot
			self:SetCursor(hot and "hand" or "arrow")

			if (hot) then
				GC.PlayHover()
				ix.codex.ShowTip(self, hot, accent)
			else
				ix.codex.HideTip(self)
			end
		end
	end

	panel.OnRemove = function(self)
		ix.codex.HideTip(self)
	end
end

do
	local PANEL = {}

	function PANEL:Init()
		self:SetMouseInputEnabled(false)
		self:SetKeyboardInputEnabled(false)
		self:SetDrawOnTop(true)
		self:SetAlpha(0)
		self.fade = 0
	end

	function PANEL:SetSpan(span, accent)
		local header = span.header and tostring(span.header) or ""
		local bodyFont = GC.GetFont("body", 17)
		local headFont = GC.GetFont("label", 13)

		self.tint = ix.codex.TipColor(span.clr, accent)
		self.header = header != "" and header:utf8upper() or nil
		self.bodyFont, self.headFont = bodyFont, headFont
		self.padX, self.padY = GC.Scale(15), GC.Scale(12)
		self.lines = GC.WrapText(tostring(span.text or ""), bodyFont, GC.Scale(270))

		surface.SetFont(bodyFont)
		local _, lineH = surface.GetTextSize("Ag")
		self.lineH = lineH

		local wide, tall = 0, #self.lines * lineH

		for _, line in ipairs(self.lines) do
			wide = math.max(wide, (surface.GetTextSize(line)))
		end

		if (self.header) then
			surface.SetFont(headFont)
			local headW, headH = surface.GetTextSize(self.header)
			self.headH = headH + GC.Scale(7)
			wide = math.max(wide, headW)
			tall = tall + self.headH
		else
			self.headH = 0
		end

		self:SetSize(math.max(wide + self.padX * 2, GC.Scale(110)), tall + self.padY * 2)
	end

	function PANEL:Think()
		if (!IsValid(self.owner)) then
			self:Remove()
			if (ix.codex.tip == self) then
				ix.codex.tip = nil
			end
			return
		end

		local w, h = self:GetSize()
		local gap = GC.Scale(16)
		local x = math.Clamp(gui.MouseX() + gap, 0, math.max(0, ScrW() - w))
		local y = gui.MouseY() - h - GC.Scale(12)

		if (y < 0) then
			y = math.min(gui.MouseY() + gap, math.max(0, ScrH() - h))
		end

		self:SetPos(x, y)
		self.fade = GC.Approach(self.fade, 1, 16)
		self:SetAlpha(self.fade * 255)
		self:MoveToFront()
	end

	function PANEL:Paint(w, h)
		local tint = self.tint or GC.colors.red
		local n = GC.Notch(GC.Scale(11), "tr")

		GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.ink, 246), n)
		GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(tint, 16), n)
		GC.DrawNotchedGradient(0, 0, w, h, GC.WithAlpha(GC.colors.bg2, 120), n)
		GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(tint, 205), math.max(1, GC.Scale(1)), n)

		surface.SetDrawColor(tint)
		surface.DrawRect(0, 0, math.max(1, GC.Scale(3)), h)

		local y = self.padY

		if (self.header) then
			GC.DrawText(self.header, self.headFont, self.padX, y, tint, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
			y = y + self.headH
		end

		for _, line in ipairs(self.lines) do
			GC.DrawText(line, self.bodyFont, self.padX, y, GC.colors.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
			y = y + self.lineH
		end
	end

	vgui.Register("ixCodexTip", PANEL, "EditablePanel")
end
