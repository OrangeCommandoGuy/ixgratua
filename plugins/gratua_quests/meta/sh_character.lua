local CHARACTER = ix.meta.character

function CHARACTER:GetActiveQuests()
	local data = self:GetData("ixActiveQuests")

	return istable(data) and data or {}
end

function CHARACTER:GetActiveQuest(questID)
	local all = self:GetActiveQuests()

	if (questID) then
		return all[questID]
	end

	local pinned = self:GetData("ixPinnedQuest")
	if (pinned and all[pinned]) then
		return all[pinned]
	end

	local _, runtime = next(all)

	return runtime or {}
end

function CHARACTER:HasActiveQuest(questID)
	return self:GetActiveQuests()[questID] != nil
end

function CHARACTER:GetActiveQuestCount()
	local count = 0

	for _ in pairs(self:GetActiveQuests()) do
		count = count + 1
	end

	return count
end

function CHARACTER:GetPinnedQuestID()
	local pinned = self:GetData("ixPinnedQuest")
	if (pinned and self:HasActiveQuest(pinned)) then
		return pinned
	end

	return (next(self:GetActiveQuests()))
end

function CHARACTER:GetFinishedQuests()
	local data = self:GetData("ixFinishedQuests")

	return istable(data) and data or {}
end

function CHARACTER:HasFinishedQuest(questID)
	return self:GetFinishedQuests()[questID] == true
end

function CHARACTER:GetAbandonedQuests()
	local data = self:GetData("ixAbandonedQuests")

	return istable(data) and data or {}
end

function CHARACTER:HasAbandonedQuest(questID)
	return self:GetAbandonedQuests()[questID] == true
end

function CHARACTER:GetQuestFlags()
	local data = self:GetData("ixQuestFlags")

	return istable(data) and data or {}
end

function CHARACTER:GetQuestFlag(flag)
	return self:GetQuestFlags()[flag]
end

if (SERVER) then
	function CHARACTER:SetActiveQuestsData(quests)
		self:SetData("ixActiveQuests", istable(quests) and quests or {})
	end

	function CHARACTER:SetPinnedQuest(questID)
		self:SetData("ixPinnedQuest", questID)
	end

	function CHARACTER:MarkQuestFinished(questID)
		local finished = self:GetFinishedQuests()
		finished[questID] = true
		self:SetData("ixFinishedQuests", finished)
	end

	function CHARACTER:ClearFinishedQuest(questID)
		local finished = self:GetFinishedQuests()
		finished[questID] = nil
		self:SetData("ixFinishedQuests", finished)
	end

	function CHARACTER:MarkQuestAbandoned(questID)
		local abandoned = self:GetAbandonedQuests()
		abandoned[questID] = true
		self:SetData("ixAbandonedQuests", abandoned)
	end

	function CHARACTER:ClearAbandonedQuest(questID)
		local abandoned = self:GetAbandonedQuests()
		if (abandoned[questID] == nil) then
			return
		end

		abandoned[questID] = nil
		self:SetData("ixAbandonedQuests", abandoned)
	end

	function CHARACTER:SetQuestFlag(flag, value)
		local flags = self:GetQuestFlags()
		flags[flag] = value
		self:SetData("ixQuestFlags", flags)
	end

	function CHARACTER:SetActiveQuest(questID)
		if (!questID or questID == "") then
			return false, "no quest"
		end

		local def = ix.quest:Get(questID)
		if (!def) then
			return false, "unknown quest"
		end

		if (def.bCrewQuest and isfunction(self.HasCrew)) then
			local crew = self:HasCrew(true)
			if (!crew) then
				return false, "requires a crew"
			end

			if (isfunction(crew.GetActiveQuestID) and crew:GetActiveQuestID() != questID) then
				return crew:SetActiveQuest(questID, self)
			end
		end

		return ix.quest:Start(self, questID)
	end

	function CHARACTER:AbandonQuest(questID)
		ix.quest:Abandon(self, questID)
	end
end
