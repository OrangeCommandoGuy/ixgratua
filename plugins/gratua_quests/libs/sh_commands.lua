CAMI.RegisterPrivilege({
	Name = "Helix - Manage Quests",
	MinAccess = "admin"
})

ix.command.Add("QuestEditor", {
	description = "Open the node-based quest editor.",
	adminOnly = true,
	privilege = "Manage Quests",
	OnRun = function(self, client)
		if (SERVER) then
			ix.quest:GrantEditor(client)
		end
	end
})

ix.command.Add("EscortEditor", {
	description = "@cmdEscortEditor",
	adminOnly = true,
	OnRun = function(_, client)
		if (SERVER) then
			ix.quest.OpenEscortEditor(client)
		end
	end
})

ix.command.Add("EscortPlace", {
	description = "@cmdEscortPlace",
	adminOnly = true,
	arguments = {ix.type.string, bit.bor(ix.type.string, ix.type.optional), bit.bor(ix.type.number, ix.type.optional)},
	OnRun = function(self, client, tag, model, speed)
		if (SERVER) then
			ix.quest.PlaceEscort(client, tag, model, speed)
		end
	end
})

ix.command.Add("EscortDecorate", {
	description = "@cmdEscortDecorate",
	adminOnly = true,
	arguments = {ix.type.string, ix.type.string, bit.bor(ix.type.string, ix.type.optional)},
	OnRun = function(self, client, tag, mode, asset)
		if (SERVER) then
			ix.quest.DecorateEscort(client, tag, mode, asset)
		end
	end
})

ix.command.Add("EscortManage", {
	description = "@cmdEscortManage",
	adminOnly = true,
	arguments = {ix.type.string, ix.type.string},
	OnRun = function(self, client, tag, operation)
		if (SERVER) then
			ix.quest.ManageEscort(client, tag, operation)
		end
	end
})

ix.command.Add("QuestStart", {
	description = "Start a quest (by id) on yourself.",
	adminOnly = true,
	privilege = "Manage Quests",
	arguments = ix.type.string,
	OnRun = function(self, client, id)
		if (!ix.quest:Has(id)) then
			return L("questUnknownQuestS", id)
		end

		local character = client:GetCharacter()
		if (!character) then
			return
		end

		character:ClearFinishedQuest(id)

		local ok, reason = character:SetActiveQuest(id)
		if (ok == false) then
			return L("eventFailedToStartS", tostring(reason))
		end
	end
})

ix.command.Add("QuestAbandon", {
	description = "Abandon a quest by id (or your pinned quest).",
	arguments = bit.bor(ix.type.string, ix.type.optional),
	OnRun = function(self, client, id)
		local character = client:GetCharacter()
		if (!character) then
			return
		end

		character:AbandonQuest((id and id != "") and id or character:GetPinnedQuestID())
	end
})

ix.command.Add("QuestPin", {
	description = "Track a quest on the HUD (by id).",
	arguments = ix.type.string,
	OnRun = function(self, client, id)
		local character = client:GetCharacter()
		if (character and character:HasActiveQuest(id)) then
			ix.quest:Pin(character, id)
		end
	end
})

