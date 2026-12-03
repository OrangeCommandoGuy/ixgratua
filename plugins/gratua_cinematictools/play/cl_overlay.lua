ix.cinematic = ix.cinematic or {}

ix.cinematic.overlaydraw = ix.cinematic.overlaydraw or {}

function ix.cinematic.overlaydraw.Fade(tl, t, x, y, w, h)
	local fade = ix.cinematic.overlay.Fade(tl, t)
	if (!fade) then return false end

	surface.SetDrawColor(fade.r, fade.g, fade.b, math.Clamp(fade.a, 0, 1) * 255)
	surface.DrawRect(x, y, w, h)
	return true
end

local function AppendSubtitles(rows, tl, t)
	for _, line in ipairs(ix.cinematic.overlay.Subtitles(tl, t)) do
		rows[#rows + 1] = {
			cue = {text = line.text, speaker = line.speaker, colour = line.colour},
			alpha = line.alpha
		}
	end
end

function ix.cinematic.overlaydraw.Subtitles(tl, t, x, y, w, h, inset)
	local subtitles = ix.subtitles
	if (!subtitles or !subtitles.PaintRows) then return 0 end

	local rows = {}
	AppendSubtitles(rows, tl, t)
	if (#rows == 0) then return 0 end

	return subtitles.PaintRows(rows, x, y, w, h, {inset = inset})
end

function ix.cinematic.overlaydraw.Bars(w, h, alpha, x, y)
	x, y = x or 0, y or 0
	local barH = ix.cinematic.overlay.BarHeight(w, h)
	surface.SetDrawColor(0, 0, 0, math.floor(255 * math.Clamp(alpha or 1, 0, 1)))
	surface.DrawRect(x, y, w, barH)
	surface.DrawRect(x, y + h - barH, w, barH)
	return barH
end

hook.Add("HUDPaint", "ixCineBars", function()
	local session = ix.cinematic.view and ix.cinematic.view.session
	if (!session or !session.bars) then return end

	local t = ix.cinematic.view.Time(session)
	if (!t) then return end

	ix.cinematic.overlaydraw.Bars(ScrW(), ScrH(), ix.cinematic.overlay.BarAlpha(t, session.duration))
end)

hook.Add("HUDPaint", "ixCineOverlay", function()
	local session = ix.cinematic.view and ix.cinematic.view.session
	if (!session or !session.timeline) then return end

	local t = ix.cinematic.view.Time(session)
	if (!t) then return end
	t = math.max(t - ix.cinematic.view.InterpDelay(), 0)

	local w, h = ScrW(), ScrH()

	local inset = session.bars
		and ix.cinematic.overlay.BarHeight(w, h)
			* math.Clamp(ix.cinematic.overlay.BarAlpha(t, session.duration), 0, 1)
		or 0

	local rows = {}
	ix.cinematic.overlaydraw.Fade(session.timeline, t, 0, 0, w, h)
	AppendSubtitles(rows, session.timeline, t)

	for _, doc in ipairs(session.subs or {}) do
		ix.cinematic.overlaydraw.Fade(doc, t, 0, 0, w, h)
		AppendSubtitles(rows, doc, t)
	end

	local subtitles = ix.subtitles
	if (!subtitles or !subtitles.PaintRows) then return end

	local source = ix.cinematic.view.VOICE_SOURCE
	if (source and subtitles.Visible and subtitles.Enabled()) then
		for _, row in ipairs(subtitles.Visible(nil, source)) do
			rows[#rows + 1] = row
		end
	end

	subtitles.PaintRows(rows, 0, 0, w, h, {inset = inset})
end)
