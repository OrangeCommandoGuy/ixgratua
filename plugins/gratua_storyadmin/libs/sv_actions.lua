local QUEST_ACTIONS = {
	complete = {
		bRequiresActive = true,
		Run = function(character, questID)
			ix.quest:Complete(character, questID)
		end
	},
	fail = {
		bRequiresActive = true,
		Run = function(character, questID)
			ix.quest:Fail(character, questID)
		end
	},
	abandon = {
		bRequiresActive = true,
		Run = function(character, questID)
			character:AbandonQuest(questID)
		end
	},
	pin = {
		bRequiresActive = true,
		Run = function(character, questID)
			ix.quest:Pin(character, questID)
		end
	},
	advance = {
		bRequiresActive = true,
		Run = function(character, questID)
			ix.quest:Advance(character, questID)
		end
	},
	addProgress = {
		bRequiresActive = true,
		Run = function(character, questID, value)
			ix.quest:AddProgress(character, questID, math.Clamp(tonumber(value) or 1, 1, 1000))
		end
	},
	completeObjective = {
		bRequiresActive = true,
		Run = function(character, questID, value)
			local index = math.Clamp(math.floor(tonumber(value) or 1), 1, 32)
			ix.quest:CompleteObjective(character, questID, index)
		end
	},
	jumpToNode = {
		bRequiresActive = true,
		Run = function(character, questID, value)
			if (!isstring(value) or !ix.quest:GetNode(questID, value)) then
				return false, "unknown node"
			end

			ix.quest:EnterNode(character, questID, value)
		end
	},
	start = {
		Run = function(character, questID)
			character:ClearFinishedQuest(questID)
			character:ClearAbandonedQuest(questID)

			return character:SetActiveQuest(questID)
		end
	},
	clearFinished = {
		Run = function(character, questID)
			character:ClearFinishedQuest(questID)
			character:ClearAbandonedQuest(questID)
		end
	}
}

ix.log.AddType("storyAdminQuest", function(client, action, questID, name)
	return string.format("%s ran '%s' on quest '%s' for %s.",
		client:Name(), tostring(action), tostring(questID), tostring(name))
end)

ix.log.AddType("storyAdminDialogue", function(client, defID, who)
	return string.format("%s aborted dialogue '%s' (%s).", client:Name(), tostring(defID), tostring(who))
end)

ix.log.AddType("storyAdminDialogueStart", function(client, defID, who)
	return string.format("%s started dialogue '%s' on %s.", client:Name(), tostring(defID), tostring(who))
end)

ix.log.AddType("storyAdminState", function(client, what, key, value, who)
	return string.format("%s set %s '%s' to '%s' on %s.",
		client:Name(), tostring(what), tostring(key), tostring(value), tostring(who))
end)

ix.log.AddType("storyAdminReset", function(client, who)
	return string.format("%s wiped the whole quest history of %s.", client:Name(), tostring(who))
end)

ix.log.AddType("storyAdminCrew", function(client, action, crewID, detail)
	return string.format("%s ran '%s' on crew '%s' (%s).",
		client:Name(), tostring(action), tostring(crewID), tostring(detail))
end)

ix.log.AddType("storyAdminCodex", function(client, who, entryID, state)
	return string.format("%s set codex '%s' to '%s' for %s.",
		client:Name(), tostring(entryID), tostring(state), tostring(who))
end)

local function Refresh(client)
	netstream.Start(client, "ixStoryAdminSnapshot", ix.storyadmin.BuildSnapshot())
end

local function With(client, charID, fn)
	return ix.storyadmin.WithCharacter(client, charID, fn)
end

local function ResolveLive(client, charID)
	if (!ix.storyadmin.CanManage(client)) then
		return nil
	end

	return ix.char.loaded[tonumber(charID) or 0]
end

netstream.Hook("ixStoryAdminQuestAction", function(client, charID, questID, action, value)
	if (!isstring(questID) or !isstring(action)) then
		return
	end

	local entry = QUEST_ACTIONS[action]
	if (!entry or !ix.quest:Has(questID)) then
		return
	end

	local handled = With(client, charID, function(character, bDetached)
		if (entry.bRequiresActive and !character:HasActiveQuest(questID)) then
			return
		end

		local ok, reason = entry.Run(character, questID, value)

		if (ok == false) then
			client:NotifyLocalized("storyAdminActionFailed", questID, tostring(reason))
		else
			ix.log.Add(client, "storyAdminQuest", action, questID, character:GetName())
		end

		if (!bDetached) then
			Refresh(client)
		end
	end)

	return handled
end)

netstream.Hook("ixStoryAdminSetFlag", function(client, charID, key, value)
	if (!isstring(key) or key == "" or key:len() > 64) then
		return
	end

	local stored = value
	if (value == "true") then
		stored = true
	elseif (value == "false") then
		stored = false
	elseif (value == "" or value == nil) then
		stored = nil
	elseif (tonumber(value)) then
		stored = tonumber(value)
	end

	With(client, charID, function(character, bDetached)
		local real = ix.storyadmin.ResolveKey(character:GetQuestFlags(), key)

		character:SetQuestFlag(real, stored)
		ix.log.Add(client, "storyAdminState", "flag", key, tostring(stored), character:GetName())

		if (!bDetached) then
			Refresh(client)
		end
	end)
end)

netstream.Hook("ixStoryAdminSetVar", function(client, charID, questID, key, value)
	if (!isstring(questID) or !isstring(key) or key == "") then
		return
	end

	With(client, charID, function(character, bDetached)
		local runtime = character:GetActiveQuest(questID)
		if (!istable(runtime) or !runtime.questID) then
			return
		end

		local def = ix.quest:Get(questID)
		runtime.vars = istable(runtime.vars) and runtime.vars or {}

		local spec = def and ix.quest:GetVariableSpec(def, key)
		runtime.vars[key] = spec and ix.quest:CoerceVariableValue(spec.type, value) or value

		ix.quest:Persist(character)
		ix.quest:MirrorToCrew(character, questID)
		ix.log.Add(client, "storyAdminState", "var", key, tostring(runtime.vars[key]), character:GetName())

		if (!bDetached) then
			Refresh(client)
		end
	end)
end)

