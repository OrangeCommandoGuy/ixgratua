local PLUGIN = PLUGIN

function PLUGIN:InitPostEntity()
	ix.quest:LoadObjectives(PLUGIN.folder.."/objectives")
	ix.quest:LoadStored()
	ix.quest:ValidateAll()

	hook.Run("OnQuestsLoaded")
end

function PLUGIN:PlayerLoadedCharacter(client, character)
	local crew = isfunction(character.HasCrew) and character:HasCrew(true)
	local crewFinished = crew and ix.quest:GetCrewFinished(crew)

	for questID in pairs(character:GetActiveQuests()) do
		if (ix.quest:Has(questID)) then
			local def = ix.quest:Get(questID)

			if (crewFinished and def and def.bCrewQuest and !def.bRepeatable and crewFinished[questID]) then
				character:MarkQuestFinished(questID)
				ix.quest:Clear(character, questID)
				client:NotifyLocalized("questCompleted", ix.quest:GetName(questID))
			else
				ix.quest:SyncDefinition(character, questID)
			end
		end
	end

	ix.quest:ResumeQuests(character)
end

netstream.Hook("ixQuestPin", function(client, questID)
	local character = client:GetCharacter()
	if (character and isstring(questID) and character:HasActiveQuest(questID)) then
		ix.quest:Pin(character, questID)
	end
end)

netstream.Hook("ixQuestAbandon", function(client, questID)
	local character = client:GetCharacter()
	if (character and isstring(questID)) then
		character:AbandonQuest(questID)
	end
end)

netstream.Hook("ixQuestJournal", function(client)
	local character = client:GetCharacter()
	if (!character) then
		return
	end

	for questID in pairs(character:GetActiveQuests()) do
		if (ix.quest:Has(questID)) then
			ix.quest:SyncDefinition(character, questID)
		end
	end

	for questID in pairs(character:GetFinishedQuests()) do
		if (ix.quest:Has(questID)) then
			ix.quest:SyncDefinition(character, questID)
		end
	end
end)
