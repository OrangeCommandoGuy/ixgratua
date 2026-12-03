ix.cinematic = ix.cinematic or {}

ix.cinematic.overlay = ix.cinematic.overlay or {}

ix.cinematic.overlay.DEFAULT_FADE = 0.35
ix.cinematic.overlay.DEFAULT_HOLD_COLOUR = {r = 0, g = 0, b = 0}

function ix.cinematic.overlay.Ramp(t, start, dur, fadeIn, fadeOut)
	dur = math.max(0, dur or 0)
	if (dur <= 0) then return 0 end

	local into = t - start
	if (into < 0 or into > dur) then return 0 end

	fadeIn = math.max(0, fadeIn or 0)
	fadeOut = math.max(0, fadeOut or 0)

	local total = fadeIn + fadeOut
	if (total > dur and total > 0) then
		local scale = dur / total
		fadeIn, fadeOut = fadeIn * scale, fadeOut * scale
	end

	if (fadeIn > 0 and into < fadeIn) then return into / fadeIn end
	if (fadeOut > 0 and into > dur - fadeOut) then return (dur - into) / fadeOut end
	return 1
end

local function ClipAlpha(clip, t)
	return ix.cinematic.overlay.Ramp(t, clip.t or 0, clip.dur or 0,
		clip.fadeIn or ix.cinematic.overlay.DEFAULT_FADE, clip.fadeOut or ix.cinematic.overlay.DEFAULT_FADE)
end

ix.cinematic.overlay.ClipAlpha = ClipAlpha

function ix.cinematic.overlay.Fade(tl, t)
	local best

	for _, clip in ipairs(ix.cinematic.trigger.LiveOfKind(tl, "fade", t)) do
		local a = ClipAlpha(clip, t) * math.Clamp(tonumber(clip.opacity) or 1, 0, 1)

		if (a > 0 and (!best or a > best.a)) then
			local col = clip.colour or ix.cinematic.overlay.DEFAULT_HOLD_COLOUR
			best = {r = col.r or 0, g = col.g or 0, b = col.b or 0, a = a}
		end
	end

	return best
end

function ix.cinematic.overlay.Subtitles(tl, t)
	local out = {}

	for _, clip in ipairs(ix.cinematic.trigger.LiveOfKind(tl, "subtitle", t)) do
		local text = clip.text or clip.label
		if (isstring(text) and string.Trim(text) != "") then
			local a = ClipAlpha(clip, t)
			if (a > 0) then
				out[#out + 1] = {
					text = text,
					speaker = (clip.speaker != "" and clip.speaker) or nil,
					colour = clip.colour,
					alpha = a,
					t = clip.t or 0,
					dur = clip.dur or 0
				}
			end
		end
	end

	table.sort(out, function(a, b) return a.t < b.t end)
	return out
end

ix.cinematic.overlay.BAR_TARGET_ASPECT = 1920 / (1080 * 0.8)
ix.cinematic.overlay.BAR_MIN = 0.04
ix.cinematic.overlay.BAR_MAX = 0.25

function ix.cinematic.overlay.BarHeight(w, h)
	if (!w or !h or h <= 0) then return 0 end

	return math.Clamp(
		(h - w / ix.cinematic.overlay.BAR_TARGET_ASPECT) * 0.5,
		h * ix.cinematic.overlay.BAR_MIN,
		h * ix.cinematic.overlay.BAR_MAX
	)
end

ix.cinematic.overlay.BAR_FADE = 0.5

function ix.cinematic.overlay.BarAlpha(t, duration, fade)
	fade = fade or ix.cinematic.overlay.BAR_FADE
	if (fade <= 0) then return 1 end

	local rising = math.Clamp((t or 0) / fade, 0, 1)
	local falling = (duration and duration > 0)
		and math.Clamp(((duration - (t or 0)) / fade), 0, 1) or 1

	return math.min(rising, falling)
end
