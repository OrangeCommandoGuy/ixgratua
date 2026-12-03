local CREW = ix.meta.crew or {}
CREW.__index = CREW

function CREW:GetStoryQuestID()
	local questID = isfunction(self.GetActiveQuestID) and self:GetActiveQuestID() or nil

	if (!isstring(questID) or questID == "") then
		return nil
	end

	return questID
end

function CREW:GetStoryFinishedQuests()
	return isfunction(self.GetFinishedQuests) and self:GetFinishedQuests() or {}
end

function CREW:StoryUpdateDB()
	if (isfunction(self.UpdateDB)) then
		self:UpdateDB()
	end
end

function CREW:BuildStoryMembers(questID)
	local members = {}

	for key, member in pairs(isfunction(self.GetMembers) and self:GetMembers() or {}) do
		local charID = tonumber(member.characterID or key)
		local character = charID and ix.char.loaded[charID] or nil

		local entry = {
			charID = charID,
			steamID = member.steamID or ix.storyadmin.CharSteamID(charID),
			rank = member.rank,
			online = character != nil or nil,
			name = ix.storyadmin.CharName(charID)
		}

		if (character and questID) then
			entry.hasQuest = character:HasActiveQuest(questID) or nil
			entry.finishedQuest = character:HasFinishedQuest(questID) or nil
			entry.tracking = (character:GetPinnedQuestID() == questID) or nil
			entry.questCount = character:GetActiveQuestCount()

			local runtime = character:GetActiveQuest(questID)
			local def = ix.quest:Get(questID)

			if (def and istable(runtime) and runtime.questID) then
				local view = ix.storyadmin.BuildQuestView(def, runtime, ix.storyadmin.QuestViewOptions())
				entry.node = view.node
				entry.stageTitle = view.stageTitle
				entry.percent = view.percent
			end
		end

		members[#members + 1] = entry
	end

	table.sort(members, function(a, b)
		if ((a.online == true) != (b.online == true)) then
			return a.online == true
		end

		return tostring(a.name or a.charID) < tostring(b.name or b.charID)
	end)

	return members
end

function CREW:BuildStoryEntry()
	local id = self:GetID()
	local questID = self:GetStoryQuestID()

	local finished = 0
	for _ in pairs(self:GetStoryFinishedQuests()) do
		finished = finished + 1
	end

	local entry = {
		id = id,
		name = isfunction(self.GetName) and self:GetName() or id,
		level = isfunction(self.GetLevel) and self:GetLevel() or nil,
		xp = isfunction(self.GetXP) and self:GetXP() or nil,
		questID = questID,
		questName = questID and ix.quest:GetName(questID) or nil,
		finished = finished,
		finishedList = ix.storyadmin.SortedKeys(self:GetStoryFinishedQuests()),
		members = self:BuildStoryMembers(questID)
	}

	entry.issues = ix.storyadmin.CrewIssues(entry)

	return entry
end

function CREW:StorySetQuest(questID)
	if (!isstring(questID) or !ix.quest:Has(questID) or !isfunction(self.SetActiveQuest)) then
		return false
	end

	return self:SetActiveQuest(questID)
end

function CREW:StoryClearQuest()
	if (!isfunction(self.ClearActiveQuest)) then
		return false
	end

	self:ClearActiveQuest(self:GetActiveQuestID())

	return true
end

function CREW:StorySyncQuest()
	local questID = self:GetStoryQuestID()

	if (!questID or !ix.quest:Has(questID)) then
		return nil
	end

	local repaired = 0

	for _, member in ipairs(self:GetActiveMembers()) do
		local character = member:GetCharacter()

		if (character and !character:HasActiveQuest(questID)) then
			character:ClearFinishedQuest(questID)
			character:ClearAbandonedQuest(questID)

			if (character:SetActiveQuest(questID)) then
				repaired = repaired + 1
			end
		end
	end

	return repaired
end

function CREW:StoryClearFinished()
	if (isfunction(self.GetFinishedQuests)) then
		table.Empty(self:GetFinishedQuests())
		self:StoryUpdateDB()
	end

	return true
end

function CREW:StoryClearFinishedOne(questID)
	if (!isstring(questID) or !isfunction(self.GetFinishedQuests)) then
		return false
	end

	local finished = self:GetFinishedQuests()

	if (finished[questID] == nil) then
		return false
	end

	finished[questID] = nil
	self:StoryUpdateDB()

	return true
end

function CREW:StorySetMemberRank(charID, rank)
	if (!isstring(rank) or !self:GetRanks()[rank]) then
		return false
	end

	self:SetMemberRank(charID, rank)

	return true
end

function CREW:StoryKickMember(charID)
	local character = ix.char.loaded[charID]

	if (character) then
		self:RemoveMember(character, character:GetPlayer())
	else
		self.members[charID] = nil
		self.members[tostring(charID)] = nil
	end

	return true
end

function CREW:StoryDropMember(charID)
	if (!isfunction(self.GetMember) or !self:GetMember(charID)) then
		return false
	end

	self.members[charID] = nil
	self.members[tostring(charID)] = nil
	self:StoryUpdateDB()

	return true
end

ix.meta.crew = CREW
