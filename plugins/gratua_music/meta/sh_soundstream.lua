local SOUNDSTREAM = ix.meta.Soundstream or {}
SOUNDSTREAM.__index = SOUNDSTREAM
SOUNDSTREAM.id = ""

local NET = "ixSoundstream"

SOUNDSTREAM.duckAttack = ix.music.DUCK_ATTACK
SOUNDSTREAM.duckRelease = ix.music.DUCK_RELEASE
local SILENCE_EPSILON = 0.001
local DRIFT_THRESHOLD = 0.05

function SOUNDSTREAM:__tostring()
	return "soundstream["..self.id.."]"
end

function SOUNDSTREAM:__eq(other)
	return self:GetID() == other:GetID()
end

function SOUNDSTREAM:GetID()
	return self.id
end

function ix.music.GetStream(id)
	return ix.music.streams[id or "main"]
end

function SOUNDSTREAM:SetDuck(id, amount)
	self.ducks = self.ducks or {}
	amount = math.Clamp(tonumber(amount) or 0, 0, 1)
	self.ducks[id] = amount > 0 and amount or nil
end

function SOUNDSTREAM:GetDuck()
	return self.duck or 0
end

function ix.music.CreateStream(id)
	id = id or "main"

	local existing = ix.music.streams[id]

	if (existing) then
		return existing
	end

	local stream = setmetatable({
		id = id,
		voices = {},
		playlist = {},
		playlistIndex = 0,
		playlistOpts = {},
		masterVolume = 1,
		ducks = {},
		duck = 0
	}, SOUNDSTREAM)

	ix.music.streams[id] = stream

	return stream
end

