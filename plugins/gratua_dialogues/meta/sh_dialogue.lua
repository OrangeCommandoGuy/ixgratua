local DIALOGUE = ix.meta.dialogue or {}
DIALOGUE.__index = DIALOGUE
DIALOGUE.id = DIALOGUE.id or ""

DIALOGUE.PHASE_LINE = "line"
DIALOGUE.PHASE_DECISION = "decision"
DIALOGUE.PHASE_CHECK = "check"
DIALOGUE.PHASE_RESOLVE = "resolve"
DIALOGUE.PHASE_CLOSED = "closed"

DIALOGUE.REGARD_DEFAULT = 50
DIALOGUE.REGARD_CHECK_OK = 6
DIALOGUE.REGARD_CHECK_FAIL = -2

function DIALOGUE:__tostring()
	return "DIALOGUE["..tostring(self.uid or self.id or "?").."]"
end

function DIALOGUE:__eq(other)
	return istable(other) and self.uid != nil and other.uid != nil and self.uid == other.uid
end

function DIALOGUE:GetID()
	return self.uid
end

function DIALOGUE:GetSessionID()
	return self.uid
end

function DIALOGUE:GetDefinitionID()
	return self.id
end

function DIALOGUE:Initialize(defID, rootEntity, initiator, data, uid)
	data = istable(data) and data or {}

	self.uid = uid
	self.id = defID
	self.definition = ix.dialogues:Get(defID)

	self.rootEntity = rootEntity
	self.initiator = initiator
	self.nodeID = nil

	self.phase = DIALOGUE.PHASE_LINE
	self.history = {}
	self.ctx = {
		flags = istable(data.flags) and data.flags or {},
		vars = istable(data.vars) and data.vars or {}
	}

	self.regard = isnumber(data.regard) and data.regard
		or (self.definition and isnumber(self.definition.regard) and self.definition.regard)
		or DIALOGUE.REGARD_DEFAULT

	self.check = nil

	self.asyncs = {}
	self.closed = false

	self.participants = {}
	self.observers = {}
	self.joinOrder = {}

	self.votes = {}
	self.leans = {}
	self.voteTime = {}
	self.rolls = {}
	self.ready = {}
	self.deadline = nil
	self.lastResolution = nil

	if (IsValid(initiator)) then
		self:AddParticipant(initiator, "speaker")
	end
end

function DIALOGUE:GetDefinition()
	return self.definition
end

function DIALOGUE:GetGroupConfig()
	return ix.dialogues:GetGroupConfig(self.definition)
end

function DIALOGUE:IsGroup()
	return self.definition != nil and istable(self.definition.group)
end

function DIALOGUE:GetNode(nodeID)
	local def = self:GetDefinition()
	if (!def or !istable(def.nodes)) then return end

	return def.nodes[nodeID or self.nodeID]
end

function DIALOGUE:GetCurrentNode()
	if (CLIENT and self.currentNode) then
		return self.currentNode
	end

	return self:GetNode(self.nodeID)
end

function DIALOGUE:GetPhase()
	return self.phase
end

function DIALOGUE:IsClosed()
	return self.closed == true
end

function DIALOGUE:GetRole(client)
	if (!IsValid(client)) then return end

	return self.participants[client] or self.observers[client]
end

function DIALOGUE:IsParticipant(client)
	return IsValid(client) and self.participants[client] != nil
end

function DIALOGUE:IsObserver(client)
	return IsValid(client) and self.observers[client] != nil
end

