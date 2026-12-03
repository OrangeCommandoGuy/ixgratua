OBJECTIVE.name = "questKillPlayers"
OBJECTIVE.description = "questKillTheGivenNumberOf2"

OBJECTIVE.arguments = {
	{key = "count", type = "number", name = "questAmount", default = 1}
}

function OBJECTIVE:GetMax(args)
	return math.max(1, tonumber(args.count) or 1)
end

function OBJECTIVE:Register()
	hook.Add("PlayerDeath", "ixQuestObjective_killplayer", function(victim, inflictor, attacker)
		if (!IsValid(attacker) or !attacker:IsPlayer() or attacker == victim) then
			return
		end

		local character = attacker:GetCharacter()
		if (!character) then
			return
		end

		ix.quest:TryProgressObjective(character, "killplayer", nil, 1)
	end)
end