if (CLIENT) then
	local function ResolvePath(path)
		if (path:sub(1, 6) != "sound/") then
			return "sound/"..path
		end

		return path
	end

	function SOUNDSTREAM:_FrontVoice()
		for i = #self.voices, 1, -1 do
			if (!self.voices[i].bStopping) then
				return self.voices[i]
			end
		end
	end

	function SOUNDSTREAM:_LeadChannel(voice)
		if (!voice) then return end

		local cr = voice.channels[voice.leadName]

		return cr and cr.channel
	end

	function SOUNDSTREAM:GetSecondsPerBeat()
		local front = self:_FrontVoice()
		local comp = front and front.data

		if (!comp or !comp.bpm or comp.bpm <= 0) then return end

		return 60 / comp.bpm
	end

	function SOUNDSTREAM:GetNextBeatTime(t, bBar)
		local spb = self:GetSecondsPerBeat()

		if (!spb) then return t end

		local comp = self:_FrontVoice().data
		local stride = spb * (bBar and (comp.beatsPerBar or 4) or 1)
		local offset = comp.beatOffset or 0
		local n = math.floor((t - offset) / stride + 0.0001) + 1

		return offset + n * stride
	end

	local function SetFade(target, duration, current)
		if (!duration or duration <= 0) then
			return target, nil
		end

		return current, math.abs(target - current) / duration
	end

	function SOUNDSTREAM:_SetLayerFade(cr, target, duration)
		cr.layerTarget = target
		cr.layerVol, cr.layerRate = SetFade(target, duration, cr.layerVol)
	end

	function SOUNDSTREAM:_StartVoice(comp, opts)
		opts = opts or {}

		local voice = {
			data = comp,
			channels = {},
			leadName = comp.layers[1].name,
			baseVolume = comp.volume or 1,
			userVol = opts.volume or 1,
			userTarget = opts.volume or 1,
			userRate = nil,
			masterVol = 1,
			masterTarget = 1,
			masterRate = nil,
			gainMain = 1,
			gainAlt = 0,
			loop = (opts.loop == nil) and comp.loop or opts.loop,
			loopStart = comp.loopStart,
			loopEnd = comp.loopEnd,
			section = nil,
			startTime = opts.startTime or 0,
			bReady = false,
			bStopping = false,
			bPlaylist = false,
			bLoopDirty = true,
			layerCount = #comp.layers,
			pendingLoads = #comp.layers,
			fileFadeOut = opts.fileFadeOut,
			onReady = opts.onReady
		}

		if (opts.fadeIn and opts.fadeIn > 0) then
			voice.masterVol = 0
			voice.masterRate = 1 / opts.fadeIn
		end

		local sectionXf

		if (opts.section and comp.sections and comp.sections[opts.section]) then
			local sec = comp.sections[opts.section]

			voice.section = opts.section
			voice.loopStart = sec.start
			voice.loopEnd = sec.finish
			sectionXf = sec.loopCrossfade

			if (opts.startTime == nil) then
				voice.startTime = sec.start
			end

			if (sec.loop != nil) then
				voice.loop = sec.loop
			end
		end

		voice.loopXf = opts.loopCrossfade or opts.loopFade or sectionXf or comp.loopCrossfade or 0

		local anySectionXf = (comp.loopCrossfade or 0) > 0

		if (comp.sections) then
			for _, s in pairs(comp.sections) do
				if ((s.loopCrossfade or 0) > 0) then
					anySectionXf = true
					break
				end
			end
		end

		local doubleBuffer = voice.loopXf > 0 or anySectionXf or (opts.doubleBuffer == true)

		if (doubleBuffer) then
			voice.pendingLoads = #comp.layers * 2
		end

		local needsSeek = #comp.layers > 1
			or voice.loop
			or comp.sections != nil
			or comp.bpm != nil
			or comp.loopStart != nil
			or comp.loopEnd != nil
			or (voice.startTime and voice.startTime > 0)
		local flags = needsSeek and "noblock noplay" or "noplay"

		if (voice.fileFadeOut != nil) then
			self.pendingFile = voice
		end

		for _, layer in ipairs(comp.layers) do
			local lvol = layer.volume

			if (opts.layers and opts.layers[layer.name] != nil) then
				lvol = opts.layers[layer.name]
			end

			local cr = {
				name = layer.name,
				channel = nil,
				alt = nil,
				layerVol = lvol,
				layerTarget = lvol,
				layerRate = nil
			}

			voice.channels[layer.name] = cr

			local function LoadChannel(field)
				sound.PlayFile(ResolvePath(layer.path), flags, function(channel, errId, errName)
					if (voice.bFreed) then
						if (IsValid(channel)) then
							channel:Stop()
						end

						return
					end

					voice.pendingLoads = voice.pendingLoads - 1

					if (!IsValid(channel)) then
						ErrorNoHalt(Format("[music] failed to load '%s': %s (%s)\n",
							layer.path, tostring(errName), tostring(errId)))
					else
						channel:SetVolume(0)
						cr[field] = channel
					end

					self:_TryStartVoice(voice)
				end)
			end

			LoadChannel("channel")

			if (doubleBuffer) then
				LoadChannel("alt")
			end
		end

		if (voice.fileFadeOut == nil) then
			self.voices[#self.voices + 1] = voice
		end

		return voice
	end

	function SOUNDSTREAM:_ActivateFile(voice)
		local channel = self:_LeadChannel(voice)

		if (!IsValid(channel)) then
			self:_FreeVoice(voice)
			return false
		end

		local length = channel:GetLength()
		if (length > 0 and voice.startTime >= length) then
			if (!voice.loop) then
				self:_FreeVoice(voice)
				return false
			end

			voice.startTime = voice.startTime % length
		end

		self.pendingFile = nil
		self:_Claim()
		self.scheduled = nil
		self:_FadeOutCurrent(voice.fileFadeOut)
		self.voices[#self.voices + 1] = voice

		return true
	end

	function SOUNDSTREAM:_TryStartVoice(voice)
		if (voice.bReady or voice.bFreed or voice.pendingLoads > 0) then return end
		if (voice.fileFadeOut != nil and !self:_ActivateFile(voice)) then return end

		voice.bReady = true

		local startT = voice.startTime or 0
		local loopStart = voice.loopStart or 0

		for _, cr in pairs(voice.channels) do
			if (IsValid(cr.channel)) then
				if (startT > 0) then
					cr.channel:SetTime(startT, true)
				end

				cr.channel:Play()
			end

			if (IsValid(cr.alt)) then
				cr.alt:SetTime(loopStart, true)
				cr.alt:Play()
			end
		end

		if (voice.onReady) then
			local cb = voice.onReady
			voice.onReady = nil
			cb()
		end
	end

	function SOUNDSTREAM:_FreeVoice(voice)
		if (voice.bFreed) then return end

		voice.bFreed = true

		if (self.pendingFile == voice) then
			self.pendingFile = nil
		end

		for _, cr in pairs(voice.channels) do
			if (IsValid(cr.channel)) then
				cr.channel:Stop()
			end

			if (IsValid(cr.alt)) then
				cr.alt:Stop()
			end

			cr.channel = nil
			cr.alt = nil
		end

		for i = #self.voices, 1, -1 do
			if (self.voices[i] == voice) then
				table.remove(self.voices, i)
				break
			end
		end
	end

	function SOUNDSTREAM:_ResumeVoice(voice)
		for _, cr in pairs(voice.channels) do
			if (IsValid(cr.channel) and cr.channel:GetState() == GMOD_CHANNEL_STOPPED) then
				cr.channel:Play()
			end

			if (IsValid(cr.alt) and cr.alt:GetState() == GMOD_CHANNEL_STOPPED) then
				cr.alt:Play()
			end
		end
	end

	function SOUNDSTREAM:_FadeOutVoice(voice, fade)
		voice.bStopping = true

		if (!fade or fade <= 0) then
			self:_FreeVoice(voice)
		else
			voice.masterTarget = 0
			voice.masterRate = voice.masterVol / fade

			if (voice.masterRate <= 0) then
				self:_FreeVoice(voice)
			end
		end
	end

	function SOUNDSTREAM:_FadeOutCurrent(fade)
		local current = {}

		for _, v in ipairs(self.voices) do
			if (!v.bStopping) then
				current[#current + 1] = v
			end
		end

		for _, v in ipairs(current) do
			self:_FadeOutVoice(v, fade)
		end
	end

	local function Resolve(compID)
		return ix.music:GetComposition(compID)
			or ix.music:RegisterComposition(compID, {
				layers = {
					{
						name = "main",
						path = compID
					}
				}
			})
	end

	function SOUNDSTREAM:_LayerMix(voice)
		local mix = {}

		for name, cr in pairs(voice.channels) do
			mix[name] = cr.layerTarget
		end

		return mix
	end

	function SOUNDSTREAM:_CrossfadeTo(comp, opts)
		opts = opts or {}

		local fadeIn = opts.fadeIn or 2
		local fadeOut = opts.fadeOut or fadeIn

		local previous = {}

		for _, v in ipairs(self.voices) do
			if (!v.bStopping) then
				previous[#previous + 1] = v
			end
		end

		return self:_StartVoice(comp, {
			fadeIn = fadeIn,
			volume = opts.volume,
			layers = opts.layers,
			loop = opts.loop,
			section = opts.section,
			startTime = opts.startTime,
			loopCrossfade = opts.loopCrossfade or opts.loopFade,
			doubleBuffer = opts.doubleBuffer,
			onReady = function()
				for _, v in ipairs(previous) do
					if (!v.bFreed) then
						self:_FadeOutVoice(v, fadeOut)
					end
				end
			end
		})
	end

	function SOUNDSTREAM:_CancelPendingFile()
		if (self.pendingFile) then
			self:_FreeVoice(self.pendingFile)
		end
	end

	function SOUNDSTREAM:Play(compID, opts)
		opts = opts or {}
		self:_CancelPendingFile()

		local fade = opts.fade
		local fadeIn = opts.fadeIn or fade or 0
		local fadeOut = opts.bImmediate and 0 or (opts.crossfade or fade or 0)

		if (opts.bFile) then
			local track = {
				id = compID,
				layers = {{name = "main", path = compID, volume = 1}}
			}

			return self:_StartVoice(
				track,
				{
					fadeIn = fadeIn,
					fileFadeOut = fadeOut,
					volume = opts.volume,
					loop = opts.loop != false,
					startTime = opts.startTime
				}
			)
		end

		self:_Claim()
		local comp = Resolve(compID)
		self.scheduled = nil
		self:_FadeOutCurrent(fadeOut)

		return self:_StartVoice(comp, {
			fadeIn = fadeIn,
			volume = opts.volume,
			layers = opts.layers,
			loop = opts.loop,
			section = opts.section,
			startTime = opts.startTime,
			loopCrossfade = opts.loopCrossfade or opts.loopFade,
			doubleBuffer = opts.doubleBuffer
		})
	end

	function SOUNDSTREAM:BlendTo(compID, opts)
		opts = opts or {}
		self:_CancelPendingFile()

		self:_Claim()

		local comp = Resolve(compID)
		local fade = opts.fade or opts.fadeIn or 2

		local doBlend = function(stream)
			stream:_CrossfadeTo(comp, {
				fadeIn = fade,
				fadeOut = opts.fadeOut or fade,
				volume = opts.volume,
				layers = opts.layers,
				loop = opts.loop,
				section = opts.section,
				startTime = opts.startTime,
				loopCrossfade = opts.loopCrossfade or opts.loopFade,
				doubleBuffer = opts.doubleBuffer
			})
		end

		if ((opts.onBeat or opts.onBar) and self:GetSecondsPerBeat() and self:_FrontVoice()) then
			self:_ScheduleBeat(doBlend, opts.onBar)
		else
			doBlend(self)
		end
	end

	function SOUNDSTREAM:Stop(fade)
		self:_CancelPendingFile()
		self.scheduled = nil
		self:ClearPlaylist()
		self:_FadeOutCurrent(fade or 0)

		if (!self.directorDriving) then
			self.manualOwned = true
			self.manualHoldUntil = RealTime() + (fade or 0)
		end
	end

	function SOUNDSTREAM:SetLayerVolume(name, volume, fade)
		self:_Claim()

		local front = self:_FrontVoice()

		if (!front) then return end

		local cr = front.channels[name]

		if (!cr) then return end

		self:_SetLayerFade(cr, volume, fade or 0)
	end

	function SOUNDSTREAM:SetVoiceVolume(volume, fade)
		self:_Claim()

		local front = self:_FrontVoice()

		if (!front) then return end

		volume = volume or 1
		front.userTarget = volume

		if (!fade or fade <= 0) then
			front.userVol = volume
			front.userRate = nil
		else
			front.userRate = math.abs(volume - front.userVol) / fade
		end
	end

	function SOUNDSTREAM:SetLoopRegion(startT, endT)
		local front = self:_FrontVoice()

		if (!front) then return end

		front.loopStart = startT
		front.loopEnd = endT
		front.loop = true
		front.bLoopDirty = true
	end

	function SOUNDSTREAM:_ScheduleBeat(action, bBar)
		self.scheduled = {
			action = action,
			mode = "beat",
			bBar = bBar,
			fireTime = nil
		}
	end

	function SOUNDSTREAM:_ScheduleLoop(action)
		self.scheduled = {
			action = action,
			mode = "loop",
			fireTime = nil
		}
	end

	function SOUNDSTREAM:QueueSection(sectionName, opts)
		opts = opts or {}

		self:_Claim()

		local front = self:_FrontVoice()

		if (!front) then return end

		local sec = front.data.sections and front.data.sections[sectionName]

		if (!sec) then return end

		local fade = opts.crossfade or opts.fade or opts.fadeIn or opts.fadeOut
		local switch

		if (fade and fade > 0) then
			switch = function(stream)
				local f = stream:_FrontVoice()
				if (!f) then return end

				stream:_CrossfadeTo(f.data, {
					fadeIn = opts.fadeIn or opts.fade or opts.crossfade or fade,
					fadeOut = opts.fadeOut or opts.fade or opts.crossfade or fade,
					section = sectionName,
					layers = stream:_LayerMix(f),
					loopCrossfade = opts.loopCrossfade or opts.loopFade
				})
			end
		else
			switch = function(stream)
				local f = stream:_FrontVoice()
				if (!f) then return end

				local s = f.data.sections and f.data.sections[sectionName]
				if (!s) then return end

				f.section = sectionName
				f.loopStart = s.start
				f.loopEnd = s.finish
				f.loop = (s.loop == nil) and true or s.loop
				f.loopXf = opts.loopCrossfade or opts.loopFade or s.loopCrossfade or f.data.loopCrossfade or 0
				f.bLoopDirty = true
				f.bSeaming = nil
				f.gainMain = 1
				f.gainAlt = 0

				for _, cr in pairs(f.channels) do
					if (IsValid(cr.channel)) then
						cr.channel:SetTime(s.start, true)
					end

					if (IsValid(cr.alt)) then
						cr.alt:SetTime(s.start, true)
					end
				end
			end
		end

		if (opts.immediate) then
			switch(self)
		elseif ((opts.onBeat or opts.onBar) and self:GetSecondsPerBeat()) then
			self:_ScheduleBeat(switch, opts.onBar)
		else
			self:_ScheduleLoop(switch)
		end
	end

	local function ToEntry(entry)
		return isstring(entry) and {id = entry} or entry
	end

	function SOUNDSTREAM:SetPlaylist(list, opts)
		self:_CancelPendingFile()
		self:_Claim()

		self.playlist = {}

		for _, entry in ipairs(list or {}) do
			self.playlist[#self.playlist + 1] = ToEntry(entry)
		end

		self.playlistOpts = opts or {}
		self.playlistIndex = 0

		if (self.playlistOpts.autoStart != false) then
			self:Next()
		end
	end

	function SOUNDSTREAM:Enqueue(entry)
		self.playlist = self.playlist or {}
		self.playlist[#self.playlist + 1] = ToEntry(entry)
	end

	function SOUNDSTREAM:ClearPlaylist()
		self.playlist = {}
		self.playlistIndex = 0
	end

	function SOUNDSTREAM:Next()
		self:_Claim()

		self.playlistIndex = (self.playlistIndex or 0) + 1

		local entry = self.playlist[self.playlistIndex]

		if (!entry) then
			if (self.playlistOpts and self.playlistOpts.loop and #self.playlist > 0) then
				self.playlistIndex = 1
				entry = self.playlist[1]
			else
				return
			end
		end

		local o = entry.opts and table.Copy(entry.opts) or {}

		if (o.loop == nil) then
			o.loop = false
		end

		if (self.playlistOpts and self.playlistOpts.crossfade and o.fade == nil) then
			o.fade = self.playlistOpts.crossfade
		end

		if (o.blend == false) then
			self:Play(entry.id, o)
		else
			self:BlendTo(entry.id, o)
		end

		local front = self:_FrontVoice()

		if (front) then
			front.bPlaylist = true
		end
	end

	function SOUNDSTREAM:Repair()
		local freed = 0

		for i = #self.voices, 1, -1 do
			local voice = self.voices[i]

			if (voice.bReady and !voice.bStopping) then
				local bAny = false

				for _, cr in pairs(voice.channels) do
					if (IsValid(cr.channel) or IsValid(cr.alt)) then
						bAny = true

						break
					end
				end

				if (!bAny) then
					self:_FreeVoice(voice)

					freed = freed + 1
				end
			end
		end

		return freed
	end

	function SOUNDSTREAM:IsPlaying()
		return self:_FrontVoice() != nil
	end

	function SOUNDSTREAM:_Claim()
		if (self.directorDriving) then return end

		self.manualOwned = true
		self.manualHoldUntil = nil
	end

	function SOUNDSTREAM:IsManualActive()
		if (self.pendingFile) then return true end
		if (!self.manualOwned) then return false end

		if ((self.manualHoldUntil or 0) > RealTime()) then return true end

		return self:IsPlaying()
	end

	function SOUNDSTREAM:GetComposition()
		local front = self:_FrontVoice()

		return front and front.data
	end

	function SOUNDSTREAM:GetSection()
		local front = self:_FrontVoice()

		return front and front.section
	end

	function SOUNDSTREAM:GetTime()
		local lead = self:_LeadChannel(self:_FrontVoice())

		return IsValid(lead) and lead:GetTime() or 0
	end

	function SOUNDSTREAM:GetLength()
		local front = self:_FrontVoice()

		if (!front) then return 0 end

		if (front.loopEnd) then
			return front.loopEnd
		end

		local lead = self:_LeadChannel(front)

		return IsValid(lead) and lead:GetLength() or 0
	end

	function SOUNDSTREAM:_NetCommand(command, p)
		p = p or {}

		if (command == "play") then
			self:Play(p.id, p.opts)
		elseif (command == "blend") then
			self:BlendTo(p.id, p.opts)
		elseif (command == "stop") then
			self:Stop(p.fade)
		elseif (command == "layer") then
			self:SetLayerVolume(p.name, p.volume, p.fade)
		elseif (command == "section") then
			self:QueueSection(p.name, p.opts)
		elseif (command == "playlist") then
			self:SetPlaylist(p.list, p.opts)
		elseif (command == "enqueue") then
			self:Enqueue(p.entry)
		elseif (command == "next") then
			self:Next()
		elseif (command == "master") then
			self.masterVolume = p.volume or 1
		end
	end

	function SOUNDSTREAM:_UpdatePlaylist()
		local front = self:_FrontVoice()

		if (!front or !front.bPlaylist or front.bAdvanced or front.loop) then return end

		local lead = self:_LeadChannel(front)

		if (!IsValid(lead)) then return end

		local length = front.loopEnd or lead:GetLength()

		if (!length or length <= 0) then return end

		local crossfade = (self.playlistOpts and self.playlistOpts.crossfade) or 2

		if (lead:GetTime() >= length - crossfade) then
			front.bAdvanced = true
			self:Next()
		end
	end

	function SOUNDSTREAM:_Update(dt)
		self.duck = ix.music.DuckStep(self.duck, ix.music.DuckMix(self.ducks),
			self.duckAttack, self.duckRelease, dt)

		local voices = self.voices

		if (#voices == 0) then return end

		local front = self:_FrontVoice()
		local frontLead = self:_LeadChannel(front)
		local frontTime = IsValid(frontLead) and frontLead:GetTime() or nil

		if (self.scheduled and front and front.bReady and frontTime) then
			local sc = self.scheduled

			if (sc.fireTime == nil) then
				if (sc.mode == "loop") then
					local lead = self:_LeadChannel(front)
					local endT = front.loopEnd

					if (!endT and IsValid(lead)) then
						local len = lead:GetLength()

						if (len and len > 0) then
							endT = len
						end
					end

					sc.fireTime = endT
				else
					sc.fireTime = self:GetNextBeatTime(frontTime, sc.bBar)
				end
			end

			if (sc.fireTime) then
				local crossed = frontTime >= sc.fireTime

				if (self.lastFrontTime and frontTime + 0.0005 < self.lastFrontTime) then
					crossed = true
				end

				if (crossed) then
					self.scheduled = nil
					sc.action(self)
				end
			end
		end

		self.lastFrontTime = frontTime

		for i = #voices, 1, -1 do
			local voice = voices[i]

			if (voice.bReady and voice.masterRate) then
				voice.masterVol = math.Approach(voice.masterVol, voice.masterTarget, voice.masterRate * dt)

				if (voice.masterVol == voice.masterTarget) then
					voice.masterRate = nil
				end
			end

			if (voice.bReady and voice.userRate) then
				voice.userVol = math.Approach(voice.userVol, voice.userTarget, voice.userRate * dt)

				if (voice.userVol == voice.userTarget) then
					voice.userRate = nil
				end
			end

			local doubleBuffer = voice.loopXf and voice.loopXf > 0
			local manualLoop = voice.loop
				and (doubleBuffer or voice.loopStart != nil or voice.loopEnd != nil or voice.layerCount > 1)

			if (voice.bLoopDirty) then
				for _, cr in pairs(voice.channels) do
					if (IsValid(cr.channel)) then
						cr.channel:EnableLooping(voice.loop and !manualLoop)
					end

					if (IsValid(cr.alt)) then
						cr.alt:EnableLooping(false)
					end
				end

				voice.bLoopDirty = nil
			end

			local lead = self:_LeadChannel(voice)
			local leadValid = IsValid(lead)
			local leadTime = leadValid and lead:GetTime() or 0
			local leadCr = voice.channels[voice.leadName]
			local leadAlt = leadCr and leadCr.alt

			local bSwap = false

			if (doubleBuffer and voice.loop and voice.bReady and leadValid) then
				local endT = voice.loopEnd or lead:GetLength()
				local startT = voice.loopStart or 0

				if (endT and endT > startT) then
					local xf = math.min(voice.loopXf, (endT - startT) * 0.5)
					local seamStart = endT - xf

					if (!voice.bSeaming and leadTime >= seamStart) then
						voice.bSeaming = true

						for _, cr in pairs(voice.channels) do
							if (IsValid(cr.alt)) then
								cr.alt:SetTime(startT, true)
								cr.alt:Play()
							end
						end
					end

					if (voice.bSeaming) then
						if (leadTime >= endT) then
							voice.gainMain = 0
							voice.gainAlt = 1
							bSwap = true
						else
							local endT = voice.loopEnd or lead:GetLength()

							local progress = (leadTime - seamStart) / xf
							voice.gainMain, voice.gainAlt = ix.director.SeamGains(progress)
						end
					else
						voice.gainMain = 1
						voice.gainAlt = 0
					end
				end
			end

			for _, cr in pairs(voice.channels) do
				if (voice.bReady and cr.layerRate) then
					cr.layerVol = math.Approach(cr.layerVol, cr.layerTarget, cr.layerRate * dt)

					if (cr.layerVol == cr.layerTarget) then
						cr.layerRate = nil
					end
				end

				local base = self.masterVolume * voice.masterVol * voice.userVol * cr.layerVol *
					voice.baseVolume * (1 - self.duck)

				if (IsValid(cr.channel)) then
					if (leadValid and cr.channel != lead
						and math.abs(cr.channel:GetTime() - leadTime) > DRIFT_THRESHOLD) then
						cr.channel:SetTime(leadTime, true)
					end

					cr.channel:SetVolume(math.max(0, base * voice.gainMain))
				end

				if (IsValid(cr.alt)) then
					if (voice.bSeaming and IsValid(leadAlt) and cr.alt != leadAlt
						and math.abs(cr.alt:GetTime() - leadAlt:GetTime()) > DRIFT_THRESHOLD) then
						cr.alt:SetTime(leadAlt:GetTime(), true)
					end

					cr.alt:SetVolume(math.max(0, base * voice.gainAlt))
				end
			end

			if (bSwap) then
				for _, cr in pairs(voice.channels) do
					cr.channel, cr.alt = cr.alt, cr.channel
				end

				voice.bSeaming = false
				voice.gainMain = 1
				voice.gainAlt = 0
			end

			local freed = false
			local endT = leadValid and (voice.loopEnd or lead:GetLength()) or nil
			local playback = leadValid
				and ix.music.ClassifyPlayback(lead:GetState() == GMOD_CHANNEL_STOPPED, leadTime, endT)
				or "playing"

			if (playback != "interrupted") then
				voice.resumeTries = nil
			elseif (voice.bReady and !voice.bStopping
				and (voice.nextResume or 0) <= RealTime()) then
				voice.resumeTries = (voice.resumeTries or 0) + 1

				if (ix.music.ShouldAbandon(voice.resumeTries)) then
					self:_FreeVoice(voice)

					freed = true
				else
					voice.nextResume = RealTime() + ix.music.RESUME_INTERVAL

					self:_ResumeVoice(voice)
				end
			end

			if (freed or (doubleBuffer and voice.loop)) then
			elseif (manualLoop and leadValid) then
				if (endT and endT > 0 and leadTime >= endT) then
					local startT = voice.loopStart or 0

					for _, cr in pairs(voice.channels) do
						if (IsValid(cr.channel)) then
							cr.channel:SetTime(startT, true)
						end
					end
				end
			elseif (!voice.loop and !voice.bStopping and voice.bReady and leadValid) then
				if (playback == "ended") then
					self:_FreeVoice(voice)
					freed = true
				end
			end

			if (!freed and voice.bStopping and voice.masterVol <= SILENCE_EPSILON) then
				self:_FreeVoice(voice)
			end
		end

		self:_UpdatePlaylist()
	end

	hook.Add("Think", "ixSoundstream.Update", function()
		local dt = FrameTime()

		for _, stream in pairs(ix.music.streams) do
			stream:_Update(dt)
		end
	end)

	netstream.Hook(NET, function(id, command, payload)
		local stream = ix.music.streams[id] or ix.music.CreateStream(id)

		stream:_NetCommand(command, payload)
	end)
end

if (SERVER) then
	function SOUNDSTREAM:Broadcast(command, payload, recipients)
		netstream.Start(recipients or player.GetAll(), NET, self.id, command, payload)
	end

	function SOUNDSTREAM:Play(compID, opts, recipients)
		opts = opts or {}

		self.current = {
			kind = "play",
			id = compID,
			opts = table.Copy(opts),
			startedAt = CurTime()
		}

		self.layerState = nil
		self.playlistState = nil

		self:Broadcast("play", {id = compID, opts = opts}, recipients)
	end

	function SOUNDSTREAM:Override(compID, opts, recipients)
		opts = opts or {}
		opts.bImmediate = true

		self:Play(compID, opts, recipients)
	end

	function SOUNDSTREAM:BlendTo(compID, opts, recipients)
		opts = opts or {}

		self.current = {
			kind = "blend",
			id = compID,
			opts = table.Copy(opts),
			startedAt = CurTime()
		}

		self.playlistState = nil

		self:Broadcast("blend", {id = compID, opts = opts}, recipients)
	end

	function SOUNDSTREAM:Stop(fade, recipients)
		self.current = nil
		self.layerState = nil
		self.playlistState = nil

		self:Broadcast("stop", {fade = fade}, recipients)
	end

	function SOUNDSTREAM:SetLayerVolume(name, volume, fade, recipients)
		self.layerState = self.layerState or {}
		self.layerState[name] = volume

		self:Broadcast("layer", {name = name, volume = volume, fade = fade}, recipients)
	end

	function SOUNDSTREAM:QueueSection(name, opts, recipients)
		if (self.current) then
			self.current.section = name
			self.current.opts.section = name
		end

		self:Broadcast("section", {name = name, opts = opts}, recipients)
	end

	function SOUNDSTREAM:SetPlaylist(list, opts, recipients)
		self.current = nil
		self.layerState = nil
		self.playlistState = {
			list = list,
			opts = opts,
			startedAt = CurTime()
		}

		self:Broadcast("playlist", {list = list, opts = opts}, recipients)
	end

	function SOUNDSTREAM:Enqueue(entry, recipients)
		if (self.playlistState) then
			self.playlistState.list[#self.playlistState.list + 1] = entry
		end

		self:Broadcast("enqueue", {entry = entry}, recipients)
	end

	function SOUNDSTREAM:Next(recipients)
		self:Broadcast("next", {}, recipients)
	end

	function SOUNDSTREAM:SetMasterVolume(volume, recipients)
		self.masterVolume = volume

		self:Broadcast("master", {volume = volume}, recipients)
	end

	function SOUNDSTREAM:ResyncTo(client)
		if (self.playlistState) then
			netstream.Start(client, NET, self.id, "playlist", {
				list = self.playlistState.list,
				opts = self.playlistState.opts
			})
		elseif (self.current) then
			local opts = table.Copy(self.current.opts)

			local offset = (opts.startTime or 0) + (CurTime() - self.current.startedAt)

			local comp = !opts.bFile and ix.music:GetComposition(self.current.id) or nil

			if (comp and comp.loop != false) then
				local sec = opts.section and comp.sections and comp.sections[opts.section]
				local lo = sec and sec.start or comp.loopStart or 0
				local hi = sec and sec.finish or comp.loopEnd

				if (!hi) then
					local lead = comp.layers[1]
					local dur = lead and SoundDuration(lead.path) or 0
					hi = dur > 0 and dur or nil
				end

				if (hi and hi > lo) then
					offset = lo + ((offset - lo) % (hi - lo))
				end
			end

			opts.startTime = offset

			netstream.Start(client, NET, self.id, self.current.kind == "blend" and "blend" or "play", {
				id = self.current.id,
				opts = opts
			})
		end

		if (self.layerState) then
			for name, volume in pairs(self.layerState) do
				netstream.Start(client, NET, self.id, "layer", {name = name, volume = volume})
			end
		end

		if (self.masterVolume and self.masterVolume != 1) then
			netstream.Start(client, NET, self.id, "master", {volume = self.masterVolume})
		end
	end

	function SOUNDSTREAM:PlaySound(soundPath, soundDuration, initialCallback, soundCallback, bLoop, fadeInTime, volume, fadeOutTime)
		if (initialCallback) then
			initialCallback()
		end

		if (GetNetVar("muteSound", false)) then
			SetNetVar("muteSound", false)
		end

		self:Play(soundPath, {
			fadeIn = fadeInTime or 0,
			crossfade = 1,
			volume = volume or 1,
			loop = false
		})

		if (timer.Exists("ixSoundstream."..self.id)) then
			timer.Remove("ixSoundstream."..self.id)
		end

		soundDuration = soundDuration or SoundDuration(soundPath)

		if (soundDuration and soundDuration > 0) then
			local fadeOut = fadeOutTime or fadeInTime or 0

			timer.Create("ixSoundstream."..self.id, math.max(soundDuration - fadeOut, 0.01), 1, function()
				local bPreventLoop = self:OnSoundEnd(soundCallback)

				if (bLoop and !bPreventLoop) then
					self:PlaySound(soundPath, soundDuration, nil, soundCallback, bLoop, fadeOut, volume, fadeOutTime)
				else
					self:Stop(fadeOut)
				end
			end)
		end
	end

	function SOUNDSTREAM:StopSound(fade)
		if (timer.Exists("ixSoundstream."..self.id)) then
			timer.Remove("ixSoundstream."..self.id)
		end

		self:Stop(fade)

		if (GetNetVar("muteSound", false)) then
			SetNetVar("muteSound", false)
		end
	end

	function SOUNDSTREAM:OnSoundEnd(callback)
		if (callback) then
			return callback()
		end
	end

	netstream.Hook("ixSoundstreamRequest", function(client)
		if ((client.ixSoundstreamResync or 0) > RealTime()) then return end

		client.ixSoundstreamResync = RealTime() + 5

		for _, stream in pairs(ix.music.streams) do
			stream:ResyncTo(client)
		end
	end)
end

ix.meta.Soundstream = SOUNDSTREAM