function DIALOGUE:AddParticipant(client, role)
	if (!IsValid(client)) then return false end

	if (!self.participants[client] and !self.observers[client]) then
		self.joinOrder[#self.joinOrder + 1] = client
	end

	self.participants[client] = role or "participant"
	self.observers[client] = nil

	return true
end

function DIALOGUE:AddObserver(client)
	if (!IsValid(client)) then return false end
	if (self.participants[client]) then return false end

	if (!self.observers[client]) then
		self.joinOrder[#self.joinOrder + 1] = client
	end

	self.observers[client] = "observer"

	return true
end

function DIALOGUE:RemoveViewer(client)
	if (!IsValid(client)) then return end

	self.participants[client] = nil
	self.observers[client] = nil
	self.votes[client] = nil
	self.voteTime[client] = nil
	self.rolls[client] = nil
	self.ready[client] = nil
end

function DIALOGUE:GetParticipants()
	local out = {}

	for client in pairs(self.participants) do
		if (IsValid(client)) then
			out[#out + 1] = client
		end
	end

	return out
end

function DIALOGUE:GetParticipantCount()
	local count = 0

	for client in pairs(self.participants) do
		if (IsValid(client)) then
			count = count + 1
		end
	end

	return count
end

function DIALOGUE:GetFloorHolder()
	for _, client in ipairs(self.joinOrder) do
		if (IsValid(client) and self.participants[client] == "speaker") then
			return client
		end
	end

	local participants = self:GetParticipants()

	return participants[1]
end

function DIALOGUE:GetRegard()
	return self.regard or DIALOGUE.REGARD_DEFAULT
end

function DIALOGUE:GetViewers()
	local out, seen = {}, {}

	for _, client in ipairs(self.joinOrder) do
		if (IsValid(client) and !seen[client] and (self.participants[client] or self.observers[client])) then
			seen[client] = true
			out[#out + 1] = client
		end
	end

	return out
end

function DIALOGUE:GetVisibleOptions(client)
	if (CLIENT) then
		return self.currentOptions or {}
	end

	local node = self:GetCurrentNode()
	if (!node or !istable(node.options)) then return {} end

	local out = {}

	for i, option in ipairs(node.options) do
		local ok = true

		if (option.class and option.class != "" and !self:HasClass(client, option.class)) then
			ok = false
		end

		if (ok and option.faction and option.faction != "" and !self:HasFaction(client, option.faction)) then
			ok = false
		end

		if (ok and istable(option.requires) and !self:CheckRequires(client, option.requires)) then
			ok = false
		end

		if (ok and option.condition) then
			ok = ix.dialogues:SafeCondition(
				option.condition,
				self.id..":"..tostring(self.nodeID)..":condition",
				self.ctx,
				self,
				client
			)
		end

		if (ok) then
			out[#out + 1] = {
				index = i,
				text = option.text, -- loc: raw
				next = option.next,
				role = option.role,
				align = option.align,
				textColor = option.textColor,
				speakerColor = option.speakerColor,
				check = istable(option.check) and option.check or nil
			}
		end
	end

	return out
end

function DIALOGUE:HasChoicesFor(client)
	return #self:GetVisibleOptions(client) > 0
end

function DIALOGUE:NodeHasChoices()
	local node = self:GetCurrentNode()
	if (!node or !istable(node.options) or #node.options == 0) then return false end

	if (CLIENT) then
		return #(self.currentOptions or {}) > 0
	end

	for _, client in ipairs(self:GetParticipants()) do
		if (self:HasChoicesFor(client)) then
			return true
		end
	end

	return false
end

function DIALOGUE:Async(id, func)
	self.asyncs = self.asyncs or {}

	local uniqueID = tostring(self:GetSessionID())..":"..tostring(id)
	async.Add(uniqueID, func)

	self.asyncs[uniqueID] = true

	return uniqueID
end

function DIALOGUE:ClearAsyncs()
	if (!self.asyncs) then return end

	for uniqueID in pairs(self.asyncs) do
		async.Remove(uniqueID)
	end

	self.asyncs = {}
end

function DIALOGUE:PreRemove()
end

function DIALOGUE:OnRemove()
	if (self.closed) then return end

	self.closed = true
	self.phase = DIALOGUE.PHASE_CLOSED
	self:PreRemove()

	self:ClearAsyncs()

	if (SERVER) then
		self:ClearTimers()
	end

	if (ix.dialogues.clientActive) then
		ix.dialogues.clientActive[self.uid] = nil
	end

	if (ix.dialogues.active) then
		ix.dialogues.active[self.uid] = nil
	end
end

function DIALOGUE:Close()
	ix.dialogues:Remove(self.uid)
end

function DIALOGUE:Abort()
	ix.dialogues:Remove(self.uid, true)
end

function DIALOGUE:EnterNode(nodeID)
	if (self.closed) then return false end

	local oldNode = self:GetCurrentNode()
	if (oldNode and oldNode.onExit) then
		ix.dialogues:SafeHook(
			oldNode.onExit,
			self.id..":"..tostring(self.nodeID)..":onExit",
			self.ctx,
			self
		)
	end

	self.nodeID = nodeID
	self.nodeEnteredAt = CurTime()

	self.votes = {}
	self.leans = {}
	self.voteTime = {}
	self.rolls = {}
	self.ready = {}
	self.deadline = nil
	self.check = nil

	local node = self:GetCurrentNode()
	if (!node) then
		self:Close()

		return false
	end

	if (isnumber(node.regard)) then
		self.regard = math.Clamp(node.regard, 0, 100)
	end

	if (node.onEnter) then
		ix.dialogues:SafeHook(node.onEnter, self.id..":"..tostring(nodeID)..":onEnter", self.ctx, self)
	end

	if (self:NodeHasChoices()) then
		self.phase = DIALOGUE.PHASE_DECISION
	else
		self.phase = DIALOGUE.PHASE_LINE
	end

	self:Sync()

	if (SERVER) then
		self:OnNodeEntered()
	end

	return true
end

function DIALOGUE:Begin()
	if (!self.definition) then
		self:Close()

		return false
	end

	return self:EnterNode(self.definition.start)
end

function DIALOGUE:Sync()
	if (CLIENT) then return end

	ix.dialogues:BroadcastUpdate(self)
end

if (SERVER) then
	local function CharOf(client)
		return IsValid(client) and client:GetCharacter() or nil
	end

	function DIALOGUE:GetInitiator()
		return self.initiator
	end

	function DIALOGUE:Notify(client, text)
		if (IsValid(client) and isfunction(client.Notify)) then
			client:Notify(tostring(text))
		end
	end

	function DIALOGUE:SetFlag(client, key, value)
		local char = CharOf(client)
		if (char and isfunction(char.SetDialogueFlag)) then
			char:SetDialogueFlag(key, value)
		end
	end

	function DIALOGUE:GetFlag(client, key)
		local char = CharOf(client)

		return char and isfunction(char.GetDialogueFlag) and char:GetDialogueFlag(key) or nil
	end

	DIALOGUE.HasFlag = DIALOGUE.GetFlag

	function DIALOGUE:GiveItem(client, uniqueID, amount)
		local char = CharOf(client)
		if (!char or !isfunction(char.GetInventory)) then return end

		local inv = char:GetInventory()
		if (inv and isfunction(inv.Add)) then
			inv:Add(uniqueID, amount or 1)
		end
	end

	function DIALOGUE:GiveCredits(client, amount)
		local char = CharOf(client)
		if (char and isfunction(char.GiveMoney)) then
			char:GiveMoney(math.Round((tonumber(amount) or 0) * ix.balance.Mult("economyDialogueMoney")))
		end
	end

	function DIALOGUE:TakeCredits(client, amount)
		local char = CharOf(client)
		if (char and isfunction(char.TakeMoney)) then
			char:TakeMoney(tonumber(amount) or 0)
		end
	end

	function DIALOGUE:HasCredits(client, amount)
		local char = CharOf(client)

		return (char and isfunction(char.GetMoney) and char:GetMoney() >= (tonumber(amount) or 0)) or false
	end

	function DIALOGUE:HasFaction(client, name)
		local char = CharOf(client)
		if (!char or !isfunction(char.GetFaction)) then return false end

		local fac = ix.faction.Get and ix.faction.Get(name)

		return fac != nil and char:GetFaction() == fac.index
	end

	function DIALOGUE:HasClass(client, name)
		local char = CharOf(client)
		if (!char or !isfunction(char.GetClass)) then return false end

		local class = ix.class.list and ix.class.list[char:GetClass()]

		return class != nil and class.uniqueID == name
	end

	function DIALOGUE:StartQuest(client, id)
		local char = CharOf(client)
		if (char and isfunction(char.SetActiveQuest) and ix.quest and ix.quest.Has and ix.quest:Has(id)) then
			char:SetActiveQuest(id)
		end
	end

	function DIALOGUE:AdvanceQuest(client)
		local char = CharOf(client)
		if (char and ix.quest and ix.quest.Advance) then
			ix.quest:Advance(char)
		end
	end

	function DIALOGUE:AddQuestProgress(client, amount)
		local char = CharOf(client)
		if (char and ix.quest and ix.quest.AddProgress) then
			ix.quest:AddProgress(char, tonumber(amount) or 1)
		end
	end
end

function DIALOGUE:NodeRevealTime(node, language)
	local rolls = self.voiceRolls and self.voiceRolls[self.nodeID]

	return ix.dialogues:CalculateNodeRevealTime(node, language, rolls)
end

function DIALOGUE:NodeHoldTime(node, language)
	if (!istable(node)) then return 0 end

	return math.max(
		ix.dialogues:ComputeReadTime(node.text, node.soundDuration, node.sound),
		DIALOGUE.NodeRevealTime(self, node, language) + ix.dialogues.LINE_TAIL
	)
end

function DIALOGUE:PendingRevealTime(language)
	local node = self and self:GetCurrentNode()
	if (!istable(node) or !self.nodeEnteredAt) then return 0 end

	return math.max(0, DIALOGUE.NodeRevealTime(self, node, language) - (CurTime() - self.nodeEnteredAt))
end

function DIALOGUE:VoiceOutcome(voice, bHeard)
	if (istable(voice) and tonumber(voice.dc)) then return bHeard and true or false end

	return self and self.checkOutcome
end

function DIALOGUE:RollVoice(nodeID, index, voice, floorChar)
	local dc = tonumber(voice and voice.dc)
	if (!dc) then return true end

	self.voiceRolls = self.voiceRolls or {}
	self.voiceRolls[nodeID] = self.voiceRolls[nodeID] or {}

	local cached = self.voiceRolls[nodeID][index]
	if (cached != nil) then return cached.ok, cached end

	local modifier = 0
	if (voice.skill and floorChar and isfunction(floorChar.GetSkillModifier)) then
		modifier = floorChar:GetSkillModifier(voice.skill) or 0
	end

	local die = math.random(1, ix.dialogues.VOICE_DIE)
	local record = {
		die = die,
		modifier = modifier,
		dc = dc,
		total = die + modifier
	}

	if (die == ix.dialogues.VOICE_DIE) then
		record.ok, record.crit = true, true
	elseif (die == 1) then
		record.ok, record.botch = false, true
	else
		record.ok = record.total >= dc
	end

	self.voiceRolls[nodeID][index] = record

	return record.ok, record
end

ix.meta.dialogue = DIALOGUE
