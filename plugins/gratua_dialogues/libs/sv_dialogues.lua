local PLUGIN = PLUGIN

ix.dialogues = ix.dialogues or {}
ix.dialogues.active = ix.dialogues.active or {}
ix.dialogues.nextID = ix.dialogues.nextID or 0
ix.dialogues.byEntity = ix.dialogues.byEntity or {}
ix.dialogues.byPlayer = ix.dialogues.byPlayer or {}

function ix.dialogues:AllocateID()
	self.nextID = (self.nextID or 0) + 1

	return self.nextID
end

function ix.dialogues:GetActive(uid)
	return self.active[uid]
end

function ix.dialogues:GetClientName(client)
	if (!IsValid(client)) then return "???" end

	local character = client:GetCharacter()

	return character and character:GetName() or client:Name()
end

function ix.dialogues:PlayGesture(entity, gesture, speed, bLoop)
	if (!IsValid(entity) or !isstring(gesture) or gesture == "") then return end

	speed = tonumber(speed) or 1
	local autostop = !bLoop

	if (isfunction(entity.DoGesture) and !entity:IsPlayer()) then
		return entity:DoGesture(gesture, autostop, speed, 0, 1)
	end

	if (entity:IsPlayer()) then
		if (isfunction(entity.PlayGestureAnimationEx)) then
			return entity:PlayGestureAnimationEx(gesture, autostop, GESTURE_SLOT_VCD, 1, 0)
		elseif (isfunction(entity.PlayGestureAnimation)) then
			return entity:PlayGestureAnimation(gesture)
		end

		return
	end

	if (!isfunction(entity.AddGestureSequence)) then return end

	local seq = entity:LookupSequence(gesture)
	if (!seq or seq < 0) then return end

	local layer = entity:AddGestureSequence(seq, autostop)
	if (layer and layer >= 0) then
		entity:SetLayerPriority(layer, 1)
		entity:SetLayerPlaybackRate(layer, speed)
		entity:SetLayerWeight(layer, 1)
	end

	return layer
end

function ix.dialogues:CheckRequires(session, client, req)
	return ix.meta.dialogue.CheckRequires(session, client, req)
end

function ix.dialogues:ApplyGives(session, client, gives)
	return ix.meta.dialogue.ApplyGives(session, client, gives)
end

function ix.dialogues:TrackViewer(session, client)
	if (!IsValid(client)) then return end

	self.byPlayer[client] = self.byPlayer[client] or {}
	self.byPlayer[client][session.uid] = true
end

function ix.dialogues:UntrackViewer(client, uid)
	local bucket = self.byPlayer[client]
	if (!bucket) then return end

	bucket[uid] = nil

	if (!next(bucket)) then
		self.byPlayer[client] = nil
	end
end

