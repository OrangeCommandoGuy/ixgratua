local function GC() return ix.gratua end

local function UI() return ix.quest.editorUI end

local sortedKeys = ix.gratua.editor.SortedKeys

local function HookSyntaxError(code)
	if (!isstring(code) or string.Trim(code) == "") then
		return nil
	end

	local result = CompileString("return function(...)\n"..code.."\nend", "quest_hook_check", false)

	return isstring(result) and result or nil
end

local TEMPLATES = {
	{
		name = "Зачистка → финиш",
		nodes = {
		{
			type = "objective",
			title = "ЗАЧИСТКА",
			objectives = {
				{
					objective = "killnpc",
					args = {class = "npc_citizen", count = 3},
					description = "Устранить [%cur%/%max%]"
				}
			}
		},
		{type = "complete", title = "ФИНИШ", rewards = {money = 100}}
	}
	},
	{
		name = "Сбор → сдать → финиш",
		nodes = {
		{
			type = "objective",
			title = "СОБРАТЬ",
			objectives = {
				{
					objective = "collect",
					args = {tag = "turnin", item = "", count = 1},
					description = "Сдать [%cur%/%max%]"
				}
			}
		},
		{type = "complete", title = "ФИНИШ", rewards = {money = 150}}
	}
	},
	{
		name = "Дойти → диалог → финиш",
		nodes = {
		{
			type = "objective",
			title = "ДОБРАТЬСЯ",
			objectives = {
				{
					objective = "goto",
					args = {x = 0, y = 0, z = 0, radius = 160},
					description = "Дойти до точки"
				}
			}
		},
		{type = "dialogue", title = "РАЗГОВОР", dialogue = ""},
		{type = "complete", title = "ФИНИШ", rewards = {money = 200}}
	}
	},
	{
		name = "Диалог → ветвление",
		nodes = {
		{type = "dialogue", title = "РАЗГОВОР", dialogue = ""},
		{type = "branch", title = "РЕШЕНИЕ", branches = {{}, {}}}
	}
	}
}

local PANEL = {}

function PANEL:Init()
	self.objectives = {}
	self.dialogues = {}

	self:BuildShell({
		graphClass = "ixQuestGraph",
		inspectorClass = "ixQuestInspector",
		title = L("questQuestEditor"),
		subtitle = "QUEST · GRAPH EDITOR"
	})
	self.logTag = "Quest"
	self.layoutColW = 380
	self:BuildToolbar()

	self.storyboard = self:Add("ixQuestStoryboard")
	self.storyboard:Dock(FILL)
	self.storyboard:SetVisible(false)
	self.storyboard.editor = self

	self.simulator = self:Add("ixQuestSimulator")
	self.simulator:Dock(FILL)
	self.simulator:SetVisible(false)
	self.simulator.editor = self
end

function PANEL:BuildToolbar()
	local gc = GC()

	self.selBtn = self:ToolbarButton("◇ —", "solid", gc.colors.red, function() self:OpenSelector() end, false)
	self:ReserveToolbarTitle(self.selBtn)
	self:ToolbarButton(L("questQuest"), "ghost", nil, function() self:ShowDefinition() end, false)
	self.sbBtn = self:ToolbarButton(
		L("questStoryboard"),
		"ghost",
		nil,
		function() self:ToggleStoryboard() end,
		false
	)
	self.simBtn = self:ToolbarButton(
		L("questSimulator"),
		"ghost",
		nil,
		function() self:ToggleSimulator() end,
		false
	)

	self:ToolbarButton(
		L("codexClose"),
		"outline",
		gc.colors.red,
		function() self:TryClose() end,
		nil,
		ix.gratua.editor.TOOLBAR_PRIORITY.ghost
	)
	self:ToolbarSeparator()
	self:ToolbarButton(L("codexSave"), "solid", gc.colors.red, function() self:Save() end)
	self:ToolbarSeparator()
	self:ToolbarButton("PLAY", "ghost", nil, function() self:PlayTest() end)
	self:ToolbarSeparator()
	self:ToolbarButton(
		L("dlgbValidate"),
		"ghost",
		nil,
		function() self:Validate() end,
		nil,
		ix.gratua.editor.TOOLBAR_PRIORITY.outline
	)
	self:ToolbarOverflow({
		{L("questLayoutAutoArrange"), function() self:AutoLayout() end},
		{L("questTemplateInsertAPreset"), function() self:OpenTemplateMenu() end},
		{L("dlgbExport"), function() self:Export() end},
		{L("questHotkeysF1"), function() self:ShowShortcuts() end}
	})
	self:ToolbarButton(
		L("questNode"),
		"outline",
		gc.colors.redMid,
		function() self:OpenAddMenu() end,
		nil,
		ix.gratua.editor.TOOLBAR_PRIORITY.solid
	)
