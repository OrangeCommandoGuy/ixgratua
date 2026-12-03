ix.quest = ix.quest or {}

ix.quest.actions = {
	setVar = {
		name = "questSetVariable",
		arguments = {
			{key = "var", type = "var", name = "questVariable2"},
			{key = "op", type = "varop", name = "questOperation", default = "set"},
			{key = "value", type = "string", name = "questValue"}
		},
		Apply = function(self, action, character, ctx)
			if (!istable(ctx)) then
				return
			end

			ctx.vars = istable(ctx.vars) and ctx.vars or {}
			self:ApplyVarOp(self:Get(ctx.questID), ctx.vars, action.var, action.op, action.value)
		end
	},
	setFlag = {
		name = "questSetFlag",
		arguments = {
			{key = "flag", type = "flag", name = "questFlag"},
			{key = "value", type = "bool", name = "questValue", default = true}
		},
		Apply = function(self, action, character, ctx)
			if (!isstring(action.flag) or action.flag == "") then
				return
			end

			local value = action.value
			if (value == nil) then
				value = true
			end

			character:SetQuestFlag(action.flag, value == true or value == "true")
		end
	},
	giveItem = {
		name = "questGiveItem",
		arguments = {
			{key = "item", type = "item", name = "questItemId"},
			{key = "count", type = "number", name = "questCount", default = 1}
		},
		Apply = function(self, action, character, ctx)
			if (!isstring(action.item) or action.item == "") then
				return
			end

			self:GrantCharacterRewards(character, {items = {[action.item] = math.max(1, tonumber(action.count) or 1)}})
		end
	},
	giveMoney = {
		name = "questGiveCredits",
		arguments = {{key = "amount", type = "number", name = "vendorUiCredits", default = 0}},
		Apply = function(self, action, character, ctx)
			local amount = tonumber(action.amount) or 0
			if (amount != 0) then
				self:GrantCharacterRewards(character, {money = amount})
			end
		end
	},
	notify = {
		name = "questNotification",
		arguments = {{key = "text", type = "string", name = "gcLogText"}},
		Apply = function(self, action, character, ctx)
			local client = character:GetPlayer()
			if (IsValid(client) and isfunction(client.Notify) and isstring(action.text) and action.text != "") then
				client:Notify(action.text)
			end
		end
	},
	grandNotify = {
		name = "questGrandNotification",
		arguments = {
			{key = "title", type = "string", name = "questTitle"},
			{key = "sub", type = "string", name = "questCaptionAccent"}
		},
		Apply = function(self, action, character, ctx)
			local client = character:GetPlayer()
			if (IsValid(client) and ix.gratua and isfunction(ix.gratua.SendGrandNotify)) then
				ix.gratua.SendGrandNotify(client, {type = "quest", title = action.title, sub = action.sub})
			end
		end
	},
	startQuest = {
		name = "questStartQuest",
		arguments = {{key = "quest", type = "quest", name = "questQuest2"}},
		Apply = function(self, action, character, ctx)
			if (isstring(action.quest) and action.quest != "" and isfunction(character.SetActiveQuest)) then
				character:SetActiveQuest(action.quest)
			end
		end
	},
	setPinned = {
		name = "questPinQuestHud",
		arguments = {{key = "quest", type = "quest", name = "questQuestEmptyThisOne"}},
		Apply = function(self, action, character, ctx)
			local quest = (isstring(action.quest) and action.quest != "") and action.quest or (ctx and ctx.questID)
			if (quest and isfunction(character.SetPinnedQuest) and character:HasActiveQuest(quest)) then
				character:SetPinnedQuest(quest)
			end
		end
	},
	takeItem = {
		name = "questTakeItem",
		arguments = {
			{key = "item", type = "item", name = "questItemId"},
			{key = "count", type = "number", name = "questCount", default = 1}
		},
		Apply = function(self, action, character, ctx)
			if (!isstring(action.item) or action.item == "") then
				return
			end

			local inventory = isfunction(character.GetInventory) and character:GetInventory()
			if (!inventory or !isfunction(inventory.GetItems)) then
				return
			end

			local matches = {}

			for _, item in pairs(inventory:GetItems()) do
				if (item.uniqueID == action.item) then
					matches[#matches + 1] = item
				end
			end

			for i = 1, math.min(math.max(1, tonumber(action.count) or 1), #matches) do
				if (isfunction(matches[i].Remove)) then
					pcall(function() matches[i]:Remove() end)
				end
			end
		end
	},
	spawnSquad = {
		name = "questSpawnASquadNextbots",
		arguments = {
			{key = "class", type = "npcclass", name = "questNextbotClass"},
			{key = "count", type = "number", name = "questCount", default = 3},
			{key = "faction", type = "string", name = "questFactionOpt", default = ""},
			{key = "spread", type = "number", name = "questSpreadOpt", default = 0}
		},
		Apply = function(self, action, character, ctx)
			if (!ix.nbSpawner or !isfunction(ix.nbSpawner.SpawnSquad) or !isstring(action.class) or action.class == "") then
				return
			end

			local ply = character:GetPlayer()
			if (!IsValid(ply)) then
				return
			end

			local opts = {}
			if (tonumber(action.spread) and tonumber(action.spread) > 0) then
				opts.spread = tonumber(action.spread)
			end

			ix.nbSpawner.SpawnSquad(
				action.class,
				ply:GetPos(),
				math.max(1, tonumber(action.count) or 3),
				(isstring(action.faction) and action.faction != "") and action.faction or nil,
				opts
			)
		end
	},
	fireHook = {
		name = "questFireHook",
		arguments = {
			{key = "hook", type = "string", name = "questHookName"},
			{key = "value", type = "string", name = "questValueOpt"}
		},
		Apply = function(self, action, character, ctx)
			if (isstring(action.hook) and action.hook != "") then
				hook.Run(action.hook, character, action.value, ctx and ctx.questID)
			end
		end
	},
	enableMapTrigger = {
		name = "questEnableMapTrigger",
		arguments = {{key = "target", type = "string", name = "questMapTriggerName"}},
		Apply = function(self, action, character, ctx)
			local target = action.target
			if (!isstring(target) or target == "") then return end

			for _, entity in ipairs(ents.FindByName(target)) do
				if (!IsValid(entity) or !entity:CreatedByMap() or entity:GetName() != target) then continue end

				local class = entity:GetClass()
				if (class == "trigger_once" or class == "trigger_multiple") then
					entity:Fire("Enable")
				end
			end
		end
	}
}

function ix.quest:GetActionSchema()
	local out = {}

	for id, data in pairs(self.actions) do
		out[id] = {id = id, name = data.name or id, arguments = data.arguments or {}}
	end

	return out
end

local warnedUnknownAction = {}

function ix.quest:RunAction(action, character, ctx)
	if (!istable(action) or !action.type) then
		return
	end

	local entry = self.actions[action.type]
	if (!entry) then
		if (!warnedUnknownAction[action.type]) then
			warnedUnknownAction[action.type] = true
			ErrorNoHalt("[ixQuest] unknown action type '"..tostring(action.type).."' — skipping.\n")
		end

		return
	end

	local ok, err = pcall(entry.Apply, self, action, character, ctx)
	if (!ok) then
		ErrorNoHalt("[ixQuest] action '"..tostring(action.type).."' errored: "..tostring(err).."\n")
	end
end

function ix.quest:RunActions(character, questID, actions)
	if (!istable(actions) or #actions == 0) then
		return
	end

	local party = self:GetParty(character, questID)

	for _, partyChar in ipairs(party) do
		if (partyChar:HasActiveQuest(questID)) then
			local ctx = partyChar:GetActiveQuest(questID)

			for _, action in ipairs(actions) do
				self:RunAction(action, partyChar, ctx)
			end

			self:Persist(partyChar)
		end
	end
end
