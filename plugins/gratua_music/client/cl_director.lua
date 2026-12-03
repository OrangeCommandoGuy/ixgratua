ix.music = ix.music or {}
ix.director = ix.director or {}

ix.director.active = ix.director.active or nil

local state = {
	tier = nil,
	target = nil,
	rot = {},
	lastHealth = nil,
	lastFightAt = 0,
	lastThreatAt = 0,
	suppressed = false,
	advanced = false
}

ix.director.state = state

local function Drive(stream, method, ...)
	stream.directorDriving = true
	stream[method](stream, ...)
	stream.directorDriving = nil
end

local function ScanThreat(client, tuning)
	local pos = client:GetPos()
	local found = ents.FindInSphere(pos, tuning.tenseRadius)
	local combatSqr = tuning.combatRadius * tuning.combatRadius
	local anyThreat, combatClose = false, false

	for i = 1, #found do
		local entity = found[i]

		if (IsValid(entity) and entity != client) then
			local bThreat = entity.isGratuaNextbot or entity:IsNPC()

			if (bThreat) then
				anyThreat = true

				if (pos:DistToSqr(entity:GetPos()) <= combatSqr) then
					combatClose = true
				end
			end
		end
	end

	return anyThreat, combatClose
end

local function CheckHurt(client, s)
	local health = client:Health()

	if (s.lastHealth == nil) then
		s.lastHealth = health
		return false
	end

	local bHurt = client:Alive() and health < s.lastHealth
	s.lastHealth = health

	return bHurt
end

local function ApplyLayers(stream, comp, target, blend)
	if (!comp or !comp.layers) then return end

	for _, layer in ipairs(comp.layers) do
		local volume = target.layers and target.layers[layer.name]

		if (volume == nil) then
			volume = layer.volume or 1
		end

		Drive(stream, "SetLayerVolume", layer.name, volume, blend)
	end
end

local function ApplyTier(stream, s, def, desiredTier)
	local effTier = ix.director.NearestTier(def, desiredTier)
	local tier = effTier and def.tiers[effTier]

	if (!tier) then
		if (s.target != nil and !stream:IsManualActive()) then
			Drive(stream, "Stop", (def.tuning and def.tuning.blend) or 2)
		end

		s.target = nil
		s.tier = desiredTier

		return
	end

	local target, index = ix.director.PickTarget(tier, s.rot[effTier] or 0)
	s.rot[effTier] = index

	local blend = tier.blend or (def.tuning and def.tuning.blend) or 4
	local cur = s.target

	s.blend = blend
	local comp = ix.music:GetComposition(target.comp)

	local playingComp = stream:IsPlaying() and stream:GetComposition() or nil
	local bSameComp = cur != nil and cur.comp == target.comp
		and playingComp and playingComp.id == target.comp

	stream.manualOwned = false
	stream.manualHoldUntil = nil

	if (bSameComp) then
		if (target.section and target.section != cur.section) then
			local bBeat = comp != nil and comp.bpm != nil and comp.bpm > 0

			Drive(stream, "QueueSection", target.section, {
				onBeat = bBeat,
				immediate = !bBeat,
				loopCrossfade = target.loopCrossfade
			})
		end

		Drive(stream, "SetVoiceVolume", target.volume, blend)
		ApplyLayers(stream, comp, target, blend)
	else
		Drive(stream, "BlendTo", target.comp, {
			fade = (cur == nil) and ((def.tuning and def.tuning.fadeIn) or blend) or blend,
			section = target.section,
			layers = target.layers,
			volume = target.volume,
			loop = target.loop != false,
			loopCrossfade = target.loopCrossfade,
			doubleBuffer = ix.director.PlaylistUsesSeam(def)
		})

		s.lastEstablish = RealTime()
		s.advanced = false
	end

	s.target = target
	s.tier = desiredTier
end

local function Tick()
	local stream = ix.music.Soundstream

	if (!stream) then return end

	stream.directorDriving = nil

	if (!ix.config.Get("musicDirector", true)) then
		if (state.target != nil and !stream:IsManualActive()) then
			Drive(stream, "Stop", 2)
		end

		state.target = nil
		state.tier = nil

		return
	end

	local client = LocalPlayer()

	if (!IsValid(client) or !client:GetCharacter()) then return end

	if (stream:IsManualActive()) then
		state.suppressed = true
		return
	end

	if (state.suppressed) then
		state.suppressed = false
		state.target = nil
		state.tier = nil
	end

	local def = ix.director.active

	if (!def) then return end

	local now = RealTime()
	local tuning = def.tuning or ix.director.DEFAULT_TUNING

	local anyThreat, combatClose = ScanThreat(client, tuning)

	if (anyThreat) then
		state.lastThreatAt = now
	end

	local bHurt = CheckHurt(client, state)
	local bFiring = client:Alive() and client:KeyDown(IN_ATTACK) and IsValid(client:GetActiveWeapon())

	if (bHurt or (combatClose and bFiring)) then
		state.lastFightAt = now
	end

	local tier = ix.director.DecideTier(now, state.lastFightAt, state.lastThreatAt, tuning)

	if (ix.director.ShouldReapply(state, tier, stream:IsPlaying(), stream:GetLength(), stream:GetTime(), now)) then
		state.advanced = true

		ApplyTier(stream, state, def, tier)
	end
end

netstream.Hook("ixMusicActive", function(def)
	ix.director.replied = true
	ix.director.active = def or nil
	state.tier = nil

	if (!ix.director.active) then
		state.target = nil

		local stream = ix.music.Soundstream

		if (stream and !stream:IsManualActive()) then
			Drive(stream, "Stop", 2)
		end
	end
end)

local function Ask()
	ix.director.resyncTries = (ix.director.resyncTries or 0) + 1
	ix.director.resyncAt = RealTime()

	netstream.Start("ixMusicRequest")
end

hook.Add("InitPostEntity", "ixMusicDirectorRequest", function()
	ix.director.replied = nil
	ix.director.resyncTries = 0

	Ask()
end)

local function RepairTick()
	local stream = ix.music.Soundstream

	if (ix.music.ShouldResync(ix.director.replied, ix.director.resyncTries, ix.director.resyncAt, RealTime())) then
		Ask()
	end

	if (!stream) then return end

	local live = ix.music.streams[stream.id or "main"]

	if (live and live != stream) then
		ix.music.Soundstream = live
		stream = live
	end

	if (isfunction(stream.Repair)) then
		stream:Repair()
	end
end

timer.Create("ixMusicRepair", ix.music.REPAIR_INTERVAL, 0, function()
	local bOk, err = pcall(RepairTick)

	if (!bOk) then
		ErrorNoHalt("[music repair] "..tostring(err).."\n")
	end
end)

timer.Create("ixMusicDirector", ix.music.DIRECTOR_INTERVAL, 0, function()
	local bOk, err = pcall(Tick)

	if (!bOk) then
		ErrorNoHalt("[music director] "..tostring(err).."\n")
	end
end)
