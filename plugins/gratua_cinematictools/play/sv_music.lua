function ix.cinematic.PlayMusic(params)
	local stream = ix.music and ix.music.Soundstream
	local source = params.comp

	if (!stream or !isstring(source) or source == "") then return end

	local composition = ix.music:GetComposition(source)
	if (!composition) then
		source = ix.cinematic.audio.Sanitise(source)
		if (!source or source:find("[:%c]")) then return end
		if (source:sub(-1) == "/" or source:match("[^/]+$") == ".") then return end
	end

	local section = params.section
	stream:Play(source, {
		bFile = !composition or nil,
		fadeIn = params.fadeIn or 0,
		crossfade = params.crossfade or 0,
		volume = params.volume or 1,
		loop = params.loop != false,
		section = composition and isstring(section) and section != "" and section or nil
	})
end
