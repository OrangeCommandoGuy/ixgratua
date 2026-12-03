AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")
include("shared.lua")

local MAX_CONTRACTS = 64
local MAX_OBJECTIVES = 8
local REFRESH_INTERVAL = 2
local ACCEPT_INTERVAL = 1

function ENT:CanAccessTerminal(client)
	if (!IsValid(client) or !client:IsPlayer() or !client:Alive()) then
		return false, "bountyServiceUnavailable"
	end

	local character = client:GetCharacter()
	local crew = character and character:HasCrew(true)
	local owner = self:GetOwnerCrew()

	if (owner == "") then
		return false, "mobUnassigned"
	end

	if (!crew or crew:GetID() != owner or !crew:GetMember(character:GetID())) then
		return false, "mobAccessDenied"
	end

	if (!self:IsConstructed() or self:GetDemolitionProgress() > 0 or IsValid(self:GetBuilderWorker())
		or !ix.quest or !isfunction(ix.quest.Start)) then
		return false, "bountyServiceUnavailable"
	end

	if (client:GetPos():DistToSqr(self:GetPos()) > self.useRange * self.useRange) then
		return false, "crewBuilderTooFar"
	end

	return true, nil, crew, character
end

function ENT:GetBountyStatus(character, crew, def)
	if (!istable(def) or def.bBounty != true or !istable(def.nodes) or !def.nodes[def.start]) then
		return
	end

	if (character:HasActiveQuest(def.id)) then
		return "active"
	end

	if (!ix.quest:MeetsRequirements(character, def)) then
		return
	end

	local active = crew:GetActiveQuestID()

	if (def.bCrewQuest and active and active != "") then
		if (active != def.id or !ix.quest:GetCrewRuntime(character, def.id)) then
			return
		end
	end

	return "available"
end

function ENT:BuildBountyContract(character, def, status)
	local runtime = character:GetActiveQuest(def.id)
	local crewActive = false

	if (!runtime and def.bCrewQuest) then
		runtime = ix.quest:GetCrewRuntime(character, def.id)
		crewActive = runtime != nil
	end

	local node = def.nodes[runtime and runtime.node or def.start]
	local terms = node and node.title
	local objectives = {}
	local objectiveList = node and ix.quest:GetObjectiveList(node) or {}

	for index, sub in ipairs(objectiveList) do
		if (index > MAX_OBJECTIVES) then break end

		local objective = ix.quest:GetObjective(sub.objective)
		local maximum = ix.quest:GetObjectiveMax(sub.objective, sub.args)
		local progress = runtime and runtime.obj and (runtime.obj[index] or runtime.obj[tostring(index)]) or 0
		local description = isstring(sub.description) and sub.description != "" and sub.description
			or objective and L(objective.name or sub.objective) or sub.objective

		objectives[#objectives + 1] = {
			description = ix.quest:FormatDescription(description, progress, maximum, def.name),
			progress = progress,
			max = maximum,
			optional = sub.optional == true,
			failed = runtime and runtime.objFailed and runtime.objFailed[index] == true or false
		}
	end

	if ((!isstring(terms) or terms == "") and node) then
		local descriptions = {}

		for index, sub in ipairs(ix.quest:GetObjectiveList(node)) do
			if (!isstring(sub.description) or sub.description == "") then continue end

			descriptions[#descriptions + 1] = ix.quest:FormatDescription(
				sub.description,
				runtime and runtime.obj and runtime.obj[index] or 0,
				ix.quest:GetObjectiveMax(sub.objective, sub.args),
				def.name
			)
		end

		terms = table.concat(descriptions, " · ")
	end

	local rewards, completeCount = nil, 0

	for _, candidate in pairs(def.nodes) do
		if (candidate.type == "complete") then
			completeCount = completeCount + 1
			rewards = candidate.rewards or def.rewards
		end
	end

	return {
		id = def.id,
		name = def.name,
		code = def.code,
		location = def.region,
		briefing = def.description,
		requirement = terms,
		nodeTitle = node and node.title,
		objectives = objectives,
		objectiveCount = #objectiveList,
		crewQuest = def.bCrewQuest == true,
		crewActive = crewActive,
		repeatable = def.bRepeatable == true,
		status = status,
		rewardText = def.rewardSum or (completeCount <= 1 and ix.quest:RewardSummary(rewards or def.rewards)),
		variableReward = completeCount > 1
	}
end

function ENT:GetBountyContracts(character, crew)
	local active, available = {}, {}

	for _, def in SortedPairs(ix.quest.definitions) do
		local status = self:GetBountyStatus(character, crew, def)
		local list = status == "active" and active or available

		if (status and #list < MAX_CONTRACTS) then
			list[#list + 1] = self:BuildBountyContract(character, def, status)
		end
	end

	for _, contract in ipairs(available) do
		if (#active >= MAX_CONTRACTS) then break end

		active[#active + 1] = contract
	end

	return active
end

function ENT:Use(activator)
	local allowed, reason = self:CanAccessTerminal(activator)

	if (!allowed) then
		if (IsValid(activator) and activator:IsPlayer()) then
			activator:NotifyLocalized(reason)
		end

		return
	end

	scripted_ents.GetStored("ix_crew_structure").t.Use(self, activator)
	self:RefreshTerminal(activator, true)
end

function ENT:RefreshTerminal(client, force)
	local allowed, _, crew, character = self:CanAccessTerminal(client)

	if (!allowed or self:GetUser() != client or client:Get3D2DInteraction() != self) then
		return false
	end

	if (!force and (self.ixBountyRefreshAt or 0) > CurTime()) then
		return false
	end

	self.ixBountyRefreshAt = CurTime() + REFRESH_INTERVAL
	self.ixBountyRevision = (self.ixBountyRevision or 0) + 1
	local contracts = self:GetBountyContracts(character, crew)
	local offered = {}

	for _, contract in ipairs(contracts) do
		if (contract.status == "available") then
			offered[contract.id] = ix.quest:Get(contract.id)
		end
	end

	self.ixBountySession = {
		client = client,
		character = character,
		crew = crew,
		revision = self.ixBountyRevision,
		offered = offered
	}
	netstream.Start(client, "ixCrewBountySync", self, {
		owner = crew:GetID(),
		characterID = character:GetID(),
		revision = self.ixBountyRevision,
		contracts = contracts
	})

	return true
end

function ENT:AcceptBounty(client, questID, revision)
	local allowed, _, crew, character = self:CanAccessTerminal(client)

	if (!allowed or self:GetUser() != client or client:Get3D2DInteraction() != self) then
		return false
	end

	if ((client.ixBountyAcceptAt or 0) > CurTime()) then
		return false
	end

	client.ixBountyAcceptAt = CurTime() + ACCEPT_INTERVAL
	local session = self.ixBountySession
	local def = isstring(questID) and ix.quest:Get(questID)

	if (!session or session.client != client or !rawequal(session.character, character)
		or !rawequal(session.crew, crew) or !isnumber(revision) or revision != session.revision
		or !def or !rawequal(session.offered[questID], def)
		or self:GetBountyStatus(character, crew, def) != "available") then
		client:NotifyLocalized("bountyContractUnavailable")
		self:RefreshTerminal(client, true)

		return false
	end

	self.ixBountySession = nil
	local started = character:SetActiveQuest(questID)

	if (!started) then
		client:NotifyLocalized("questCannotStart")
	end

	self:RefreshTerminal(client, true)

	return started == true
end
