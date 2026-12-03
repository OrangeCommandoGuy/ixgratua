OBJECTIVE.name = "actorUse"
OBJECTIVE.description = "questCompletesOnAnIxquestinteractEvent"

OBJECTIVE.arguments = {
	{key = "tag", type = "string", name = "questEventTag", default = ""},
	{key = "count", type = "number", name = "questAmount", default = 1}
}

function OBJECTIVE:GetMax(args)
	return math.max(1, tonumber(args.count) or 1)
end

function OBJECTIVE:Register()
	hook.Add("ixQuestInteract", "ixQuestObjective_interact", function(client, tag, amount)
		if (!IsValid(client)) then
			return
		end

		local character = client:GetCharacter()
		if (!character) then
			return
		end

		ix.quest:TryProgressObjective(character, "interact", function(args)
			return tostring(args.tag) == tostring(tag)
		end, tonumber(amount) or 1)
	end)
end
