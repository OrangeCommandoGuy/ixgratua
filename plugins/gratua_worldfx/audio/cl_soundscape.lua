ix.ambient = ix.ambient or {}
ix.ambient.soundscape = ix.ambient.soundscape or {}

local channel = ix.ambient.channel
local math = math
local ipairs = ipairs
local pairs = pairs
local IsValid = IsValid
local isfunction = isfunction
local CurTime = CurTime
local RealTime = RealTime
local FrameTime = FrameTime

local SCATTER_LEVEL = 75

local function ClampVolume(value)
	return math.Clamp(value or 0, 0, 1)
end

local function EntryVolume(entry)
	return (entry and entry.volume) or 1
end

function ix.ambient.soundscape.ResetScatter(state)
	state.scatterNext = {}

	for index, entry in ipairs(state.cfg.scatter or {}) do
		state.scatterNext[index] = CurTime() + ix.ambient.ScatterDelay(entry, math.random())
	end
end

function ix.ambient.soundscape.StartBed(state, index, bed)
	if (state.beds[index] != nil) then return end

	state.beds[index] = false
	state.bedFade[index] = 0
	state.bedPendingAt[index] = RealTime()

	channel.Play(bed.path, state.cfg, true, function(handle)
		if (!state.alive or !IsValid(handle)) then
			channel.Stop(handle)
			state.beds[index] = nil

			return
		end

		channel.Place(handle, state.cfg, state.pos)
		channel.Tune(handle, bed.pitch)
		handle:Play()

		state.beds[index] = handle
		state.bedPendingAt[index] = nil
	end)
end

function ix.ambient.soundscape.Resume(state, key, handle)
	state.nextResume = state.nextResume or {}

	local now = RealTime()

	if ((state.nextResume[key] or 0) > now) then return end

	state.nextResume[key] = now + ix.ambient.RESUME_RATE

	handle:Play()
end

function ix.ambient.soundscape.Retire(state)
	if (!IsValid(state.track)) then return end

	channel.Stop(state.retiring)

	state.retiring = state.track
	state.retiringEntry = state.trackEntry
	state.retireFade = 1
	state.track = nil
	state.trackEntry = nil
end