ix.command.Add("QuestList", {
	description = "List your active quests.",
	OnRun = function(self, client)
		local character = client:GetCharacter()
		if (!character) then
			return
		end

		local lines = {}

		for questID, runtime in pairs(character:GetActiveQuests()) do
			lines[#lines + 1] = questID.." @ "..tostring(runtime.node).." ["..tostring(runtime.progress or 0).."]"
		end

		return #lines > 0 and table.concat(lines, " | ") or L("questNoActive")
	end
})

local function LookedAtCharacter(client)
	local target = client:GetEyeTrace().Entity
	if (!IsValid(target) or !target:IsPlayer()) then
		return nil, L("questLookAtAPlayer")
	end

	local character = target:GetCharacter()
	if (!character) then
		return nil, L("questThePlayerHasNoCharacter")
	end

	return character, target
end

ix.command.Add("QuestState", {
	description = "Dump the quest runtime (node, progress, vars, flags, timers) of the player you're looking at.",
	adminOnly = true,
	privilege = "Manage Quests",
	OnRun = function(self, client)
		local character, err = LookedAtCharacter(client)
		if (!character) then
			return err
		end

		return "\n"..ix.quest:DescribeState(character)
	end
})

ix.command.Add("QuestGive", {
	description = "Give a quest (by id) to the player you're looking at.",
	adminOnly = true,
	privilege = "Manage Quests",
	arguments = ix.type.string,
	OnRun = function(self, client, id)
		if (!ix.quest:Has(id)) then
			return L("questUnknownQuestS", id)
		end

		local character, target = LookedAtCharacter(client)
		if (!character) then
			return target
		end

		character:ClearFinishedQuest(id)

		local ok, reason = character:SetActiveQuest(id)
		if (ok == false) then
			return L("questFailedS", tostring(reason))
		end

		return L("questQuestSGivenToS", id, target:Name())
	end
})

ix.command.Add("QuestForceComplete", {
	description = "Force-complete the looked-at player's quest (by id, or their pinned).",
	adminOnly = true,
	privilege = "Manage Quests",
	arguments = bit.bor(ix.type.string, ix.type.optional),
	OnRun = function(self, client, id)
		local character, err = LookedAtCharacter(client)
		if (!character) then
			return err
		end

		id = (id and id != "") and id or character:GetPinnedQuestID()
		if (!id or !character:HasActiveQuest(id)) then
			return L("questTheTargetHasNoSuch")
		end

		ix.quest:Complete(character, id)
	end
})

ix.command.Add("QuestForceFail", {
	description = "Force-fail the looked-at player's quest (by id, or their pinned).",
	adminOnly = true,
	privilege = "Manage Quests",
	arguments = bit.bor(ix.type.string, ix.type.optional),
	OnRun = function(self, client, id)
		local character, err = LookedAtCharacter(client)
		if (!character) then
			return err
		end

		id = (id and id != "") and id or character:GetPinnedQuestID()
		if (!id or !character:HasActiveQuest(id)) then
			return L("questTheTargetHasNoSuch")
		end

		ix.quest:Fail(character, id)
	end
})

ix.command.Add("QuestReset", {
	description = "Reset the looked-at player's quest history (active + finished + flags).",
	superAdminOnly = true,
	OnRun = function(self, client)
		local character, target = LookedAtCharacter(client)
		if (!character) then
			return target
		end

		for id in pairs(table.Copy(character:GetActiveQuests())) do
			character:AbandonQuest(id)
		end

		character:SetData("ixFinishedQuests", {})
		character:SetData("ixQuestFlags", {})

		return L("questQuestsResetForS", target:Name())
	end
})

ix.command.Add("QuestTag", {
	description = "Tag the entity you're looking at for quests (giver/use/turnin/protect).",
	adminOnly = true,
	privilege = "Manage Quests",
	arguments = {ix.type.string, bit.bor(ix.type.string, ix.type.optional)},
	OnRun = function(self, client, kind, value)
		local target = client:GetEyeTrace().Entity
		if (!IsValid(target)) then
			return L("questNothingToLookAt")
		end

		local map = {
			giver = "ixQuestGiver",
			use = "ixQuestUse",
			turnin = "ixQuestTurnin",
			protect = "ixQuestProtect"
		}
		local field = map[string.lower(kind or "")]
		if (!field) then
			return L("questTypeGiverUseTurninProtect")
		end

		target:SetNetVar(field, value or "")

		return L("questSetSS", field, (value or ""))
	end
})

ix.command.Add("QuestHere", {
	description = "Print your current position (for the 'goto' objective's X/Y/Z).",
	adminOnly = true,
	privilege = "Manage Quests",
	OnRun = function(self, client)
		local pos = client:GetPos()

		return string.format("X %d  Y %d  Z %d", math.Round(pos.x), math.Round(pos.y), math.Round(pos.z))
	end
})

ix.command.Add("QuestProgress", {
	description = "Add progress to your pinned quest's objective (debug).",
	adminOnly = true,
	privilege = "Manage Quests",
	arguments = bit.bor(ix.type.number, ix.type.optional),
	OnRun = function(self, client, amount)
		local character = client:GetCharacter()
		if (!character) then
			return
		end

		local pinned = character:GetPinnedQuestID()
		if (!pinned) then
			return L("questNoActiveQuest")
		end

		ix.quest:AddProgress(character, pinned, amount or 1)
	end
})
