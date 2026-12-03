local AUDIO_ROOT = "gratua_characters/artificial_intelligence/terminal_core/music/"
local BED = AUDIO_ROOT.."dowhatyouhaveto_terminal.wav"
local ENDING = AUDIO_ROOT.."thewake_terminal.wav"
local ROOM = "music/ambient/sickness.mp3"
local BED_DURATION = 41
local ROOM_VOLUME = 0.3
local ROOM_FADE_IN = 1.2
local ROOM_RETRY_DELAY = 2
local ROOM_LOAD_TIMEOUT = 8
local ROOM_LOAD_ATTEMPTS = 3
local SEEK_TOLERANCE = 0.1
local BOOT_CUE = "hfg/interface/zoomstart.mp3"
local END_CUE = "hfg/interface/zoomend.mp3"
local BED_PHASES = {
	intro = true,
	boot = true,
	quiz = true
}

local function StopStream(panel)
	panel.streamRequest = nil
	if (IsValid(panel.stream)) then panel.stream:Stop() end

	panel.stream = nil
	panel.roomFadeAt = nil
end

local function OpenStream(panel, phase, soundPath, prepare)
	local path = "sound/"..soundPath
	if (!file.Exists(path, "GAME")) then return end

	local request = {}
	panel.streamRequest = request
	sound.PlayFile(path, "noplay noblock", function(channel)
		local current = IsValid(panel) and panel.streamRequest == request and panel.audioPhase == phase
		if (!current) then
			if (IsValid(channel)) then channel:Stop() end
			return
		end

		panel.streamRequest = nil
		if (!IsValid(channel)) then return end

		if (!prepare(panel, channel)) then
			channel:Stop()
			return
		end

		panel.stream = channel
		channel:Play()
	end)
end

local function OpenEnding(panel, at, expires)
	OpenStream(panel, "ending", ENDING, function(_, channel)
		local now = CurTime()
		local offset = math.max(0, now - at)
		if (now >= expires or offset >= channel:GetLength()) then return false end

		if (offset > 0) then
			channel:SetTime(offset)
			if (math.abs(channel:GetTime() - offset) > SEEK_TOLERANCE) then return false end
		end

		channel:SetVolume(1)
		return true
	end)
end

local function PrepareRoom(panel, channel)
	channel:EnableLooping(true)
	channel:SetVolume(0)
	panel.roomFadeAt = RealTime()

	return true
end

local function TryRoom(panel, now)
	panel.streamRequest = nil

	panel.roomRequestedAt = now
	panel.roomAttempts = panel.roomAttempts + 1

	OpenStream(panel, "lobby", ROOM, PrepareRoom)
end

local function OpenPatch(path, volume)
	local client = LocalPlayer()
	if (!IsValid(client) or !file.Exists("sound/"..path, "GAME")) then return end

	local patch = CreateSound(client, path)
	if (!patch) then return end

	patch:SetSoundLevel(0)
	patch:PlayEx(volume, 100)

	return patch
end

function ix.arg.StopAudio(panel)
	if (panel.music) then panel.music:Stop() end
	if (panel.voice) then panel.voice:Stop() end
	StopStream(panel)

	panel.music = nil
	panel.voice = nil
	panel.musicAt = nil
	panel.roomRequestedAt = nil
	panel.roomAttempts = 0
end

function ix.arg.UpdateAudio(panel, snapshot)
	local phase = snapshot.phase
	if (panel.audioPhase != phase) then
		if (!BED_PHASES[panel.audioPhase] or !BED_PHASES[phase]) then
			ix.arg.StopAudio(panel)
		end

		panel.audioPhase = phase
		if (phase == "ending") then
			panel.musicAt = snapshot.at + ix.arg.ENDING_MUSIC_AT
		elseif (phase == "lobby") then
			TryRoom(panel, RealTime())
		end
	end

	if (panel.audioToken == snapshot.token) then return end

	panel.audioToken = snapshot.token
	if (panel.voice) then panel.voice:Stop() end

	panel.voice = snapshot.voice and OpenPatch(snapshot.voice, 0.5) or nil
end

local function TickEnding(panel, now)
	local expires = panel.snapshot.at + ix.arg.ENDING_DURATION
	if (now >= expires) then
		StopStream(panel)
		panel.musicAt = nil
		return
	end

	local at = panel.musicAt
	if (!at or now < at) then return end

	panel.musicAt = nil
	OpenEnding(panel, at, expires)
end

local function TickRoom(panel)
	local now = RealTime()
	if (!IsValid(panel.stream)) then
		if (panel.roomAttempts >= ROOM_LOAD_ATTEMPTS) then return end

		local interval = panel.streamRequest and ROOM_LOAD_TIMEOUT or ROOM_RETRY_DELAY
		if (now >= panel.roomRequestedAt + interval) then TryRoom(panel, now) end
		return
	end

	if (!panel.roomFadeAt) then return end

	local progress = math.Clamp((now - panel.roomFadeAt) / ROOM_FADE_IN, 0, 1)
	panel.stream:SetVolume(ROOM_VOLUME * math.ease.InOutSine(progress))
	if (progress >= 1) then panel.roomFadeAt = nil end
end

function ix.arg.TickAudio(panel, now)
	local phase = panel.audioPhase
	if (phase == "ending") then
		TickEnding(panel, now)
		return
	end

	if (phase == "lobby") then
		TickRoom(panel)
		return
	end

	if (!BED_PHASES[phase] or (panel.musicAt and now < panel.musicAt)) then return end

	if (panel.music) then panel.music:Stop() end
	panel.music = OpenPatch(BED, 0.25)
	panel.musicAt = now + BED_DURATION
end

function ix.arg.PlayCue(clearing)
	local path = clearing and END_CUE or BOOT_CUE
	if (file.Exists("sound/"..path, "GAME")) then surface.PlaySound(path) end
end
