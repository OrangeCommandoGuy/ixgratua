OBJECTIVE.name = "questUseObject"
OBJECTIVE.description = "questPressEOnTheTagged"

OBJECTIVE.arguments = {
	{key = "tag", type = "string", name = "questObjectTag", default = ""},
	{key = "count", type = "number", name = "questCount", default = 1}
}

function OBJECTIVE:GetMax(args)
	return math.max(1, tonumber(args.count) or 1)
end

function OBJECTIVE:Register()
	hook.Add("PlayerUse", "ixQuestObjective_usepoint", function(client, entity)
		if (!IsValid(entity) or !IsValid(client)) then
			return
		end

		local tag = entity:GetNetVar("ixQuestUse", "")
		if (tag == "") then
			return
		end

		if ((client.ixQuestUsePointNext or 0) > CurTime()) then
			return
		end
		client.ixQuestUsePointNext = CurTime() + 0.5

		local character = client:GetCharacter()
		if (!character) then
			return
		end

		ix.quest:TryProgressObjective(character, "usepoint", function(args)
			return tostring(args.tag) == tag
		end, 1)
	end)
end
