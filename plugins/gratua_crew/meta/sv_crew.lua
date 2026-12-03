local CREW = ix.meta.crew or {}
CREW.__index = CREW
CREW.id = ""
CREW.level = 1
CREW.xp = 0
CREW.activeQuest = false
CREW.members = {}

local MAX_CREW_LEVEL = MAX_CREW_LEVEL
local RANK_POLICY_TIMEOUT = 8

function CREW:New(id)
	return setmetatable({
		id = id,
		activeQuest = false,
		members = {},
		xp = 0,
		level = 1
	}, self)
end

local function NormalizeMembers(members)
	local out = {}

	for key, member in pairs(members or {}) do
		local id = tonumber(member.characterID) or tonumber(key) or key
		member.characterID = tonumber(member.characterID) or id
		out[id] = member
	end

	return out
end

function CREW:FromRow(data)
	return setmetatable({
		id = data.id,
		level = tonumber(data.level),
		xp = tonumber(data.xp),
		activeQuest = data.activeQuest or false,
		members = NormalizeMembers(data.members and util.JSONToTable(data.members) or {}),
		finishedQuests = data.finishedQuests and util.JSONToTable(data.finishedQuests) or {}
	}, self)
end

function CREW:__tostring()
	return "CREW-"..self.id
end

function CREW:__eq(other)
	return self:GetID() == other:GetID()
end

function CREW:GetXPRequired()
	return ix.crew:GetXPRequired(self.level)
end

function CREW:AddXP(amount, isQuest)
	if (amount <= 0) then return end

	if (self.level >= MAX_CREW_LEVEL) then return end

	if (isQuest) then
		amount = amount * (ix.config.Get("crewXPQuestMult", 1) or 1)
	end

	amount = math.floor(amount * ix.balance.Mult("progressionCrewXP"))

	if (amount <= 0) then return end

	self.xp = self.xp + amount
	hook.Run("OnCrewXPGained", self, amount)

	local oldLevel = self.level

	while (self.level < MAX_CREW_LEVEL) do
		local required = self:GetXPRequired()
		if (self.xp < required) then
			break
		end

		self.xp = self.xp - required
		self.level = self.level + 1

		hook.Run("OnCrewLevelUp", self, self.level - 1, self.level)
	end

	if (self.level >= MAX_CREW_LEVEL) then
		self.xp = 0
	end

	self:UpdateDB()

	local members = self:GetActiveMembers()
	ix.crew:SyncCrew(members, self:GetID(), "xp", self.xp, false)

	if (self.level != oldLevel) then
		ix.crew:SyncCrew(members, self:GetID(), "level", self.level, false)
	end
end

function CREW:SetActiveQuest(questID, initiator)
	local def = ix.quest:Get(questID)
	if (!def) then return false, "unknown quest" end

	local activeQuest = self:GetActiveQuestID()

	if (activeQuest and activeQuest != "") then
		return false, "crew quest already active"
	end

	local members = self:GetActiveMembers()
	initiator = initiator or members[1] and members[1]:GetCharacter()

	if (!initiator or !rawequal(initiator:HasCrew(true), self)) then
		return false, "requires a crew member"
	end

	local allowed, reason = ix.quest:MeetsRequirements(initiator, def)
	if (!allowed) then return false, reason end

	self.activeQuest = questID
	local started, startReason = ix.quest:Start(initiator, questID, true)

	if (!started) then
		self.activeQuest = false

		return false, startReason
	end

	for _, member in ipairs(members) do
		if (self.activeQuest != questID) then break end

		local character = member:GetCharacter()

		if (character and character:GetID() != initiator:GetID()) then
			ix.quest:Start(character, questID, true)
		end
	end

	self:UpdateDB()
	ix.crew:SyncCrew(members, self:GetID(), "activeQuest", self.activeQuest, false)

	return true
end

function CREW:GetActiveQuest()
	return ix.quest and ix.quest.list[self.activeQuest] or false
end

function CREW:GetActiveQuestID()
	return self.activeQuest
end

