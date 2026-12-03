local function GC() return ix.gratua end

local function UI() return ix.quest.editorUI end

local function NodeType(n)
	return n.type or "objective"
end

local NODE = {}

function NODE:HasIssue()
	local n = self:GetNode()
	if (!n) then
		return false
	end

	local nodes = self.graph.def.nodes
	local kind = NodeType(n)

	if (kind == "objective") then
		local subs = ix.quest:GetObjectiveList(n)
		if (#subs == 0) then
			return true
		end

		for _, sub in ipairs(subs) do
			if (!sub.objective or sub.objective == "") then
				return true
			end
		end

		return n.next != nil and !nodes[n.next]
	elseif (kind == "dialogue") then
		return (!n.dialogue or n.dialogue == "") or (n.next != nil and !nodes[n.next])
	elseif (kind == "branch") then
		if (#(n.branches or {}) == 0) then
			return true
		end

		for _, br in ipairs(n.branches or {}) do
			if (br.next and !nodes[br.next]) then
				return true
			end
		end
	end

	return false
end

function NODE:PortAtCursor()
	local mx, my = self:CursorPos()
	local w, h = self:GetSize()
	if (mx < w - GC().Scale(18)) then
		return nil
	end

	local n = self:GetNode()
	if (!n) then
		return nil
	end

	local kind = NodeType(n)

	if (kind == "branch") then
		local rows = math.max(1, #(n.branches or {}))
		local top = h * 0.50
		local rowH = (h - top - h * 0.05) / rows

		for i = 1, rows do
			if (math.abs(my - (top + (i - 0.5) * rowH)) <= rowH * 0.5) then
				return i
			end
		end

		return nil
	end

	if (kind == "complete" or kind == "fail") then
		return nil
	end

	if (math.abs(my - h * 0.5) <= h * 0.25) then
		return "single"
	end

	return nil
end

function NODE:GetContextItems()
	local ed = self.graph.editor
	if (!IsValid(ed)) then
		return
	end

	local gc = GC()
	local id = self.nodeID
	local n = self:GetNode()
	if (!n) then
		return
	end

	local items = {}

	if (ed.def.start != id) then
		items[#items + 1] = {
			text = L("eventMakeStartNode"),
			accent = gc.colors.green,
			fn = function() ed:SetStartNode(id) end
		}
	end

	if (isfunction(ed.PlayTest)) then
		items[#items + 1] = {
			text = L("questTestFromHere"),
			accent = gc.colors.green,
			fn = function() ed:PlayTest(id) end
		}
	end

	items[#items + 1] = {text = L("eventDuplicate"), fn = function() ed:DuplicateNode(id) end}
	if (NodeType(n) == "branch") then
		items[#items + 1] = {
			text = L("questBranch"),
			accent = gc.colors.amber,
			fn = function() ed:AddBranchTo(id) end
		}
	end

	items[#items + 1] = {
		text = L("eventDeleteNode"),
		accent = gc.colors.red,
		fn = function() ed:DeleteNode(id) end
	}

	return items
end

function NODE:PaintCard(w, h)
	local gc = GC()
	local ui = UI()
	local c = gc.colors
	local n = self:GetNode()
	if (!n) then
		return
	end

	local kind = NodeType(n)
	local accent = ui.NodeColor(kind)
	local isStart = self.graph.def.start == self.nodeID
	local issue = self:HasIssue()
	local warnCol = c.hot

	if (self:IsCompact()) then
		self:PaintCompactCard(w, h, accent, self.nodeID, issue, istable(n.objectives) and #n.objectives or 0)

		return
	end

	self:PaintCardShell(w, h, {accent = accent, issue = issue, headerH = h * 0.20})

	local pad = w * 0.05
	local label = ui.NodeLabel(kind)
	local labelFont = gc.GetFontExact("sub", h * 0.085)
	gc.DrawText(label, labelFont, pad, h * 0.11, accent, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	if (issue) then
		gc.DrawText(
			"⚠",
			labelFont,
			pad + ui.TextWidth(labelFont, label) + gc.Scale(6),
			h * 0.11,
			warnCol,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	local idFont = gc.GetFontExact("cond", h * 0.10)
	local idMax = w - pad * 2 - ui.TextWidth(labelFont, label) - gc.Scale(10)
	if (issue) then
		idMax = idMax - ui.TextWidth(labelFont, "⚠ ")
	end

	gc.DrawText(
		ui.Ellipsize(self.nodeID, idFont, idMax),
		idFont,
		w - pad,
		h * 0.11,
		c.tx,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)

	if (isStart) then
		gc.DrawText(
			L("questStart"),
			gc.GetFontExact("sub", h * 0.066),
			pad,
			h * 0.245,
			c.green,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	local titleFont = gc.GetFontExact("label", h * 0.105)
	gc.DrawText(
		ui.Ellipsize(n.title or "—", titleFont, w - pad * 2),
		titleFont,
		pad,
		h * 0.41,
		c.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	local subFont = gc.GetFontExact("cond", h * 0.082)
	if (kind == "objective") then
		local schema = self.graph.editor and self.graph.editor.objectives
		local subs = ix.quest:GetObjectiveList(n)
		local first = subs[1] or {}
		local objSchema = schema and schema[first.objective]
		local objName = (objSchema and objSchema.name) or first.objective or "—"

		if (objSchema and istable(objSchema.arguments) and istable(first.args)) then
			local vals = {}

			for _, arg in ipairs(objSchema.arguments) do
				local v = first.args[arg.key]
				if (v != nil and v != "") then
					vals[#vals + 1] = tostring(v)
				end
			end

			if (#vals > 0) then
				objName = objName.." · "..table.concat(vals, " ")
			end
		end

		if (#subs > 1) then
			objName = objName.."  +"..(#subs - 1)
		end

		gc.DrawText(
			ui.Ellipsize(tostring(objName), subFont, w - pad * 2),
			subFont,
			pad,
			h * 0.58,
			c.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	elseif (kind == "dialogue") then
		gc.DrawText(
			ui.Ellipsize("◇ "..tostring(n.dialogue or "—"), subFont, w - pad * 2),
			subFont,
			pad,
			h * 0.58,
			c.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	elseif (kind == "complete") then
		local parts = {}
		if (istable(n.rewards)) then
			local r = n.rewards
			if (tonumber(r.money) and r.money > 0) then
				parts[#parts + 1] = L("questScr", r.money)
			end

			if (tonumber(r.crewXP) and r.crewXP > 0) then
				parts[#parts + 1] = "+"..r.crewXP.."XP"
			end

			if (istable(r.items)) then
				for itemID, qty in pairs(r.items) do
					parts[#parts + 1] = qty.."×"..itemID
				end
			end
		end

		local txt = #parts > 0 and table.concat(parts, " · ") or L("questFinish")
		if (n.nextQuest and n.nextQuest != "") then
			txt = txt.." → "..n.nextQuest
		end

		gc.DrawText(
			ui.Ellipsize(txt, subFont, w - pad * 2),
			subFont,
			pad,
			h * 0.58,
			gc.WithAlpha(c.green, 220),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	elseif (kind == "fail") then
		gc.DrawText(
			L("questQuestFailure"),
			subFont,
			pad,
			h * 0.58,
			gc.WithAlpha(c.red, 220),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	if (kind == "branch") then
		local optFont = gc.GetFontExact("cond", h * 0.058)
		local top = h * 0.50
		local rows = math.max(1, #(n.branches or {}))
		local rowH = (h - top - h * 0.05) / rows
		local optX = pad
		local optMax = w - optX - gc.Scale(14)

		for i, br in ipairs(n.branches or {}) do
			local y = top + (i - 1) * rowH
			local text
			if (br.condition and br.condition != "") then
				text = "? "..tostring(br.condition)
			elseif (istable(br.conditions) and #br.conditions > 0) then
				local types = {}

				for _, cond in ipairs(br.conditions) do
					types[#types + 1] = tostring(cond.type or "?")
				end

				text = "? "..table.concat(types, " & ")
			else
				text = L("questElse")
			end

			gc.DrawText(
				ui.Ellipsize(i..". "..text, optFont, optMax),
				optFont,
				optX,
				y + rowH * 0.5,
				br.next and c.tx or c.txFaint,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)

			gc.DrawPort(
				w,
				y + rowH * 0.5,
				gc.Scale(5),
				br.next and accent or c.txFaint,
				br.next and "out" or "in",
				br.next and self.selFrac or 0
			)
		end
	elseif (kind != "complete" and kind != "fail") then
		gc.DrawPort(
			w,
			h * 0.5,
			gc.Scale(5),
			n.next and accent or c.txFaint,
			n.next and "out" or "in",
			n.next and self.selFrac or 0
		)
	end

	if (!isStart) then
		self:PaintInPort(w, h, c.tx)
	end
end

vgui.Register("ixQuestNode", NODE, "ixGratuaGraphNode")

local PANEL = {}

PANEL.nodeClass = "ixQuestNode"
PANEL.nodeW = 280
PANEL.inPortFrac = 0.20

function PANEL:NodeHeight(n)
	if (NodeType(n) == "branch") then
		return 96 + math.max(1, #(n.branches or {})) * 26
	end

	return 112
end

function PANEL:SetQuest(def) self:SetGraph(def) end

function PANEL:EmptyText() return L("questNoQuest") end

function PANEL:HintText()
	return L("questLmbPanShiftBoxSelect")
end

function PANEL:GetOutPorts(id, n, ax, ay, aw, ah)
	local accent = UI().NodeColor(NodeType(n))
	local ports = {}
	local kind = NodeType(n)

	if (kind == "branch") then
		local top = ah * 0.50
		local rows = math.max(1, #(n.branches or {}))
		local rowH = (ah - top - ah * 0.05) / rows

		for i, br in ipairs(n.branches or {}) do
			ports[#ports + 1] = {
				x = ax + aw,
				y = ay + top + (i - 0.5) * rowH,
				opt = i,
				target = br.next,
				color = accent
			}
		end
	elseif (kind != "complete" and kind != "fail") then
		ports[#ports + 1] = {x = ax + aw, y = ay + ah * 0.5, opt = nil, target = n.next, color = accent}
	end

	return ports
end

function PANEL:OpenCanvasMenu()
	local ed = self.editor
	if (!IsValid(ed) or !self.def) then
		return
	end

	local wx, wy = self:ToWorldCursor()
	local gc = GC()
	UI().Menu(gui.MouseX(), gui.MouseY(), {
		{
			text = L("questObjective2"),
			accent = gc.colors.cyan,
			fn = function() ed:AddNodeAt("objective", wx, wy) end
		},
		{
			text = L("questDialogue"),
			accent = gc.colors.purple,
			fn = function() ed:AddNodeAt("dialogue", wx, wy) end
		},
		{
			text = L("questBranching"),
			accent = gc.colors.amber,
			fn = function() ed:AddNodeAt("branch", wx, wy) end
		},
		{
			text = L("questFinish2"),
			accent = gc.colors.green,
			fn = function() ed:AddNodeAt("complete", wx, wy) end
		},
		{
			text = L("questFail"),
			accent = gc.colors.red,
			fn = function() ed:AddNodeAt("fail", wx, wy) end
		}
	})
end

function PANEL:ApplyConnect(fromId, branchIndex, targetId)
	if (!fromId or fromId == targetId or !self.def or !self.def.nodes[fromId]) then
		return
	end
	if (targetId and !self.def.nodes[targetId]) then
		return
	end

	local n = self.def.nodes[fromId]
	if (branchIndex) then
		if (n.branches and n.branches[branchIndex]) then
			n.branches[branchIndex].next = targetId
		end
	else
		n.next = targetId
	end

	if (IsValid(self.editor)) then
		self.editor:MarkDirty(true)
		if (self.selected == fromId) then
			self.editor.inspector:SetNode(self.def, fromId)
		end
	end
end

vgui.Register("ixQuestGraph", PANEL, "ixGratuaGraph")
