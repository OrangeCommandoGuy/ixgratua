ix.quest = ix.quest or {}

local PLUGIN = PLUGIN

function ix.quest:AssignEntity(entity, questID)
	if (!IsValid(entity)) then
		return
	end

	entity:SetNetVar("ixQuestGiver", questID or "")
end

function PLUGIN:PlayerUse(client, entity)
	if (!IsValid(entity) or !IsValid(client)) then
		return
	end

	local questID = entity:GetNetVar("ixQuestGiver", "")
	if (questID == "" or !ix.quest:Has(questID)) then
		return
	end

	if ((client.ixQuestGiverNext or 0) > CurTime()) then
		return
	end
	client.ixQuestGiverNext = CurTime() + 1

	local character = client:GetCharacter()
	if (!character) then
		return
	end

	if (character:HasActiveQuest(questID)) then
		ix.quest:Pin(character, questID)

		return
	end

	local ok, reason = character:SetActiveQuest(questID)
	if (ok == false and reason) then
		client:NotifyLocalized("questCannotStart")
	end
end
