ix.cinematic = ix.cinematic or {}

ix.cinematic.light = ix.cinematic.light or {}

ix.cinematic.light.STYLES = {
	"steady",
	"pulse",
	"flicker",
	"strobe",
	"fade in",
	"fade out"
}
ix.cinematic.light.MAX_BRIGHTNESS = 12
ix.cinematic.light.MAX_SIZE = 4096

function ix.cinematic.light.Params(clip)
	clip = clip or {}

	local col = clip.colour
	return {
		colour = {
			r = math.Clamp(tonumber(col and col.r) or 255, 0, 255),
			g = math.Clamp(tonumber(col and col.g) or 200, 0, 255),
			b = math.Clamp(tonumber(col and col.b) or 140, 0, 255)
		},
		brightness = math.Clamp(tonumber(clip.brightness) or 2, 0, ix.cinematic.light.MAX_BRIGHTNESS),
		size = math.Clamp(tonumber(clip.size) or 400, 8, ix.cinematic.light.MAX_SIZE),
		decay = math.max(0, tonumber(clip.decay) or 0),
		style = clip.style or "steady",
		rate = math.Clamp(tonumber(clip.rate) or 2, 0.05, 30),
		target = (clip.target != "" and clip.target) or nil,
		bone = (clip.bone != "" and clip.bone) or nil,
		offset = clip.offset,
		pos = clip.pos
	}
end

function ix.cinematic.light.Intensity(style, localT, dur, rate)
	local span = (dur and dur > 0) and dur or 1
	local frac = math.Clamp(localT / span, 0, 1)

	if (style == "fade in") then return frac end
	if (style == "fade out") then return 1 - frac end
	if (style == "pulse") then
		return 0.5 + 0.5 * math.sin(localT * math.pi * 2 * (rate or 2))
	end
	if (style == "strobe") then
		local phase = (localT * (rate or 2)) % 1
		return (phase < 0.4) and 1 or 0
	end
	if (style == "flicker") then
		local a = math.sin(localT * 37.13 * (rate or 2))
		local b = math.sin(localT * 91.71 * (rate or 2) + 1.7)
		return math.Clamp(0.65 + 0.35 * (a * 0.6 + b * 0.4), 0, 1)
	end

	return 1
end

local function Playable(clip)
	local p = ix.cinematic.light.Params(clip)
	return p.brightness > 0 and p.size > 0
end

function ix.cinematic.light.LiveAt(tl, t)
	local out = {}

	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.kind != "light" or track.muted or track.hidden) then continue end

		for _, clip in ipairs(track.clips or {}) do
			local from = clip.t or 0
			local dur = clip.dur or 0

			if (t >= from and (dur <= 0 or t <= from + dur) and Playable(clip)) then
				local p = ix.cinematic.light.Params(clip)
				p.intensity = ix.cinematic.light.Intensity(p.style, t - from, dur, p.rate)
				p.clip = clip
				p.key = tostring(track.id).."|"..tostring(from)
				out[#out + 1] = p
			end
		end
	end

	return out
end

function ix.cinematic.light.Describe(clip)
	local p = ix.cinematic.light.Params(clip)
	return string.format("%s  \xC2\xB7  %d units  \xC2\xB7  %s", p.style, p.size,
		p.target and ("on "..p.target) or "world")
end
