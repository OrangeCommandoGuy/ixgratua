ix.quest = ix.quest or {}
ix.quest.nodeVisits = ix.quest.nodeVisits or setmetatable({}, {__mode = "k"})

local PLUGIN = PLUGIN

function ix.quest:GetNodeVisit(runtime)
	local visit = self.nodeVisits[runtime]
	if (!visit) then
		visit = {}
		self.nodeVisits[runtime] = visit
	end

	return visit
end

function ix.quest:Persist(character)
	character:SetActiveQuestsData(character:GetActiveQuests())
end

function ix.quest:GetClientDefinition(def)
	self.clientDefCache = self.clientDefCache or {}
	if (self.clientDefCache[def.id]) then
		return self.clientDefCache[def.id]
	end

	local out = {
		id = def.id,
		name = def.name,
		description = def.description,
		start = def.start,
		bRepeatable = def.bRepeatable,
		bCrewQuest = def.bCrewQuest,
		bBounty = def.bBounty,
		category = def.category,
		chapter = def.chapter,
		code = def.code,
		sub = def.sub,
		giver = def.giver,
		region = def.region,
		difficulty = def.difficulty,
		rewardSum = def.rewardSum,
		rewardChips = def.rewardChips,
		nodes = {}
	}

	for nodeID, node in pairs(def.nodes or {}) do
		local clientNode = {
			type = node.type or "objective",
			title = node.title,
			description = node.description,
			next = node.next
		}

		if (clientNode.type == "objective") then
			clientNode.subobjectives = {}
			clientNode.objMode = node.objMode

			for i, sub in ipairs(self:GetObjectiveList(node)) do
				local objective = self:GetObjective(sub.objective)
				local timed = objective and objective.bTimed or nil
				clientNode.subobjectives[i] = {
					objective = sub.objective,
					objectiveName = objective and objective.name or sub.objective,
					max = self:GetObjectiveMax(sub.objective, sub.args),
					description = sub.description,
					optional = sub.optional or nil,
					timed = timed,
					duration = timed and math.max(0, tonumber(sub.args and sub.args.duration) or 30) or nil,
					fail = timed and (sub.args and (sub.args.fail == true or sub.args.fail == "true")) or nil
				}

				local m = self:GetObjectiveMarker(sub.objective, sub.args)
				if (istable(m)) then
					clientNode.markers = clientNode.markers or {}
					clientNode.markers[#clientNode.markers + 1] = m
					clientNode.marker = clientNode.marker or m
				end
			end

			local first = clientNode.subobjectives[1]
			if (first) then
				clientNode.objective = first.objective
				clientNode.objectiveName = first.objectiveName
				clientNode.max = first.max
				clientNode.description = clientNode.description or first.description
			end
		elseif (clientNode.type == "dialogue") then
			clientNode.dialogue = node.dialogue
		elseif (clientNode.type == "complete") then
			clientNode.nextQuest = node.nextQuest
		end

		if (istable(node.rewards)) then
			clientNode.rewards = node.rewards
		end

		out.nodes[nodeID] = clientNode
	end

	self.clientDefCache[def.id] = out

	return out
end

function ix.quest:SyncDefinition(character, questID)
	local client = character:GetPlayer()
	if (!IsValid(client)) then
		return
	end

	local def = self:Get(questID)
	if (!def) then
		return
	end

	netstream.Start(client, "ixQuestDefinition", self:GetClientDefinition(def))
end

function ix.quest:RewardSummary(rewards)
	if (!istable(rewards)) then
		return nil
	end

	local parts = {}
	if (tonumber(rewards.money) and rewards.money > 0) then
		parts[#parts + 1] = L("questSCr2", rewards.money)
	end

	if (tonumber(rewards.crewXP) and rewards.crewXP > 0) then
		parts[#parts + 1] = "*+"..rewards.crewXP.." XP*"
	end

	if (istable(rewards.items)) then
		for itemID, qty in pairs(rewards.items) do
			parts[#parts + 1] = (tonumber(qty) or 1).."× "..tostring(itemID)
		end
	end

	return #parts > 0 and table.concat(parts, " · ") or nil
end

function ix.quest:GrandNotify(client, questID, data)
	if (!IsValid(client)) then
		return
	end
	data = data or {}

	if (ix.gratua and isfunction(ix.gratua.SendGrandNotify)) then
		ix.gratua.SendGrandNotify(client, {
			type = "quest",
			accent = data.accent,
			label = data.label,
			aurebesh = data.aurebesh,
			title = self:GetName(questID),
			sub = data.sub
		})
	elseif (data.langKey) then
		client:NotifyLocalized(data.langKey, self:GetName(questID))
	end
end

function ix.quest:GetParty(character, questID)
	local def = self:Get(questID)

	if (def and def.bCrewQuest and isfunction(character.HasCrew)) then
		local crew = character:HasCrew(true)

		if (crew and isfunction(crew.GetActiveMembers)) then
			if (!crew:GetMember(character:GetID())) then
				return {}
			end

			local party = {}

			for _, member in ipairs(crew:GetActiveMembers()) do
				local memberChar = member:GetCharacter()
				if (memberChar and crew:GetMember(memberChar:GetID())) then
					party[#party + 1] = memberChar
				end
			end

			if (#party > 0) then
				return party
			end
		end
	end

	return {character}
end

function ix.quest:GetCrewRuntime(character, questID)
	local def = self:Get(questID)
	local crew = def and def.bCrewQuest and isfunction(character.HasCrew) and character:HasCrew(true)

	if (!crew or !crew:GetMember(character:GetID()) or crew:GetActiveQuestID() != questID) then
		return
	end

	for _, partyChar in ipairs(self:GetParty(character, questID)) do
		local runtime = partyChar:GetActiveQuest(questID)

		if (runtime and runtime.questID == questID and def.nodes[runtime.node]) then
			return runtime
		end
	end
end

function ix.quest:MirrorToCrew(character, questID)
	local def = self:Get(questID)
	if (!def or !def.bCrewQuest) then
		return
	end

	local rt = character:GetActiveQuest(questID)
	if (!rt) then
		return
	end

	local sourceEntry = self:GetNodeVisit(rt).entry

	for _, partyChar in ipairs(self:GetParty(character, questID)) do
		if (partyChar:GetID() == character:GetID()) then continue end

		local quests = partyChar:GetActiveQuests()
		local previous = quests[questID]
		if (!previous) then continue end

		local mirror = {
			questID = questID,
			node = rt.node,
			progress = rt.progress,
			obj = table.Copy(rt.obj or {}),
			vars = table.Copy(rt.vars or {}),
			timerEnd = istable(rt.timerEnd) and table.Copy(rt.timerEnd) or nil,
			timerReal = istable(rt.timerReal) and table.Copy(rt.timerReal) or nil,
			objFailed = istable(rt.objFailed) and table.Copy(rt.objFailed) or nil
		}

		local previousVisit = self:GetNodeVisit(previous)
		local sameVisit = previous.node == rt.node and previousVisit.entry == sourceEntry
		self.nodeVisits[mirror] = sameVisit and previousVisit or {entry = sourceEntry}

		quests[questID] = mirror
		partyChar:SetActiveQuestsData(quests)
	end
end

function ix.quest:MeetsRequirements(character, def)
	if (character:HasFinishedQuest(def.id) and !def.bRepeatable) then
		return false, "already finished"
	end

	if (def.bCrewQuest and isfunction(character.HasCrew)) then
		local crew = character:HasCrew(true)

		if (!crew or !crew:GetMember(character:GetID())) then
			return false, "requires a crew"
		end

		if (!def.bRepeatable and self:GetCrewFinished(crew)[def.id]) then
			return false, "already finished"
		end
	end

	if (istable(def.requires) and !self:EvalConditions(def.requires, character, nil)) then
		return false, "prerequisites not met"
	end

	if (isfunction(def.requiresLua)) then
		local ok, result = pcall(def.requiresLua, character)
		if (!ok) then
			ErrorNoHalt("[ixQuest] requiresLua error in "..tostring(def.id)..": "..tostring(result).."\n")

			return false, "prerequisite errored"
		end

		if (result == false) then
			return false, "prerequisites not met"
		end
	end

	return true
end

function ix.quest:Start(character, questID, freshCrew)
	if (!character) then
		return false, "no character"
	end

	local def = self:Get(questID)
	if (!def) then
		return false, "unknown quest '"..tostring(questID).."'"
	end

	if (character:HasActiveQuest(questID)) then
		return false, "already active"
	end

	local ok, reason = self:MeetsRequirements(character, def)
	if (!ok) then
		return false, reason
	end

	local runtime
	local crew = def.bCrewQuest and isfunction(character.HasCrew) and character:HasCrew(true)

	if (!freshCrew and def.bBounty == true and crew and crew:GetActiveQuestID() == questID) then
		local shared = self:GetCrewRuntime(character, questID)

		if (!shared) then
			return false, "crew quest unavailable"
		end

		runtime = table.Copy(shared)
		self:NormalizeRuntime(runtime)
	end

	local quests = character:GetActiveQuests()
	quests[questID] = runtime or {
		questID = questID,
		node = def.start,
		progress = 0,
		vars = self:SeedVariables(def)
	}
	character:SetActiveQuestsData(quests)
	character:ClearAbandonedQuest(questID)
	character:SetPinnedQuest(questID)
	self:SyncDefinition(character, questID)

	if (runtime) then
		self:ResumeQuest(character, questID)
	else
		self:EnterNode(character, questID, def.start, true)
	end

	hook.Run("OnQuestStarted", character, questID, def)

	local client = character:GetPlayer()
	if (IsValid(client)) then
		self:GrandNotify(client, questID, {
			accent = "cyan",
			label = L("questBeatNew"),
			aurebesh = "NEW CONTRACT",
			sub = def.description,
			langKey = "questStarted"
		})
	end

	return true
end

function ix.quest:EnterNode(character, questID, nodeID, initialEntry)
	local rt = character:GetActiveQuest(questID)
	if (!rt or !rt.questID) then
		return
	end

	local def = self:Get(questID)
	if (!def) then
		return
	end

	local node = def.nodes[nodeID]
	if (!node) then
		return self:Complete(character, questID)
	end

	self.nodeVisits[rt] = initialEntry and {} or {entry = {}}
	rt.node = nodeID
	rt.progress = 0
	rt.obj = {}
	rt.timerEnd = nil
	rt.timerReal = nil
	rt.objFailed = nil
	self:Persist(character)

	if (isfunction(node.onEnter)) then
		local ok, err = pcall(node.onEnter, character, rt)
		if (!ok) then
			ErrorNoHalt("[ixQuest] onEnter error in "..questID..":"..nodeID..": "..tostring(err).."\n")
		end
	end

	self:RunActions(character, questID, node.actions)

	hook.Run("OnQuestNodeEntered", character, questID, nodeID, node)

	local nodeType = node.type or "objective"

	if (nodeType == "objective") then
		for subIndex, sub in ipairs(self:GetObjectiveList(node)) do
			local objective = self:GetObjective(sub.objective)
			if (objective and isfunction(objective.OnStart)) then
				objective:OnStart(
					character,
					questID,
					nodeID,
					subIndex,
					self:NormalizeArgs(sub.objective, sub.args)
				)
			end
		end

		if (character:HasActiveQuest(questID) and character:GetActiveQuest(questID).node == nodeID
			and self:AreObjectivesComplete(character, questID)) then
			self:Advance(character, questID)
		end
	elseif (nodeType == "dialogue") then
		self:StartDialogueNode(character, questID, node)
	elseif (nodeType == "branch") then
		self:EvaluateBranch(character, questID, node)
	elseif (nodeType == "complete") then
		self:Complete(character, questID, node)
	elseif (nodeType == "fail") then
		self:Fail(character, questID, node)
	end
end

local function ReindexByNumber(t)
	if (!istable(t)) then
		return t
	end

	local out, changed = {}, false

	for k, v in pairs(t) do
		local nk = tonumber(k)
		if (nk != nil) then
			out[nk] = v
			if (nk != k) then
				changed = true
			end
		else
			out[k] = v
		end
	end

	return changed and out or t
end

function ix.quest:NormalizeRuntime(rt)
	if (!istable(rt)) then
		return false
	end

	local oObj, oEnd, oReal, oFail = rt.obj, rt.timerEnd, rt.timerReal, rt.objFailed
	rt.obj = ReindexByNumber(rt.obj)
	rt.timerEnd = ReindexByNumber(rt.timerEnd)
	rt.timerReal = ReindexByNumber(rt.timerReal)
	rt.objFailed = ReindexByNumber(rt.objFailed)

	return rt.obj != oObj or rt.timerEnd != oEnd or rt.timerReal != oReal or rt.objFailed != oFail
end

function ix.quest:ResumeQuest(character, questID)
	local rt = character:GetActiveQuest(questID)
	if (rt and rt.questID and self:NormalizeRuntime(rt)) then
		self:Persist(character)
	end

	local node = rt and rt.questID and self:GetNode(questID, rt.node)
	if (!node) then return end

	local nodeType = node.type or "objective"

	if (nodeType == "objective") then
		for subIndex, sub in ipairs(self:GetObjectiveList(node)) do
			local objective = self:GetObjective(sub.objective)
			if (objective and isfunction(objective.OnLoad)) then
				objective:OnLoad(
					character,
					questID,
					rt.node,
					subIndex,
					self:NormalizeArgs(sub.objective, sub.args)
				)
			end
		end
	elseif (nodeType == "dialogue") then
		self:StartDialogueNode(character, questID, node)
	end
end

function ix.quest:ResumeQuests(character)
	if (!character) then
		return
	end

	local ids = {}

	for questID in pairs(character:GetActiveQuests()) do
		ids[#ids + 1] = questID
	end

	for _, questID in ipairs(ids) do
		self:ResumeQuest(character, questID)
	end
end

function ix.quest:IsObjectiveRequired(sub)
	if (!istable(sub) or sub.optional) then
		return false
	end

	local objective = self:GetObjective(sub.objective)
	if (objective and isfunction(objective.GatesCompletion)
		and !objective:GatesCompletion(self:NormalizeArgs(sub.objective, sub.args))) then
		return false
	end

	return true
end

function ix.quest:AreObjectivesComplete(character, questID)
	local rt = character:GetActiveQuest(questID)
	local node = rt and self:GetNode(questID, rt.node)
	if (!node) then
		return false
	end

	local anyMode = node.objMode == "any"
	local gating, done = 0, 0

	for subIndex, sub in ipairs(self:GetObjectiveList(node)) do
		if (self:IsObjectiveRequired(sub)) then
			gating = gating + 1
			if ((rt.obj and rt.obj[subIndex] or 0) >= self:GetObjectiveMax(sub.objective, sub.args)) then
				done = done + 1
			end
		end
	end

	if (gating == 0) then
		return true
	end

	return anyMode and (done > 0) or (done >= gating)
end

function ix.quest:AddObjectiveProgress(character, questID, subIndex, amount)
	local rt = character:GetActiveQuest(questID)
	if (!rt or !rt.questID) then
		return
	end

	local node = self:GetNode(questID, rt.node)
	if (!node or (node.type or "objective") != "objective") then
		return
	end

	local sub = self:GetObjectiveList(node)[subIndex]
	if (!sub) then
		return
	end

	local max = self:GetObjectiveMax(sub.objective, sub.args)
	rt.obj = istable(rt.obj) and rt.obj or {}
	rt.obj[subIndex] = math.Clamp((rt.obj[subIndex] or 0) + (amount or 1), 0, max)
	rt.progress = rt.obj[1] or 0
	self:Persist(character)

	hook.Run("OnQuestProgress", character, questID, rt.node, rt.obj[subIndex], max, subIndex)
	self:MirrorToCrew(character, questID)

	if (self:AreObjectivesComplete(character, questID)) then
		self:Advance(character, questID)
	end
end

function ix.quest:CompleteObjective(character, questID, subIndex)
	self:AddObjectiveProgress(character, questID, subIndex, math.huge)
end

function ix.quest:FailObjective(character, questID, subIndex)
	local rt = character:GetActiveQuest(questID)
	if (!rt or !rt.questID) then
		return
	end

	rt.objFailed = istable(rt.objFailed) and rt.objFailed or {}
	if (rt.objFailed[subIndex]) then
		return
	end

	rt.objFailed[subIndex] = true
	self:Persist(character)

	hook.Run("OnQuestObjectiveFailed", character, questID, rt.node, subIndex)
	self:MirrorToCrew(character, questID)
end

function ix.quest:AddProgress(character, questID, amount)
	if (isnumber(questID)) then
		questID, amount = nil, questID
	end

	questID = questID or character:GetPinnedQuestID()

	local rt = character:GetActiveQuest(questID)
	if (!rt or !rt.questID) then
		return
	end

	local node = self:GetNode(questID, rt.node)
	if (!node or (node.type or "objective") != "objective") then
		return
	end

	local target = 1

	for subIndex, sub in ipairs(self:GetObjectiveList(node)) do
		if (self:IsObjectiveRequired(sub) and (rt.obj and rt.obj[subIndex] or 0) < self:GetObjectiveMax(sub.objective, sub.args)) then
			target = subIndex
			break
		end
	end

	self:AddObjectiveProgress(character, questID, target, amount or 1)
end

function ix.quest:SetProgress(character, questID, value)
	if (isnumber(questID)) then
		questID, value = nil, questID
	end

	questID = questID or character:GetPinnedQuestID()

	local rt = character:GetActiveQuest(questID)
	if (!rt or !rt.questID) then
		return
	end

	rt.obj = istable(rt.obj) and rt.obj or {}
	rt.obj[1] = 0
	rt.progress = 0
	self:Persist(character)
	self:AddObjectiveProgress(character, questID, 1, value)
end

function ix.quest:Advance(character, questID)
	questID = questID or character:GetPinnedQuestID()

	local rt = character:GetActiveQuest(questID)
	if (!rt or !rt.questID) then
		return
	end

	local node = self:GetNode(questID, rt.node)
	if (!node) then
		return self:Complete(character, questID)
	end

	hook.Run("OnQuestNodeCompleted", character, questID, rt.node)

	if (node.next) then
		if (istable(node.rewards)) then
			self:GrantRewards(character, questID, node.rewards)
		end

		self:EnterNode(character, questID, node.next)
	else
		self:Complete(character, questID, node)
	end

	local result = character:GetActiveQuest(questID)
	if (result and result.questID) then
		self:MirrorToCrew(character, questID)
	end
end

local function BranchMatches(self, branch, character, rt)
	local hasDecl = istable(branch.conditions) and #branch.conditions > 0
	local hasLua = isfunction(branch.condition)

	if (!hasDecl and !hasLua) then
		return true
	end

	if (hasDecl and !self:EvalConditions(branch.conditions, character, rt)) then
		return false
	end

	if (hasLua) then
		local ok, result = pcall(branch.condition, character, rt)
		if (!ok or !result) then
			return false
		end
	end

	return true
end

function ix.quest:EvaluateBranch(character, questID, node)
	local rt = character:GetActiveQuest(questID)
	if (!rt) then
		return
	end

	local chosen

	for _, branch in ipairs(node.branches or {}) do
		if (BranchMatches(self, branch, character, rt)) then
			chosen = branch.next
			break
		end
	end

	if (chosen and self:GetNode(questID, chosen)) then
		self:EnterNode(character, questID, chosen)
	else
		self:Complete(character, questID)
	end
end

function ix.quest:GrantCharacterRewards(character, rewards)
	if (!istable(rewards)) then
		return
	end

	if (isnumber(rewards.money) and rewards.money != 0 and isfunction(character.GiveMoney)) then
		local money = math.Round(rewards.money * ix.balance.Mult("economyQuestMoney"))

		if (money != 0) then
			pcall(function() character:GiveMoney(money) end)
		end
	end

	if (istable(rewards.items) and isfunction(character.GetInventory)) then
		local inventory = character:GetInventory()
		if (inventory) then
			for itemID, quantity in pairs(rewards.items) do
				for _ = 1, (tonumber(quantity) or 1) do
					pcall(function() inventory:Add(itemID) end)
				end
			end
		end
	end

	if (istable(rewards.setFlags)) then
		for flag, value in pairs(rewards.setFlags) do
			character:SetQuestFlag(flag, value)
		end
	end

	hook.Run("OnQuestRewardGranted", character, rewards)
end

function ix.quest:GrantRewards(character, questID, rewards)
	if (!istable(rewards) or table.IsEmpty(rewards)) then
		return
	end

	local def = self:Get(questID)

	if (def and def.bCrewQuest and rewards.crewXP and isfunction(character.HasCrew)) then
		local crew = character:HasCrew(true)
		if (crew and isfunction(crew.AddXP)) then
			pcall(function() crew:AddXP(rewards.crewXP, true) end)
		end
	end

	local party = self:GetParty(character, questID)
	local share = ix.balance.PartyShare(#party)
	local granted = rewards

	if (share != 1 and isnumber(rewards.money)) then
		granted = {}

		for key, value in pairs(rewards) do
			granted[key] = value
		end

		granted.money = rewards.money * share
	end

	for _, partyChar in ipairs(party) do
		if (partyChar:HasActiveQuest(questID)) then
			self:GrantCharacterRewards(partyChar, granted)
		end
	end
end

function ix.quest:GetCrewFinished(crew)
	if (crew and isfunction(crew.GetFinishedQuests)) then
		return crew:GetFinishedQuests()
	end

	return istable(crew and crew.finishedQuests) and crew.finishedQuests or {}
end

function ix.quest:FinishParty(character, questID, langKey, bMarkFinished, grand)
	grand = grand or {}
	grand.langKey = langKey

	for _, partyChar in ipairs(self:GetParty(character, questID)) do
		if (partyChar:HasActiveQuest(questID)) then
			if (bMarkFinished) then
				partyChar:MarkQuestFinished(questID)
			end

			self:Clear(partyChar, questID)

			local ply = partyChar:GetPlayer()
			if (IsValid(ply)) then
				self:GrandNotify(ply, questID, grand)
			end
		end
	end

	local def = self:Get(questID)

	if (bMarkFinished and def and def.bCrewQuest and isfunction(character.HasCrew)) then
		local crew = character:HasCrew(true)

		if (crew) then
			if (isfunction(crew.MarkQuestFinished)) then
				crew:MarkQuestFinished(questID)
			end

			if (isfunction(crew.ClearActiveQuest)) then
				crew:ClearActiveQuest(questID)
			end
		end
	end
end

function ix.quest:Complete(character, questID, node)
	questID = questID or character:GetPinnedQuestID()

	local rt = character:GetActiveQuest(questID)
	if (!rt or !rt.questID) then
		return
	end

	local def = self:Get(questID)
	local rewards = (node and node.rewards) or (def and def.rewards) or {}

	self:GrantRewards(character, questID, rewards)
	self:FinishParty(character, questID, "questCompleted", true, {
		label = L("questBeatDone"),
		aurebesh = "CONTRACT COMPLETE",
		sub = self:RewardSummary(rewards)
	})

	if (node and isfunction(node.onComplete)) then
		pcall(node.onComplete, character, rt)
	end

	hook.Run("OnQuestCompleted", character, questID, def)

	local nextQuest = (node and node.nextQuest) or (def and def.nextQuest)
	if (nextQuest and self:Has(nextQuest)) then
		character:SetActiveQuest(nextQuest)
	end
end

function ix.quest:Fail(character, questID, node)
	questID = questID or character:GetPinnedQuestID()

	local rt = character:GetActiveQuest(questID)
	if (!rt or !rt.questID) then
		return
	end

	self:FinishParty(character, questID, "questFailed", false, {
		accent = "red",
		label = L("questBeatFail"),
		aurebesh = "CONTRACT FAILED"
	})

	if (node and isfunction(node.onFail)) then
		pcall(node.onFail, character, rt)
	end

	hook.Run("OnQuestFailed", character, questID)
end

function ix.quest:Clear(character, questID)
	local quests = character:GetActiveQuests()
	quests[questID] = nil
	character:SetActiveQuestsData(quests)

	if (character:GetData("ixPinnedQuest") == questID) then
		character:SetPinnedQuest(next(quests))
	end
end

function ix.quest:Abandon(character, questID)
	questID = questID or character:GetPinnedQuestID()
	if (!questID or !character:HasActiveQuest(questID)) then
		return
	end

	self:Clear(character, questID)
	character:MarkQuestAbandoned(questID)
	hook.Run("OnQuestAbandoned", character, questID)
end

function ix.quest:SetFlag(character, flag, value)
	character:SetQuestFlag(flag, value)
end

function ix.quest:GetFlagValue(character, flag)
	return character:GetQuestFlag(flag)
end

function ix.quest:Pin(character, questID)
	if (character:HasActiveQuest(questID)) then
		character:SetPinnedQuest(questID)
	end
end

local pendingDialogue = {}

local function QueuePendingDialogue(client, questID, nodeID)
	local list = pendingDialogue[client]
	if (!list) then
		list = {}
		pendingDialogue[client] = list
	end

	for _, p in ipairs(list) do
		if (p.questID == questID) then
			p.nodeID = nodeID

			return
		end
	end

	list[#list + 1] = {questID = questID, nodeID = nodeID}
end

function ix.quest:StartDialogueNode(character, questID, node)
	local client = character:GetPlayer()
	if (!IsValid(client)) then
		return
	end

	if (!ix.dialogues or !isfunction(ix.dialogues.Has) or !ix.dialogues:Has(node.dialogue)) then
		if (ix.dialogues and isfunction(ix.dialogues.Has) and node.dialogue) then
			ErrorNoHalt(
				"[ixQuest] quest '"..tostring(questID).."' references unknown dialogue '"
				..tostring(node.dialogue).."' — skipping.\n"
			)
		end

		return self:Advance(character, questID)
	end

	local rt = character:GetActiveQuest(questID)
	if (!rt or !rt.questID) then
		return
	end

	local target = IsValid(node.targetEntity) and node.targetEntity or client

	local seedVars = table.Copy(rt.vars or {})
	seedVars.ixQuestAdvance = {questID = questID, node = rt.node}

	local result = ix.dialogues:Start(node.dialogue, target, client, {vars = seedVars})

	if (!isstring(result)) then
		return
	end

	if (result == "initiator already in a dialogue") then
		return QueuePendingDialogue(client, questID, rt.node)
	end

	self:Advance(character, questID)
end

function ix.quest:DrainPendingDialogue(client)
	local list = IsValid(client) and pendingDialogue[client]
	if (!list) then
		return
	end

	local character = client:GetCharacter()
	if (!character) then
		pendingDialogue[client] = nil

		return
	end

	local attempts = #list

	while (attempts > 0 and #list > 0) do
		attempts = attempts - 1

		local p = table.remove(list, 1)
		local rt = character:GetActiveQuest(p.questID)
		if (rt and rt.questID and rt.node == p.nodeID) then
			local node = self:GetNode(p.questID, rt.node)
			if (node and (node.type or "objective") == "dialogue") then
				self:StartDialogueNode(character, p.questID, node)
				if (IsValid(client) and client.ixCurrentDialogue) then
					break
				end
			end
		end
	end

	if (#list == 0) then
		pendingDialogue[client] = nil
	end
end

function PLUGIN:PlayerDisconnected(client)
	pendingDialogue[client] = nil
end

function PLUGIN:DialogueEnded(session, bForce)
	if (!session) then
		return
	end

	local ender = session.initiator
	if (IsValid(ender)) then
		timer.Simple(0, function()
			if (IsValid(ender)) then
				ix.quest:DrainPendingDialogue(ender)
			end
		end)
	end

	if (bForce) then
		return
	end

	local ctx = session.ctx
	local tag = ctx and ctx.vars and ctx.vars.ixQuestAdvance
	if (!istable(tag)) then
		return
	end

	local client = session.initiator
	if (!IsValid(client)) then
		return
	end

	local character = client:GetCharacter()
	if (!character) then
		return
	end

	local rt = character:GetActiveQuest(tag.questID)
	if (!rt or rt.node != tag.node) then
		return
	end

	rt.vars = rt.vars or {}

	local function Merge(source)
		if (!istable(source)) then
			return
		end

		for key, value in pairs(source) do
			if (key != "ixQuestAdvance") then
				rt.vars[key] = value
			end
		end
	end

	Merge(ctx.vars)
	Merge(ctx.flags)
	ix.quest:Persist(character)

	ix.quest:Advance(character, tag.questID)
end