function CREW:ClearActiveQuest(questID)
	if (!self.activeQuest or (questID and self.activeQuest != questID)) then
		return
	end

	self.activeQuest = false
	self:UpdateDB()
	ix.crew:SyncCrew(self:GetActiveMembers(), self:GetID(), "activeQuest", false, false)
end

function CREW:ReleaseInactiveQuest(questID)
	if (self:GetActiveQuestID() != questID) then
		return false
	end

	local loaded = ix.char and ix.char.loaded or {}
	local active = {}

	for _, client in ipairs(self:GetActiveMembers()) do
		local character = client:GetCharacter()

		if (character) then
			active[character:GetID()] = character
		end
	end

	for key, member in pairs(self:GetMembers()) do
		local characterID = tonumber(member.characterID) or tonumber(key) or key
		local character = active[characterID] or loaded[characterID] or loaded[tostring(characterID)]

		if (!character or character:HasActiveQuest(questID)) then
			return false
		end
	end

	self:ClearActiveQuest(questID)

	return true
end

function CREW:GetFinishedQuests()
	self.finishedQuests = istable(self.finishedQuests) and self.finishedQuests or {}

	return self.finishedQuests
end

function CREW:MarkQuestFinished(questID)
	self:GetFinishedQuests()[questID] = true
	self:UpdateDB()
end

function CREW:GetID()
	return self.id
end

function CREW:GetLevel()
	return self.level
end

function CREW:GetXP()
	return self.xp
end

function CREW:GetDepot()
	return ix.crew.depotList[self:GetID()]
end

function CREW:CheckRecipeExecution(characterID, recipeID, seal)
	local allowed, reason = ix.crew:CanCraft(self, recipeID)
	if (!allowed) then return false, reason end

	local def = ix.crew:GetRecipe(recipeID)
	if (seal and def:GetFabricatorSeal() != seal) then return false, "recipeInvalid" end

	if (characterID and !self:MemberHasPermission(characterID, "useResources")) then
		return false, "crewNoPermission"
	end

	if (characterID and !self:CanSpendResources(characterID, ix.crew:RecipeResourceCost(def))) then
		return false, "crewQuotaExceeded"
	end

	local depot = self:GetDepot()
	if (!depot) then return false, "recipeNoDepot" end

	if (!seal) then return true, nil, def, depot end

	local cost, output = def.cost or {}, def.output or {}

	for _, key in ipairs(ix.crew.RECIPE_MATERIALS) do
		local gain = output[key] or 0
		local need = cost[key] or 0
		local stored = depot[key] or 0

		if (gain > 0 and gain > depot:GetMaterialCapacity(key) - (stored - need)) then
			return false, "recipeDepotFull"
		end
	end

	return true, nil, def, depot
end

function CREW:GetName()
	return self.name or self.id
end

function CREW:SetName(name)
	self.name = name
	ix.crew:SaveCrewSettings(self)
	ix.crew:SyncCrew(self:GetActiveMembers(), self:GetID(), "name", self.name, false)
end

function CREW:GetMembers()
	return self.members
end

function CREW:UpdateDB()
	ix.crew:UpdateCrew(self:GetID(), self)
end

function CREW:IsDefault()
	return self:GetID() == ix.crew.defaultID
end

function CREW:GetMember(characterID)
	return self.members[characterID] or self.members[tostring(characterID)]
end

function CREW:GetMemberCount()
	local count = 0

	for _ in pairs(self.members) do
		count = count + 1
	end

	return count
end

function CREW:GetMemberRank(characterID)
	local member = self:GetMember(characterID)

	return member and member.rank or nil
end

local DEFAULT_RANK = "member"

local function NormalizeRank(rank)
	if (rank == nil or rank == "" or rank == "none") then
		return DEFAULT_RANK
	end

	return rank
end

local function NumID(characterID)
	if (istable(characterID)) then
		characterID = characterID:GetID()
	end

	return tonumber(characterID) or characterID
end

function CREW:GetRanks()
	if (!istable(self.ranks)) then
		self.ranks = ix.crew:DefaultRanks()
	end

	return self.ranks
