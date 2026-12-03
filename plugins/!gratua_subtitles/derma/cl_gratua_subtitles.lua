ix.subtitles = ix.subtitles or {}

ix.subtitles.FONT_PX = 24
ix.subtitles.NAME_GAP = ": "
ix.subtitles.MAX_WIDTH = 760
ix.subtitles.WIDTH_FRAC = 0.62
ix.subtitles.BOTTOM = 74

ix.subtitles.ROW_GAP = 0.3
ix.subtitles.OUTLINE = 1

local S = ix.subtitles
local MAX_ENTRIES = 4

local function Palette()
	local GC = ix.gratua

	if (!GC or !GC.colors) then return nil end

	local c = GC.colors

	return {
		red = c.red,
		redhot = c.redHot,
		white = c.tx,
		black = c.ink,
		gray = c.txDim,
		faint = c.txFaint,
		blue = c.cyan,
		cyan = c.cyan,
		green = c.green,
		yellow = c.amber,
		amber = c.amber,
		orange = c.hot,
		purple = c.purple
	}
end

local function RunColour(name, fallback)
	if (!name) then return fallback end

	local live = Palette()
	local col = live and live[name]
	if (col) then return col end

	local raw = ix.subtitles.PALETTE[name]
	return raw and Color(raw[1], raw[2], raw[3]) or fallback
end

local function LayoutOf(cue, font, maxW)
	local key = font.."|"..math.floor(maxW)
	if (cue.layout and cue.layout.key == key) then return cue.layout end

	surface.SetFont(font)

	local runs = {}

	if (cue.speaker) then
		local upper = string.utf8upper or string.upper
		runs[1] = {text = upper(cue.speaker)..S.NAME_GAP, colour = "speaker"}
	end

	for _, run in ipairs(S.ParseRuns(cue.text)) do
		runs[#runs + 1] = run
	end

	local lines = S.WrapRuns(runs, function(str) return (surface.GetTextSize(str)) end, maxW)
	local widths = {}

	for i, line in ipairs(lines) do
		local width = 0

		for _, run in ipairs(line) do
			width = width + surface.GetTextSize(run.text)
		end

		widths[i] = width
	end

	cue.layout = {key = key, lines = lines, widths = widths}

	return cue.layout
end

function ix.subtitles.Suppressed()
	local view = ix.cinematic and ix.cinematic.view
	return (view and view.session and view.session.timeline) and true or false
end

local function DrawLine(segs, font, cx, lineY, fullW, alpha, baseColour, accent)
	local GC = ix.gratua
	local x = cx - fullW * 0.5
	local outline = math.max(1, GC.Scale(ix.subtitles.OUTLINE))
	local shadow = GC.WithAlpha(GC.colors.ink, alpha * 235)

	for _, seg in ipairs(segs) do
		if (seg.text != "") then
			local col = seg.colour == "speaker" and accent or RunColour(seg.colour, baseColour)

			GC.DrawText(seg.text, font, x - outline, lineY, shadow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
			GC.DrawText(seg.text, font, x + outline, lineY, shadow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
			GC.DrawText(seg.text, font, x, lineY - outline, shadow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
			GC.DrawText(seg.text, font, x, lineY + outline, shadow, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
			GC.DrawText(seg.text, font, x, lineY, GC.WithAlpha(col, alpha * 255), TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

			x = x + surface.GetTextSize(seg.text)
		end
	end
end

function ix.subtitles.PaintRows(rows, x, y, w, h, opts)
	local GC = ix.gratua

	if (!GC or !rows or #rows == 0) then return 0 end

	opts = opts or {}

	local scale = math.Clamp(ix.option and ix.option.Get("subtitleScale", 1) or 1, 0.7, 2)
	local font = GC.GetFont("cond", S.FONT_PX * scale)
	local maxW = math.min(GC.Scale(S.MAX_WIDTH * scale), w * S.WIDTH_FRAC)

	surface.SetFont(font)
	local _, textH = surface.GetTextSize("A")
	local lineH = math.floor(textH * 1.08)
	local gap = lineH * S.ROW_GAP

	local cx = x + w * 0.5
	local cursor = y + h - GC.Scale(S.BOTTOM) - (opts.inset or 0)

	local oldest = math.max(1, #rows - MAX_ENTRIES + 1)

	for i = #rows, oldest, -1 do
		local row = rows[i]
		local cue = row.cue
		local layout = LayoutOf(cue, font, maxW)
		local blockH = #layout.lines * lineH

		cursor = cursor - blockH

		local top = cursor
		local alpha = math.Clamp(row.alpha or 1, 0, 1)
		local baseColour = cue.colour
			and Color(cue.colour.r or 255, cue.colour.g or 255, cue.colour.b or 255)
			or GC.colors.tx
		local accent = cue.speakerColor or GC.colors.red

		for lineIndex, segs in ipairs(layout.lines) do
			if (#segs > 0) then
				DrawLine(
					segs,
					font,
					cx,
					top + (lineIndex - 1) * lineH,
					layout.widths[lineIndex],
					alpha,
					baseColour,
					accent
				)
			end
		end

		cursor = cursor - gap
	end

	return #rows
end

local PANEL = {}

function PANEL:Init()
	self:SetPos(0, 0)
	self:SetSize(ScrW(), ScrH())
	self:SetZPos(30000)
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
end

function PANEL:Paint(w, h)
	if (w != ScrW() or h != ScrH()) then
		self:SetSize(ScrW(), ScrH())
		return
	end

	if (S.Suppressed()) then return end

	S.PaintRows(S.Visible(), 0, 0, w, h)
end

vgui.Register("ixSubtitles", PANEL, "Panel")

if (IsValid(ix.gui.subtitles)) then
	ix.gui.subtitles:Remove()
end

ix.gui.subtitles = vgui.Create("ixSubtitles")
