local DIALOGUE = ix.meta.dialogue

function DIALOGUE:New(defID, rootEntity, initiator, data, uid)
	local dialogue = setmetatable({}, self)
	dialogue:Initialize(defID, rootEntity, initiator, data, uid)

	return dialogue
end

local PHASE_LINE = "line"
local PHASE_DECISION = "decision"

function DIALOGUE:CheckRequires(client, req)
	if (!istable(req)) then return true end

	if (req.flag and !self:GetFlag(client, req.flag)) then return false end
	if (req.noflag and self:GetFlag(client, req.noflag)) then return false end
	if (req.faction and req.faction != "" and !self:HasFaction(client, req.faction)) then return false end
	if (req.class and req.class != "" and !self:HasClass(client, req.class)) then return false end
	if (req.credits and !self:HasCredits(client, tonumber(req.credits) or 0)) then return false end

	if (req.item and req.item != "") then
		local char = IsValid(client) and client:GetCharacter()
		local inv = char and isfunction(char.GetInventory) and char:GetInventory()
		if (!inv or !isfunction(inv.HasItem) or !inv:HasItem(req.item)) then return false end
	end

	if (req.quest and req.quest != "") then
		local char = IsValid(client) and client:GetCharacter()
		if (!char or !isfunction(char.HasActiveQuest) or !char:HasActiveQuest(req.quest)) then return false end
	end

	if (req.trait and req.trait != "") then
		local char = IsValid(client) and client:GetCharacter()
		if (!char or !isfunction(char.HasTrait) or !char:HasTrait(req.trait)) then return false end
	end

	if (req.notrait and req.notrait != "") then
		local char = IsValid(client) and client:GetCharacter()
		if (char and isfunction(char.HasTrait) and char:HasTrait(req.notrait)) then return false end
	end

	return true
end

function DIALOGUE:ApplyGives(client, gives)
	if (!istable(gives) or !IsValid(client)) then return end

	if (gives.item and gives.item != "") then
		self:GiveItem(client, gives.item, tonumber(gives.itemAmount) or 1)
	end

	if (gives.credits) then
		self:GiveCredits(client, tonumber(gives.credits) or 0)
	end

	if (gives.takeCredits) then
		self:TakeCredits(client, tonumber(gives.takeCredits) or 0)
	end

	if (gives.flag and gives.flag != "") then
		self:SetFlag(client, gives.flag, true)
	end

	if (gives.quest and gives.quest != "") then
		self:StartQuest(client, gives.quest)
	end

	if (gives.trait and gives.trait != "") then
		local char = client:GetCharacter()

		if (char and isfunction(char.GrantTrait)) then
			char:GrantTrait(gives.trait, "dialogue", true)
		end
	end

	if (gives.actorGroup and gives.actorGroup != "" and istable(ix.actor)) then
		ix.actor.Dispatch(
			gives.actorGroup,
			ix.actor.SanitiseScope(gives.actorScope),
			gives.actorState == "off" and "off" or "on"
		)
	end

	if (gives.vendor and ix.vendor and IsValid(self.rootEntity) and self.rootEntity.ixVendor) then
		ix.vendor.Open(client, self.rootEntity)
	end
end

function DIALOGUE:ClearTimers()
	timer.Remove("ixDlgDecide:"..self.uid)
	timer.Remove("ixDlgLine:"..self.uid)
	timer.Remove("ixDlgResolve:"..self.uid)
end