function ix.dialogues:GatherGroup(initiator, cfg, rootEntity, data)
	local out = {}
	if (!IsValid(initiator)) then return out end

	local radius = (data and data.radius) or cfg.radius or 0
	if (radius <= 0) then return out end

	local origin = IsValid(rootEntity) and rootEntity:GetPos() or initiator:GetPos()
	local radiusSqr = radius * radius

	local crew
	if (cfg.restrictToCrew and isfunction(initiator.HasCrew)) then
		crew = initiator:HasCrew(true)
	end

	for _, ply in player.Iterator() do
		if (ply == initiator or !IsValid(ply)) then continue end
		if (!ply:Alive()) then continue end
		if (!ply:IsBot() and !ply:GetCharacter()) then continue end
		if (ply.ixCurrentDialogue) then continue end
		if (origin:DistToSqr(ply:GetPos()) > radiusSqr) then continue end

		if (crew) then
			local plyCrew = isfunction(ply.HasCrew) and ply:HasCrew(true)
			if (!plyCrew or plyCrew.id != crew.id) then continue end
		end

		out[#out + 1] = ply
	end

	return out
end

function ix.dialogues:BeginSession(session)
	session:Begin()

	for _, client in ipairs(session:GetViewers()) do
		self:SendStart(session, client)
	end

	session:SetLocked(true)

	hook.Run("DialogueBegan", session)

	return session
end

function ix.dialogues:Start(defID, rootEntity, initiator, data)
	if (!self:Has(defID)) then
		return "unknown definition"
	end

	if (IsValid(initiator) and initiator.ixCurrentDialogue) then
		return "initiator already in a dialogue"
	end

	local uid = self:AllocateID()
	local session = ix.meta.dialogue:New(defID, rootEntity, initiator, data, uid)

	self.active[uid] = session
	self:TrackEntity(session, rootEntity)

	if (IsValid(initiator)) then
		self:TrackViewer(session, initiator)
	end

	return self:BeginSession(session)
end

function ix.dialogues:StartGroup(defID, rootEntity, initiator, data)
	if (!self:Has(defID)) then
		return "unknown definition"
	end

	if (IsValid(initiator) and initiator.ixCurrentDialogue) then
		return "initiator already in a dialogue"
	end

	data = istable(data) and data or {}

	local def = self:Get(defID)
	local cfg = self:GetGroupConfig(def) or self.groupDefaults

	local uid = self:AllocateID()
	local session = ix.meta.dialogue:New(defID, rootEntity, initiator, data, uid)

	self.active[uid] = session
	self:TrackEntity(session, rootEntity)

	if (IsValid(initiator)) then
		self:TrackViewer(session, initiator)
	end

	local pool = istable(data.participants) and data.participants or self:GatherGroup(
		initiator,
		cfg,
		rootEntity,
		data
	)
	local slots = ((data.maxParticipants or cfg.maxParticipants) or 4) - session:GetParticipantCount()

	for _, ply in ipairs(pool) do
		if (slots <= 0) then break end
		if (ply == initiator or !IsValid(ply) or ply.ixCurrentDialogue) then continue end

		if (session:AddParticipant(ply, "participant")) then
			self:TrackViewer(session, ply)
			slots = slots - 1
		end
	end

	for _, ply in ipairs(istable(data.observers) and data.observers or {}) do
		if (IsValid(ply) and !ply.ixCurrentDialogue and session:AddObserver(ply)) then
			self:TrackViewer(session, ply)
		end
	end

	return self:BeginSession(session)
end

function ix.dialogues:TrackEntity(session, rootEntity)
	if (!IsValid(rootEntity)) then return end

	local entIndex = rootEntity:EntIndex()
	self.byEntity[entIndex] = self.byEntity[entIndex] or {}
	self.byEntity[entIndex][session.uid] = true
end

function ix.dialogues:ClearTimers(session)
	return ix.meta.dialogue.ClearTimers(session)
end

function ix.dialogues:GetEligibleVoters(session)
	return ix.meta.dialogue.GetEligibleVoters(session)
end

function ix.dialogues:ApplyMusic(session, music)
	if (!istable(music)) then return end

	local s = ix.music and ix.music.Soundstream
	if (!s) then return end

	local op = music.op or "play"

	local function Blank(v) return (isstring(v) and v != "") and v or nil end

	if (op == "play") then
		if (!Blank(music.comp)) then return end
		s:Play(music.comp, {
			fadeIn = music.fade or 0,
			volume = music.volume or 1,
			loop = music.loop != false,
			section = Blank(music.section)
		})
	elseif (op == "blend") then
		if (!Blank(music.comp)) then return end
		s:BlendTo(music.comp, {
			fade = music.fade or 2,
			volume = music.volume or 1,
			loop = music.loop != false,
			section = Blank(music.section),
			onBeat = music.onBeat or nil,
			onBar = music.onBar or nil
		})
	elseif (op == "section") then
		if (!Blank(music.section)) then return end
		s:QueueSection(music.section, {
			crossfade = (music.fade and music.fade > 0) and music.fade or nil,
			onBeat = music.onBeat or nil,
			onBar = music.onBar or nil
		})
	elseif (op == "layer") then
		if (!Blank(music.layer)) then return end
		s:SetLayerVolume(music.layer, music.volume or 1, music.fade or 0)
	elseif (op == "stop") then
		s:Stop(music.fade or 0)
	end
end

function ix.dialogues:OnNodeEntered(session)
	return ix.meta.dialogue.OnNodeEntered(session)
end

function ix.dialogues:ScheduleBotVotes(session, voters, decisionTime)
	return ix.meta.dialogue.ScheduleBotVotes(session, voters, decisionTime)
end

function ix.dialogues:MarkReady(session, client)
	return ix.meta.dialogue.MarkReady(session, client)
end

function ix.dialogues:GoTo(session, target, checkOutcome)
	return ix.meta.dialogue.GoTo(session, target, checkOutcome)
end

function ix.dialogues:SetLocked(session, locked)
	return ix.meta.dialogue.SetLocked(session, locked)
end

function ix.dialogues:AdvanceLine(session)
	return ix.meta.dialogue.AdvanceLine(session)
end

function ix.dialogues:SkipLine(session, client, nodeID)
	return ix.meta.dialogue.SkipLine(session, client, nodeID)
end

function ix.dialogues:SubmitVote(session, client, index)
	return ix.meta.dialogue.SubmitVote(session, client, index)
end

function ix.dialogues:TopLean(session)
	return ix.meta.dialogue.TopLean(session)
end

function ix.dialogues:ResolveDecision(session)
	return ix.meta.dialogue.ResolveDecision(session)
end

function ix.dialogues:BuildAssistRoster(session, roller, check)
	return ix.meta.dialogue.BuildAssistRoster(session, roller, check)
end

function ix.dialogues:BeginCheck(session, optionIndex)
	return ix.meta.dialogue.BeginCheck(session, optionIndex)
end

function ix.dialogues:SubmitRoll(session, client, assistSteamIDs)
	return ix.meta.dialogue.SubmitRoll(session, client, assistSteamIDs)
end

function ix.dialogues:CancelCheck(session, client)
	return ix.meta.dialogue.CancelCheck(session, client)
end

function ix.dialogues:ResolveCheck(session, assistSteamIDs)
	return ix.meta.dialogue.ResolveCheck(session, assistSteamIDs)
end

function ix.dialogues:TransferFloor(session, fromClient, toClient)
	return ix.meta.dialogue.TransferFloor(session, fromClient, toClient)
end

function ix.dialogues:ClientLanguage(client)
	local default = (ix.config and ix.config.language) or "english"

	if (!IsValid(client) or !ix.option or !isfunction(ix.option.Get)) then return default end

	return ix.option.Get(client, "language", default)
end

function ix.dialogues:PackNode(session, node, client)
	return ix.meta.dialogue.PackNode(session, node, client)
end

function ix.dialogues:PackFact(fact, lang)
	if (!istable(fact)) then return nil end

	local rows = {}

	for i, row in ipairs(istable(fact.rows) and fact.rows or {}) do
		rows[i] = {self:LocValue(row[1], lang), self:LocValue(row[2], lang)}
	end

	return {title = self:LocValue(fact.title, lang), aur = fact.aur, rows = rows}
end

function ix.dialogues:BuildClientOptions(session, client)
	return ix.meta.dialogue.BuildClientOptions(session, client)
end

function ix.dialogues:GetCheckBaseMod(session)
	return ix.meta.dialogue.GetCheckBaseMod(session)
end

function ix.dialogues:PackCheck(session)
	return ix.meta.dialogue.PackCheck(session)
end

function ix.dialogues:GetClientSig(client)
	local name = self:GetClientName(client)
	if (!isstring(name) or name == "") then return "?" end

	local nextOffset = utf8.offset(name, 2)
	local first = nextOffset and string.sub(name, 1, nextOffset - 1) or string.sub(name, 1, 1)

	return string.upper(first)
end

function ix.dialogues:GetClientLeadAttr(client)
	local char = IsValid(client) and isfunction(client.GetCharacter) and client:GetCharacter()
	if (char and isfunction(char.GetLeadAttribute)) then
		return char:GetLeadAttribute()
	end

	return "fis"
end

function ix.dialogues:PackParticipants(session)
	return ix.meta.dialogue.PackParticipants(session)
end

function ix.dialogues:GetSessionSnapshot(session, client)
	return ix.meta.dialogue.GetSessionSnapshot(session, client)
end

function ix.dialogues:SendStart(session, client)
	if (!IsValid(client)) then return end

	local payload = {
		uid = session.uid,
		defID = session.id,
		rootEntity = IsValid(session.rootEntity) and session.rootEntity:EntIndex() or nil,
		initiator = IsValid(session.initiator) and session.initiator:EntIndex() or nil,
		vars = session.ctx.vars,
		phase = session.phase,
		isGroup = session:IsGroup(),
		selfRole = session:GetRole(client),
		accent = session.definition and session.definition.accent or nil,
		participants = session:PackParticipants(),
		snapshot = session:GetSessionSnapshot(client)
	}

	client.ixCurrentDialogue = session.uid

	if (client:IsBot()) then return end

	netstream.Start(client, "ixDialogueStart", payload)
end

function ix.dialogues:SendUpdate(client, session)
	if (!IsValid(client) or client:IsBot() or session.closed) then return end

	local snapshot = session:GetSessionSnapshot(client)
	if (!snapshot) then return end

	netstream.Start(client, "ixDialogueUpdate", snapshot)
end

function ix.dialogues:BroadcastUpdate(session)
	if (!session) then return end

	for _, client in ipairs(session:GetViewers()) do
		self:SendUpdate(client, session)
	end
end

function ix.dialogues:LocaliseResolution(resolution, lang)
	local out = table.Copy(resolution)

	out.chosenText = self:LocValue(resolution.chosenText, lang)

	for i, roll in ipairs(resolution.rolls or {}) do
		out.rolls[i].text = self:LocValue(roll.text, lang)
	end

	return out
end

function ix.dialogues:BroadcastResolve(session, resolution)
	for _, client in ipairs(session:GetViewers()) do
		if (IsValid(client) and !client:IsBot()) then
			netstream.Start(
				client,
				"ixDialogueResolve",
				self:LocaliseResolution(resolution, self:ClientLanguage(client))
			)
		end
	end
end

function ix.dialogues:BroadcastRollResult(session, payload)
	for _, client in ipairs(session:GetViewers()) do
		if (IsValid(client) and !client:IsBot()) then
			netstream.Start(client, "ixDialogueRollResult", payload)
		end
	end
end

function ix.dialogues:Remove(uid, bForce)
	local session = self.active[uid]
	if (!session) then return end

	local rootEntity = session.rootEntity
	local viewers = session:GetViewers()

	session:ClearTimers()
	session:OnRemove()
	self.active[uid] = nil

	hook.Run("DialogueEnded", session, bForce or false)

	if (IsValid(rootEntity)) then
		local entIndex = rootEntity:EntIndex()
		local bucket = self.byEntity[entIndex]

		if (bucket) then
			bucket[uid] = nil
			if (!next(bucket)) then
				self.byEntity[entIndex] = nil
			end
		end
	end

	for _, client in ipairs(viewers) do
		if (IsValid(client)) then
			self:UntrackViewer(client, uid)
			if (!client:IsBot()) then
				client:Freeze(false)
			end

			if (client.ixCurrentDialogue == uid) then
				client.ixCurrentDialogue = nil
			end

			if (!client:IsBot()) then
				netstream.Start(client, "ixDialogueRemoved", uid, bForce)
			end
		end
	end
end

function ix.dialogues:RemoveParticipant(session, client, bForce)
	if (!session) then return end

	return ix.meta.dialogue.RemoveParticipant(session, client, bForce)
end

function ix.dialogues:CloseAllForEntity(rootEntity, bForce)
	if (!IsValid(rootEntity)) then return end

	local bucket = self.byEntity[rootEntity:EntIndex()]
	if (!bucket) then return end

	for uid in pairs(table.Copy(bucket)) do
		self:Remove(uid, bForce)
	end
end

function ix.dialogues:CloseAllForPlayer(client, bForce)
	if (!IsValid(client)) then return end

	local bucket = self.byPlayer[client]
	if (!bucket) then return end

	for uid in pairs(table.Copy(bucket)) do
		local session = self.active[uid]
		if (session) then
			session:RemoveParticipant(client, bForce)
		end
	end
end

function ix.dialogues:CloseAll(bForce)
	for uid in pairs(table.Copy(self.active)) do
		self:Remove(uid, bForce)
	end
end

function PLUGIN:PlayerDisconnected(client)
	ix.dialogues:CloseAllForPlayer(client, true)
end

function PLUGIN:PlayerDeath(client)
	ix.dialogues:CloseAllForPlayer(client, true)
end

function PLUGIN:EntityRemoved(entity)
	if (entity:IsPlayer()) then return end

	ix.dialogues:CloseAllForEntity(entity, true)
end

function ix.dialogues:AssignEntity(entity, defID)
	if (!IsValid(entity)) then return end

	defID = (isstring(defID) and defID != "") and defID or nil
	entity:SetNetVar("ixDialogue", defID)
end

function PLUGIN:PlayerUse(client, entity)
	if (!IsValid(entity) or !IsValid(client)) then return end
	if (entity.CanActorInteract and !entity:CanActorInteract()) then return end

	local defID = entity:GetNetVar("ixDialogue")
	if (!defID or !ix.dialogues:Has(defID)) then return end
	if (client.ixCurrentDialogue) then return end
	if ((client.ixDlgUseNext or 0) > CurTime()) then return end

	client.ixDlgUseNext = CurTime() + 1

	local def = ix.dialogues:Get(defID)
	if (istable(def.group)) then
		ix.dialogues:StartGroup(defID, entity, client)
	else
		ix.dialogues:Start(defID, entity, client)
	end
end