netstream.Hook("ixStoryAdminResetQuests", function(client, charID)
	With(client, charID, function(character, bDetached)
		for id in pairs(table.Copy(character:GetActiveQuests())) do
			character:AbandonQuest(id)
		end

		character:SetData("ixFinishedQuests", {})
		character:SetData("ixAbandonedQuests", {})
		character:SetData("ixQuestFlags", {})

		ix.log.Add(client, "storyAdminReset", character:GetName())

		if (!bDetached) then
			Refresh(client)
		end
	end)
end)

netstream.Hook("ixStoryAdminGoto", function(client, charID)
	local character = ResolveLive(client, charID)
	local target = character and character:GetPlayer()

	if (!IsValid(target) or target == client) then
		return
	end

	client:SetPos(target:GetPos() + target:GetForward() * 64 + Vector(0, 0, 8))
	client:SetEyeAngles((target:GetPos() - client:GetPos()):Angle())
end)

netstream.Hook("ixStoryAdminDialogueAbort", function(client, uid)
	if (!ix.storyadmin.CanManage(client)) then
		return
	end

	local session = ix.dialogues:GetActive(tonumber(uid) or 0)
	if (!session) then
		return
	end

	local names = session:GetStoryViewerNameList()
	local defID = session.id

	ix.dialogues:Remove(session.uid, true)
	ix.log.Add(client, "storyAdminDialogue", defID, table.concat(names, ", "))
	Refresh(client)
end)

netstream.Hook("ixStoryAdminDialogueStart", function(client, charID, defID)
	local character = ResolveLive(client, charID)
	local target = character and character:GetPlayer()

	if (!IsValid(target) or !isstring(defID) or !ix.dialogues:Has(defID)) then
		return
	end

	local result = ix.dialogues:Start(defID, target, target, {})

	if (isstring(result)) then
		client:NotifyLocalized("storyAdminActionFailed", defID, result)
	else
		ix.log.Add(client, "storyAdminDialogueStart", defID, character:GetName())
	end

	Refresh(client)
end)

local function CrewByID(crewID)
	if (!ix.crew or !istable(ix.crew.list) or !isstring(crewID)) then
		return nil
	end

	return ix.crew.list[crewID]
end

netstream.Hook("ixStoryAdminCrewAction", function(client, crewID, action, value)
	if (!ix.storyadmin.CanManage(client)) then
		return
	end

	local crew = CrewByID(crewID)
	if (!crew or !isstring(action)) then
		return
	end

	local detail = tostring(value or "-")

	if (action == "setQuest") then
		if (!crew:StorySetQuest(value)) then
			return
		end
	elseif (action == "clearQuest") then
		if (!crew:StoryClearQuest()) then
			return
		end
	elseif (action == "sync") then
		local repaired = crew:StorySyncQuest()

		if (!repaired) then
			return
		end

		detail = repaired.." member(s)"
	elseif (action == "clearFinished") then
		crew:StoryClearFinished()
	elseif (action == "clearFinishedOne") then
		if (!crew:StoryClearFinishedOne(value)) then
			return
		end
	else
		return
	end

	ix.log.Add(client, "storyAdminCrew", action, crewID, detail)
	Refresh(client)
end)

local CODEX_STATE = {grant = true, revoke = false, ["default"] = nil}

netstream.Hook("ixStoryAdminCodex", function(client, charID, entryID, state)
	if (!isstring(entryID) or entryID == "" or entryID:len() > 128) then
		return
	end

	if (state != "grant" and state != "revoke" and state != "default") then
		return
	end

	With(client, charID, function(character, bDetached)
		if (bDetached) then
			character:SetCodexOverride(entryID, CODEX_STATE[state])
		else
			ix.codex.SetOverride(character, entryID, CODEX_STATE[state])
		end

		ix.log.Add(client, "storyAdminCodex", character:GetName(), entryID, state)

		if (!bDetached) then
			Refresh(client)
		end
	end)
end)

netstream.Hook("ixStoryAdminCodexSync", function(client, charID, kind, value)
	if (kind != nil and kind != "category" and kind != "entry") then
		return
	end

	if (kind and (!isstring(value) or value == "" or value:len() > 128)) then
		return
	end

	local filter

	if (kind == "entry") then
		filter = function(id) return id == value end
	elseif (kind == "category") then
		filter = function(id)
			local entry = ix.codex.Get(id)

			return !entry or entry:GetCategory() == value
		end
	end

	With(client, charID, function(character, bDetached)
		local added, pruned = character:SyncCodex(filter)

		ix.log.Add(client, "storyAdminCodex", character:GetName(),
			"sync:"..tostring(kind or "all")..(value and (":"..value) or ""),
			added.." added, "..pruned.." pruned")

		if (!bDetached) then
			local target = character:GetPlayer()

			if (IsValid(target)) then
				ix.codex.SyncAll(target)
			end

			Refresh(client)
		end
	end)
end)

netstream.Hook("ixStoryAdminCodexClear", function(client, charID)
	With(client, charID, function(character, bDetached)
		character:ClearCodexOverrides()
		ix.log.Add(client, "storyAdminCodex", character:GetName(), "clear", "")

		if (!bDetached) then
			local target = character:GetPlayer()

			if (IsValid(target)) then
				ix.codex.SyncAll(target)
			end

			Refresh(client)
		end
	end)
end)
