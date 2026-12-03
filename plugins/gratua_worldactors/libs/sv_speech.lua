ix.actor = ix.actor or {}

local IsValid = IsValid
local istable = istable
local ipairs = ipairs
local math = math
local player = player
local hook = hook
local CurTime = CurTime

ix.actor.BEAT = 0.25

function ix.actor.ResetSpeech(entity)
	entity.ixSpeech = {}
	entity.ixSounds = {}
	entity.ixNextBeat = nil
end

function ix.actor.HasAudience(entity, range)
	local origin = entity:GetPos()
	local rangeSqr = range * range

	for _, client in player.Iterator() do
		if (!client:Alive()) then continue end
		if (client:GetPos():DistToSqr(origin) <= rangeSqr) then return true end
	end

	return false
end

function ix.actor.Say(entity, entry, cfg)
	local speaker = cfg.label != "" and cfg.label or nil

	if (entry.bSubtitle and istable(ix.subtitles)) then
		local duration = entity:Subtitle(entry.phrase == "" and entry.text or nil, {
			phrase = entry.phrase != "" and entry.phrase or nil,
			speaker = speaker,
			sound = entry.sound,
			bEmit = entry.sound != nil,
			level = entry.level,
			pitch = entry.pitch,
			volume = entry.volume,
			range = cfg.speechRange,
			source = "actor"
		})

		if (duration and duration > 0) then return duration end
	elseif (entry.sound) then
		entity:EmitSound(entry.sound, entry.level, entry.pitch, entry.volume)
	end

	return ix.actor.SpeechHold(entry, istable(ix.subtitles) and ix.subtitles.ReadTime or nil)
end

function ix.actor.Speak(entity, index)
	if (!ix.actor.IsActor(entity) or entity:GetDead()) then return false end

	local cfg = entity.ixConfig
	if (!cfg or #cfg.speeches == 0) then return false end

	local state = entity.ixSpeech or {}
	entity.ixSpeech = state

	index = tonumber(index)

	if (!index or !cfg.speeches[index]) then
		index = ix.actor.Draw(state, #cfg.speeches, math.random)
	end

	local entry = cfg.speeches[index]
	if (!entry) then return false end

	local hold = ix.actor.Say(entity, entry, cfg)

	if (entry.gesture != "") then
		entity:PlayGesture(entry.gesture, {slot = "speech"})
	end

	state.speakUntil = CurTime() + hold
	state.nextSpeech = ix.actor.NextTime(state.speakUntil, cfg.speechEvery, math.random)

	hook.Run("OnActorSpoke", entity, index, entry)

	return true
end

function ix.actor.SpeakTargets(target, scope, index)
	local count = 0

	for _, entity in ipairs(ix.actor.Targets(target, scope)) do
		if (ix.actor.Speak(entity, index)) then
			count = count + 1
		end
	end

	return count
end

function ix.actor.SpeechThink(entity)
	local cfg = entity.ixConfig
	if (!cfg or #cfg.speeches == 0) then return end

	local state = entity.ixSpeech or {}
	entity.ixSpeech = state

	local now = CurTime()

	if (!state.nextSpeech) then
		state.nextSpeech = ix.actor.NextTime(now, cfg.speechEvery, math.random)

		return
	end

	if (!ix.actor.ShouldSpeak(now, state, cfg, ix.actor.HasAudience(entity, cfg.speechRange))) then return end

	if (!ix.actor.RollChance(cfg.speechChance, math.random)) then
		state.nextSpeech = ix.actor.NextTime(now, cfg.speechEvery, math.random)

		return
	end

	ix.actor.Speak(entity)
end

function ix.actor.SoundThink(entity)
	local cfg = entity.ixConfig
	if (!cfg or #cfg.sounds == 0) then return end

	local state = entity.ixSounds or {}
	entity.ixSounds = state

	local now = CurTime()

	for index, entry in ipairs(cfg.sounds) do
		local at = state[index]

		if (!at) then
			state[index] = ix.actor.NextTime(now, entry.every, math.random)
			continue
		end

		if (!ix.actor.ShouldPlaySound(now, at)) then continue end

		state[index] = ix.actor.NextTime(now, entry.every, math.random)

		if (ix.actor.RollChance(entry.chance, math.random)) then
			entity:EmitSound(entry.path, entry.level,
				ix.actor.PitchFrom(entry.pitch, math.random), entry.volume)
		end
	end
end

function ix.actor.PlaySequence(entity, sequence, bGesture, speed)
	if (!ix.actor.IsActor(entity) or entity:GetDead()) then return false end

	sequence = ix.actor.SanitiseSequence(sequence)
	if (sequence == "") then return false end

	speed = ix.actor.Number(speed, 0.05, 10, 1)

	if (bGesture) then
		return entity:PlayGesture(sequence, {slot = "action", speed = speed}) != nil
	end

	local id = entity:LookupSequence(sequence)
	if (!id or id <= 0) then return false end

	entity:ResetSequence(id)
	entity:SetCycle(0)
	entity:SetPlaybackRate(speed)

	return true
end

function ix.actor.PlaySequenceTargets(target, scope, sequence, bGesture, speed)
	local count = 0

	for _, entity in ipairs(ix.actor.Targets(target, scope)) do
		if (ix.actor.PlaySequence(entity, sequence, bGesture, speed)) then
			count = count + 1
		end
	end

	return count
end

function ix.actor.KillTargets(target, scope, attacker)
	local count = 0

	for _, entity in ipairs(ix.actor.Targets(target, scope)) do
		if (ix.actor.Kill(entity, attacker)) then
			count = count + 1
		end
	end

	return count
end

function ix.actor.BindDialogue(target, scope, defID)
	local count = 0

	defID = ix.actor.SanitiseText(defID, ix.actor.MAX_NAME)

	for _, entity in ipairs(ix.actor.Targets(target, scope)) do
		local cfg = entity.ixConfig
		if (!cfg or entity.actorUseMode) then continue end

		cfg.dialogueID = defID
		cfg.useMode = defID != "" and "dialogue" or "none"

		ix.actor.ApplyBindings(entity, cfg)
		count = count + 1
	end

	return count
end
