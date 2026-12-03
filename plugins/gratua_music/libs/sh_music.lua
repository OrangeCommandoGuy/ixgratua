ix.music = ix.music or {}
ix.music.songList = ix.music.songList or {}
ix.music.compositions = ix.music.compositions or {}
ix.music.streams = ix.music.streams or {}
ix.music.Soundstream = ix.music.Soundstream or false

ix.music.defaultBeatsPerBar = 4

function ix.music:RegisterComposition(id, data)
	assert(istable(data) and istable(data.layers) and #data.layers > 0,
		"composition '"..tostring(id).."' needs at least one layer")

	local layers = {}

	for i, layer in ipairs(data.layers) do
		layers[i] = {
			name   = layer.name or ("layer"..i),
			path   = layer.path,
			volume = layer.volume == nil and 1 or layer.volume
		}
	end

	local comp = {
		id          = id,
		layers      = layers,
		volume      = data.volume or 1,
		loop        = data.loop != false,
		bpm         = data.bpm,
		beatsPerBar = data.beatsPerBar or self.defaultBeatsPerBar,
		beatOffset  = data.beatOffset or 0,
		loopStart   = data.loopStart,
		loopEnd     = data.loopEnd,
		loopCrossfade = data.loopCrossfade,
		sections    = data.sections,
		lyrics      = data.lyrics
	}

	self.compositions[id] = comp

	if (#layers == 1) then
		self.songList[layers[1].path] = self.songList[layers[1].path] or {
			soundPath = layers[1].path,
			lyrics    = comp.lyrics
		}
	end

	return comp
end

function ix.music:GetComposition(id)
	return self.compositions[id]
end

ix.music.END_TOLERANCE = 0.02
ix.music.RESUME_MARGIN = 0.25

function ix.music.ClassifyPlayback(bStopped, elapsed, length)
	elapsed = elapsed or 0

	if (!length or length <= 0) then
		return bStopped and "ended" or "playing"
	end

	if (elapsed >= length - ix.music.END_TOLERANCE) then
		return "ended"
	end

	if (!bStopped) then
		return "playing"
	end

	if (elapsed >= length - ix.music.RESUME_MARGIN) then
		return "ended"
	end

	return "interrupted"
end

ix.music.RESUME_INTERVAL = 0.25
ix.music.RESUME_MAX = 8

function ix.music.ShouldAbandon(attempts)
	return (tonumber(attempts) or 0) >= ix.music.RESUME_MAX
end

function ix.music:CreateSong(soundPath, lyrics)
	self.songList[soundPath] = {
		soundPath = soundPath,
		lyrics = lyrics
	}

	if (!self.compositions[soundPath]) then
		self:RegisterComposition(soundPath, {
			layers = {{name = "main", path = soundPath}},
			lyrics = lyrics
		})
	end
end

function ix.music:GetSong(soundPath)
	return ix.music.songList[soundPath]
end

ix.music:CreateSong("gratua_music/reaps/Reaps - Nine Inch Nails - Reaps Remixes 001 - 04 Only (Reaps Remix).wav", {
	{minute = 1, second = 6, text = "I'm becoming less defined as days go by"},
	{minute = 1, second = 13, text = "Fading away, well, you might say"},
	{minute = 1, second = 16, text = "I'm losing focus"},
	{minute = 1, second = 20, text = "Kinda drifting into the abstract"},
	{minute = 1, second = 23, text = "In terms of how I see myself"},
	{minute = 1, second = 25, text = "Sometimes i think i can see right through myself"},
	{minute = 1, second = 34, text = "(sometimes i can see right through myself)"},
	{minute = 1, second = 43, text = "Less concerned about fitting into the world"},
	{minute = 1, second = 48, text = "Your world that is"},
	{minute = 1, second = 50, text = "'Cause it doesn't really matter anymore"},
	{minute = 1, second = 55, text = "No it doesn't really matter anymore"},
	{minute = 1, second = 58, text = "None of this really matters anymore"},
	{minute = 2, second = 18, text = "Yes, I am alone, but then again I always was"},
	{minute = 2, second = 22, text = "As far back as I can tell"},
	{minute = 2, second = 24, text = "I think maybe it's because"},
	{minute = 2, second = 26, text = "Because you were never really real"},
	{minute = 2, second = 29, text = "To begin with"},
	{minute = 2, second = 32, text = "I just made you up to hurt myself"},
	{minute = 2, second = 53, text = "There is no YOU"},
	{minute = 2, second = 55, text = "There is only (me)"},
	{minute = 2, second = 57, text = "There is no YOU"},
	{minute = 2, second = 59, text = "There is only (me)"},
	{minute = 3, second = 2, text = "There is no fucking YOU"},
	{minute = 3, second = 4, text = "There is only (me)"},
	{minute = 3, second = 6, text = "There is no fucking YOU"},
	{minute = 3, second = 8, text = "There is only (me)"},
	{minute = 3, second = 11, text = "Only"},
	{minute = 3, second = 28, text = "Well, the tiniest little dot caught my eye"},
	{minute = 3, second = 31, text = "And it turned to be a scab"},
	{minute = 3, second = 33, text = "And I had this funny feeling"},
	{minute = 3, second = 35, text = "Like I just knew it's something bad"},
	{minute = 3, second = 38, text = "I just couldn't leave it alone"},
	{minute = 3, second = 42, text = "Pickin' at that scab"},
	{minute = 3, second = 44, text = "It was a doorway trying to seal itself shut"},
	{minute = 3, second = 48, text = "But I climbed through"},
	{minute = 3, second = 51, text = "Now I am somewhere where I am not supposed to be"},
	{minute = 3, second = 55, text = "And I can see things I never really should've seen"},
	{minute = 3, second = 59, text = "And now I know why, and now I know why"},
	{minute = 4, second = 4, text = "Things aren't as pretty on the inside"},

	{minute = 4, second = 11, text = "There is no YOU"},
	{minute = 4, second = 13, text = "There is only (me)"},
	{minute = 4, second = 16, text = "There is no YOU"},
	{minute = 4, second = 18, text = "There is only (me)"},
	{minute = 4, second = 20, text = "There is no fucking YOU"},
	{minute = 4, second = 22, text = "There is only (me)"},
	{minute = 4, second = 25, text = "There is no fucking YOU"},
	{minute = 4, second = 27, text = "There is only (me)"},
	{minute = 4, second = 30, text = "Only"}
})

ix.music:RegisterComposition("1999cmbt", {
	bpm         = 100,
	beatsPerBar = 4,
	beatOffset  = 0,
	volume      = 0.8,
	loop        = true,

	layers = {
		{name = "Gtrs", path = "dynamic_music/1999/1999CmbtGtrs.wav"},
		{name = "PercA",  path = "dynamic_music/1999/1999CmbtPercA.wav"},
		{name = "PercB",  path = "dynamic_music/1999/1999CmbtPercB.wav"},
		{name = "Synths",  path = "dynamic_music/1999/1999CmbtSynths.wav"},
		{name = "Vocals",  path = "dynamic_music/1999/1999CmbtVocals.wav"}
	},

	sections = {
		verse  = {start = 0,  finish = 33, loop = true},
		prechorus = {start = 33, finish = 81, loop = true},
		chorus = {start = 81, finish = 138, loop = true},
		bridge = {start = 139, finish = 170, loop = true},
		postbridge = {start = 171, finish = 233, loop = true}
	}
})

ix.music:RegisterComposition("desperationwaltz", {
	bpm         = 100,
	beatsPerBar = 4,
	beatOffset  = 0,
	volume      = 1,
	loop        = true,

	layers = {
		{name = "Gtrs", path = "dynamic_music/desperation_waltz/dw_gtrs.wav"},
		{name = "Drums",  path = "dynamic_music/desperation_waltz/dw_drums.wav"},
		{name = "Bass",  path = "dynamic_music/desperation_waltz/dw_bass.wav"},
		{name = "Textures",  path = "dynamic_music/desperation_waltz/dw_textures.wav"}
	},

	sections = {
		intro  = {start = 0, finish = 9.6, loop = true},
		verse = {start = 10, finish = 28.75, loop = true},
		chorus = {start = 28.8, finish = 38.4, loop = true},
		prebridge = {start = 38.4, finish = 48, loop = true},
		bridge = {start = 48, finish = 67.2, loop = true},
		chorusverse = {start = 67.2, finish = 96, loop = true},
		bridgechorus = {start = 96, finish = 115.2, loop = true},
		ending = {start = 115.3, finish = 134.3, loop = false}
	}
})

ix.music:RegisterComposition("scumbags", {
	bpm         = 90,
	beatsPerBar = 4,
	beatOffset  = 0,
	volume      = 1,
	loop        = true,

	layers = {
		{name = "rGtrs", path = "dynamic_music/scumbags/sb_rgtrs.wav"},
		{name = "lGtrs", path = "dynamic_music/scumbags/sb_lgtrs.wav"},
		{name = "Pulse", path = "dynamic_music/scumbags/sb_pulse.wav"},
		{name = "Thump", path = "dynamic_music/scumbags/sb_ethump.wav"},
		{name = "PercA",  path = "dynamic_music/scumbags/sb_perca.wav"},
		{name = "PercB",  path = "dynamic_music/scumbags/sb_percb.wav"},
		{name = "Bass",  path = "dynamic_music/scumbags/sb_bass.wav"},
		{name = "Atmosphere",  path = "dynamic_music/scumbags/sb_atmosphere.wav"}
	},

	sections = {
		intro  = {start = 0, finish = 10.6, loop = true},
		verse = {start = 10.66, finish = 21.3, loop = true},
		prechorus = {start = 21.33, finish = 31.9, loop = true},
		verse2 = {start = 32, finish = 42.6, loop = true},
		prechorus2 = {start = 42.66, finish = 53.3, loop = true},
		chorus = {start = 53.33, finish = 74.66, loop = true}
	}
})
ix.music.DUCK_ATTACK = 0.25
ix.music.DUCK_RELEASE = 1.5

function ix.music.DuckMix(ducks)
	local deepest = 0

	for _, amount in pairs(ducks or {}) do
		local value = tonumber(amount) or 0

		if (value > deepest) then
			deepest = value
		end
	end

	return math.Clamp(deepest, 0, 1)
end

function ix.music.DuckStep(current, target, attack, release, dt)
	current = math.Clamp(tonumber(current) or 0, 0, 1)
	target = math.Clamp(tonumber(target) or 0, 0, 1)

	local rate = target > current and (tonumber(attack) or ix.music.DUCK_ATTACK)
		or (tonumber(release) or ix.music.DUCK_RELEASE)

	if (rate <= 0) then return target end

	return math.Approach(current, target, (tonumber(dt) or 0) / rate)
end

ix.music.REPAIR_INTERVAL = 5
ix.music.DIRECTOR_INTERVAL = 0.35
ix.music.RESYNC_DELAY = 5
ix.music.RESYNC_BACKOFF_CAP = 8
ix.music.RESYNC_MAX = 6

function ix.music.ResyncDelay(attempts)
	attempts = math.max(0, tonumber(attempts) or 0)

	return ix.music.RESYNC_DELAY * math.min(2 ^ math.max(0, attempts - 1), ix.music.RESYNC_BACKOFF_CAP)
end

function ix.music.ShouldResync(bReplied, attempts, lastAt, now)
	if (bReplied) then return false end

	attempts = tonumber(attempts) or 0

	if (attempts >= ix.music.RESYNC_MAX) then return false end

	return ((tonumber(now) or 0) - (tonumber(lastAt) or 0)) >= ix.music.ResyncDelay(attempts)
end
