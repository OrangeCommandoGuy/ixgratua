OBJECTIVE.name = "questSurvive"
OBJECTIVE.description = "questHoldOutForTheGiven"
OBJECTIVE.bTimed = true

OBJECTIVE.arguments = {
	{key = "duration", type = "number", name = "questSeconds", default = 60}
}

function OBJECTIVE:GetMax()
	return 1
end

local function Endure(character, questID, nodeID, subIndex)
	if (!character or !IsValid(character:GetPlayer())) then
		return
	end

	local rt = character:GetActiveQuest(questID)
	if (rt and rt.node == nodeID) then
		ix.quest:CompleteObjective(character, questID, subIndex)
	end
end

function OBJECTIVE:OnStart(character, questID, nodeID, subIndex, args)
	local duration = math.max(1, tonumber(args.duration) or 60)

	local rt = character:GetActiveQuest(questID)
	if (istable(rt)) then
		ix.quest:RecordTimerDeadline(rt, subIndex, duration)
		ix.quest:Persist(character)
	end

	timer.Simple(duration, function() Endure(character, questID, nodeID, subIndex) end)
end

function OBJECTIVE:OnLoad(character, questID, nodeID, subIndex, args)
	local rt = character:GetActiveQuest(questID)
	local remaining = ix.quest:ResumeTimerDeadline(rt, subIndex)
	if (!remaining) then
		return
	end
	ix.quest:Persist(character)

	timer.Simple(remaining, function() Endure(character, questID, nodeID, subIndex) end)
end

function OBJECTIVE:Register()
	hook.Add("PlayerDeath", "ixQuestObjective_survive", function(victim)
		if (!IsValid(victim) or !isfunction(victim.GetCharacter)) then
			return
		end

		local character = victim:GetCharacter()
		if (!character) then
			return
		end

		for questID in pairs(character:GetActiveQuests()) do
			local rt = character:GetActiveQuest(questID)
			local node = rt and rt.questID and ix.quest:GetNode(questID, rt.node)
			if (node and (node.type or "objective") == "objective") then
				for subIndex, sub in ipairs(ix.quest:GetObjectiveList(node)) do
					if (sub.objective == "survive" and (rt.obj and rt.obj[subIndex] or 0) < 1) then
						ix.quest:Fail(character, questID)
						break
					end
				end
			end
		end
	end)
end
