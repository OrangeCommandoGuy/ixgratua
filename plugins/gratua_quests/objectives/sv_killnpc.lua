OBJECTIVE.name = "questKillNpcs"
OBJECTIVE.description = "questKillTheGivenNumberOf"

OBJECTIVE.arguments = {
	{
		key = "class",
		type = "npcclass",
		name = "questNpcClass",
		default = "npc_citizen"
	},
	{key = "count", type = "number", name = "questAmount", default = 3}
}

function OBJECTIVE:GetMax(args)
	return math.max(1, tonumber(args.count) or 1)
end

function OBJECTIVE:Register()
	hook.Add("OnNPCKilled", "ixQuestObjective_killnpc", function(npc, attacker, inflictor)
		if ((IsValid(npc) and npc.nbLabRunID != nil)
			or (IsValid(attacker) and attacker.nbLabRunID != nil)
			or (IsValid(inflictor) and inflictor.nbLabRunID != nil)) then return end

		if (!IsValid(attacker) or !attacker:IsPlayer()) then
			return
		end

		local character = attacker:GetCharacter()
		if (!character) then
			return
		end

		ix.quest:TryProgressObjective(character, "killnpc", function(args)
			return IsValid(npc) and npc:GetClass() == tostring(args.class)
		end, 1)
	end)
end