function DIALOGUE:GetEligibleVoters()
	local out = {}

	for _, client in ipairs(self:GetParticipants()) do
		if (self:HasChoicesFor(client)) then
			out[#out + 1] = client
		end
	end

	return out
end

function DIALOGUE:OnNodeEntered()
	self:ClearTimers()
	if (self.closed) then return end

	hook.Run("DialogueNodeEntered", self)

	local curNode = self:GetCurrentNode()
	if (curNode and curNode.gesture) then
		ix.dialogues:PlayGesture(self.rootEntity, curNode.gesture, curNode.gestureSpeed, curNode.gestureLoop)
	end

	if (curNode and curNode.music) then
		ix.dialogues:ApplyMusic(self, curNode.music)
	end

	local cfg = self:GetGroupConfig()

	if (self.phase == PHASE_DECISION) then
		local floor = self:GetFloorHolder()
		local decisionTime = (cfg and cfg.decisionTime and cfg.decisionTime > 0)
			and cfg.decisionTime or ix.dialogues.groupDefaults.decisionTime

		local shouldTime = self:GetParticipantCount() > 1 or (IsValid(floor) and floor:IsBot())

		if (shouldTime) then
			self.deadline = CurTime() + decisionTime

			timer.Create("ixDlgDecide:"..self.uid, decisionTime, 1, function()
				local s = ix.dialogues.active[self.uid]
				if (s) then
					s:ResolveDecision()
				end
			end)
		else
			self.deadline = nil
		end

		self:ScheduleBotVotes(self:GetEligibleVoters(), decisionTime)
	elseif (self.phase == PHASE_LINE) then
		local node = self:GetCurrentNode()
		local readTime = self:NodeHoldTime(node)
		local lineTime = math.max(cfg and cfg.lineTime or 6, readTime) + 2

		timer.Create("ixDlgLine:"..self.uid, lineTime, 1, function()
			local s = ix.dialogues.active[self.uid]
			if (s) then
				s:AdvanceLine()
			end
		end)
	end
end

function DIALOGUE:ScheduleBotVotes(voters, decisionTime)
	local window = (decisionTime and decisionTime > 0) and decisionTime or ix.dialogues.groupDefaults.decisionTime
	local maxDelay = math.Clamp(window - 1, 0.8, 5)
	local floor = self:GetFloorHolder()

	for _, bot in ipairs(voters) do
		if (!IsValid(bot) or !bot:IsBot()) then continue end

		local delay = (bot == floor) and math.Rand(maxDelay * 0.75, maxDelay) or math.Rand(0.8, maxDelay * 0.6)

		timer.Simple(delay, function()
			local s = ix.dialogues.active[self.uid]
			if (!s or s.closed or s.phase != PHASE_DECISION) then return end
			if (!IsValid(bot) or !s:IsParticipant(bot)) then return end
			if (s.votes[bot] or s.leans[bot]) then return end

			local options = s:GetVisibleOptions(bot)
			if (#options == 0) then return end

			s:SubmitVote(bot, options[math.random(#options)].index)
		end)
	end
end

function DIALOGUE:MarkReady(client)
	if (self.closed or self.phase != PHASE_LINE) then return false end
	if (!self:IsParticipant(client)) then return false end

	self.ready[client] = true

	for _, c in ipairs(self:GetParticipants()) do
		if (!c:IsBot() and !self.ready[c]) then return true end
	end

	self:AdvanceLine()

	return true
end

function DIALOGUE:GoTo(target, checkOutcome)
	self.checkOutcome = checkOutcome

	if (!isstring(target) or target == "") then
		self:Close()

		return
	end

	local defID, nodeID = string.match(target, "^([%w_]+):(.+)$")
	if (defID and nodeID and ix.dialogues:Has(defID)) then
		local oldNode = self:GetCurrentNode()
		if (oldNode and oldNode.onExit) then
			ix.dialogues:SafeHook(oldNode.onExit, self.id..":onExit", self.ctx, self)
		end

		self.id = defID
		self.definition = ix.dialogues:Get(defID)
		self.nodeID = nil
		self:EnterNode(nodeID)
	else
		self:EnterNode(target)
	end
end

function DIALOGUE:SetLocked(locked)
	local def = self:GetDefinition()
	if (def and def.lockMovement == false) then return end

	local root = self.rootEntity

	for _, client in ipairs(self:GetParticipants()) do
		if (IsValid(client)) then
			client:Freeze(locked)
			if (locked and IsValid(root) and root != client) then
				client:SetEyeAngles((root:GetPos() - client:GetPos()):Angle())
			end
		end
	end
end

function DIALOGUE:AdvanceLine()
	if (self.closed) then return end

	self:ClearTimers()

	local node = self:GetCurrentNode()
	if (node and node.next) then
		self:GoTo(node.next)
	else
		self:Close()
	end
end

function DIALOGUE:SkipLine(client, nodeID)
	if (self.closed or self.phase != PHASE_LINE) then return false end
	if (!self:IsParticipant(client)) then return false end
	if (nodeID != nil and nodeID != self.nodeID) then return false end
	if (!ix.dialogues:IsNodeSkippable(self:GetCurrentNode(), self:GetDefinition())) then return false end

	if (client == self:GetFloorHolder()) then
		self:AdvanceLine()

		return true
	end

	return self:MarkReady(client)
end

function DIALOGUE:SubmitVote(client, index)
	if (self.closed or self.phase != PHASE_DECISION) then return false end
	if (!self:IsParticipant(client)) then return false end

	local valid = false

	for _, opt in ipairs(self:GetVisibleOptions(client)) do
		if (opt.index == index) then
			valid = true
			break
		end
	end

	if (!valid) then return false end

	if (client == self:GetFloorHolder()) then
		self.votes[client] = index
		self.voteTime[client] = CurTime()
		self:ResolveDecision()
	else
		self.leans[client] = index
		ix.dialogues:BroadcastUpdate(self)
	end

	return true
end

function DIALOGUE:TopLean()
	local counts = {}

	for client, index in pairs(self.leans) do
		if (IsValid(client)) then
			counts[index] = (counts[index] or 0) + 1
		end
	end

	local best, bestCount

	for index, count in pairs(counts) do
		if (!bestCount or count > bestCount or (count == bestCount and index < best)) then
			best, bestCount = index, count
		end
	end

	return best
end

function DIALOGUE:ResolveDecision()
	if (self.closed or self.phase != PHASE_DECISION) then return end

	self:ClearTimers()

	local node = self:GetCurrentNode()
	if (!node) then
		self:Close()

		return
	end

	local cfg = self:GetGroupConfig()
	local rollMin = cfg and cfg.rollMin or 1
	local rollMax = cfg and cfg.rollMax or 100

	local entries = {}

	for client, index in pairs(self.votes) do
		if (IsValid(client) and self:IsParticipant(client)) then
			local ok = false

			for _, opt in ipairs(self:GetVisibleOptions(client)) do
				if (opt.index == index) then
					ok = true
					break
				end
			end

			if (ok) then
				local bonus = hook.Run("DialogueRollBonus", client, self)
				bonus = tonumber(bonus) or 0
				entries[#entries + 1] = {
					client = client,
					index = index,
					time = self.voteTime[client] or 0,
					roll = math.max(0, math.random(rollMin, rollMax) + bonus)
				}
			end
		end
	end

	local winner
	if (#entries > 0) then
		table.sort(entries, function(a, b)
			if (a.roll != b.roll) then return a.roll > b.roll end
			return a.time < b.time
		end)

		winner = entries[1]

		for _, e in ipairs(entries) do
			self.rolls[e.client] = { roll = e.roll, index = e.index }
		end
	end

	local chosenIndex, winnerClient
	if (winner) then
		chosenIndex = winner.index
		winnerClient = winner.client
	else
		winnerClient = self:GetFloorHolder()
		chosenIndex = self:TopLean()
		if (chosenIndex and !(istable(node.options) and node.options[chosenIndex])) then
			chosenIndex = nil
		end

		if (!chosenIndex) then
			for _, client in ipairs(self:GetParticipants()) do
				local opts = self:GetVisibleOptions(client)
				if (#opts > 0) then
					chosenIndex = opts[1].index
					break
				end
			end
		end
	end

	if (!chosenIndex) then
		if (node.next) then
			self:GoTo(node.next)
		else
			self:Close()
		end

		return
	end

	local option = node.options[chosenIndex]
	if (!option) then
		self:Close()

		return
	end

	if (istable(option.check) and self:BeginCheck(chosenIndex)) then
		return
	end

	if (option.effect) then
		ix.dialogues:SafeHook(
			option.effect,
			self.id..":"..tostring(self.nodeID)..":effect",
			self.ctx,
			self,
			winnerClient
		)
	end

	self:ApplyGives(winnerClient, option.gives)

	hook.Run("DialogueOptionResolved", self, winnerClient, option, chosenIndex)

	self.history[#self.history + 1] = {
		node = self.nodeID,
		option = chosenIndex,
		by = IsValid(winnerClient) and winnerClient:SteamID64() or nil,
		roll = winner and winner.roll or nil
	}

	local group = #entries > 1
	local rolls = {}

	for _, e in ipairs(entries) do
		rolls[#rolls + 1] = {
			steamID = e.client:SteamID64(),
			name = ix.dialogues:GetClientName(e.client),
			roll = e.roll,
			index = e.index,
			text = node.options[e.index] and node.options[e.index].text or "", -- loc: raw
			winner = e == winner
		}
	end

	table.sort(rolls, function(a, b) return a.roll > b.roll end)

	local resolution = {
		uid = self.uid,
		nodeID = self.nodeID,
		group = group,
		rolls = rolls,
		winner = IsValid(winnerClient) and {
			steamID = winnerClient:SteamID64(),
			entIndex = winnerClient:EntIndex(),
			name = ix.dialogues:GetClientName(winnerClient),
			index = chosenIndex
		} or nil,
		chosenText = option.text, -- loc: raw
		chosenSpeaker = IsValid(winnerClient) and ix.dialogues:GetClientName(winnerClient) or "@dlgpYou",
		chosenColor = option.textColor or "white"
	}

	self.lastResolution = resolution
	self.phase = ix.meta.dialogue.PHASE_RESOLVE

	ix.dialogues:BroadcastResolve(self, resolution)

	local rollWindow = group and (cfg and cfg.resolveTime or 3) or 0
	local pending = self:PendingRevealTime()
	local resolveTime = math.max(
		rollWindow,
		pending + ix.dialogues.REVEAL_GAP + ix.dialogues:AnswerHoldTime(option.text)
	)
	timer.Create("ixDlgResolve:"..self.uid, resolveTime, 1, function()
		local s = ix.dialogues.active[self.uid]
		if (!s) then return end

		if (option.next) then
			s:GoTo(option.next)
		else
			s:Close()
		end
	end)
end

function DIALOGUE:BuildAssistRoster(roller, check)
	local out = {}
	if (!istable(check) or !check.assists) then return out end

	for _, client in ipairs(self:GetParticipants()) do
		if (client == roller or !IsValid(client)) then continue end

		local attr = ix.dialogues:GetClientLeadAttr(client)
		local bonus = (ix.skill and ix.skill.AssistBonus) and ix.skill.AssistBonus(attr, check.attr) or 1

		out[#out + 1] = {
			client = client,
			steamID = client:SteamID64(),
			name = ix.dialogues:GetClientName(client),
			attr = attr,
			sig = ix.dialogues:GetClientSig(client),
			bonus = bonus
		}
	end

	return out
end

function DIALOGUE:BeginCheck(optionIndex)
	local node = self:GetCurrentNode()
	local option = node and istable(node.options) and node.options[optionIndex]
	if (!option or !istable(option.check)) then return false end

	local check = ix.dialogues:EnrichCheck(option.check)
	local roller = self:GetFloorHolder()

	self.phase = ix.meta.dialogue.PHASE_CHECK
	self.check = {
		optionIndex = optionIndex,
		data = check,
		roller = roller,
		assists = self:BuildAssistRoster(roller, check),
		rolled = false
	}

	self:ClearTimers()

	local cfg = self:GetGroupConfig()
	local checkTime = (cfg and cfg.checkTime and cfg.checkTime > 0) and cfg.checkTime or ix.dialogues.groupDefaults.checkTime
	self.deadline = CurTime() + checkTime

	timer.Create("ixDlgCheck:"..self.uid, checkTime, 1, function()
		local s = ix.dialogues.active[self.uid]
		if (s and s.phase == ix.meta.dialogue.PHASE_CHECK and s.check and !s.check.rolled) then
			s:ResolveCheck({})
		end
	end)

	if (IsValid(roller) and roller:IsBot()) then
		timer.Simple(math.Rand(0.6, math.Clamp(checkTime - 1, 0.8, 4)), function()
			local s = ix.dialogues.active[self.uid]
			if (s and s.phase == ix.meta.dialogue.PHASE_CHECK and s.check and !s.check.rolled) then
				s:ResolveCheck({})
			end
		end)
	end

	ix.dialogues:BroadcastUpdate(self)

	return true
end

function DIALOGUE:SubmitRoll(client, assistSteamIDs)
	if (self.closed or self.phase != ix.meta.dialogue.PHASE_CHECK) then return false end

	local c = self.check
	if (!c or c.rolled) then return false end
	if (client != c.roller) then return false end

	self:ResolveCheck(istable(assistSteamIDs) and assistSteamIDs or {})

	return true
end

function DIALOGUE:CancelCheck(client)
	if (self.closed or self.phase != ix.meta.dialogue.PHASE_CHECK) then return false end

	local c = self.check
	if (!c or c.rolled) then return false end
	if (client != c.roller) then return false end

	self.check = nil
	self.votes = {}
	self.leans = {}
	self.voteTime = {}
	self.phase = PHASE_DECISION

	self:OnNodeEntered()
	ix.dialogues:BroadcastUpdate(self)

	return true
end

function DIALOGUE:ResolveCheck(assistSteamIDs)
	if (self.closed or self.phase != ix.meta.dialogue.PHASE_CHECK) then return end

	local c = self.check
	if (!c or c.rolled) then return end

	c.rolled = true
	self:ClearTimers()

	local d = c.data
	local roller = c.roller

	local mod = self:GetCheckBaseMod()

	local enabled = {}

	for _, id in ipairs(istable(assistSteamIDs) and assistSteamIDs or {}) do
		enabled[tostring(id)] = true
	end

	local usedAssists = {}
	if (d.assists) then
		for _, a in ipairs(c.assists or {}) do
			if (enabled[tostring(a.steamID)] and IsValid(a.client)) then
				mod = mod + a.bonus
				usedAssists[#usedAssists + 1] = {steamID = a.steamID, name = a.name, bonus = a.bonus}
			end
		end
	end

	local d1, d2 = 1, 1
	local result
	if (ix.skill and ix.skill.RollDice and ix.skill.Resolve) then
		d1, d2 = ix.skill.RollDice()
		result = ix.skill.Resolve(d1, d2, mod, d.target)
	else
		result = {
			d1 = d1,
			d2 = d2,
			sum = 2,
			total = 2 + mod,
			crit = false,
			botch = false,
			ok = true
		}
	end

	local delta = result.ok and ix.meta.dialogue.REGARD_CHECK_OK or ix.meta.dialogue.REGARD_CHECK_FAIL
	self.regard = math.Clamp(self:GetRegard() + delta, 0, 100)

	local node = self:GetCurrentNode()
	local option = node and istable(node.options) and node.options[c.optionIndex]

	if (option and result.ok) then
		if (option.effect) then
			ix.dialogues:SafeHook(
				option.effect,
				self.id..":"..tostring(self.nodeID)..":effect",
				self.ctx,
				self,
				roller
			)
		end

		self:ApplyGives(roller, option.gives)
	end

	hook.Run("DialogueCheckResolved", self, roller, option, result, d)

	self.history[#self.history + 1] = {
		node = self.nodeID,
		option = c.optionIndex,
		by = IsValid(roller) and roller:SteamID64() or nil,
		check = d.skill,
		ok = result.ok,
		roll = result.total
	}

	local target = result.ok and d.to.ok or d.to.fail

	local payload = {
		uid = self.uid,
		nodeID = self.nodeID,
		skill = d.skill,
		sk = d.sk,
		aur = d.aur,
		attr = d.attr,
		color = d.color,
		d1 = result.d1,
		d2 = result.d2,
		sum = result.sum,
		mod = mod,
		total = result.total,
		target = d.target,
		crit = result.crit,
		botch = result.botch,
		ok = result.ok,
		regard = self.regard,
		roller = IsValid(roller) and {
			steamID = roller:SteamID64(),
			name = ix.dialogues:GetClientName(roller)
		} or nil,
		assists = usedAssists
	}

	self.lastCheck = payload
	self.phase = ix.meta.dialogue.PHASE_RESOLVE

	ix.dialogues:BroadcastRollResult(self, payload)

	local cfg = self:GetGroupConfig()
	local resolveTime = (cfg and cfg.resolveTime) or 3
	timer.Create("ixDlgResolve:"..self.uid, resolveTime, 1, function()
		local s = ix.dialogues.active[self.uid]
		if (!s) then return end

		if (target) then
			s:GoTo(target, result.ok)
		else
			s:Close()
		end
	end)
end

function DIALOGUE:TransferFloor(fromClient, toClient)
	if (self.closed) then return false end
	if (!IsValid(fromClient) or !IsValid(toClient)) then return false end
	if (fromClient == toClient or !self:IsParticipant(toClient)) then return false end
	if (fromClient != self:GetFloorHolder()) then return false end

	for client, role in pairs(self.participants) do
		if (role == "speaker") then
			self.participants[client] = "participant"
		end
	end

	self.participants[toClient] = "speaker"

	local c = self.check
	if (self.phase == ix.meta.dialogue.PHASE_CHECK and c and !c.rolled) then
		c.roller = toClient
		c.assists = self:BuildAssistRoster(toClient, c.data)
	end

	ix.dialogues:BroadcastUpdate(self)

	return true
end

function DIALOGUE:PackNode(node, client)
	local floorChar
	local floor = self:GetFloorHolder()
	if (IsValid(floor) and isfunction(floor.GetCharacter)) then
		floorChar = floor:GetCharacter()
	end

	local lang = ix.dialogues:ClientLanguage(client)

	local voices
	if (istable(node.voices)) then
		voices = {}

		for i, v in ipairs(node.voices) do
			local heard, roll = self:RollVoice(self.nodeID, i, v, floorChar)

			if (heard or ix.dialogues:HasVoiceFailBody(v)) then
				local ev = ix.dialogues:EnrichVoice(v, floorChar, self:VoiceOutcome(v, heard), lang)

				if (ev) then
					ev.roll = roll
					voices[#voices + 1] = ev
				end
			end
		end
	end

	local def = self:GetDefinition()
	local speaker = ix.dialogues:LocValue(node.speaker, lang)

	return {
		speaker = (speaker != "" and speaker) or "@dlgpYou",
		text = ix.dialogues:LocValue(node.text, lang),
		textColor = node.textColor,
		speakerColor = node.speakerColor or "blue",
		type = node.type,
		sound = node.sound or false,
		speakerPortrait = node.speakerPortrait or false,
		portrait = ix.dialogues:GetPortraitFrame(node, def),
		endNode = node.endNode and true or false,
		skippable = ix.dialogues:IsNodeSkippable(node, def),
		instant = ix.dialogues:IsNodeInstant(node),
		voices = voices,
		fact = ix.dialogues:PackFact(node.fact, lang),
		typeSound = node.typeSound
	}
end

function DIALOGUE:BuildClientOptions(client)
	local out = {}
	local lang = ix.dialogues:ClientLanguage(client)

	for _, opt in ipairs(self:GetVisibleOptions(client)) do
		out[#out + 1] = {
			id = opt.index,
			text = ix.dialogues:LocValue(opt.text, lang),
			textColor = opt.textColor or "white",
			speakerColor = opt.speakerColor or "blue",
			align = opt.align,
			check = opt.check and ix.dialogues:EnrichCheck(opt.check) or nil
		}
	end

	return out
end

function DIALOGUE:GetCheckBaseMod()
	local c = self.check
	if (!c) then return 0 end

	local base = (c.data and c.data.base) or 0
	local roller = c.roller
	if (IsValid(roller) and isfunction(roller.GetCharacter)) then
		local char = roller:GetCharacter()
		if (char and isfunction(char.GetSkillModifier)) then
			base = base + char:GetSkillModifier(c.data.skill)
		end
	end

	return base
end

function DIALOGUE:PackCheck()
	local c = self.check
	if (!c or self.phase != ix.meta.dialogue.PHASE_CHECK) then return nil end

	local d = c.data
	local roller = c.roller

	local assists = {}

	for _, a in ipairs(c.assists or {}) do
		assists[#assists + 1] = {
			steamID = a.steamID,
			name = a.name,
			attr = a.attr,
			sig = a.sig,
			bonus = a.bonus
		}
	end

	return {
		optionIndex = c.optionIndex,
		skill = d.skill,
		sk = d.sk,
		aur = d.aur,
		attr = d.attr,
		color = d.color,
		target = d.target,
		diff = d.diff,
		diffAur = d.diffAur,
		base = self:GetCheckBaseMod(),
		allowAssists = d.assists == true,
		roller = IsValid(roller) and {
			steamID = roller:SteamID64(),
			entIndex = roller:EntIndex(),
			name = ix.dialogues:GetClientName(roller)
		} or nil,
		assists = assists,
		rolled = c.rolled == true
	}
end

function DIALOGUE:PackParticipants()
	local out = {}
	local floor = self:GetFloorHolder()

	for _, client in ipairs(self:GetViewers()) do
		out[#out + 1] = {
			steamID = client:SteamID64(),
			name = ix.dialogues:GetClientName(client),
			role = self:GetRole(client),
			voted = self.votes[client] != nil,
			sig = ix.dialogues:GetClientSig(client),
			attr = ix.dialogues:GetClientLeadAttr(client),
			floor = client == floor
		}
	end

	return out
end

function DIALOGUE:GetSessionSnapshot(client)
	local node = self:GetCurrentNode()
	if (!node) then return end

	local cfg = self:GetGroupConfig()
	local eligible = self:GetEligibleVoters()
	local votedCount = 0

	for _, c in ipairs(eligible) do
		if (self.votes[c]) then
			votedCount = votedCount + 1
		end
	end

	local inCheck = self.phase == ix.meta.dialogue.PHASE_CHECK

	local leans
	if (self:IsGroup() and !inCheck) then
		leans = {}

		for voter, index in pairs(self.leans) do
			if (IsValid(voter)) then
				leans[index] = leans[index] or {}
				leans[index][#leans[index] + 1] = {
					steamID = voter:SteamID64(),
					sig = ix.dialogues:GetClientSig(voter),
					attr = ix.dialogues:GetClientLeadAttr(voter)
				}
			end
		end
	end

	return {
		uid = self.uid,
		defID = self.id,
		nodeID = self.nodeID,
		phase = self.phase,
		rootEntity = IsValid(self.rootEntity) and self.rootEntity:EntIndex() or nil,
		initiator = IsValid(self.initiator) and self.initiator:EntIndex() or nil,
		node = self:PackNode(node, client),
		options = inCheck and {} or self:BuildClientOptions(client),
		closed = self.closed,
		selfCanVote = (!inCheck) and self:HasChoicesFor(client) or false,
		selfVoted = self.votes[client] != nil,
		selfLean = self.leans[client],
		votedCount = votedCount,
		voterCount = #eligible,
		decisionRemaining = self.deadline and math.max(0, self.deadline - CurTime()) or nil,
		decisionTotal = (self.deadline and cfg)
			and (inCheck and cfg.checkTime or cfg.decisionTime) or nil,
		participants = self:PackParticipants(),
		regard = self:GetRegard(),
		floorHolder = IsValid(self:GetFloorHolder()) and self:GetFloorHolder():SteamID64() or nil,
		leans = leans,
		check = self:PackCheck()
	}
end

function DIALOGUE:RemoveParticipant(client, bForce)
	if (!self or !IsValid(client)) then return end

	local wasVoter = self.phase == PHASE_DECISION and self:HasChoicesFor(client)

	self:RemoveViewer(client)
	ix.dialogues:UntrackViewer(client, self.uid)
	if (!client:IsBot()) then
		client:Freeze(false)
	end

	if (client.ixCurrentDialogue == self.uid) then
		client.ixCurrentDialogue = nil
	end

	if (!client:IsBot()) then
		netstream.Start(client, "ixDialogueRemoved", self.uid, bForce)
	end

	if (self:GetParticipantCount() == 0) then
		ix.dialogues:Remove(self.uid, true)

		return
	end

	ix.dialogues:BroadcastUpdate(self)

	if (wasVoter and self.phase == PHASE_DECISION) then
		local eligible = self:GetEligibleVoters()
		if (#eligible > 0) then
			for _, c in ipairs(eligible) do
				if (!self.votes[c]) then return end
			end

			self:ResolveDecision()
		end
	end
end
