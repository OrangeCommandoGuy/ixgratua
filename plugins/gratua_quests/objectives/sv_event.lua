OBJECTIVE.name = "event"
OBJECTIVE.description = "questReactsToAGameEvent"

OBJECTIVE.arguments = {
	{key = "event", type = "string", name = "questEventId", default = ""},
	{
		key = "trigger",
		type = "enum",
		name = "questTrigger",
		default = "activate",
		options = {
		{value = "activate", label = "questEventActivated"},
		{value = "deactivate", label = "questEventDeactivated"},
		{value = "enterZone", label = "questEnteringTheEventZone"}
	}
	},
	{
		key = "outcome",
		type = "enum",
		name = "gcStepConfirm",
		default = "complete",
		options = {
		{value = "complete", label = "questCompleteTheObjective"},
		{value = "fail", label = "questFailTheQuest"}
	}
	}
}

function OBJECTIVE:GetMax()
	return 1
end

local function Apply(character, trigger, eventID)
	if (!character) then return end

	ix.quest:TryProgressObjective(character, "event", function(args)
		return tostring(args.event) == eventID
			and (args.trigger or "activate") == trigger
			and (args.outcome or "complete") != "fail"
	end, 1)

	local questIDs = {}

	for questID in pairs(character:GetActiveQuests()) do
		questIDs[#questIDs + 1] = questID
	end

	for _, questID in ipairs(questIDs) do
		local rt = character:GetActiveQuest(questID)
		local node = rt and rt.questID and ix.quest:GetNode(questID, rt.node)
		if (!node or (node.type or "objective") != "objective") then continue end

		for _, sub in ipairs(ix.quest:GetObjectiveList(node)) do
			if (sub.objective == "event") then
				local args = ix.quest:NormalizeArgs("event", sub.args)
				if (tostring(args.event) == eventID
					and (args.trigger or "activate") == trigger
					and args.outcome == "fail") then
					ix.quest:Fail(character, questID)
					break
				end
			end
		end
	end
end

function OBJECTIVE:Register()
	local function Global(trigger)
		return function(event)
			if (!event or !event.id) then return end
			local id = tostring(event.id)
			ix.quest:ForEachPlayerCharacter(function(_, character) Apply(character, trigger, id) end)
		end
	end

	hook.Add("OnEventActivated", "ixQuestObjective_event", Global("activate"))
	hook.Add("OnEventDeactivated", "ixQuestObjective_event", Global("deactivate"))

	hook.Add("OnEventZoneEnter", "ixQuestObjective_event", function(event, zone, client)
		if (!event or !event.id or !IsValid(client)) then return end
		local character = client:GetCharacter()
		if (character) then
			Apply(character, "enterZone", tostring(event.id))
		end
	end)
end
