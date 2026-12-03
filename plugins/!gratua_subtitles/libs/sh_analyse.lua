ix.subtitles = ix.subtitles or {}

ix.subtitles.cache = ix.subtitles.cache or {}

local SOUND_FLAGS = "^[%)%^%*%#%<%>%~%+%!%@%$]+"

function ix.subtitles.Resolve(path)
	if (istable(path)) then
		path = path[1]
	end

	if (!isstring(path)) then return nil end

	path = string.Trim(path)
	path = path:gsub("\\", "/")
	path = path:gsub(SOUND_FLAGS, "")

	if (path == "" or path:find("..", 1, true)) then return nil end

	return (path:sub(1, 6) == "sound/") and path or ("sound/"..path)
end

function ix.subtitles.Analyse(soundPath)
	if (!isstring(soundPath) or soundPath == "") then return nil end

	local cached = ix.subtitles.cache[soundPath]
	if (cached != nil) then return cached or nil end

	local resolved = ix.subtitles.Resolve(soundPath)
	local analysis

	if (resolved) then
		local handle = file.Open(resolved, "rb", "GAME")

		if (handle) then
			local size = handle:Size()

			analysis = ix.subtitles.wav.Analyse(function(pos, length)
				handle:Seek(pos)

				return handle:Read(length)
			end, size)

			handle:Close()
		end
	end

	if (!analysis or !analysis.duration or analysis.duration <= 0) then
		local duration = SoundDuration(soundPath) or 0
		analysis = duration > 0 and {duration = duration} or nil
	end

	ix.subtitles.cache[soundPath] = analysis or false

	return analysis
end

function ix.subtitles.Prefetch(soundPath)
	if (istable(soundPath)) then
		for _, path in ipairs(soundPath) do
			ix.subtitles.Prefetch(path)
		end

		return
	end

	ix.subtitles.Analyse(soundPath)
end

function ix.subtitles.Estimate(data)
	if (isstring(data)) then
		data = {text = data}
	end

	if (!istable(data)) then return 0 end

	local analysis = data.sound and ix.subtitles.Analyse(data.sound) or nil
	local cues = ix.subtitles.Cues(data, analysis)

	if (#cues > 0) then return ix.subtitles.Duration(cues) end

	if (analysis and analysis.duration) then return analysis.duration + ix.subtitles.TAIL end

	return 0
end
