local function GC() return ix.gratua end

local function UI() return ix.quest.editorUI end

local PANEL = {}

function PANEL:Init()
	self.scroll = self:Add("ixGratuaScroll")
	self.scroll:Dock(FILL)
	self.scroll:DockMargin(GC().ScaleW(90), GC().Scale(18), GC().ScaleW(90), GC().Scale(24))
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(11, 9, 8, 255)
	surface.DrawRect(0, 0, w, h)
end

function PANEL:Spine(def)
	local order, seen = {}, {}
	local id = def.start

	while (id and def.nodes[id] and !seen[id]) do
		seen[id] = true
		order[#order + 1] = id

		local n = def.nodes[id]
		local t = n.type or "objective"

		if (t == "branch") then
			local b = istable(n.branches) and n.branches[1]
			id = b and b.next or nil
		elseif (t == "complete" or t == "fail") then
			id = nil
		else
			id = n.next
		end
	end

	return order, seen
end

function PANEL:Summary(n)
	local kind = n.type or "objective"

	if (kind == "objective") then
		local subs = ix.quest:GetObjectiveList(n)
		local first = subs[1] or {}
		local schema = self.editor and self.editor.objectives
		local name = (schema and schema[first.objective] and schema[first.objective].name) or first.objective or "—"
		if (#subs > 1) then
			name = name.."  +"..(#subs - 1)
		end

		return name
	elseif (kind == "dialogue") then
		return "◇ "..tostring(n.dialogue or "—")
	elseif (kind == "branch") then
		return L("questSBranchingS", #(n.branches or {}))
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
		end

		return #parts > 0 and table.concat(parts, " · ") or L("questFinish")
	elseif (kind == "fail") then
		return L("questQuestFailure")
	end

	return ""
end

function PANEL:AddHeader(text, aur)
	local gc = GC()
	local head = self.scroll:Add("EditablePanel")
	head:Dock(TOP)
	head:DockMargin(0, gc.Scale(10), 0, gc.Scale(6))
	head:SetTall(gc.Scale(30))
	head.Paint = function(_, w, h)
		gc.DrawText(
			text,
			gc.GetFont("disp", 22),
			0,
			h * 0.5,
			gc.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		if (aur and aur != "") then
			gc.DrawAurText(
				aur,
				gc.GetFont("aur", 11),
				UI().TextWidth(gc.GetFont("disp", 22), text) + gc.Scale(12),
				h * 0.62,
				gc.colors.txFaint,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
		end
	end
end

function PANEL:AddCard(index, id, def)
	local gc = GC()
	local ui = UI()

	local card = self.scroll:Add("EditablePanel")
	card:Dock(TOP)
	card:DockMargin(0, gc.Scale(3), 0, gc.Scale(3))
	card:SetTall(gc.Scale(58))
	card:SetCursor("hand")
	card.OnMousePressed = function(_, code)
		if (!IsValid(self.editor)) then return end
		if (code == MOUSE_RIGHT) then
			local items = {{text = L("dlgbOpen"), fn = function() self.editor:SelectStoryboardNode(id) end}}
			if (index) then
				items[#items + 1] = {text = L("dlgbMoveUp"), fn = function() self.editor:StoryMoveStep(id, -1) end}
				items[#items + 1] = {text = L("dlgbMoveDown"), fn = function() self.editor:StoryMoveStep(id, 1) end}
			end

			items[#items + 1] = {
				text = L("questDeleteStep"),
				accent = gc.colors.red,
				fn = function() self.editor:StoryDeleteStep(id) end
			}

			ui.Menu(gui.MouseX(), gui.MouseY(), items)
		else
			self.editor:SelectStoryboardNode(id)
		end
	end

	card.Paint = function(pnl, w, h)
		local n = def.nodes[id]
		if (!n) then return end

		local kind = n.type or "objective"
		local accent = ui.NodeColor(kind)
		local sel = IsValid(self.editor) and self.editor.graph and self.editor.graph.selected == id
		local isStart = def.start == id
		local issue = self.editor and self.editor._issueNodeSet and self.editor._issueNodeSet[id]
		local notch = gc.Notch(gc.Scale(10), "tr")

		gc.DrawNotchedRect(0, 0, w, h, gc.WithAlpha(gc.colors.surface, 235), notch)
		gc.DrawNotchedBorder(
			0,
			0,
			w,
			h,
			sel and gc.colors.red or (pnl:IsHovered() and gc.WithAlpha(accent, 210) or gc.WithAlpha(accent, 110)),
			gc.Scale(2),
			notch
		)

		surface.SetDrawColor(accent)
		surface.DrawRect(0, 0, gc.Scale(5), h)

		gc.DrawText(
			index and tostring(index) or "·",
			gc.GetFont("disp", 24),
			gc.Scale(28),
			h * 0.5,
			accent,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)

		local bx = gc.Scale(56)
		gc.DrawText(
			ui.NodeLabel(kind),
			gc.GetFont("sub", 12),
			bx,
			h * 0.30,
			accent,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		gc.DrawText(
			ui.Ellipsize(tostring(n.title or id), gc.GetFont("label", 18), w - bx - gc.Scale(230)),
			gc.GetFont("label", 18),
			bx,
			h * 0.64,
			gc.colors.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		gc.DrawText(
			ui.Ellipsize(self:Summary(n), gc.GetFont("cond", 15), gc.Scale(200)),
			gc.GetFont("cond", 15),
			w - gc.Scale(28),
			h * 0.5,
			gc.colors.txDim,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)

		if (isStart) then
			gc.DrawText(
				L("gcStart"),
				gc.GetFont("sub", 10),
				bx,
				h - gc.Scale(3),
				gc.colors.green,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_BOTTOM
			)
		end

		if (issue) then
			ix.quest.DrawDiamond(w - gc.Scale(10), gc.Scale(11), gc.Scale(4), gc.Scale(4), gc.colors.amber)
		end
	end
end

function PANEL:Rebuild()
	self.scroll:Clear()

	local ed = self.editor
	if (!IsValid(ed) or !ed.def) then return end
	local def = ed.def

	if (isfunction(ed.IssueCount)) then
		ed:IssueCount()
	end

	self:AddHeader(L("questStoryboardS", tostring(ed.currentID or "")), "STORYBOARD")

	local order, seen = self:Spine(def)

	for i, id in ipairs(order) do
		self:AddCard(i, id, def)
	end

	local others = {}

	for _, nid in ipairs(UI().SortedKeys(def.nodes)) do
		if (!seen[nid]) then
			others[#others + 1] = nid
		end
	end

	if (#others > 0) then
		self:AddHeader(L("questOtherNodes"), L("questBranchesAndUnreachable"))

		for _, nid in ipairs(others) do
			self:AddCard(nil, nid, def)
		end
	end

	local gc = GC()

	local addBtn = self.scroll:Add("ixGratuaButton")
	addBtn:Dock(TOP)
	addBtn:DockMargin(0, gc.Scale(10), 0, gc.Scale(4))
	addBtn:SetTall(gc.Scale(46))
	addBtn:SetButtonStyle("outline")
	addBtn:SetAccent(gc.colors.redMid)
	addBtn:SetActiveText(L("questStep"))
	addBtn.DoClick = function()
		if (!IsValid(ed)) then return end
		UI().Menu(gui.MouseX(), gui.MouseY(), {
			{
				text = L("questObjectiveObjective"),
				accent = gc.colors.redMid,
				fn = function() ed:StoryAddStep("objective") end
			},
			{
				text = L("questDialogueDialogue"),
				accent = gc.colors.purple,
				fn = function() ed:StoryAddStep("dialogue") end
			}
		})
	end

	local hint = self.scroll:Add("EditablePanel")
	hint:Dock(TOP)
	hint:DockMargin(0, gc.Scale(8), 0, 0)
	hint:SetTall(gc.Scale(26))
	hint.Paint = function(_, w, h)
		gc.DrawText(
			L("questLmbEditRmbUpDown"),
			gc.GetFont("cond", 14),
			0,
			h * 0.5,
			gc.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end
end

vgui.Register("ixQuestStoryboard", PANEL, "EditablePanel")
