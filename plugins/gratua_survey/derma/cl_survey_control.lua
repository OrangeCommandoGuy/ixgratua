local GC = ix.gratua
local HOVER_SPEED = ix.gratua.HOVER_SPEED or 12

local PANEL = {}

local function HasField(def, key)
	for _, field in ipairs(def.configFields) do
		if (field.key == key) then return true end
	end
	return false
end

local WHITE = Color(255, 255, 255)

local function LerpCol(t, a, b)
	return Color(Lerp(t, a.r, b.r), Lerp(t, a.g, b.g), Lerp(t, a.b, b.b), Lerp(t, a.a or 255, b.a or 255))
end

function PANEL:Init()
	self.options = {}
	self.interactive = true
	self.answer = nil
	self.answerIndex = nil
	self.hoverAnim = {}
	self.selectPulse = 0
	self.fillAnim = 0
	self:SetCursor("hand")
	self:SetMouseInputEnabled(true)
end

function PANEL:SetInteractive(state)
	self.interactive = state and true or false
	self:SetCursor(self.interactive and "hand" or "arrow")
end

function PANEL:SetQuestion(question)
	self.question = question
	self.options = question and question:GetOptions() or {}

	local def = question and question:GetTypeDef()
	self.display = def and def.display or "cells"
	self.hasEnds = def and HasField(def, "lowLabel") and HasField(def, "highLabel")
	self.lowLabel = question and question:GetConfig("lowLabel", "")
	self.highLabel = question and question:GetConfig("highLabel", "")
	self.answer = nil
	self.answerIndex = nil
	self.hoverAnim = {}
	self.selectPulse = 0
	self.fillAnim = 0
end

function PANEL:GetAnswer() return self.answer end
function PANEL:SetAnswer(value) self.answer = value end

