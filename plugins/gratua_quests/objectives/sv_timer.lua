OBJECTIVE.name = "questTimer"
OBJECTIVE.description = "questWhenTheTimeRunsOut"
OBJECTIVE.bTimed = true

OBJECTIVE.arguments = {
	{key = "duration", type = "number", name = "questSeconds", default = 30},
	{key = "fail", type = "bool", name = "questFailTheQuest2", default = false}
}

function OBJECTIVE:GetMax()
	return 1
end

function OBJECTIVE:GatesCompletion(args)
	return !(args.fail == true or args.fail == "true")
end

local function Fire(character, questID, nodeID, subIndex, doFail)
	if (!character or !IsValid(character:GetPlayer())) then
		return
	end

	local rt = character:GetActiveQuest(questID)
	if (!rt or rt.node != nodeID) then
		return
	end

	if (doFail) then
		local node = ix.quest:GetNode(questID, nodeID)
		local sub = node and ix.quest:GetObjectiveList(node)[subIndex]
		if (sub and sub.optional) then
			ix.quest:FailObjective(character, questID, subIndex)
		else
			ix.quest:Fail(character, questID)
		end
	else
		ix.quest:CompleteObjective(character, questID, subIndex)
	end
end

function OBJECTIVE:OnStart(character, questID, nodeID, subIndex, args)
	local duration = math.max(0, tonumber(args.duration) or 30)
	local doFail = args.fail == true or args.fail == "true"

	local rt = character:GetActiveQuest(questID)
	if (istable(rt)) then
		ix.quest:RecordTimerDeadline(rt, subIndex, duration)
		ix.quest:Persist(character)
	end

	timer.Simple(duration, function() Fire(character, questID, nodeID, subIndex, doFail) end)
end

function OBJECTIVE:OnLoad(character, questID, nodeID, subIndex, args)
	local rt = character:GetActiveQuest(questID)
	local remaining = ix.quest:ResumeTimerDeadline(rt, subIndex)
	if (!remaining) then
		return
	end
	ix.quest:Persist(character)

	local doFail = args.fail == true or args.fail == "true"
	timer.Simple(remaining, function() Fire(character, questID, nodeID, subIndex, doFail) end)
end
