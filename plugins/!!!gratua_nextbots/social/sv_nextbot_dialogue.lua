hook.Add("DialogueBegan", "ixNbDialogueHold", function(session)
	local bot = session and session.rootEntity
	if (IsValid(bot) and bot.isGratuaNextbot and bot.NbEnterDialogue) then
		bot:NbEnterDialogue(session)
	end
end)

hook.Add("DialogueEnded", "ixNbDialogueRelease", function(session)
	local bot = session and session.rootEntity
	if (IsValid(bot) and bot.isGratuaNextbot and bot.NbExitDialogue) then
		bot:NbExitDialogue()
	end
end)