end

function CREW:GetRankPermissions(rank)
	local ranks = self:GetRanks()
	local def = ranks[rank] or ranks[NormalizeRank(rank)] or ranks[DEFAULT_RANK]

	return (def and def.permissions) or {}
end

function CREW:MemberHasPermission(characterID, perm)
	self:GetRanks()

	return ix.crew:DataMemberHasPermission(self, NumID(characterID), perm)
end

function CREW:SetRankPermission(rank, perm, bValue, onSaved)
	rank = NormalizeRank(rank)

	if (rank == "leader" or !isbool(bValue) or !ix.crew:IsEditableRankPermission(self.id, perm)) then
		return false
	end

	local def = self:GetRanks()[rank]
	if (!istable(def)) then
		return false
	end

	local candidate = table.Copy(self:GetRanks())
	def = candidate[rank]
	local field = self:IsDefault() and "basePermissions" or "permissions"
	def[field] = istable(def[field]) and def[field] or {}
	def[field][perm] = bValue

	return self:CommitRankPolicy(candidate, onSaved)
end

function CREW:CommitRankPolicy(candidate, onSaved)
	if (self.rankWrite or self.ranksReady == false) then return false end

	local serial = ix.crew.loadSerial
	local token = {}
	self.rankWrite = token

	local function IsCurrent()
		return self.rankWrite == token and serial == ix.crew.loadSerial and rawequal(ix.crew.list[self.id], self)
	end

	local function Finish(success)
		if (!IsCurrent()) then return end
		self.rankWrite = nil

		if (success) then
			self.ranks = candidate
			self:PublishRanks()
		end

		if (onSaved) then
			onSaved(success)
		end
	end

	ix.crew:WriteRankPolicy(self, candidate, IsCurrent, Finish)
	if (IsCurrent()) then
		timer.Simple(RANK_POLICY_TIMEOUT, function() Finish(false) end)
	end

	return true
end

function CREW:SetRankResourceLimit(rank, limit)
	if (self.rankWrite) then return false end

	rank = NormalizeRank(rank)

	local ranks = self:GetRanks()
	if (rank == "leader" or !ranks[rank]) then
		return false
	end

	ranks[rank].resourceLimit = math.max(-1, math.floor(tonumber(limit) or -1))

	self:SaveRanks()

	return true
end

function CREW:SaveRanks()
	ix.crew:SaveCrewSettings(self)
	self:PublishRanks()
end

function CREW:PublishRanks()
	hook.Run("OnCrewRanksChanged", self)
	ix.crew:SyncCrew(self:GetActiveMembers(), self:GetID(), "ranks", self.ranks, true)
end

function CREW:GetResourceLimit(characterID)
	characterID = NumID(characterID)

	if (self:IsLeader(characterID) or self:IsDefault()) then
		return -1
	end

	local def = self:GetRanks()[NormalizeRank(self:GetMemberRank(characterID))]

	return def and tonumber(def.resourceLimit) or -1
end

function CREW:GetResourceUsed(characterID)
	characterID = NumID(characterID)

	return (self.resourceUsage and tonumber(self.resourceUsage[characterID])) or 0
end

function CREW:CanSpendResources(characterID, cost)
	local limit = self:GetResourceLimit(characterID)
	if (limit < 0) then
		return true
	end

	return self:GetResourceUsed(characterID) + (tonumber(cost) or 0) <= limit
end

function CREW:RecordResourceSpend(characterID, cost)
	if (self:GetResourceLimit(characterID) < 0) then
		return
	end

	characterID = NumID(characterID)
	self.resourceUsage = self.resourceUsage or {}
	self.resourceUsage[characterID] = (self.resourceUsage[characterID] or 0) + (tonumber(cost) or 0)
end

function CREW:ResetResourceUsage()
	self.resourceUsage = {}
end

function CREW:GetLeaderID()
	for _, member in pairs(self.members) do
		if (member.rank == "leader") then
			return member.characterID
		end
	end

	return nil
end

