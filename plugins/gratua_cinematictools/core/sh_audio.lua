ix.cinematic = ix.cinematic or {}

ix.cinematic.audio = ix.cinematic.audio or {}

ix.cinematic.audio.MAX_PATH = 260
ix.cinematic.audio.DEFAULT_LEVEL = 75
ix.cinematic.audio.DEFAULT_VOLUME = 1
ix.cinematic.audio.DEFAULT_PITCH = 100
ix.cinematic.audio.VOICE_EXTENSIONS = {wav = true, mp3 = true}

function ix.cinematic.audio.Sanitise(path)
	if (!isstring(path)) then return nil end

	path = string.Trim(path)
	if (path == "" or #path > ix.cinematic.audio.MAX_PATH) then return nil end
	if (string.find(path, "..", 1, true)) then return nil end

	path = string.gsub(path, "\\", "/")
	path = string.gsub(path, "^/+", "")
	if (path == "") then return nil end

	return path
end

function ix.cinematic.audio.VoicePath(value)
	if (!isstring(value)) then return nil end

	local path = string.Trim(value):gsub("\\", "/")
	if (path:sub(1, 1) == "/" or path:find("[:%c<>|?*\"]") or path:find("//", 1, true)) then return nil end

	path = ix.cinematic.audio.Sanitise(path)
	if (!path) then return nil end

	path = path:gsub("^sound/", "")
	if (path:find("^%p") or path:find("/./", 1, true)) then return nil end

	local ext = path:lower():match("[^/]+%.(%w+)$")
	if (ext and ix.cinematic.audio.VOICE_EXTENSIONS[ext]) then return path end
end

function ix.cinematic.audio.VoiceDuration(params)
	local path = istable(params) and ix.cinematic.audio.VoicePath(params.sound)
	if (!path or !ix.subtitles or !ix.subtitles.Analyse) then return 0 end

	local analysis = ix.subtitles.Analyse(path)
	return analysis and analysis.duration + ix.subtitles.TAIL or 0
end

function ix.cinematic.audio.Params(clip)
	clip = clip or {}

	local level = tonumber(clip.level)
	level = level and math.Clamp(level, 0, 180) or ix.cinematic.audio.DEFAULT_LEVEL

	return {
		volume = math.Clamp(tonumber(clip.volume) or ix.cinematic.audio.DEFAULT_VOLUME, 0, 1),
		level = level,
		pitch = math.Clamp(tonumber(clip.pitch) or ix.cinematic.audio.DEFAULT_PITCH, 1, 255),
		spatial = level > 0 and (clip.target != nil and clip.target != ""),
		target = (clip.target != "" and clip.target) or nil
	}
end

local function Playable(clip)
	return ix.cinematic.audio.Sanitise(clip.sound) != nil
end

function ix.cinematic.audio.Started(track, prevT, t)
	if (!track or track.muted) then return {} end

	return ix.cinematic.trigger.Crossings(track.clips, prevT, t, Playable)
end

function ix.cinematic.audio.StartedAll(tl, prevT, t)
	return ix.cinematic.trigger.CrossingsOfKind(tl, "audio", prevT, t, Playable)
end

function ix.cinematic.audio.LiveAt(tl, t)
	return ix.cinematic.trigger.LiveOfKind(tl, "audio", t, Playable)
end
