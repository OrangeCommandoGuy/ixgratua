OBJECTIVE.name = "questHandInItems"
OBJECTIVE.description = "questBringItemsToTheTagged"

OBJECTIVE.arguments = {
	{key = "tag", type = "tag", name = "questNpcTag", default = ""},
	{key = "item", type = "item", name = "questItemId", default = ""},
	{key = "count", type = "number", name = "questCount", default = 1}
}

function OBJECTIVE:GetMax(args)
	return math.max(1, tonumber(args.count) or 1)
end

function OBJECTIVE:Register()
	hook.Add("PlayerUse", "ixQuestObjective_collect", function(client, entity)
		if (!IsValid(entity) or !IsValid(client)) then
			return
		end

		local tag = entity:GetNetVar("ixQuestTurnin", "")
		if (tag == "") then
			return
		end

		if ((client.ixQuestCollectNext or 0) > CurTime()) then
			return
		end
		client.ixQuestCollectNext = CurTime() + 0.75

		local character = client:GetCharacter()
		if (!character) then
			return
		end

		ix.quest:TryProgressObjective(character, "collect", function(args, node, char)
			if (tostring(args.tag) != tag) then
				return false
			end

			local need = math.max(1, tonumber(args.count) or 1)
			local inventory = isfunction(char.GetInventory) and char:GetInventory()
			if (!inventory or !isfunction(inventory.GetItems)) then
				return false
			end

			local have = {}

			for _, item in pairs(inventory:GetItems()) do
				if (item.uniqueID == tostring(args.item)) then
					have[#have + 1] = item
				end
			end

			if (#have < need) then
				return false
			end

			for i = 1, need do
				if (isfunction(have[i].Remove)) then
					pcall(function() have[i]:Remove() end)
				end
			end

			return true
		end, math.huge)
	end)
end
