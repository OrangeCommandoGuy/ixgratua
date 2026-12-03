local function GC() return ix.gratua end

local function EmptyToNil(v)
	v = string.Trim(tostring(v or ""))

	return v != "" and v or nil
end

local function ValidateNpcClass(v)
	v = string.Trim(tostring(v or ""))
	if (v == "") then
		return true
	end

	if (scripted_ents.Get(v)) then
		return true
	end

	local npcs = list.Get("NPC")
	local spawn = list.Get("SpawnableEntities")
	if (istable(npcs) and npcs[v]) then
		return true
	end
	if (istable(spawn) and spawn[v]) then
		return true
	end

	if ((istable(npcs) and next(npcs)) or (istable(spawn) and next(spawn))) then
		return false, L("questNpcClassNotFound")
	end

	return true
end

local function DictToText(dict)
	if (!istable(dict)) then
		return ""
	end

	local parts = {}

	for k, v in pairs(dict) do
		parts[#parts + 1] = k.."="..tostring(v)
	end

	table.sort(parts)

	return table.concat(parts, ", ")
end

local function TextToDict(text, parse)
	local out = {}

	for _, pair in ipairs(string.Explode(",", tostring(text or ""))) do
		local k, v = pair:match("^%s*([%w_]+)%s*=%s*(.-)%s*$")
		if (k and v and v != "") then
			local parsed = parse(v)
			if (parsed != nil) then
				out[k] = parsed
			end
		end
	end

	return next(out) and out or nil
end

local function ItemsToText(items) return DictToText(items) end

local function TextToItems(text)
	return TextToDict(text, function(v) return v:match("^%d+$") and tonumber(v) or nil end)
end

local function FlagsToText(flags) return DictToText(flags) end

local function TextToFlags(text)
	return TextToDict(text, function(v)
		if (v == "true") then return true end
		if (v == "false") then return false end
		return tonumber(v) or v
	end)
end

local PANEL = {}

function PANEL:OnChanged()
	if (IsValid(self.editor)) then
		self.editor:RefreshList()
		self.editor:MarkDirty()
	end
end

function PANEL:OnRebuild()
	if (self.nodeID) then
		self:SetNode(self.def, self.nodeID)
	else
		self:ShowDefinition(self.def, self.defID)
	end
end

function PANEL:Changed() self:MarkChanged() end

function PANEL:Rebuild() self:OnRebuild() end

function PANEL:NodeIDList(includeNone)
	local list = {}
	if (includeNone) then
		list[#list + 1] = {value = nil, label = L("eventNoneEnd")}
	end

	if (self.def) then
		for _, id in ipairs(ix.quest.editorUI.SortedKeys(self.def.nodes)) do
			list[#list + 1] = {value = id, label = id}
		end
	end

	return list
end

function PANEL:MakeSortedItems(dict, includeNone, labelFn)
	local items = {}
	if (includeNone) then
		items[#items + 1] = {value = nil, label = "—"}
	end

	for _, key in ipairs(ix.quest.editorUI.SortedKeys(dict)) do
		items[#items + 1] = {value = key, label = labelFn and labelFn(key, dict[key]) or key}
	end

	return items
end

function PANEL:QuestIDItems(includeNone)
	return self:MakeSortedItems(self.editor and self.editor.defs or {}, includeNone)
end

function PANEL:FactionItems()
	local items = {}

	for _, faction in ipairs(self.editor and self.editor.factions or {}) do
		items[#items + 1] = {value = faction.uniqueID, label = L(faction.name or faction.uniqueID)}
	end

	return items
end

local function TypeLabel(key, value)
	return (value.name or key).." · "..key
end

function PANEL:ConditionTypeItems()
	return self:MakeSortedItems(self.editor and self.editor.conditions or {}, false, TypeLabel)
end

function PANEL:ActionTypeItems()
	return self:MakeSortedItems(self.editor and self.editor.actions or {}, false, TypeLabel)
end

function PANEL:ObjectiveItems()
	return self:MakeSortedItems(self.editor and self.editor.objectives or {}, false, TypeLabel)
end

function PANEL:DialogueItems()
	local items = {{value = "", label = "—"}}

	for _, id in ipairs(self.editor and self.editor.dialogues or {}) do
		items[#items + 1] = {value = id, label = id}
	end

	return items
end

function PANEL:ItemItems()
	return self:MakeSortedItems(self.editor and self.editor.items or {}, true, function(key, value)
		return tostring(value).." · "..key
	end)
end

function PANEL:ValidateItemsText(text)
	local known = self.editor and self.editor.items
	if (!istable(known) or !next(known)) then
		return true
	end

	for _, pair in ipairs(string.Explode(",", tostring(text or ""))) do
		local k = pair:match("^%s*([%w_]+)%s*=")
		if (k and !known[k]) then
			return false, L("questUnknownItemS", k)
		end
	end

	return true
end

function PANEL:FirstObjectiveID()
	local schema = self.editor and self.editor.objectives
	if (!schema) then
		return ""
	end

	return ix.quest.editorUI.SortedKeys(schema)[1] or ""
end

function PANEL:BuildArgField(label, argSpec, current, onSet)
	if (current == nil) then
		current = argSpec.default
	end

	local t = argSpec.type

	if (t == "number") then
		self:AddNumber(label, current, {
			min = 0,
			max = 100,
			unbounded = true,
			allowEmpty = true,
			onSet = onSet
		})
	elseif (t == "bool") then
		self:AddToggle(label, current == true or current == "true", onSet)
	elseif (t == "dialogue") then
		self:AddPicker(label, current, self:DialogueItems(), onSet)
	elseif (t == "quest") then
		self:AddPicker(label, current, self:QuestIDItems(), onSet)
	elseif (t == "faction") then
		self:AddPicker(label, current, self:FactionItems(), onSet)
	elseif (t == "item") then
		self:AddPicker(label, current, self:ItemItems(), onSet)
	elseif (t == "escortTag") then
		local entries = {}
		for _, tag in ipairs(self.editor and self.editor.escortTags or {}) do
			entries[#entries + 1] = {value = tag, label = tag}
		end

		if (#entries > 0) then
			self:AddPicker(L("questEscortEditorSaved"), current, entries, onSet, true)
		end

		self:AddField(label, current, {onSet = function(v) onSet(EmptyToNil(v)) end})
	elseif (t == "npcclass") then
		self:AddField(label, current, {validate = ValidateNpcClass, onSet = function(v) onSet(EmptyToNil(v)) end})
	elseif (t == "var") then
		self:AddPicker(label, current, self:VariableItems(), onSet)
	elseif (t == "op") then
		self:AddPicker(label, current or "==", self:OperatorItems(), onSet)
	elseif (t == "varop") then
		self:AddPicker(label, current or "set", self:VarOpItems(), onSet)
	elseif (t == "enum") then
		self:AddPicker(label, current, self:EnumItems(argSpec.options), onSet)
	else
		self:AddField(label, current, {onSet = function(v) onSet(EmptyToNil(v)) end})
	end
end

function PANEL:EnumItems(options)
	local items = {}

	for _, o in ipairs(options or {}) do
		if (istable(o)) then
			items[#items + 1] = {value = o.value, label = o.label or tostring(o.value)}
		else
			items[#items + 1] = {value = o, label = tostring(o)}
		end
	end

	return items
end

function PANEL:VariableItems()
	local items = {}

	for _, v in ipairs((self.def and self.def.variables) or {}) do
		if (isstring(v.key) and v.key != "") then
			items[#items + 1] = {value = v.key, label = v.key..(v.type and (" · "..v.type) or "")}
		end
	end

	if (#items == 0) then
		items[1] = {value = nil, label = L("questDeclareVariablesInTheQuest")}
	end

	return items
end

function PANEL:OperatorItems()
	return {
		{value = "==", label = L("questEquals")},
		{value = "~=", label = L("questNotEqual")},
		{value = ">=", label = L("questAtLeast")},
		{value = "<=", label = L("questAtMost")},
		{value = ">", label = L("questGreaterThan")},
		{value = "<", label = L("questLessThan")}
	}
end

function PANEL:VarOpItems()
	return {
		{value = "set", label = L("questAssign")},
		{value = "add", label = L("questAdd")},
		{value = "sub", label = L("questSubtract")},
		{value = "toggle", label = L("questToggle")}
	}
end

function PANEL:SeedArgDefaults(entry, schema)
	local meta = schema and entry and schema[entry.type]
	if (!meta) then return end

	for _, arg in ipairs(meta.arguments or meta.args or {}) do
		if (entry[arg.key] == nil and arg.default != nil) then
			entry[arg.key] = arg.default
		end
	end
end

function PANEL:AddConditionList(title, list)
	local gc = GC()
	local schema = self.editor and self.editor.conditions or {}

	self:AddSection(title, L("questConditionsAnd"))

	for i, cond in ipairs(list) do
		self:AddPicker(
			L("eventSType", i),
			cond.type and schema[cond.type] and schema[cond.type].name or cond.type,
			self:ConditionTypeItems(),
			function(v)
				for k in pairs(cond) do
					if (k != "type") then
						cond[k] = nil
					end
				end

				cond.type = v
			end,
			true
		)

		local meta = schema[cond.type]
		if (meta) then
			self:SeedArgDefaults(cond, schema)

			for _, arg in ipairs(meta.arguments or meta.args or {}) do
				self:BuildArgField(
					i.." · "..arg.name,
					arg,
					cond[arg.key],
					function(v) cond[arg.key] = v end
				)
			end
		end

		self:AddButton(L("questRemoveConditionS", i), "outline", gc.colors.red, function()
			table.remove(list, i)
			self:MarkChanged()
			self:Rebuild()
		end)
	end

	self:AddButton(L("questCondition"), "outline", gc.colors.redMid, function()
		list[#list + 1] = {type = "flag"}
		self:MarkChanged()
		self:Rebuild()
	end)
end

function PANEL:AddActionList(title, list)
	local gc = GC()
	local schema = self.editor and self.editor.actions or {}

	self:AddSection(title, L("questOnEnterInOrder"))

	for i, action in ipairs(list) do
		self:AddPicker(
			L("questSAction", i),
			action.type and schema[action.type] and schema[action.type].name or action.type,
			self:ActionTypeItems(),
			function(v)
				for k in pairs(action) do
					if (k != "type") then
						action[k] = nil
					end
				end

				action.type = v
			end,
			true
		)

		local meta = schema[action.type]
		if (meta) then
			self:SeedArgDefaults(action, schema)

			for _, arg in ipairs(meta.arguments or meta.args or {}) do
				self:BuildArgField(
					i.." · "..arg.name,
					arg,
					action[arg.key],
					function(v) action[arg.key] = v end
				)
			end
		end

		self:AddReorder(list, i)
		self:AddButton(L("questRemoveActionS", i), "outline", gc.colors.red, function()
			table.remove(list, i)
			self:MarkChanged()
			self:Rebuild()
		end)
	end

	self:AddButton(L("questAction"), "outline", gc.colors.redMid, function()
		list[#list + 1] = {type = "setVar"}
		self:MarkChanged()
		self:Rebuild()
	end)
end

function PANEL:AddRewards(rewards)
	self:AddNumber(L("questMoneyCredits"), rewards.money, {
		min = 0,
		max = 10000,
		unbounded = true,
		allowEmpty = true,
		onSet = function(v) rewards.money = v end
	})
	self:AddNumber(L("questCrewxpCrewExperience"), rewards.crewXP, {
		min = 0,
		max = 1000,
		unbounded = true,
		allowEmpty = true,
		onSet = function(v) rewards.crewXP = v end
	})
	self:AddField(
		L("questItemsIdCount"),
		ItemsToText(rewards.items),
		{
			onSet = function(v) rewards.items = TextToItems(v) end,
			validate = function(v) return self:ValidateItemsText(v) end
		}
	)
	self:AddField(L("questSetflagsFlagValue"), FlagsToText(rewards.setFlags), {onSet = function(v) rewards.setFlags = TextToFlags(v) end})
	self:AddNote(function()
		local parts = {}
		if (tonumber(rewards.money) and rewards.money > 0) then
			parts[#parts + 1] = L("questSCr", rewards.money)
		end

		if (tonumber(rewards.crewXP) and rewards.crewXP > 0) then
			parts[#parts + 1] = "+"..rewards.crewXP.." XP"
		end

		if (istable(rewards.items)) then
			for id, qty in SortedPairs(rewards.items) do
				parts[#parts + 1] = qty.."× "..id
			end
		end

		return #parts > 0 and ("→ "..table.concat(parts, " · ")) or L("questNoRewards")
	end)
end

function PANEL:AddReorder(list, i)
	if (i > 1) then
		self:AddButton(L("questUpS", i), "outline", nil, function()
			list[i], list[i - 1] = list[i - 1], list[i]
			self:MarkChanged()
			self:Rebuild()
		end)
	end

	if (i < #list) then
		self:AddButton(L("questDownS", i), "outline", nil, function()
			list[i], list[i + 1] = list[i + 1], list[i]
			self:MarkChanged()
			self:Rebuild()
		end)
	end
end

function PANEL:DeriveRewardChips(def)
	local rewards

	for _, id in ipairs(ix.quest.editorUI.SortedKeys(def.nodes or {})) do
		local node = def.nodes[id]
		if (node and node.type == "complete" and istable(node.rewards)) then
			rewards = node.rewards
			break
		end
	end

	rewards = rewards or def.rewards

	local chips = {}
	if (istable(rewards)) then
		if (tonumber(rewards.money) and rewards.money > 0) then
			chips[#chips + 1] = {kind = "cred", label = L("gcCredits"), value = tostring(rewards.money)}
		end

		if (tonumber(rewards.crewXP) and rewards.crewXP > 0) then
			chips[#chips + 1] = {kind = "xp", label = L("questCrewExperience"), value = "+"..rewards.crewXP}
		end

		if (istable(rewards.items)) then
			local names = self.editor and self.editor.items or {}

			for itemID, qty in SortedPairs(rewards.items) do
				chips[#chips + 1] = {
					kind = "item",
					label = tostring(names[itemID] or itemID):utf8upper(),
					value = "× "..qty
				}
			end
		end
	end

	return chips
end

function PANEL:AddRewardChipPreview(chips)
	local gc = GC()
	local kindCol = {cred = gc.colors.amber, item = gc.colors.cyan, xp = gc.colors.green}

	local row = self.scroll:Add("EditablePanel")
	row:Dock(TOP)
	row:DockMargin(gc.Scale(14), gc.Scale(4), gc.Scale(14), gc.Scale(8))
	row:SetTall(gc.Scale(46))
	row.Paint = function(_, w, h)
		local n = math.min(#chips, 4)
		if (n == 0) then
			gc.DrawText(
				L("questNoChipsAddSomeOr"),
				gc.GetFont("cond", 14),
				0,
				h * 0.5,
				gc.colors.txFaint,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)

			return
		end

		local gap = gc.Scale(6)
		local cw = (w - gap * (n - 1)) / n

		for i = 1, n do
			local chip = chips[i]
			local cx = (i - 1) * (cw + gap)
			local col = kindCol[chip.kind] or gc.colors.red
			gc.DrawNotchedRect(cx, 0, cw, h, Color(0, 0, 0, 60), gc.Notch(gc.Scale(8), "tr"))
			gc.DrawNotchedBorder(
				cx,
				0,
				cw,
				h,
				gc.WithAlpha(col, 120),
				math.max(1, gc.Scale(1)),
				gc.Notch(gc.Scale(8), "tr")
			)
			ix.quest.DrawTypeGlyph(
				chip.kind == "xp" and "sidestory" or (chip.kind == "item" and "side" or "main"),
				cx + gc.Scale(13),
				h * 0.5,
				gc.Scale(7),
				col
			)
			gc.DrawText(
				gc.editor.Ellipsize(tostring(chip.label or ""):utf8upper(), gc.GetFont("cond", 10), cw - gc.Scale(26)),
				gc.GetFont("cond", 10),
				cx + gc.Scale(24),
				gc.Scale(8),
				gc.colors.txFaint,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_TOP
			)
			gc.DrawText(
				gc.editor.Ellipsize(tostring(chip.value or ""), gc.GetFont("disp", 16), cw - gc.Scale(26)),
				gc.GetFont("disp", 16),
				cx + gc.Scale(24),
				h * 0.64,
				col,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
		end
	end

	return row
end

function PANEL:KindBadge(nodeType)
	local gc = GC()
	local ui = ix.quest.editorUI
	local accent = ui.NodeColor(nodeType)

	local bar = self.scroll:Add("EditablePanel")
	bar:Dock(TOP)
	bar:DockMargin(gc.Scale(14), gc.Scale(14), gc.Scale(14), gc.Scale(4))
	bar:SetTall(gc.Scale(44))
	bar.Paint = function(_, w, h)
		gc.DrawNotchedRect(0, 0, w, h, gc.WithAlpha(accent, 22), gc.Notch(gc.Scale(8), "trbl"))
		gc.DrawNotchedBorder(0, 0, w, h, accent, gc.Scale(2), gc.Notch(gc.Scale(8), "trbl"))
		gc.DrawText(
			ui.NodeLabel(nodeType),
			gc.GetFont("disp", 22),
			gc.Scale(12),
			h * 0.5,
			accent,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	return bar
end

function PANEL:SetNode(def, id)
	self.def = def
	self.defID = nil
	self.nodeID = id
	self:Clear()

	if (!def or !id or !def.nodes or !def.nodes[id]) then
		return
	end

	local gc = GC()
	local n = def.nodes[id]
	local nodeType = n.type or "objective"

	self:KindBadge(nodeType)

	self:AddField(L("questIdPressEnterToRename"), id, {
		onEnter = function(v)
			if (IsValid(self.editor)) then
				self.editor:RenameNode(id, v)
			end
		end
	})

	self:AddSection(L("questGeneral"), "NODE")
	self:AddPicker(L("questNodeType"), nodeType, {
		{value = "objective", label = L("questObjectiveObjective")},
		{value = "dialogue", label = L("questDialogueDialogue")},
		{value = "branch", label = L("questBranchingBranch")},
		{value = "complete", label = L("questFinishComplete")},
		{value = "fail", label = L("questFailFail")}
	}, function(v) self:ChangeType(n, v) end, true)
	self:AddField(L("questTitleTitleHud"), n.title, {onSet = function(v) n.title = EmptyToNil(v) end})

	if (nodeType == "objective") then
		self:BuildObjective(def, id, n)
	elseif (nodeType == "dialogue") then
		self:BuildDialogue(def, id, n)
	elseif (nodeType == "branch") then
		self:BuildBranch(def, id, n)
	elseif (nodeType == "complete") then
		self:BuildComplete(def, id, n)
	elseif (nodeType == "fail") then
		self:BuildFail(def, id, n)
	end

	n.actions = istable(n.actions) and n.actions or {}
	self:AddActionList(L("questActionsOnEnter"), n.actions)

	self:AddSection(L("questFunctions"), "LUA HOOKS")
	self:AddCode("onEnter", "(character, ctx)", n.onEnter, 104, function(v) n.onEnter = v end)

	self:AddSection(L("dlguNode"), "ACTIONS")
	self:AddField(L("questCommentOpt"), n.comment, {multiline = true, tall = 56, onSet = function(v) n.comment = EmptyToNil(v) end})
	if (def.start != id) then
		self:AddButton(L("dlgbMakeStart"), "outline", gc.colors.redMid, function()
			def.start = id
			self:MarkChanged()
			self:Rebuild()
		end)
	end

	self:AddButton(L("dlgbDeleteNode"), "outline", gc.colors.red, function()
		if (IsValid(self.editor)) then
			self.editor:DeleteNode(id)
		end
	end)

	self:AddSpacer(40)
end

function PANEL:ChangeType(n, newType)
	n.type = newType

	if (newType == "objective") then
		if (!istable(n.objectives) or #n.objectives == 0) then
			n.objectives = {
				{
					objective = n.objective or self:FirstObjectiveID(),
					args = istable(n.args) and n.args or {},
					description = n.description
				}
			}
		end

		n.objective, n.args, n.description = nil, nil, nil
		n.branches = nil
	elseif (newType == "dialogue") then
		n.branches = nil
	elseif (newType == "branch") then
		n.branches = istable(n.branches) and n.branches or {{}}
		n.next = nil
	elseif (newType == "complete" or newType == "fail") then
		n.next = nil
		n.branches = nil
	end
end

function PANEL:BuildObjective(def, id, n)
	local gc = GC()
	local schema = self.editor and self.editor.objectives or {}

	if (!istable(n.objectives)) then
		n.objectives = {
			{
				objective = n.objective,
				args = istable(n.args) and n.args or {},
				description = n.description
			}
		}
		n.objective, n.args, n.description = nil, nil, nil
	end

	if (#n.objectives == 0) then
		n.objectives[1] = {objective = self:FirstObjectiveID(), args = {}}
	end

	self:AddSection(L("questStageObjectives"), "OBJECTIVES")
	if (#n.objectives > 1) then
		self:AddPicker(L("questModeHowManyNeeded"), n.objMode or "all", {
			{value = "all", label = L("questAllAllAnd")},
			{value = "any", label = L("questAnyAnyOr")}
		}, function(v) n.objMode = (v == "any") and "any" or nil end)
	end

	for i, sub in ipairs(n.objectives) do
		local key = L("questObjectiveS", i)
		local title = key..(sub.objective and (" · "..tostring(sub.objective)) or "")
		if (sub.optional) then
			title = L("questSBonus", title)
		end

		self:AddSection(title, "", false, key):SetIssueSource(function()
			if (!schema[sub.objective]) then return "error" end
			if (#ix.quest:DescriptionIssues(sub.description or "") > 0) then return "warn" end
			return nil
		end)

		self:AddPicker(L("questObjectiveType"), sub.objective, self:ObjectiveItems(), function(v)
			sub.objective = v
			sub.args = {}
		end, true)

		local objective = schema[sub.objective]
		if (objective and istable(objective.arguments)) then
			sub.args = istable(sub.args) and sub.args or {}
			local xyz = 0

			for _, arg in ipairs(objective.arguments) do
				self:BuildArgField(
					arg.name.." · "..arg.key,
					arg,
					sub.args[arg.key],
					function(v) sub.args[arg.key] = v end
				)
				if (arg.key == "x" or arg.key == "y" or arg.key == "z") then
					xyz = xyz + 1
				end
			end

			if (xyz >= 3) then
				local args = sub.args
				self:AddButton(L("questCurrentPositionXYZ"), "outline", gc.colors.redMid, function()
					local pos = LocalPlayer():GetEyeTrace().HitPos
					args.x, args.y, args.z = math.Round(pos.x), math.Round(pos.y), math.Round(pos.z)
					self:MarkChanged()
					self:Rebuild()
				end)
			end
		end

		local descField = self:AddField(L("eventDescription"), sub.description, {
			multiline = true,
			tall = 64,
			onSet = function(v) sub.description = EmptyToNil(v) end
		})

		local function DescChanged(v)
			sub.description = EmptyToNil(v)
			self:MarkChanged()
		end

		ix.quest.AttachTokenMenu(descField:GetEntry(), DescChanged)

		local tokenBtn = vgui.Create("ixGratuaButton")
		tokenBtn:SetButtonStyle("ghost")
		tokenBtn:SetTextSizeRef(14)
		tokenBtn:SetActiveText(L("questTokens"))
		tokenBtn.DoClick = function() ix.quest.OpenTokenMenu(descField:GetEntry(), DescChanged) end
		descField:SetAccessory(tokenBtn, 108)
		self:AddNote(function()
			local text = sub.description or ""
			local issues = ix.quest:DescriptionIssues(text)

			if (#issues > 0) then
				return "⚠ "..table.concat(issues, " · ")
			end

			local max = tonumber(sub.args and sub.args.count) or 1

			return "→ "..ix.quest:FormatDescription(text, 0, max, def.name)
		end)
		self:AddToggle(L("questOptionalBonus"), sub.optional, function(v) sub.optional = v or nil end)
		self:AddButton(L("questRemoveObjectiveS", i), "outline", gc.colors.red, function()
			table.remove(n.objectives, i)
			if (#n.objectives == 0) then
				n.objectives[1] = {objective = self:FirstObjectiveID(), args = {}}
			end

			self:MarkChanged()
			self:Rebuild()
		end)
	end

	self:AddButton(L("questObjectiveParallel"), "outline", gc.colors.redMid, function()
		n.objectives[#n.objectives + 1] = {objective = self:FirstObjectiveID(), args = {}}
		self:MarkChanged()
		self:Rebuild()
	end)

	self:AddSection(L("dlggFlow"), "FLOW")
	self:AddPicker(L("questNextNextNode"), n.next, self:NodeIDList(true), function(v) n.next = v end)

	n.rewards = istable(n.rewards) and n.rewards or {}
	self:AddSection(L("questStageRewards"), "STEP REWARDS")
	self:AddRewards(n.rewards)
end

function PANEL:BuildDialogue(def, id, n)
	self:AddSection(L("dlguDialogue"), "DIALOGUE")
	self:AddPicker(
		L("questDialogueWhichDialogueToStart"),
		n.dialogue,
		self:DialogueItems(),
		function(v) n.dialogue = v end
	)
	self:AddNote(function()
		local previews = self.editor and self.editor.dialoguePreviews
		local txt = previews and n.dialogue and previews[n.dialogue]
		if (txt and txt != "") then return "« "..txt.." »" end
		if (n.dialogue and n.dialogue != "") then return L("questNoLinePreview") end

		return L("questNoDialogueSelected")
	end)
	self:AddPicker(L("questNextAfterTheDialogue"), n.next, self:NodeIDList(true), function(v) n.next = v end)

	n.rewards = istable(n.rewards) and n.rewards or {}
	self:AddSection(L("questStageRewards"), "STEP REWARDS")
	self:AddRewards(n.rewards)
end

function PANEL:BuildBranch(def, id, n)
	local gc = GC()
	n.branches = istable(n.branches) and n.branches or {{}}

	self:AddSection(L("questBranching2"), L("questBranchesTopToBottomFirst"))

	local hasDefault = false

	for i, branch in ipairs(n.branches) do
		branch.conditions = istable(branch.conditions) and branch.conditions or {}
		local conditional = #branch.conditions > 0 or (isstring(branch.condition) and branch.condition != "")
		if (!conditional) then
			hasDefault = true
		end

		self:AddSection(
			L("questBranchSS", i, (conditional and "" or L("questDefault"))),
			conditional and L("questIfConditionsAnd") or L("questElseCatchesEverything")
		)
		self:AddConditionList(L("questSBranchConditions", i), branch.conditions)
		self:AddCode(
			L("questSConditionLuaOpt", i),
			"(character, ctx)→bool",
			branch.condition,
			72,
			function(v) branch.condition = v end
		)
		self:AddPicker(
			i..(conditional and L("questNextIfTrue") or L("questNextElseNode")),
			branch.next,
			self:NodeIDList(true),
			function(v) branch.next = v end
		)
		self:AddReorder(n.branches, i)
		self:AddButton(L("questRemoveBranchS", i), "outline", gc.colors.red, function()
			table.remove(n.branches, i)
			if (#n.branches == 0) then
				n.branches = {{}}
			end

			self:MarkChanged()
			self:Rebuild()
		end)
	end

	self:AddButton(L("questBranchConditional"), "outline", gc.colors.redMid, function()
		n.branches[#n.branches + 1] = {conditions = {}}
		self:MarkChanged()
		self:Rebuild()
	end)

	if (!hasDefault) then
		self:AddNote(function() return L("questNoDefaultBranchABranching") end)
		self:AddButton(L("questDefaultBranchElse"), "outline", gc.colors.redMid, function()
			n.branches[#n.branches + 1] = {}
			self:MarkChanged()
			self:Rebuild()
		end)
	end
end

function PANEL:BuildComplete(def, id, n)
	n.rewards = istable(n.rewards) and n.rewards or {}

	self:AddSection(L("storyAdminRewards"), "REWARDS")
	self:AddRewards(n.rewards)

	self:AddPicker(
		L("questNextquestChainNextQuest"),
		n.nextQuest,
		self:QuestIDItems(true),
		function(v) n.nextQuest = v end
	)
	self:AddCode("onComplete", "(character, ctx)", n.onComplete, 96, function(v) n.onComplete = v end)
end

function PANEL:BuildFail(def, id, n)
	self:AddSection(L("dlgpFailure"), "FAIL")
	self:AddCode("onFail", "(character, ctx)", n.onFail, 96, function(v) n.onFail = v end)
end

function PANEL:ShowDefinition(def, id)
	self.def = def
	self.defID = id
	self.nodeID = nil
	self:Clear()

	if (!def) then
		return
	end

	local gc = GC()

	self:AddSection(L("dlguBrowseQuest"), "DEFINITION")
	self:AddField(L("questIdReadOnly"), id or "—", {readOnly = true})
	self:AddField(L("questNameName"), def.name, {onSet = function(v) def.name = EmptyToNil(v) end})
	self:AddField(L("questDescriptionDescription"), def.description, {
		multiline = true,
		tall = 72,
		onSet = function(v) def.description = EmptyToNil(v) end
	})
	self:AddPicker(L("questStartStartNode"), def.start, self:NodeIDList(false), function(v) def.start = v end)

	self:AddNote(function()
		local info = isfunction(ix.quest.GetCategoryInfo) and ix.quest:GetCategoryInfo(def, false) or {tag = "—"}
		local stages, walk, seen = 0, def.start, {}

		while (walk and istable(def.nodes) and def.nodes[walk] and !seen[walk]) do
			seen[walk] = true
			local node = def.nodes[walk]
			local t = node.type or "objective"

			if ((t == "objective" or t == "dialogue") and node.title and node.title != "") then
				stages = stages + 1
			end

			walk = node.next
		end

		return L(
			"questSSStagesS",
			(info.tag and L(info.tag) or "—"),
			string.upper(tostring(def.code or id or "")),
			stages
		)
	end)

	self:AddSection(L("eventParameters"), "FLAGS")
	self:AddToggle(L("questRepeatableBrepeatable"), def.bRepeatable, function(st) def.bRepeatable = st or nil end)
	self:AddToggle(L("questCrewQuestBcrewquest"), def.bCrewQuest, function(st) def.bCrewQuest = st or nil end)
	self:AddToggle(L("questSelectableBounty"), def.bBounty == true, function(st) def.bBounty = st == true or nil end)
	self:AddNote(function() return L("questBountyOptionsNote") end)

	self:AddSection(L("questPresentation"), "PRESENTATION")
	self:AddPicker(L("questCategoryQuestType"), def.category, {
		{value = nil, label = L("questAuto")},
		{value = "main", label = L("questMainMainRed")},
		{value = "sidestory", label = L("questSideSideStoryCyan")},
		{value = "side", label = L("questContractSideAmber")}
	}, function(v) def.category = v end)
	self:AddField(L("questChapterChapterJournalGroupOpt"), def.chapter, {onSet = function(v) def.chapter = EmptyToNil(v) end})
	self:AddField(L("questCodeCodeQ017Default"), def.code, {onSet = function(v) def.code = EmptyToNil(v) end})
	self:AddField(L("questGiverClient"), def.giver, {onSet = function(v) def.giver = EmptyToNil(v) end})
	self:AddField(L("questRegionRegion"), def.region, {onSet = function(v) def.region = EmptyToNil(v) end})
	self:AddField(L("questSubCardSubtitleDefaultClient"), def.sub, {onSet = function(v) def.sub = EmptyToNil(v) end})
	self:AddNumber(L("questDifficultyDifficulty05"), def.difficulty, {
		min = 0,
		max = 5,
		allowEmpty = true,
		onSet = function(v) def.difficulty = v end
	})

	def.rewardChips = istable(def.rewardChips) and def.rewardChips or {}
	self:AddSection(L("questRewardsDisplay"), L("questRewardChipsDisplayOnlyNot"))

	for i, chip in ipairs(def.rewardChips) do
		self:AddPicker(L("questSKind", i), chip.kind, {
			{value = "cred", label = L("questCreditsCredAmber")},
			{value = "item", label = L("questItemItemCyan")},
			{value = "xp", label = L("questExperienceXpGreen")}
		}, function(v) chip.kind = v end)
		self:AddField(L("questSCaption", i), chip.label, {onSet = function(v) chip.label = EmptyToNil(v) end})
		self:AddField(L("questSValue", i), chip.value, {onSet = function(v) chip.value = EmptyToNil(v) end})
		self:AddReorder(def.rewardChips, i)
		self:AddButton(L("questRemoveRewardS", i), "outline", gc.colors.red, function()
			table.remove(def.rewardChips, i)
			self:MarkChanged()
			self:Rebuild()
		end)
	end

	self:AddButton(L("questRewardChip"), "outline", gc.colors.redMid, function()
		def.rewardChips[#def.rewardChips + 1] = {kind = "cred"}
		self:MarkChanged()
		self:Rebuild()
	end)
	self:AddButton(L("questFillFromRewardsComplete"), "outline", gc.colors.redMid, function()
		def.rewardChips = self:DeriveRewardChips(def)
		self:MarkChanged()
		self:Rebuild()
	end)
	self:AddRewardChipPreview(def.rewardChips)
	self:AddField(L("questRewardsumRewardSummaryDefaultAuto"), def.rewardSum, {onSet = function(v) def.rewardSum = EmptyToNil(v) end})

	def.variables = istable(def.variables) and def.variables or {}
	local varUsage = ix.quest:VariableUsage(def)
	self:AddSection(L("eventVariables"), L("questVariablesStateWithoutLua"))

	for i, v in ipairs(def.variables) do
		self:AddField(L("eventSKey", i), v.key, {onSet = function(val) v.key = EmptyToNil(val) end})
		self:AddPicker(L("eventSType", i), v.type or "bool", {
			{value = "bool", label = L("questYesNoBool")},
			{value = "number", label = L("questNumberNumber")},
			{value = "string", label = L("questTextString")}
		}, function(val) v.type = val end)
		self:AddField(L("questSDefault", i), v.default, {onSet = function(val) v.default = EmptyToNil(val) end})
		self:AddField(L("questSNameOpt", i), v.name, {onSet = function(val) v.name = EmptyToNil(val) end})
		self:AddNote(function()
			local u = varUsage[v.key]
			if (!u) then return L("questDeclareAKey") end
			local w = #u.writes > 0 and (L("questWrittenByS", table.concat(u.writes, ", "))) or L("questWrittenNowhere")
			local r = #u.reads > 0 and (L("questReadByS", table.concat(u.reads, ", "))) or L("questReadNowhere")

			return w.."  ·  "..r
		end)
		self:AddButton(L("questRemoveVariableS", i), "outline", gc.colors.red, function()
			table.remove(def.variables, i)
			self:MarkChanged()
			self:Rebuild()
		end)
	end

	self:AddButton(L("questVariable"), "outline", gc.colors.redMid, function()
		def.variables[#def.variables + 1] = {type = "bool"}
		self:MarkChanged()
		self:Rebuild()
	end)

	def.requires = istable(def.requires) and def.requires or {}
	self:AddConditionList(L("questStartRequirements"), def.requires)
	self:AddCode(
		L("questRequiresluaStartConditionLuaOpt"),
		"(character)→bool",
		def.requiresLua,
		72,
		function(v) def.requiresLua = v end
	)

	self:AddSection(L("dlggActions"), "ACTIONS")
	self:AddButton(L("dlgbExport"), "outline", gc.colors.redMid, function()
		if (IsValid(self.editor)) then
			self.editor:Export()
		end
	end)
	self:AddButton(L("questDeleteQuest"), "outline", gc.colors.red, function()
		if (IsValid(self.editor)) then
			self.editor:DeleteQuest()
		end
	end)

	self:AddSpacer(40)
end

vgui.Register("ixQuestInspector", PANEL, "ixGratuaForm")
