ix.cinematic = ix.cinematic or {}

ix.cinematic.view = ix.cinematic.view or {}

ix.cinematic.view.session = ix.cinematic.view.session or nil
ix.cinematic.view.VOICE_SOURCE = "cinematicVoiceLine"

function ix.cinematic.view.Stop()
	if (ix.subtitles and ix.subtitles.Clear) then
		ix.subtitles.Clear(ix.cinematic.view.VOICE_SOURCE)
	end

	ix.cinematic.view.session = nil
end

function ix.cinematic.view.Start(data)
	local tl = ix.cinematic.timeline.FromJSON(data.json)
	if (!tl) then return end

	ix.cinematic.view.Stop()

	local subs = data.subs and util.JSONToTable(data.subs) or nil
	local loop = data.loop == true
	local now = CurTime()
	local hasStart = isnumber(data.start) and (loop or (data.start <= now and data.start > now - 600))

	ix.cinematic.view.session = {
		timeline = tl,
		subs = istable(subs) and subs or {},
		index = data.index or {},
		duration = data.duration or ix.cinematic.timeline.ComputeDuration(tl),
		loop = loop,
		anchor = data.anchor,
		bars = data.bars == true,
		startTime = hasStart and data.start or now,
		states = {}
	}
end

function ix.cinematic.view.Entity(session, objectID)
	local index = session.index[objectID]

	return index and Entity(index) or nil
end

function ix.cinematic.view.Context(session, dt)
	return {
		anchor = session.anchor,

		ObjectTransform = function(id)
			local ent = ix.cinematic.view.Entity(session, id)
			if (!IsValid(ent)) then return nil end

			return ent:GetPos(), ent:GetAngles()
		end,

		DrawnTransform = function(id)
			local ent = ix.cinematic.view.Entity(session, id)
			if (!IsValid(ent)) then return nil end

			return ent:GetPos(), ent:GetAngles()
		end,

		aspect = ScrW() / ScrH(),
		mode = "engine",
		dt = dt,
		aimSmooth = GetConVar("ix_cine_aimsmooth") and GetConVar("ix_cine_aimsmooth"):GetFloat() or 0,
		Resolve = function(clip, t)
			return ix.cinematic.vcam.ResolveClipTargets(clip, function(objectID, bone)
				local ent = ix.cinematic.view.Entity(session, objectID)
				if (!IsValid(ent)) then return nil end

				local point = ix.cinematic.util.ResolveAimBase(ent, bone, ent:GetPos())
				local radius = ent.BoundingRadius and ent:BoundingRadius() or 0

				return point, ent:GetPos(), ent:GetAngles(), radius
			end)
		end
	}
end

function ix.cinematic.view.Time(session)
	local elapsed = math.max(0, CurTime() - session.startTime)
	local duration = session.duration
	if (session.loop and duration > 0) then
		local pass = math.floor(elapsed / duration)
		return math.max(0, elapsed - pass * duration)
	end

	return math.min(elapsed, duration)
end

hook.Add("Think", "ixCineSessionLights", function()
	local session = ix.cinematic.view.session
	if (!session) then
		if (next(ix.cinematic.lights.active)) then
			ix.cinematic.lights.StopAll()
		end

		return
	end

	local t = ix.cinematic.view.Time(session)
	ix.cinematic.lights.Sync(ix.cinematic.light.LiveAt(session.timeline, t),
		function(objectID, bone)
			local ent = ix.cinematic.view.Entity(session, objectID)
			if (!IsValid(ent)) then return nil end
			return ix.cinematic.util.ResolveAimBase(ent, bone, ent:GetPos())
		end)
end)

hook.Add("Think", "ixCineViewWatchdog", function()
	local session = ix.cinematic.view.session
	if (!session or session.loop) then return end

	if (CurTime() - (session.startTime or 0) > (session.duration or 0) + 5) then
		ix.cinematic.view.Stop()
	end
end)

function ix.cinematic.view.InterpDelay()
	local interp = GetConVar("cl_interp")
	local ratio = GetConVar("cl_interp_ratio")
	local rate = GetConVar("cl_updaterate")

	local flat = interp and interp:GetFloat() or 0
	local fromRate = 0

	if (ratio and rate and rate:GetFloat() > 0) then
		fromRate = ratio:GetFloat() / rate:GetFloat()
	end

	return math.Clamp(math.max(flat, fromRate) + engine.TickInterval() * 0.5, 0, 0.5)
end

hook.Add("CalcView", "ixCineView", function(client, origin, angles, fov)
	local session = ix.cinematic.view.session
	if (!session) then return end

	local t = math.max(ix.cinematic.view.Time(session) - ix.cinematic.view.InterpDelay(), 0)
	local pos, ang, outFov = ix.cinematic.runtime.EvalView(
		session.timeline, t, ix.cinematic.view.Context(session, FrameTime()), session.states)

	if (!pos) then return end

	return {
		origin = pos,
		angles = ang or angles,
		fov = outFov or fov,
		drawviewer = true
	}
end)

hook.Add("HUDShouldDraw", "ixCineHUD", function(name)
	if (!ix.cinematic.view.session) then return end
	if (name == "CHudCrosshair" or name == "CHudHealth" or name == "CHudBattery") then return false end
end)