function CREW:IsLeader(characterID)
	if (istable(characterID)) then
		characterID = characterID:GetID()
	end

	local member = self:GetMember(characterID)

	return member != nil and member.rank == "leader"
end

function CREW:GetMemberName(characterID)
	local member = self:GetMember(NumID(characterID))

	return member and member.name or nil
end

function CREW:RefreshMemberName(character)
	if (!character or !isfunction(character.GetName) or !isfunction(character.GetID)) then
		return false
	end

	local member = self:GetMember(character:GetID())
	if (!member) then
		return false
	end

	local name = character:GetName()
	if (member.name == name) then
		return false
	end

	member.name = name
	self:SyncMembers()

	return true
end

function CREW:SyncMembers()
	self:UpdateDB()
	ix.crew:SyncCrew(self:GetActiveMembers(), self:GetID(), "members", self.members, true)
end

function CREW:SetLeader(characterID)
	local member = self:GetMember(characterID)
	if (!member) then
		return false
	end

	for _, other in pairs(self.members) do
		if (other.rank == "leader") then
			other.rank = "none"
		end
	end

	member.rank = "leader"

	hook.Run("OnCrewLeaderChanged", self, member.characterID)
	self:SyncMembers()

	return true
end

function CREW:SetMemberRank(characterID, rank)
	if (rank == "leader") then
		return self:SetLeader(characterID)
	end

	local member = self:GetMember(characterID)
	if (!member) then
		return false
	end

	member.rank = rank
	self:SyncMembers()

	return true
end

function CREW:AssignMemberRank(targetID, rank)
	local member = self:GetMember(targetID)
	if (!member) then return false, "crewTargetNotInCrew" end
	if (!isstring(rank)) then return false, "crewUnknownRank" end

	rank = string.lower(string.Trim(rank))

	if (rank == "leader") then return false, "crewUsePromote" end
	if (!self:GetRanks()[rank]) then return false, "crewUnknownRank" end
	if (member.rank == "leader") then return false, "crewCannotRankLeader" end

	if (member.rank != rank) then
		self:SetMemberRank(targetID, rank)
	end

	return true, "crewRankSet", member.name or ("#"..targetID), rank
end

function CREW:PromoteNextLeader()
	local bestKey, bestID

	for key, member in pairs(self.members) do
		if (member.rank == "leader") then
			return false
		end

		local id = tonumber(member.characterID) or tonumber(key)
		if (id and (!bestID or id < bestID)) then
			bestID, bestKey = id, key
		end
	end

	if (!bestKey) then
		return false
	end

	self.members[bestKey].rank = "leader"

	hook.Run("OnCrewLeaderChanged", self, self.members[bestKey].characterID)

	return true
end

function CREW:AddMember(character, client)
	self.members[character:GetID()] = {
		characterID = character:GetID(),
		steamID = client:SteamID64(),
		name = isfunction(character.GetName) and character:GetName() or nil,
		rank = next(self.members) == nil and "leader" or "none"
	}

	self:UpdateDB()

	ix.crew:InitialSyncCrew(client)
	ix.crew:SyncCrew(self:GetActiveMembers(), self:GetID(), "members", self.members, true)

	if (isfunction(ix.crew.BackfillMemberQuest)) then
		ix.crew:BackfillMemberQuest(character)
	end
end

function CREW:RemoveMember(character, client)
	local charID = character:GetID()
	local member = self:GetMember(charID)
	if (!member) then
		return
	end

	local bWasLeader = member.rank == "leader"

	self.members[charID] = nil
	self.members[tostring(charID)] = nil

	if (bWasLeader) then
		self:PromoteNextLeader()
	end

	self:UpdateDB()
	ix.crew:SyncCrew(self:GetActiveMembers(), self:GetID(), "members", self.members, true)
end

function CREW:GetActiveMembers()
	local members = {}

	for _, client in player.Iterator() do
		local crew = client:HasCrew(true)
		if (!crew) then continue end

		if (crew.id == self.id) then
			members[#members + 1] = client
		end
	end

	return members
end

ix.meta.crew = CREW
