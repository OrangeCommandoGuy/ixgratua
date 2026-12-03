ix.cinematic = ix.cinematic or {}

ix.cinematic.particle = ix.cinematic.particle or {}

ix.cinematic.particle.MAX_NAME = 128

function ix.cinematic.particle.Sanitise(name)
	if (!isstring(name)) then return nil end

	name = string.Trim(name)
	if (name == "" or #name > ix.cinematic.particle.MAX_NAME) then return nil end

	if (string.find(name, "[^%w_%-%./]")) then return nil end
	if (string.find(name, "..", 1, true)) then return nil end

	return name
end

ix.cinematic.particle.ATTACH_MODES = {"follow", "origin", "world"}

function ix.cinematic.particle.Params(clip)
	clip = clip or {}

	local mode = clip.attach
	if (mode != "origin" and mode != "world") then
		mode = "follow"
	end

	local target = (clip.target != "" and clip.target) or nil
	if (!target) then
		mode = "world"
	end

	return {
		mode = mode,
		target = target,
		bone = (clip.bone != "" and clip.bone) or nil,
		offset = clip.offset,
		loops = clip.loops == true
	}
end

local function Playable(clip)
	return ix.cinematic.particle.Sanitise(clip.effect) != nil
end

function ix.cinematic.particle.Started(track, prevT, t)
	if (!track or track.muted) then return {} end

	return ix.cinematic.trigger.Crossings(track.clips, prevT, t, Playable)
end

function ix.cinematic.particle.StartedAll(tl, prevT, t)
	return ix.cinematic.trigger.CrossingsOfKind(tl, "particle", prevT, t, Playable)
end

function ix.cinematic.particle.LiveAt(tl, t)
	return ix.cinematic.trigger.LiveOfKind(tl, "particle", t, Playable)
end

function ix.cinematic.particle.Ended(tl, prevT, t)
	local out = {}

	for _, track in ipairs((tl and tl.tracks) or {}) do
		if (track.kind == "particle" and !track.muted) then
			for _, clip in ipairs(track.clips or {}) do
				local stop = (clip.t or 0) + (clip.dur or 0)
				if (stop > prevT and stop <= t and Playable(clip) and ix.cinematic.particle.Params(clip).loops) then
					out[#out + 1] = clip
				end
			end
		end
	end

	return out
end
