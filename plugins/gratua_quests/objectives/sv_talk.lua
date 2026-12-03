OBJECTIVE.name = "questTalk"
OBJECTIVE.description = "questFinishTheGivenDialogueTalk"

OBJECTIVE.arguments = {
	{key = "dialogue", type = "dialogue", name = "actorDialogue", default = ""}
}

function OBJECTIVE:GetMax(args)
	return 1
end

function OBJECTIVE:Register()
	hook.Add("DialogueEnded", "ixQuestObjective_talk", function(session, bForce)
		if (bForce or !session) then
			return
		end

		local client = session.initiator
		if (!IsValid(client)) then
			return
		end

		local character = client:GetCharacter()
		if (!character) then
			return
		end

		ix.quest:TryProgressObjective(character, "talk", function(args)
			return tostring(args.dialogue) == tostring(session.id)
		end, 1)
	end)
end