netstream.Hook("ixCineSceneStart", function(data) ix.cinematic.view.Start(data) end)
ix.cinematic.view.SHROUD_CLASS = "ix_gc_scenic_character"

hook.Add("Think", "ixCineShroudGhosts", function()
	local session = ix.cinematic.view.session

	if (!session) then
		if (ix.cinematic.view.shrouded) then
			for ent in pairs(ix.cinematic.view.shrouded) do
				if (IsValid(ent)) then
					ent:SetNoDraw(false)
				end
			end

			ix.cinematic.view.shrouded = nil
		end

		return
	end

	local mine = {}

	for _, index in pairs(session.index or {}) do
		mine[index] = true
	end

	ix.cinematic.view.shrouded = ix.cinematic.view.shrouded or {}

	for _, ent in ipairs(ents.FindByClass(ix.cinematic.view.SHROUD_CLASS)) do
		if (!IsValid(ent) or mine[ent:EntIndex()]) then continue end

		if (!ent:GetNoDraw()) then
			ent:SetNoDraw(true)
			ix.cinematic.view.shrouded[ent] = true
		end
	end
end)

local MAX_TERMINAL_CHANNELS = 16
local TERMINAL_LOAD_TIMEOUT = 5
local TERMINAL_PLAYBACK_LIMIT = 60
local DEFAULT_3D_DISTANCE = 200

ix.cinematic.view.terminalAudio = ix.cinematic.view.terminalAudio or {}

local function SweepTerminalAudio(now, cancelID)
	local active = ix.cinematic.view.terminalAudio
	local count = 0
	for entry in pairs(active) do
		local cancelled = cancelID and entry.id == cancelID
		local channel = entry.channel
		if (!channel) then
			if (cancelled) then entry.id = nil end
			count = count + 1
		elseif (cancelled or now >= entry.expires or !IsValid(channel) or channel:GetState() == GMOD_CHANNEL_STOPPED) then
			active[entry] = nil
			if (IsValid(channel)) then channel:Stop() end
		else
			count = count + 1
		end
	end

	return count
end

hook.Add("Think", "ixCineTerminalAudio", function()
	if (next(ix.cinematic.view.terminalAudio)) then
		SweepTerminalAudio(SysTime())
	end
end)

netstream.Hook("ixCineTerminalAudio", function(id, path, volume, pitch, level, pos)
	local now = SysTime()
	if (SweepTerminalAudio(now) >= MAX_TERMINAL_CHANNELS) then return end

	local active = ix.cinematic.view.terminalAudio
	local entry = {id = id, expires = now + TERMINAL_LOAD_TIMEOUT}
	active[entry] = true

	sound.PlayFile("sound/"..path, pos and "3d mono noplay" or "noplay", function(channel)
		local loadedAt = SysTime()
		if (!IsValid(channel)) then
			active[entry] = nil
			return
		end

		if (!entry.id or loadedAt >= entry.expires) then
			active[entry] = nil
			channel:Stop()
			return
		end

		local audio = ix.cinematic.audio
		local rate = pitch / audio.DEFAULT_PITCH
		if (pos) then
			channel:SetPos(pos)
			channel:Set3DFadeDistance(DEFAULT_3D_DISTANCE * level / audio.DEFAULT_LEVEL, 0)
		end

		channel:SetVolume(volume)
		channel:SetPlaybackRate(rate)
		entry.channel = channel
		entry.expires = loadedAt + TERMINAL_PLAYBACK_LIMIT
		channel:Play()
	end)
end)

netstream.Hook("ixCineSceneStop", function(_, terminalAudioID)
	ix.cinematic.view.Stop()
	if (terminalAudioID) then
		SweepTerminalAudio(SysTime(), terminalAudioID)
	end
end)

netstream.Hook("ixCineAudioPlay", function(path, volume, pitch, caption)
	local ply = LocalPlayer()
	if (!IsValid(ply) or !isstring(path)) then return end

	if (caption) then
		local session = ix.cinematic.view.session
		if (!session or caption.scene != session.timeline.uniqueID or !file.Exists("sound/"..path, "GAME")) then
			return
		end
	end

	ply:EmitSound(path, 0, tonumber(pitch) or 100, tonumber(volume) or 1, CHAN_STATIC)

	if (caption and ix.subtitles and ix.subtitles.Add) then
		caption.text = (caption.text or ""):gsub("&", "&&")
		caption.sound = path
		caption.source = ix.cinematic.view.VOICE_SOURCE
		ix.subtitles.Add(caption)
	end
end)

netstream.Hook("ixCineAudioStop", function(paths, sceneID)
	local ply = LocalPlayer()
	if (!IsValid(ply)) then return end

	local session = ix.cinematic.view.session
	if (sceneID and session and session.timeline.uniqueID == sceneID and ix.subtitles and ix.subtitles.Clear) then
		ix.subtitles.Clear(ix.cinematic.view.VOICE_SOURCE)
	end

	for _, path in ipairs(paths or {}) do
		if (isstring(path)) then
			ply:StopSound(path)
		end
	end
end)
