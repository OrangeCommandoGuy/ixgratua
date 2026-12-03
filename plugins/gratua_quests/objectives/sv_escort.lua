OBJECTIVE.name = "questEscortProtect"
OBJECTIVE.description = "questProtectTheTaggedEntityNetvar"

OBJECTIVE.arguments = {
	{key = "tag", type = "string", name = "questTargetTag", default = ""},
	{key = "duration", type = "number", name = "questSeconds", default = 60}
}

function OBJECTIVE:GetMax()
	return 1
end

function OBJECTIVE:OnStart(character, questID, nodeID, subIndex, args)
	local duration = math.max(0, tonumber(args.duration) or 60)

	timer.Simple(duration, function()
		if (!character or !IsValid(character:GetPlayer())) then
			return
		end

		local rt = character:GetActiveQuest(questID)
		if (rt and rt.node == nodeID) then
			ix.quest:CompleteObjective(character, questID, subIndex)
		end
	end)
end

local function ProtectedDied(entity)
	if (!IsValid(entity)) then
		return
	end

	local tag = entity:GetNetVar("ixQuestProtect", "")
	if (tag == "") then
		return
	end

	ix.quest:ForEachPlayerCharacter(function(client, character)
		local ids = {}

		for questID in pairs(character:GetActiveQuests()) do
			ids[#ids + 1] = questID
		end

		for _, questID in ipairs(ids) do
			local rt = character:GetActiveQuest(questID)
			local node = rt and ix.quest:GetNode(questID, rt.node)
			if (node and (node.type or "objective") == "objective") then
				for _, sub in ipairs(ix.quest:GetObjectiveList(node)) do
					if (sub.objective == "escort" and tostring(ix.quest:NormalizeArgs("escort", sub.args).tag) == tag) then
						ix.quest:Fail(character, questID)
						break
					end
				end
			end
		end
	end)
end

function OBJECTIVE:Register()
	hook.Add("OnNPCKilled", "ixQuestObjective_escortNPC", function(npc) ProtectedDied(npc) end)
	hook.Add("EntityRemoved", "ixQuestObjective_escortRemoved", function(ent) ProtectedDied(ent) end)
end