end

function PANEL:OpenTemplateMenu()
	if (!self.def) then
		return
	end

	local items = {}

	for _, tpl in ipairs(TEMPLATES) do
		items[#items + 1] = {
			text = tpl.name,
			accent = GC().colors.green,
			fn = function() self:AddTemplate(tpl.nodes) end
		}
	end

	UI().Menu(gui.MouseX(), gui.MouseY(), items)
end

function PANEL:AddTemplate(specs)
	if (!self.def or !istable(specs) or #specs == 0) then
		return
	end

	local w, h = self.graph:GetSize()
	local wx, wy = self.graph:ToWorld(w * 0.3, h * 0.4)

	local ids = {}

	for i, spec in ipairs(specs) do
		ids[i] = self:UniqueID(spec.type or "objective")
	end

	for i, spec in ipairs(specs) do
		local node = self:MakeNode(spec.type or "objective", wx + (i - 1) * 340, wy)

		for k, v in pairs(table.Copy(spec)) do
			node[k] = v
		end

		local t = node.type or "objective"

		if (i < #specs and (t == "objective" or t == "dialogue")) then
			node.next = ids[i + 1]
		end

		self.def.nodes[ ids[i] ] = node
		self.graph:AddNodePanel(ids[i])
	end

	self.graph:SelectNode(ids[1])
	self.graph:CenterOn(ids[1])
	self:MarkDirty()
	self:RefreshList()
end

function PANEL:OpenAddMenu()
	local gc = GC()
	UI().Menu(gui.MouseX(), gui.MouseY(), {
		{
			text = L("questObjectiveObjective"),
			accent = gc.colors.cyan,
			fn = function() self:AddNode("objective") end
		},
		{
			text = L("questDialogueDialogue"),
			accent = gc.colors.purple,
			fn = function() self:AddNode("dialogue") end
		},
		{
			text = L("questBranchingBranch"),
			accent = gc.colors.amber,
			fn = function() self:AddNode("branch") end
		},
		{
			text = L("questFinishComplete"),
			accent = gc.colors.green,
			fn = function() self:AddNode("complete") end
		},
		{
			text = L("questFailFail"),
			accent = gc.colors.red,
			fn = function() self:AddNode("fail") end
		}
	})
end

function PANEL:OnRemove()
	if (ix.gui.questEditor == self) then
		ix.gui.questEditor = nil
	end
end

function PANEL:ShowView(which)
	self.storyMode = which == "story"
	self.simMode = which == "sim"

	if (IsValid(self.graph)) then
		self.graph:SetVisible(which == "graph")
	end

	if (IsValid(self.storyboard)) then
		self.storyboard:SetVisible(which == "story")
		if (which == "story") then
			self.storyboard:Rebuild()
		end
	end

	if (IsValid(self.simulator)) then
		self.simulator:SetVisible(which == "sim")
		if (which == "sim") then
			self.simulator:Restart()
		end
	end

	if (IsValid(self.sbBtn)) then
		self.sbBtn:SetActiveText(which == "story" and L("eventGraph") or L("questStoryboard")):SizeToContents()
	end

	if (IsValid(self.simBtn)) then
		self.simBtn:SetActiveText(which == "sim" and L("eventGraph") or L("questSimulator")):SizeToContents()
	end

	self:InvalidateLayout()

	if (which == "graph" and IsValid(self.graph)) then
		timer.Simple(0, function()
			if (IsValid(self) and IsValid(self.graph)) then
				self.graph:FitView()
			end
		end)
	end
end

function PANEL:ToggleStoryboard()
	self:ShowView(self.storyMode and "graph" or "story")
end

function PANEL:ToggleSimulator()
	self:ShowView(self.simMode and "graph" or "sim")
end

function PANEL:SelectStoryboardNode(id)
	if (!self.def or !self.def.nodes[id]) then return end
	if (IsValid(self.graph)) then
		self.graph.selected = id
	end

	self.inspector:SetNode(self.def, id)
	self:RefreshList()
end

function PANEL:RewireSpine(order)
	if (!self.def or !istable(order)) then return end

	for i = 1, #order do
		local n = self.def.nodes[ order[i] ]
		local t = n and (n.type or "objective")

		if (t == "objective" or t == "dialogue") then
			n.next = order[i + 1]
		end
	end

	if (order[1]) then
		self.def.start = order[1]
	end
end

function PANEL:StoryAddStep(kind)
	if (!self.def) then return end
	kind = (kind == "dialogue") and "dialogue" or "objective"

	local order = (IsValid(self.storyboard) and self.storyboard:Spine(self.def)) or {}
	local insertAt = #order + 1
	local lastID = order[#order]
	local lastT = lastID and self.def.nodes[lastID] and (self.def.nodes[lastID].type or "objective")

	if (lastT == "complete" or lastT == "fail") then
		insertAt = #order
	end

	local id = self:UniqueID("step")
	local prev = order[insertAt - 1] and self.def.nodes[ order[insertAt - 1] ]
	self.def.nodes[id] = self:MakeNode(kind, (prev and prev.x or 160) + 340, prev and prev.y or 200)

	table.insert(order, insertAt, id)
	self:RewireSpine(order)

	if (IsValid(self.graph)) then
		self.graph:AddNodePanel(id)
	end

	self:AutoLayout()
	self:SelectStoryboardNode(id)
end

function PANEL:StoryMoveStep(id, dir)
	if (!self.def or !IsValid(self.storyboard)) then return end

	local order = self.storyboard:Spine(self.def)
	local idx

	for i, nid in ipairs(order) do
		if (nid == id) then
			idx = i
			break
		end
	end

	if (!idx) then return end

	local j = idx + dir
	if (j < 1 or j > #order) then return end

	local function Plain(nid)
		local t = self.def.nodes[nid] and (self.def.nodes[nid].type or "objective")

		return t == "objective" or t == "dialogue"
	end

	if (!Plain(id) or !Plain(order[j])) then return end

	order[idx], order[j] = order[j], order[idx]
	self:RewireSpine(order)
	self:AutoLayout()
	self:RefreshList()
end

function PANEL:StoryDeleteStep(id)
	if (!self.def or !self.def.nodes[id]) then return end

	local nextID = self.def.nodes[id].next

	for _, node in pairs(self.def.nodes) do
		if (node.next == id) then
			node.next = nextID
		end

		if (istable(node.branches)) then
			for _, b in ipairs(node.branches) do
				if (b.next == id) then
					b.next = nextID
				end
			end
		end
	end

	if (self.def.start == id) then
		self.def.start = nextID
	end

	self.def.nodes[id] = nil
	if (!self.def.start or !self.def.nodes[self.def.start]) then
		self.def.start = next(self.def.nodes)
	end

	if (IsValid(self.graph)) then
		self.graph:RemoveNodePanel(id)
	end

	self.inspector:SetNode(nil)
	self:AutoLayout()
	self:RefreshList()
end

function PANEL:FirstObjectiveID()
	return sortedKeys(self.objectives)[1] or ""
end

function PANEL:SetData(payload)
	payload = istable(payload) and payload or {}
	self.defs = istable(payload.defs) and payload.defs or {}
	self.objectives = istable(payload.objectives) and payload.objectives or {}
	self.dialogues = istable(payload.dialogues) and payload.dialogues or {}
	self.dialoguePreviews = istable(payload.dialoguePreviews) and payload.dialoguePreviews or {}
	self.conditions = istable(payload.conditions) and payload.conditions or {}
	self.actions = istable(payload.actions) and payload.actions or {}
	self.factions = istable(payload.factions) and payload.factions or {}
	self.items = istable(payload.items) and payload.items or {}
	self.escortTags = istable(payload.escortTags) and payload.escortTags or {}
	self.history = {}
	self.dirty = {}

	local i = 0

	for _, def in pairs(self.defs) do
		for _, n in pairs(def.nodes or {}) do
			if (!isnumber(n.x)) then
				n.x = 120 + (i % 5) * 340
			end

			if (!isnumber(n.y)) then
				n.y = 120 + math.floor(i / 5) * 220
			end

			i = i + 1
		end
	end

	if (!self.currentID and ix.quest.editorLastID and self.defs[ix.quest.editorLastID]) then
		self.currentID = ix.quest.editorLastID
	end

	local keys = sortedKeys(self.defs)
	if (self.currentID and self.defs[self.currentID]) then
		self:SelectQuest(self.currentID)
	elseif (keys[1]) then
		self:SelectQuest(keys[1])
	else
		self.currentID = nil
		self.def = nil
		self.graph:SetGraph(nil)
		self.inspector:SetNode(nil)
		self.list:Clear()
		if (IsValid(self.selBtn)) then
			self:SetSelectorText("◇ —")
		end
	end
end

function PANEL:SelectQuest(id)
	local def = self.defs[id]
	if (!def) then
		return
	end

	def.nodes = def.nodes or {}

	self.currentID = id
	self.def = def
	self:InitHistory(id)
	self.graph:SetGraph(def)
	self.inspector:SetNode(nil)

	if (IsValid(self.selBtn)) then
		self:SetSelectorText("◇ "..id)
	end

	self:RefreshList()

	if (def.nodes[def.start]) then
		self.graph:SelectNode(def.start)
	end

	timer.Simple(0, function()
		if (IsValid(self) and IsValid(self.graph)) then
			self.graph:FitView()
		end
	end)
end

function PANEL:OpenSelector()
	local items = {}

	for _, id in ipairs(sortedKeys(self.defs)) do
		items[#items + 1] = {text = id, fn = function() self:SelectQuest(id) end}
	end

	items[#items + 1] = {
		text = L("questNewQuest"),
		accent = GC().colors.redMid,
		fn = function() self:NewQuest() end
	}

	local x, y = self.selBtn:LocalToScreen(0, self.selBtn:GetTall())
	UI().Menu(x, y, items)
end

function PANEL:NewQuest()
	UI().Prompt(L("questNewQuestId"), "", function(text)
		text = string.lower(string.Trim(text)):gsub("[^%w_]", "_")
		if (text == "" or self.defs[text]) then
			return
		end

		self.defs[text] = {
			name = string.upper(text),
			description = "",
			bRepeatable = false,
			bCrewQuest = false,
			start = "start",
			nodes = {start = self:MakeNode("objective", 160, 180)}
		}
		self:SelectQuest(text)
		self:MarkDirty()
	end)
end

function PANEL:MakeNode(kind, x, y)
	local node = {type = kind, x = math.Round(x), y = math.Round(y)}

	if (kind == "objective") then
		node.title = L("questNewObjective")
		node.objectives = {
			{
				objective = self:FirstObjectiveID(),
				args = {},
				description = L("questObjectiveCurMax")
			}
		}
	elseif (kind == "dialogue") then
		node.title = L("dlguDialogue")
		node.dialogue = ""
	elseif (kind == "branch") then
		node.title = L("questBranching2")
		node.branches = {{}}
	elseif (kind == "complete") then
		node.title = L("questFinish3")
		node.rewards = {}
	elseif (kind == "fail") then
		node.title = L("dlgpFailure")
	end

	return node
end

function PANEL:AddNodeAt(kind, wx, wy)
	if (!self.def) then
		return
	end

	local id = self:UniqueID(kind)
	self.def.nodes[id] = self:MakeNode(kind, wx, wy)
	self.graph:AddNodePanel(id)
	self.graph:SelectNode(id)
	self.graph:CenterOn(id)
	self:MarkDirty()
end

function PANEL:AddNode(kind)
	if (!self.def) then
		return
	end

	local w, h = self.graph:GetSize()
	local wx, wy = self.graph:ToWorld(w * 0.45, h * 0.4)
	self:AddNodeAt(kind, wx, wy)
end

function PANEL:AddBranchTo(id)
	local n = self.def and self.def.nodes[id]
	if (!n or (n.type or "objective") != "branch") then
		return
	end

	n.branches = n.branches or {}
	n.branches[#n.branches + 1] = {}
	self:MarkDirty()

	if (self.graph.selected == id) then
		self.inspector:SetNode(self.def, id)
	end
end

function PANEL:ShowDefinition()
	if (!self.def) then
		return
	end
	self.graph.selected = nil
	self:RefreshList()
	self.inspector:ShowDefinition(self.def, self.currentID)
end

function PANEL:DeleteQuest()
	if (!self.currentID) then
		return
	end

	local id = self.currentID
	UI().Confirm(L("questDeleteQuestSPermanently", id), function()
		if (!IsValid(self) or self.currentID != id) then
			return
		end

		netstream.Start("ixQuestEditorDelete", id)

		self.defs[id] = nil
		self.dirty[id] = nil
		self.history[id] = nil
		self.currentID = nil
		self.def = nil

		local keys = sortedKeys(self.defs)
		if (keys[1]) then
			self:SelectQuest(keys[1])
		else
			self.graph:SetGraph(nil)
			self.inspector:Clear()
			self.list:Clear()
			if (IsValid(self.selBtn)) then
				self:SetSelectorText("◇ —")
			end
		end
	end)
end

function PANEL:Schemas()
	local dialogues = {}

	for _, id in ipairs(self.dialogues or {}) do
		dialogues[id] = true
	end

	return {
		conditions = self.conditions,
		actions = self.actions,
		dialogues = dialogues,
		items = self.items
	}
end

function PANEL:GetIssues()
	local issues = ix.quest:GetIssues(self.def, self.objectives, self:Schemas())
	if (!istable(self.def)) then
		return issues
	end

	local function Scan(code, label)
		if (HookSyntaxError(code)) then
			issues[#issues + 1] = L("questSLuaError", label)
		end
	end

	Scan(self.def.requiresLua, "requiresLua")

	for id, node in pairs(self.def.nodes or {}) do
		Scan(node.onEnter, id.." · onEnter")
		Scan(node.onComplete, id.." · onComplete")
		Scan(node.onFail, id.." · onFail")
		if (istable(node.branches)) then
			for bi, branch in ipairs(node.branches) do
				Scan(branch.condition, L("questSBranchS", id, bi))
			end
		end
	end

	return issues
end

function PANEL:IssueCount()
	if (!self.def) then
		return 0
	end

	if (self._issuesFor != self.def or !self._issuesAt or CurTime() - self._issuesAt > 0.25) then
		local issues = self:GetIssues()
		self._issuesCount = #issues
		self._issueNodeSet = {}

		for _, issue in ipairs(issues) do
			local nid = issue:match("^([%w_]+)")
			if (nid and self.def.nodes[nid]) then
				local kind = ix.quest:IssueSeverity(issue)
				if (kind == "error" or !self._issueNodeSet[nid]) then
					self._issueNodeSet[nid] = kind
				end
			end
		end

		self._issuesFor = self.def
		self._issuesAt = CurTime()
	end

	return self._issuesCount
end

function PANEL:Validate()
	if (!self.def) then
		return
	end

	local issues = self:GetIssues()

	if (#issues == 0) then
		chat.AddText(GC().colors.green, "[Quest] ", color_white, L("questCheckPassedNoErrors"))
		surface.PlaySound("buttons/button14.wav")

		return
	end

	surface.PlaySound("buttons/button10.wav")

	local items, MAX = {}, 30

	for i = 1, math.min(#issues, MAX) do
		local issue = issues[i]
		local nodeID = issue:match("^([%w_]+)")
		local jumpable = (nodeID and self.def.nodes[nodeID]) and true or false
		local warn = ix.quest:IssueSeverity(issue) == "warn"
		items[#items + 1] = {
			text = (warn and "⚠ " or "✖ ")..issue,
			accent = warn and GC().colors.amber or GC().colors.red,
			fn = function()
				if (jumpable) then
					self:FocusNode(nodeID)
				end
			end
		}
	end

	if (#issues > MAX) then
		items[#items + 1] = {text = L("questSMore", (#issues - MAX)), fn = function() end}
	end

	UI().Menu(gui.MouseX(), gui.MouseY(), items)
end

function PANEL:RefreshList()
	local gc = GC()
	self.list:Clear()
	if (!self.def) then
		return
	end

	self:IssueCount()

	local function Listed(id)
		local n = self.def.nodes[id]

		return self:ListMatches(id.." "..tostring(n and n.title or ""))
	end

	local order = {}
	if (self.def.nodes[self.def.start] and Listed(self.def.start)) then
		order[1] = self.def.start
	end

	for _, id in ipairs(sortedKeys(self.def.nodes)) do
		if (id != self.def.start and Listed(id)) then
			order[#order + 1] = id
		end
	end

	local header = self.list:Add("EditablePanel")
	header:Dock(TOP)
	header:DockMargin(gc.Scale(14), gc.Scale(12), gc.Scale(12), gc.Scale(8))
	header:SetTall(gc.Scale(28))
	header.Paint = function(_, w, h)
		gc.DrawText(
			L("dlguTabNodes"),
			gc.GetFont("disp", 20),
			0,
			h * 0.5,
			gc.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		gc.DrawText(
			tostring(#order),
			gc.GetFont("val", 18),
			w,
			h * 0.5,
			gc.colors.txDim,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end

	for _, id in ipairs(order) do
		self:AddListRow(id)
	end

	if (self.storyMode and IsValid(self.storyboard)) then
		self.storyboard:Rebuild()
	end
end

function PANEL:AddListRow(id)
	local gc = GC()
	local ui = ix.quest.editorUI

	local row = self.list:Add("EditablePanel")
	row:Dock(TOP)
	row:DockMargin(gc.Scale(8), gc.Scale(2), gc.Scale(8), gc.Scale(2))
	row:SetTall(gc.Scale(50))
	row:SetCursor("hand")
	row.OnMousePressed = function(_, code)
		if (code == MOUSE_RIGHT) then
			ui.Menu(gui.MouseX(), gui.MouseY(), {
				{text = L("dlgbOpen"), fn = function() self:FocusNode(id) end},
				{
					text = L("questTestFromHere2"),
					accent = gc.colors.green,
					fn = function() self:PlayTest(id) end
				},
				{text = L("dlgbMakeStart"), fn = function() self:SetStartNode(id) end},
				{text = L("dlgbDuplicate"), fn = function() self:DuplicateNode(id) end},
				{
					text = L("gcDelete"),
					accent = gc.colors.red,
					fn = function() self:DeleteNode(id) end
				}
			})
		else
			self:FocusNode(id)
		end
	end
	row.Paint = function(pnl, w, h)
		local n = self.def.nodes[id]
		if (!n) then
			return
		end

		local kind = n.type or "objective"
		local accent = ui.NodeColor(kind)
		local isStart = self.def.start == id
		local sel = self.graph and self.graph.selected == id

		if (sel) then
			surface.SetDrawColor(gc.WithAlpha(gc.colors.red, 30))
			surface.DrawRect(0, 0, w, h)
		elseif (pnl:IsHovered()) then
			surface.SetDrawColor(gc.WithAlpha(gc.colors.red, 14))
			surface.DrawRect(0, 0, w, h)
		end

		surface.SetDrawColor(accent)
		surface.DrawRect(0, 0, gc.Scale(4), h)

		local textX = gc.Scale(15)
		local maxText = w - textX - gc.Scale(58)
		gc.DrawText(
			ui.Ellipsize((isStart and "▸ " or "")..id, gc.GetFont("cond", 19), maxText),
			gc.GetFont("cond", 19),
			textX,
			h * 0.34,
			sel and gc.colors.red or gc.colors.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		gc.DrawText(
			ui.NodeLabel(kind).." · "..ui.Ellipsize(tostring(n.title or ""), gc.GetFont("sub", 12), maxText * 0.8),
			gc.GetFont("sub", 12),
			textX,
			h * 0.70,
			gc.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		local rx = w - gc.Scale(10)
		local severity = self._issueNodeSet and self._issueNodeSet[id]
		if (severity) then
			ix.quest.DrawDiamond(
				rx - gc.Scale(4),
				h * 0.5,
				gc.Scale(5),
				gc.Scale(5),
				severity == "error" and gc.colors.red or gc.colors.amber
			)
			rx = rx - gc.Scale(18)
		end

		if (isStart) then
			gc.DrawText(
				"START",
				gc.GetFont("sub", 11),
				rx,
				h * 0.5,
				gc.colors.green,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_CENTER
			)
		end
	end
end

function PANEL:PaintBottom(w, h)
	local gc = GC()
	local c = gc.colors

	surface.SetDrawColor(gc.WithAlpha(gc.colors.surfaceBot, 250))
	surface.DrawRect(0, 0, w, h)
	surface.SetDrawColor(c.redLine)
	surface.DrawRect(0, 0, w, gc.Scale(2))

	if (!self.def) then
		local emptyFont = gc.GetFont("cond", 22)
		gc.DrawText(
			UI().Ellipsize(L("questNoQuestPickOneWith"), emptyFont, w - gc.Scale(48)),
			emptyFont,
			gc.Scale(24),
			h * 0.5,
			c.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		return
	end

	local counts = {objective = 0, dialogue = 0, branch = 0, complete = 0, fail = 0}
	local total = 0

	for _, n in pairs(self.def.nodes) do
		total = total + 1
		local t = n.type or "objective"
		counts[t] = (counts[t] or 0) + 1
	end

	local issues = self:IssueCount()
	local stats = {
		{"QUEST", self.currentID, c.cyan},
		{"START", self.def.start, c.green},
		{"NODES", total, c.red},
		{L("questObjectives"), counts.objective, c.cyan},
		{L("dlguBrand"), counts.dialogue, c.purple},
		{L("questBranches"), counts.branch, c.amber},
		{L("questFinishFail"), counts.complete.." / "..counts.fail, c.green},
		{
			"CREW",
			self.def.bCrewQuest and "YES" or "NO",
			self.def.bCrewQuest and c.green or c.txDim
		},
		{
			"STATUS",
			issues == 0 and "VALID" or (issues.." ISSUES"),
			issues == 0 and c.green or c.red
		},
		{
			"SAVE",
			self.dirty[self.currentID] and L("dlguUnsaved") or L("dlguSaved"),
			self.dirty[self.currentID] and c.amber or c.txFaint
		}
	}

	local x0 = gc.Scale(24)
	local cellW = (w - x0 * 2) / #stats
	local subFont, valFont = gc.GetFont("sub", 13), gc.GetFont("val", 24)

	for i, s in ipairs(stats) do
		local x = x0 + (i - 1) * cellW
		gc.DrawText(
			UI().Ellipsize(s[1], subFont, cellW - gc.Scale(8)),
			subFont,
			x,
			h * 0.30,
			c.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		gc.DrawText(
			UI().Ellipsize(tostring(s[2]), valFont, cellW - gc.Scale(12)),
			valFont,
			x,
			h * 0.62,
			s[3] or c.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	local hintFont = gc.GetFont("sub", 12)
	gc.DrawText(
		UI().Ellipsize(L("questRmbMenu2LmbGo"), hintFont, w - gc.Scale(48)),
		hintFont,
		gc.Scale(24),
		h - gc.Scale(12),
		c.txFaint,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_BOTTOM
	)
end

function PANEL:Save()
	if (!self.def or !self.currentID) then
		return
	end
	netstream.Start("ixQuestEditorSave", self.currentID, self.def)
end

function PANEL:Export()
	if (!self.currentID) then
		return
	end
	netstream.Start("ixQuestEditorExport", self.currentID)
end

function PANEL:PlayTest(fromNode)
	if (!self.def or !self.currentID) then
		return
	end
	netstream.Start("ixQuestEditorPlay", self.currentID, self.def, isstring(fromNode) and fromNode or nil)
	ix.quest.editorLastID = self.currentID
	self.dirty[self.currentID] = nil
	self:Remove()
end

function PANEL:Toast(text, bError)
	self._toast = {
		text = tostring(text or ""),
		err = bError and true or false,
		expire = CurTime() + 3.5
	}
end

function PANEL:PaintToast(w, h)
	local t = self._toast
	if (!t or t.expire <= CurTime()) then return end

	local gc = ix.gratua
	local col = t.err and gc.colors.red or gc.colors.green
	local a = math.Clamp((t.expire - CurTime()) / 0.6, 0, 1)
	local font = gc.GetFont("cond", 20)

	surface.SetFont(font)
	local tw = surface.GetTextSize(t.text)
	local bw, bh = tw + gc.Scale(44), gc.Scale(42)
	local bx, by = (w - bw) * 0.5, gc.Scale(72)

	gc.DrawNotchedRect(bx, by, bw, bh, gc.WithAlpha(gc.colors.surface, 245 * a), gc.Notch(gc.Scale(8), "trbl"))
	gc.DrawNotchedBorder(
		bx,
		by,
		bw,
		bh,
		Color(col.r, col.g, col.b, 255 * a),
		gc.Scale(2),
		gc.Notch(gc.Scale(8), "trbl")
	)
	gc.DrawText(
		t.text,
		font,
		w * 0.5,
		by + bh * 0.5,
		Color(col.r, col.g, col.b, 255 * a),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
end

function PANEL:PaintOver(w, h)
	ix.gratua.DrawEditorChrome(self, w, h)
	self:PaintToast(w, h)
end

vgui.Register("ixQuestEditor", PANEL, "ixGratuaGraphEditor")

netstream.Hook("ixQuestEditorOpen", function(payload)
	local editor = ix.gui.questEditor
	if (!IsValid(editor)) then
		editor = vgui.Create("ixQuestEditor")
		ix.gui.questEditor = editor
	end

	editor:SetData(payload or {})
	editor:MakePopup()
end)

netstream.Hook("ixQuestEditorNotify", function(msg, bError)
	local editor = ix.gui.questEditor
	if (IsValid(editor) and editor.Toast) then
		editor:Toast(msg, bError)
	else
		chat.AddText(
			bError and Color(223, 62, 50) or Color(95, 201, 76),
			"[Quest] ",
			color_white,
			tostring(msg)
		)
	end

	surface.PlaySound(bError and "buttons/button10.wav" or "buttons/button14.wav")
end)

netstream.Hook("ixQuestEditorSaved", function(id)
	local editor = ix.gui.questEditor
	if (IsValid(editor) and istable(editor.dirty)) then
		editor.dirty[id] = nil
	end
end)
