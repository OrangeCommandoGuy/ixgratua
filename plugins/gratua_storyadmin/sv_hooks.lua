local PLUGIN = PLUGIN

ix.storyadmin.lastRewards = ix.storyadmin.lastRewards or {}

ix.log.AddType("questStarted", function(client, questID, name)
	return string.format("%s started quest '%s' (%s).", client:Name(), tostring(name), tostring(questID))
end)

ix.log.AddType("questCompleted", function(client, questID, name)
	return string.format("%s completed quest '%s' (%s).", client:Name(), tostring(name), tostring(questID))
end)

ix.log.AddType("questFailed", function(client, questID, name)
	return string.format("%s failed quest '%s' (%s).", client:Name(), tostring(name), tostring(questID))
end)

ix.log.AddType("questAbandoned", function(client, questID, name)
	return string.format("%s abandoned quest '%s' (%s).", client:Name(), tostring(name), tostring(questID))
end)

ix.log.AddType("questObjectiveFailed", function(client, questID, nodeID, index)
	return string.format("%s lost objective %s of '%s' at node '%s'.",
		client:Name(), tostring(index), tostring(questID), tostring(nodeID))
end)

ix.log.AddType("dialogueStarted", function(client, defID, count)
	return string.format("%s started dialogue '%s' with %s participant(s).",
		client:Name(), tostring(defID), tostring(count))
end)

ix.log.AddType("dialogueEnded", function(client, defID, steps, outcome)
	return string.format("Dialogue '%s' with %s %s after %s resolved step(s).",
		tostring(defID), client:Name(), tostring(outcome), tostring(steps))
end)

ix.log.AddType("dialogueOption", function(client, defID, nodeID, text)
	return string.format("%s answered '%s' in '%s' at node '%s'.",
		client:Name(), tostring(text), tostring(defID), tostring(nodeID))
end)

ix.log.AddType("dialogueCheck", function(client, defID, skill, total, target, outcome)
	return string.format("%s rolled %s vs %s on %s in '%s' - %s.",
		client:Name(), tostring(total), tostring(target), tostring(skill), tostring(defID), tostring(outcome))
end)

local function PushQuestRecord(character, questID, outcome)
	local rewards = (outcome == "completed") and ix.storyadmin.lastRewards[character:GetID()] or nil

	ix.storyadmin.RingPush(ix.storyadmin.questRing,
		ix.storyadmin.BuildQuestRecord(character:BuildStoryQuestInput(questID, outcome, rewards)))

	ix.storyadmin.lastRewards[character:GetID()] = nil

	for _, partyChar in ipairs(ix.quest:GetParty(character, questID)) do
		ix.storyadmin.ClearTrail(partyChar:GetID(), questID)
	end

	ix.storyadmin.ClearTrail(character:GetID(), questID)
end

function PLUGIN:OnQuestRewardGranted(character, rewards)
	ix.storyadmin.lastRewards[character:GetID()] = ix.quest:RewardSummary(rewards)
end

function PLUGIN:OnQuestStarted(character, questID)
	local client = character:GetPlayer()

	if (IsValid(client)) then
		ix.log.Add(client, "questStarted", questID, ix.quest:GetName(questID))
	end
end

function PLUGIN:OnQuestNodeEntered(character, questID, nodeID)
	if (!character) then
		return
	end

	character:RecordStoryNode(questID, nodeID)
end

function PLUGIN:OnQuestObjectiveFailed(character, questID, nodeID, subIndex)
	local client = character:GetPlayer()

	if (IsValid(client)) then
		ix.log.Add(client, "questObjectiveFailed", questID, nodeID, subIndex)
	end
end

function PLUGIN:OnQuestCompleted(character, questID)
	PushQuestRecord(character, questID, "completed")

	local client = character:GetPlayer()
	if (IsValid(client)) then
		ix.log.Add(client, "questCompleted", questID, ix.quest:GetName(questID))
	end
end

function PLUGIN:OnQuestFailed(character, questID)
	PushQuestRecord(character, questID, "failed")

	local client = character:GetPlayer()
	if (IsValid(client)) then
		ix.log.Add(client, "questFailed", questID, ix.quest:GetName(questID))
	end
end

function PLUGIN:OnQuestAbandoned(character, questID)
	PushQuestRecord(character, questID, "abandoned")

	local client = character:GetPlayer()
	if (IsValid(client)) then
		ix.log.Add(client, "questAbandoned", questID, ix.quest:GetName(questID))
	end
end

function PLUGIN:DialogueBegan(session)
	session.ixStoryStarted = CurTime()

	local client = session.initiator
	if (IsValid(client)) then
		ix.log.Add(client, "dialogueStarted", session.id, session:GetParticipantCount())
	end
end

function PLUGIN:DialogueOptionResolved(session, winner, option)
	if (!IsValid(winner)) then
		return
	end

	ix.log.Add(winner, "dialogueOption", session.id, session.nodeID,
		ix.storyadmin.Truncate(option and ix.storyadmin.LocText(option.text) or "", 80))
end

function PLUGIN:DialogueCheckResolved(session, roller, _, result, check)
	if (!IsValid(roller)) then
		return
	end

	ix.log.Add(roller, "dialogueCheck", session.id, check and check.skill or "?",
		result.total, check and check.target or 0, result.ok and "pass" or "fail")
end

function PLUGIN:DialogueEnded(session, bForced)
	if (!session or !session.id) then
		return
	end

	local record = ix.storyadmin.RingPush(ix.storyadmin.dialogueRing,
		ix.storyadmin.BuildDialogueRecord(session:BuildStoryRecordInput(bForced)))

	local initiator = session.initiator
	if (IsValid(initiator) and record) then
		ix.log.Add(initiator, "dialogueEnded", session.id, #record.steps, bForced and "was aborted" or "ended")
	end
end
