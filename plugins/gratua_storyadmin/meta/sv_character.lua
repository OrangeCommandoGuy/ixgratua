local CHARACTER = ix.meta.character

function CHARACTER:GetStoryTrail(questID)
	return ix.storyadmin.GetTrail(self:GetID(), questID)
end

function CHARACTER:RecordStoryNode(questID, nodeID)
	local key = ix.storyadmin.TrailKey(self:GetID(), questID)

	ix.storyadmin.trails[key] = ix.storyadmin.PushTrail(ix.storyadmin.trails[key], nodeID)
end

function CHARACTER:GetStoryCrew()
	return isfunction(self.HasCrew) and self:HasCrew(true) or nil
end

function CHARACTER:GetStoryCodex()
	local overrides = isfunction(self.GetCodexOverrides) and self:GetCodexOverrides() or nil

	return ix.storyadmin.CodexOverrides(overrides)
end

function CHARACTER:BuildStoryQuestViews()
	local views = {}

	for questID, runtime in pairs(self:GetActiveQuests()) do
		local def = ix.quest:Get(questID)

		if (def) then
			local view = ix.storyadmin.BuildQuestView(def, runtime, ix.storyadmin.QuestViewOptions())
			view.trail = self:GetStoryTrail(questID)

			views[#views + 1] = view
		else
			views[#views + 1] = ix.storyadmin.MissingQuestView(questID, runtime.node)
		end
	end

	table.sort(views, function(a, b) return a.id < b.id end)

	return views
end

function CHARACTER:BuildStoryEntry(bOffline)
	local client = self:GetPlayer()
	local crew = self:GetStoryCrew()

	local finished = 0
	for _ in pairs(self:GetFinishedQuests()) do
		finished = finished + 1
	end

	local entry = {
		charID = self:GetID(),
		name = self:GetName(),
		steamID = isfunction(self.GetSteamID) and self:GetSteamID() or nil,
		nick = IsValid(client) and client:Nick() or nil,
		offline = bOffline or nil,
		crewID = crew and crew:GetID() or nil,
		crewName = crew and crew:GetName() or nil,
		crewRank = (crew and isfunction(crew.GetMemberRank)) and crew:GetMemberRank(self:GetID()) or nil,
		faction = isfunction(self.GetFaction) and ix.storyadmin.FactionName(self:GetFaction()) or nil,
		money = isfunction(self.GetMoney) and self:GetMoney() or nil,
		pinned = self:GetPinnedQuestID(),
		finished = finished,
		finishedList = ix.storyadmin.SortedKeys(self:GetFinishedQuests()),
		abandoned = ix.storyadmin.SortedKeys(self:GetAbandonedQuests()),
		codex = self:GetStoryCodex(),
		flags = ix.storyadmin.FlagList(self:GetQuestFlags()),
		data = ix.storyadmin.DataList(self:GetData()),
		quests = self:BuildStoryQuestViews(),
		sessions = ix.storyadmin.SessionsFor(client)
	}

	entry.issues = ix.storyadmin.CharacterIssues(entry)

	return entry
end

function CHARACTER:BuildStoryQuestInput(questID, outcome, rewardSum)
	local def = ix.quest:Get(questID)
	local crew = self:GetStoryCrew()
	local trail = self:GetStoryTrail(questID)

	return {
		id = questID,
		name = ix.quest:GetName(questID),
		at = os.time(),
		outcome = outcome,
		node = trail and trail[#trail] or nil,
		crewQuest = def and def.bCrewQuest or false,
		charID = self:GetID(),
		charName = self:GetName(),
		steamID = isfunction(self.GetSteamID) and self:GetSteamID() or nil,
		crewID = crew and crew:GetID() or nil,
		crewName = crew and crew:GetName() or nil,
		trail = trail,
		rewardSum = rewardSum
	}
end