function PANEL:GetDesiredHeight()
	local n = math.max(1, #self.options)
	if (self.display == "buttons") then return GC.Scale(64) end
	if (self.display == "options") then return n * GC.Scale(52) + (n - 1) * GC.Scale(12) end

	local base = (self.display == "pips") and GC.Scale(46) or GC.Scale(50)
	if (self.hasEnds) then
		base = base + GC.Scale(33)
	end
	return base
end

function PANEL:ComputeRects(w)
	local rects = {}
	local n = #self.options
	if (n == 0) then return rects end

	if (self.display == "options") then
		local h = GC.Scale(52)
		local gap = GC.Scale(12)
		for i, opt in ipairs(self.options) do
			rects[i] = {x = 0, y = (i - 1) * (h + gap), w = w, h = h, index = i, opt = opt}
		end
	elseif (self.display == "buttons") then
		local gap = GC.Scale(14)
		local bw = (w - gap * (n - 1)) / n
		for i, opt in ipairs(self.options) do
			rects[i] = {
				x = (i - 1) * (bw + gap),
				y = 0,
				w = bw,
				h = GC.Scale(64),
				index = i,
				opt = opt
			}
		end
	else
		local gap = GC.Scale(self.display == "pips" and 12 or 6)
		local h = self.display == "pips" and GC.Scale(46) or GC.Scale(50)
		local cw = (w - gap * (n - 1)) / n
		for i, opt in ipairs(self.options) do
			rects[i] = {x = (i - 1) * (cw + gap), y = 0, w = cw, h = h, index = i, opt = opt}
		end
	end
	return rects
end

function PANEL:OnMousePressed()
	if (!self.interactive) then return end

	local mx, my = self:CursorPos()
	for _, r in ipairs(self:ComputeRects(self:GetWide())) do
		if (mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h) then
			self.answer = r.opt.value
			self.answerIndex = r.index
			self.selectPulse = CurTime()
			GC.PlayPress()
			if (self.OnAnswered) then
				self:OnAnswered(r.opt.value, r.opt)
			end
			return
		end
	end
end

local function DrawCell(r, selected, hv, pulse, accent)
	local c = GC.colors
	local notch = GC.Notch(GC.Scale(8), "all")

	if (selected) then
		GC.DrawNotchedRect(r.x, r.y, r.w, r.h, accent, notch)
		GC.DrawNotchedBorder(r.x, r.y, r.w, r.h, accent, GC.Scale(2), notch)
		if (pulse > 0.01) then
			GC.DrawNotchedRect(r.x, r.y, r.w, r.h, GC.WithAlpha(WHITE, 120 * pulse), notch)
		end
	else
		if (hv > 0.01) then
			GC.DrawNotchedRect(r.x, r.y, r.w, r.h, GC.WithAlpha(c.redGhost, 255 * hv), notch)
		end
		GC.DrawNotchedBorder(r.x, r.y, r.w, r.h, GC.WithAlpha(c.red, Lerp(hv, 90, 255)), GC.Scale(2), notch)
	end

	local fontSize = r.w < GC.Scale(46) and 19 or 26
	local textColor = selected and c.ink or LerpCol(hv, c.txDim, c.tx)
	GC.DrawText(
		r.opt.label,
		GC.GetFont("disp", fontSize),
		r.x + r.w * 0.5,
		r.y + r.h * 0.5,
		textColor,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
end

local function DrawButton(r, selected, hv, pulse, accentKey)
	local c = GC.colors
	local accent = GC.Accent(accentKey)
	local notch = GC.Notch(GC.Scale(10), "all")

	if (selected) then
		GC.DrawNotchedRect(r.x, r.y, r.w, r.h, accent.main, notch)
		GC.DrawNotchedBorder(r.x, r.y, r.w, r.h, accent.main, GC.Scale(2), notch)
		if (pulse > 0.01) then
			GC.DrawNotchedRect(r.x, r.y, r.w, r.h, GC.WithAlpha(WHITE, 110 * pulse), notch)
		end
	else
		if (hv > 0.01) then
			GC.DrawNotchedRect(r.x, r.y, r.w, r.h, GC.WithAlpha(accent.main, 30 * hv), notch)
		end
		GC.DrawNotchedBorder(r.x, r.y, r.w, r.h, LerpCol(hv, accent.dim, accent.main), GC.Scale(2), notch)
	end

	local textColor = selected and c.ink or LerpCol(hv, accent.dim, accent.main)
	GC.DrawText(
		r.opt.label:upper(),
		GC.GetFont("disp", 30),
		r.x + r.w * 0.5,
		r.y + r.h * 0.5,
		textColor,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
end

local function DrawOption(r, selected, hv, pulse)
	local c = GC.colors
	local notch = GC.Notch(GC.Scale(8), "all")
	local lit = math.max(selected and 1 or 0, hv)

	GC.DrawNotchedRect(r.x, r.y, r.w, r.h, Color(15, 11, 10, 150), notch)
	if (lit > 0.01) then
		GC.DrawNotchedRect(r.x, r.y, r.w, r.h, GC.WithAlpha(c.redGhost, 220 * lit), notch)
	end
	GC.DrawNotchedBorder(r.x, r.y, r.w, r.h, LerpCol(lit, c.redLine, c.red), GC.Scale(2), notch)

	local pad = GC.Scale(18)
	local ds = GC.Scale(14)
	local dx, dy = r.x + pad + ds * 0.5, r.y + r.h * 0.5
	draw.NoTexture()
	surface.SetDrawColor(selected and c.red or LerpCol(hv, c.redLine, c.red))
	surface.DrawTexturedRectRotated(dx, dy, ds, ds, 45)
	if (selected) then
		surface.SetDrawColor(c.red)
		surface.DrawTexturedRectRotated(dx, dy, ds * (0.5 + pulse * 0.25), ds * (0.5 + pulse * 0.25), 45)
	end

	GC.DrawText(
		r.opt.label,
		GC.GetFont("cond", 22),
		r.x + pad + ds + GC.Scale(14),
		dy,
		selected and c.tx or LerpCol(hv, c.txDim, c.tx),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	if (r.opt.aur) then
		GC.DrawText(r.opt.aur, GC.GetFont("aur", 13), r.x + r.w - pad, dy, c.redMid, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end
end

local function DrawPip(r, fillAmt, hv, accent)
	local c = GC.colors
	local size = math.min(r.w, r.h) * 0.62
	local cx, cy = r.x + r.w * 0.5, r.y + r.h * 0.5

	draw.NoTexture()
	surface.SetDrawColor(GC.WithAlpha(c.red, Lerp(hv, 90, 210)))
	surface.DrawTexturedRectRotated(cx, cy, size, size, 45)
	surface.SetDrawColor(GC.colors.bg)
	surface.DrawTexturedRectRotated(cx, cy, size - GC.Scale(4), size - GC.Scale(4), 45)

	if (fillAmt > 0.01) then
		surface.SetDrawColor(accent)
		surface.DrawTexturedRectRotated(cx, cy, size * fillAmt, size * fillAmt, 45)
	end
end

function PANEL:Paint(w, h)
	if (#self.options == 0) then return end

	local rects = self:ComputeRects(w)
	local mx, my = self:CursorPos()
	local canHover = self:IsHovered() and self.interactive
	local ft = FrameTime()
	local pulse = self.selectPulse > 0 and math.max(0, 1 - (CurTime() - self.selectPulse) / 0.45) or 0

	if (self.display == "pips") then
		self.fillAnim = Lerp(ft * 10, self.fillAnim, self.answerIndex or 0)
	end

	for _, r in ipairs(rects) do
		local i = r.index
		local isHover = canHover and mx >= r.x and mx <= r.x + r.w and my >= r.y and my <= r.y + r.h
		self.hoverAnim[i] = Lerp(ft * HOVER_SPEED, self.hoverAnim[i] or 0, isHover and 1 or 0)
		local hv = self.hoverAnim[i]
		local selected = self.answer != nil and self.answer == r.opt.value
		local accentKey = r.opt.accent or "red"

		if (self.display == "options") then
			DrawOption(r, selected, hv, pulse)
		elseif (self.display == "buttons") then
			DrawButton(r, selected, hv, pulse, accentKey)
		elseif (self.display == "pips") then
			DrawPip(r, math.Clamp(self.fillAnim - (i - 1), 0, 1), hv, GC.Accent(accentKey).main)
		else
			DrawCell(r, selected, hv, pulse, GC.Accent(accentKey).main)
		end
	end

	if (self.hasEnds and (self.display == "cells" or self.display == "pips")) then
		local n = #self.options
		local first, last = rects[1], rects[n]
		local y = (rects[1].y + rects[1].h) + GC.Scale(11)
		local font = GC.GetFont("cond", 16)
		GC.DrawText(
			(self.options[1].label).." · "..(self.lowLabel or ""),
			font,
			first.x,
			y,
			GC.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		GC.DrawText(
			(self.highLabel or "").." · "..(self.options[n].label),
			font,
			last.x + last.w,
			y,
			GC.colors.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_TOP
		)
	end
end

vgui.Register("ixSurveyControl", PANEL, "EditablePanel")
