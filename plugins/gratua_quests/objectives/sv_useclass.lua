OBJECTIVE.name = "questUseClass"
OBJECTIVE.description = "questPressEOnAnEntity"

OBJECTIVE.arguments = {
	{key = "class", type = "npcclass", name = "questEntityClass", default = ""},
	{key = "count", type = "number", name = "questCount", default = 1}
}

function OBJECTIVE:GetMax(args)
	return math.max(1, tonumber(args.count) or 1)
end

function OBJECTIVE:Register()
	hook.Add("PlayerUse", "ixQuestObjective_useclass", function(client, entity)
		if (!IsValid(entity) or !IsValid(client)) then
			return
		end

		if ((client.ixQuestUseClassNext or 0) > CurTime()) then
			return
		end
		client.ixQuestUseClassNext = CurTime() + 0.5

		local character = client:GetCharacter()
		if (!character) then
			return
		end

		local class = entity:GetClass()
		ix.quest:TryProgressObjective(character, "useclass", function(args)
			return args.class and args.class != "" and tostring(args.class) == class
		end, 1)
	end)
end