function ix.ambient.soundscape.NextTrack(state)
	local cfg = state.cfg
	local entries = state.entries or {}

	if (#entries == 0) then return end

	state.cursor = state.cursor or {}

	local index = ix.ambient.QueueAdvance(state.cursor, #entries, cfg.order, cfg.loop, math.random)

	if (!index) then return end

	local entry = entries[index]
	if (!entry) then return end

	state.pendingTrack = true
	state.trackPendingAt = RealTime()

	channel.Play(entry.path, cfg, false, function(handle)
		state.pendingTrack = false
		state.trackPendingAt = nil

		if (!state.alive or !IsValid(handle)) then
			channel.Stop(handle)

			state.failures = (state.failures or 0) + 1
			state.exhausted = state.failures >= #entries

			if (state.exhausted) then
				state.exhaustedAt = RealTime()
			end

			return
		end

		state.failures = 0

		channel.Place(handle, cfg, state.pos)
		channel.Tune(handle, entry.pitch)
		handle:Play()

		ix.ambient.soundscape.Retire(state)

		state.track = handle
		state.trackEntry = entry
		state.trackFade = 0
		state.handedOff = false
	end)
end

function ix.ambient.soundscape.Start(state)
	state.alive = true
	state.beds = {}
	state.bedFade = {}
	state.cursor = {}
	state.nextResume = {}
	state.bedPendingAt = {}
	state.trackPendingAt = nil
	state.failures = 0
	state.exhausted = false
	state.entries = state.cfg:SequenceEntries()

	for index, bed in ipairs(state.cfg.beds or {}) do
		ix.ambient.soundscape.StartBed(state, index, bed)
	end

	if (#state.entries > 0) then
		ix.ambient.soundscape.NextTrack(state)
	end

	ix.ambient.soundscape.ResetScatter(state)
end

function ix.ambient.soundscape.Stop(state)
	state.alive = false

	for index, handle in pairs(state.beds or {}) do
		channel.Stop(handle)
		state.beds[index] = nil
	end

	channel.Stop(state.track)
	channel.Stop(state.retiring)

	state.bedFade = {}
	state.cursor = {}
	state.nextResume = {}
	state.bedPendingAt = {}
	state.trackPendingAt = nil
	state.track = nil
	state.trackEntry = nil
	state.retiring = nil
	state.retiringEntry = nil
	state.entries = nil
	state.scatterNext = {}
end

function ix.ambient.soundscape.Repair(state)
	if (!state.alive) then return 0 end

	local cfg = state.cfg
	local now = RealTime()
	local fixed = 0

	state.bedPendingAt = state.bedPendingAt or {}

	for index = 1, #(cfg.beds or {}) do
		local slot = state.beds[index]
		local kind = "dead"

		if (slot == nil) then
			kind = "missing"
		elseif (slot == false) then
			kind = "loading"
		elseif (IsValid(slot)) then
			kind = "live"
		end

		if (ix.ambient.SlotAction(kind, now - (state.bedPendingAt[index] or now)) == "restart") then
			channel.Stop(slot)

			state.beds[index] = nil
			state.bedPendingAt[index] = nil

			ix.ambient.soundscape.StartBed(state, index, cfg.beds[index])

			fixed = fixed + 1
		end
	end

	if (state.pendingTrack and (now - (state.trackPendingAt or now)) >= ix.ambient.LOAD_TIMEOUT) then
		state.pendingTrack = false
		state.trackPendingAt = nil
		fixed = fixed + 1
	end

	if (ix.ambient.ShouldRetryExhausted(state.exhausted, state.exhaustedAt, now)) then
		state.exhausted = false
		state.failures = 0
		state.exhaustedAt = nil
		fixed = fixed + 1
	end

	return fixed
end

local function TickScatter(state)
	local cfg = state.cfg

	if (state.gain <= 0) then return end

	local now = CurTime()

	for index, entry in ipairs(cfg.scatter or {}) do
		local at = state.scatterNext[index]

		if (!at) then
			state.scatterNext[index] = now + ix.ambient.ScatterDelay(entry, math.random())
			continue
		end

		if (now < at) then continue end

		state.scatterNext[index] = now + ix.ambient.ScatterDelay(entry, math.random())

		if (math.random() > (entry.chance or 1)) then continue end

		local volume = ix.ambient.RangeValue(entry.volume, 0.6, math.random()) * (cfg.volume or 1)
		local pitch = math.floor(ix.ambient.RangeValue(entry.pitch, 100, math.random()))
		local pos = state.pos

		if ((entry.spread or 0) > 0) then
			pos = pos + VectorRand() * entry.spread
		end

		local path = channel.GamePath(entry.path)

		if (cfg.spatial == "3d") then
			sound.Play(path, pos, SCATTER_LEVEL, pitch, ClampVolume(volume))
		else
			sound.Play(path, pos, 0, pitch, ClampVolume(volume * state.gain))
		end
	end
end

local function TickBeds(state, delta)
	local cfg = state.cfg

	state.bedFade = state.bedFade or {}

	for index, handle in pairs(state.beds) do
		if (!IsValid(handle)) then continue end

		if (handle:GetState() == GMOD_CHANNEL_STOPPED) then
			ix.ambient.soundscape.Resume(state, index, handle)
		end

		local bed = cfg.beds[index]
		local fade = ix.ambient.Approach(state.bedFade[index] or 1, 1, (bed and bed.fadeIn) or 0, delta)

		state.bedFade[index] = fade
		handle:SetVolume(ClampVolume(state.gain * fade * EntryVolume(bed)))
	end
end

local function TickSequence(state, delta)
	local cfg = state.cfg

	if (#(state.entries or {}) == 0) then return end

	if (IsValid(state.retiring)) then
		state.retiring:SetVolume(ClampVolume(state.gain * state.retireFade *
			EntryVolume(state.retiringEntry)))
		state.retireFade = math.max(0, (state.retireFade or 1) - delta / math.max(0.05, cfg.crossfade or 2))

		if (state.retireFade <= 0) then
			channel.Stop(state.retiring)

			state.retiring = nil
			state.retiringEntry = nil
		end
	end

	if (state.pendingTrack) then return end

	if (!IsValid(state.track)) then
		if (!state.exhausted) then
			ix.ambient.soundscape.NextTrack(state)
		end

		return
	end

	local entry = state.trackEntry

	state.trackFade = ix.ambient.Approach(state.trackFade or 1, 1,
		cfg:EntryFade(entry), delta)
	state.track:SetVolume(ClampVolume(state.gain * state.trackFade * EntryVolume(entry)))

	if (!state.handedOff and isfunction(state.track.GetLength)) then
		if (ix.ambient.ShouldHandOff(state.track:GetLength(), state.track:GetTime(), cfg.crossfade)) then
			state.handedOff = true

			ix.ambient.soundscape.NextTrack(state)

			return
		end
	end

	local length = isfunction(state.track.GetLength) and state.track:GetLength() or 0
	local playback = ix.ambient.ClassifyPlayback(
		state.track:GetState() == GMOD_CHANNEL_STOPPED, state.track:GetTime(), length)

	if (playback == "interrupted") then
		ix.ambient.soundscape.Resume(state, "track", state.track)
	elseif (playback == "ended") then
		channel.Stop(state.track)
		state.track = nil
		state.trackEntry = nil

		ix.ambient.soundscape.NextTrack(state)
	end
end

local function Replace(state)
	if (!state.moved) then return end

	state.moved = false

	for _, handle in pairs(state.beds or {}) do
		ix.ambient.channel.Place(handle, state.cfg, state.pos)
	end

	ix.ambient.channel.Place(state.track, state.cfg, state.pos)
	ix.ambient.channel.Place(state.retiring, state.cfg, state.pos)
end

function ix.ambient.soundscape.Tick(state)
	if (!state.alive) then return end

	local delta = FrameTime()

	Replace(state)
	TickBeds(state, delta)
	TickSequence(state, delta)
	TickScatter(state)
end
