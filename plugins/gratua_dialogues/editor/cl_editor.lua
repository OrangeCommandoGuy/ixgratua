local GC = ix.gratua
local OPS = ix.dlgops
local CAT = ix.dlgcat

local ss = OPS.ss
local C, A = OPS.C, OPS.A
local Over, Tone = OPS.Over, OPS.Tone
local PALETTE, PANE = OPS.palette, OPS.PANE
local DrawTracked, TrackedWidth = OPS.DrawTracked, OPS.TrackedWidth
local UI = ix.dialogues.editorUI

local sortedKeys = GC.editor.SortedKeys

local BRAND_LEFT, BRAND_GAP = 18, 26
local BRAND_TITLE_SIZE, BRAND_TITLE_TRACKING = 17, 0.14
local BRAND_SUBTITLE_SIZE, BRAND_SUBTITLE_TRACKING = 9.5, 0.2
local BRAND_SUBTITLE = "DIALOGUE EDITOR"

local PANEL = {}

PANEL.railFrac, PANEL.railMin, PANEL.railMax = 0.155, 220, 340
PANEL.inspFrac, PANEL.inspMin, PANEL.inspMax = 0.26, 380, 640

function PANEL:Init()
	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)
	self:MakePopup()

	self.defs, self.dirty, self.history = {}, {}, {}
	self.railMode = "nodes"

	self.bar = self:Add("EditablePanel")
	self.bar:Dock(TOP)
	self.bar.Paint = function(_, w, h) self:PaintBar(w, h) end

	self.status = self:Add("EditablePanel")
	self.status:Dock(BOTTOM)
	self.status.Paint = function(_, w, h) self:PaintStatus(w, h) end

	self.rail = self:Add("EditablePanel")
	self.rail:Dock(LEFT)
	self.rail.Paint = function(_, w, h)
		OPS.DrawPane(0, 0, w, h)
		surface.SetDrawColor(A("red", 60))
		surface.DrawRect(w - math.max(1, ss(1)), 0, math.max(1, ss(1)), h)
	end

	self.inspector = self:Add("ixDlgInspector")
	self.inspector:Dock(RIGHT)
	self.inspector.editor = self

	self.canvas = self:Add("ixDlgCanvas")
	self.canvas:Dock(FILL)
	self.canvas.editor = self
	self.canvas.OnNodeSelected = function(_, id) self:OnNodeSelected(id) end

	self:BuildBar()
	self:BuildRail()
end

function PANEL:OnRemove()
	if (ix.gui.dlgEditor == self) then
		ix.gui.dlgEditor = nil
	end
end

function PANEL:BarButton(label, keycap, variant, onClick)
	local btn = self.bar:Add("ixDlgBtn")
	btn:SetSizeClass("x")
	btn:SetLabel(label)
	btn:SetVariant(variant or "")
	if (keycap) then
		btn:SetKeycap(keycap)
	end

	btn.DoClick = onClick

	self.barButtons[#self.barButtons + 1] = btn

	return btn
end

function PANEL:BuildBar()
	self.barButtons = {}

	self.pickBtn = self:BarButton(L("dlgbNoDialogue"), nil, "pri", function() self:OpenDialogueBrowser() end)
	self.defBtn = self:BarButton(L("dlgbSettings"), nil, "", function() self:ShowDefinition() end)

	self:BarButton(L("dlgbAddLine"), nil, "", function() self:AddNode(false) end)
	self:BarButton(L("dlgbAddDecision"), nil, "", function() self:AddNode(true) end)
	self:BarButton(L("dlgbLayout"), nil, "", function() self:AutoLayout() end)
	self:BarButton(L("dlgbValidate"), nil, "", function() self:Validate() end)
	self:BarButton(L("dlgbTest"), nil, "", function() self:PlayTest(false) end)
	self:BarButton(L("dlgbTestGroup"), nil, "", function() self:PlayTest(true) end)

	self.langBtn = self:BarButton(OPS.EditLang() == "english" and "EN" or "RU", nil, "", function()
		OPS.ToggleEditLang()
		self.langBtn:SetLabel(OPS.EditLang() == "english" and "EN" or "RU")
		self:LayoutBar()
		self.inspector:Rebuild()
	end)

	self.saveBtn = self:BarButton(L("dlgbSave"), "S", "pri", function() self:Save() end)
	self.closeBtn = self:BarButton(L("dlgbClose"), "ESC", "", function() self:TryClose() end)
end

function PANEL:BuildRail()
	self.railTabs = self.rail:Add("EditablePanel")
	self.railTabs:Dock(TOP)
	self.railTabs:SetTall(ss(34))
	GC.DockMargin(self.railTabs, 10, 10, 10, 4)
	self.railTabs:SetMouseInputEnabled(true)
	self.railTabs.Paint = function(_, w, h) self:PaintRailTabs(w, h) end
	self.railTabs.OnMousePressed = function(pnl)
		local mx = pnl:CursorPos()
		self:SetRailMode(mx < pnl:GetWide() * 0.5 and "dialogues" or "nodes")
	end

	self.search = OPS.FlatEntry(self.rail, "val", 14, 8, function(entry, w, h)
		surface.SetDrawColor(Over(PALETTE.red, entry:HasFocus() and 0.1 or 0.05, PANE))
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(entry:HasFocus() and C.red or A("red", 60))
		surface.DrawOutlinedRect(0, 0, w, h, math.max(1, ss(1)))
	end)
	self.search:Dock(TOP)
	GC.DockMargin(self.search, 10, 0, 10, 6)
	self.search:SetTall(ss(26))
	self.search:SetPlaceholderText(L("dlguSearch"))
	self.search.OnChange = function(entry)
		self.filter = string.lower(string.Trim(entry:GetValue() or ""))
		self:RefreshRail()
	end

	self.newBtn = self.rail:Add("ixDlgBtn")
	self.newBtn:Dock(BOTTOM)
	GC.DockMargin(self.newBtn, 10, 6, 10, 10)
	self.newBtn:SetSizeClass("")
	self.newBtn:SetLabel(L("dlgbNewDialogue"))
	self.newBtn.DoClick = function() self:NewDialogue() end

	self.list = self.rail:Add("ixGratuaScroll")
	self.list:Dock(FILL)
	GC.DockMargin(self.list, 4, 0, 4, 0)
end

function PANEL:SetRailMode(mode)
	if (self.railMode == mode) then return end

	self.railMode = mode
	self.newBtn:SetLabel(L(mode == "dialogues" and "dlgbNewDialogue" or "dlgbNewLine"))
	self.newBtn.DoClick = function()
		if (mode == "dialogues") then
			self:NewDialogue()
		else
			self:AddNode(false)
		end
	end

	self:RefreshRail()
end

function PANEL:PaintRailTabs(w, h)
	local half = w * 0.5
	local dlgCount, nodeCount = 0, 0

	for _ in pairs(self.defs) do
		dlgCount = dlgCount + 1
	end

	for _ in pairs(self.def and self.def.nodes or {}) do
		nodeCount = nodeCount + 1
	end

	local tabs = {{L("dlguTabDialogues"), dlgCount, "dialogues", 0}, {L("dlguTabNodes"), nodeCount, "nodes", half}}

	for _, tab in ipairs(tabs) do
		local on = self.railMode == tab[3]

		if (on) then
			surface.SetDrawColor(Over(PALETTE.red, 0.16, PANE))
			surface.DrawRect(tab[4], 0, half, h)
			surface.SetDrawColor(C.red)
			surface.DrawRect(tab[4], h - math.max(1, ss(2)), half, math.max(1, ss(2)))
		end

		local font = GC.GetFont("label", 11.5)
		local label = tab[1]
		local tw = TrackedWidth(label, font, 0.14)
		local countFont = GC.GetFont("val", 11)
		local cw = GC.editor.TextWidth(countFont, tostring(tab[2])) + ss(6)
		local x = tab[4] + (half - tw - cw) * 0.5

		DrawTracked(label, font, x, h * 0.5, on and C.tx or C.txFaint, 0.14)
		GC.DrawText(
			tostring(tab[2]),
			countFont,
			x + tw + ss(6),
			h * 0.5,
			on and A("red", 200) or A("txFaint", 160),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	surface.SetDrawColor(A("red", 30))
	surface.DrawRect(0, h - 1, w, 1)
end

function PANEL:PaintBar(w, h)
	OPS.DrawPane(0, 0, w, h)

	surface.SetDrawColor(C.red)
	surface.DrawRect(0, h - math.max(1, ss(2)), w, math.max(1, ss(2)))

	local x = ss(BRAND_LEFT)
	local titleFont = GC.GetFont("label", BRAND_TITLE_SIZE)
	local subtitleFont = GC.GetFont("aur", BRAND_SUBTITLE_SIZE)
	DrawTracked(L("dlguBrand"), titleFont, x, h * 0.38, C.tx, BRAND_TITLE_TRACKING)
	DrawTracked(BRAND_SUBTITLE, subtitleFont, x, h * 0.72, A("txFaint", 190), BRAND_SUBTITLE_TRACKING)
end

function PANEL:PaintStatus(w, h)
	OPS.DrawPane(0, 0, w, h)

	surface.SetDrawColor(A("red", 70))
	surface.DrawRect(0, 0, w, 1)

	if (!self.def) then
		GC.DrawText(
			L("dlguStatusEmpty"),
			GC.GetFont("label", 13),
			ss(18),
			h * 0.5,
			C.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		return
	end

	local summary = UI.Summary(self.def)
	local issues = self:IssueCount()
	local saved = !self.dirty[self.currentID]

	local cells = {
		{L("dlguCapDialogue"), self.currentID, nil},
		{L("dlguCapStart"), self.def.start, summary.badStart and "bad" or "on"},
		{L("dlguCapNodes"), L("dlguNodesDecisions", summary.nodes, summary.decisions), nil},
		{L("dlguCapFinals"), summary.endings, summary.endings > 0 and nil or "warn"}
	}

	if (summary.checks > 0) then
		cells[#cells + 1] = {L("dlguCapChecks"), summary.checks, "info"}
	end

	if (self.def.presentation == "comlink") then
		cells[#cells + 1] = {L("dlguCapView"), L("dlguViewComlink"), "info"}
	end

	cells[#cells + 1] = {
		L("dlguCapMode"),
		L(summary.group and "dlguModeGroup" or "dlguModeSolo"),
		summary.group and "on" or nil
	}
	cells[#cells + 1] = {
		L("dlguCapValidate"),
		issues == 0 and L("dlguValClean") or L("dlguValIssues", issues),
		issues == 0 and "on" or "bad"
	}
	cells[#cells + 1] = {L("dlguCapSave"), L(saved and "dlguSaved" or "dlguUnsaved"), saved and nil or "warn"}

	local capFont, valFont = GC.GetFont("sub", 10), GC.GetFont("val", 15)
	local capY, valY = h * 0.5 - ss(9), h * 0.5 + ss(7)
	local x, limit = ss(18), w - ss(18)

	for _, cell in ipairs(cells) do
		local cw = math.max(TrackedWidth(cell[1], capFont, 0.14), GC.editor.TextWidth(valFont, tostring(cell[2])))
		if (x + cw > limit) then break end

		local tone = OPS.StateTone(cell[3])

		DrawTracked(cell[1], capFont, x, capY, A("txFaint", 190), 0.14)
		GC.DrawText(
			tostring(cell[2]),
			valFont,
			x,
			valY,
			cell[3] and tone or C.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		x = x + cw + ss(24)
	end
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(Tone(PALETTE.bg, 250))
	surface.DrawRect(0, 0, w, h)
end

local function FracWide(frac, minRef, maxRef)
	return math.floor(math.Clamp(ScrW() * frac, GC.Scale(minRef), GC.Scale(maxRef)))
end

function PANEL:PerformLayout(w, h)
	if (!IsValid(self.bar)) then return end

	self.bar:SetTall(ss(56))
	self.status:SetTall(ss(52))
	self.rail:SetWide(FracWide(self.railFrac, self.railMin, self.railMax))
	self.inspector:SetWide(FracWide(self.inspFrac, self.inspMin, self.inspMax))

	self:LayoutBar()
end

function PANEL:LayoutBar()
	if (!self.barButtons) then return end

	local w = self.bar:GetWide()
	local y = ss(9)
	local right = w - ss(14)

	for _, btn in ipairs({self.closeBtn, self.saveBtn}) do
		if (IsValid(btn)) then
			btn:SizeToLabel()
			right = right - btn:GetWide()
			btn:SetPos(right, y)
			right = right - ss(8)
			btn:SetVisible(true)
		end
	end

	local titleWidth = TrackedWidth(L("dlguBrand"), GC.GetFont("label", BRAND_TITLE_SIZE), BRAND_TITLE_TRACKING)
	local subtitleWidth = TrackedWidth(BRAND_SUBTITLE, GC.GetFont("aur", BRAND_SUBTITLE_SIZE), BRAND_SUBTITLE_TRACKING)
	local x = ss(BRAND_LEFT) + math.max(titleWidth, subtitleWidth) + ss(BRAND_GAP)

	for _, btn in ipairs(self.barButtons) do
		if (btn != self.closeBtn and btn != self.saveBtn) then
			btn:SizeToLabel()

			local fits = x + btn:GetWide() <= right
			btn:SetVisible(fits)

			if (fits) then
				btn:SetPos(x, y)
				x = x + btn:GetWide() + ss(6)
			end
		end
	end
end

function PANEL:SetData(stored)
	self.defs = istable(stored) and stored or {}
	self.history, self.dirty = {}, {}

	local i = 0

	for _, def in pairs(self.defs) do
		for _, node in pairs(def.nodes or {}) do
			if (!isnumber(node.x)) then
				node.x = 140 + (i % 5) * 420
			end

			if (!isnumber(node.y)) then
				node.y = 140 + math.floor(i / 5) * 260
			end

			i = i + 1
		end
	end

	local remembered = UI.LastOpened()
	local keys = sortedKeys(self.defs)

	if (self.currentID and self.defs[self.currentID]) then
		self:SelectDialogue(self.currentID)
	elseif (remembered and self.defs[remembered]) then
		self:SelectDialogue(remembered)
	elseif (keys[1]) then
		self:SelectDialogue(keys[1])
	else
		self.currentID, self.def = nil, nil
		self.canvas:SetGraph(nil)
		self.inspector:ShowDefinition(nil)
		self:SetRailMode("dialogues")
		self:RefreshRail()
	end
end

function PANEL:SelectDialogue(id)
	local def = self.defs[id]
	if (!def) then return end

	local wanted = UI.LastNode(id)

	self.currentID, self.def = id, def
	self:InitHistory(id)
	self.canvas:SetGraph(def)

	if (IsValid(self.pickBtn)) then
		self.pickBtn:SetLabel(id)
		self:LayoutBar()
	end

	local landing = (wanted and def.nodes[wanted]) and wanted or (def.nodes[def.start] and def.start)

	self:SetRailMode("nodes")
	self:RefreshRail()

	if (landing) then
		self.canvas:SelectNode(landing)
	else
		self.inspector:ShowDefinition(def, id)
	end

	UI.Remember(id, landing)

	timer.Simple(0, function()
		if (IsValid(self) and IsValid(self.canvas)) then
			self.canvas:FitView()
		end
	end)
end

function PANEL:OnNodeSelected(id)
	self.inspector:SetNode(self.def, id)
	self:RefreshRail()

	if (self.currentID and id) then
		UI.Remember(self.currentID, id)
	end
end

function PANEL:ShowDefinition()
	if (!self.def) then return end

	self.canvas.selected = nil
	self:RefreshRail()
	self.inspector:ShowDefinition(self.def, self.currentID)
end

function PANEL:FocusNode(id)
	if (!self.def or !self.def.nodes[id]) then return end

	self.canvas:SelectNode(id)
	self.canvas:CenterOn(id)
end

function PANEL:Matches(...)
	local filter = self.filter
	if (!filter or filter == "") then return true end

	for _, value in ipairs({...}) do
		if (value and string.find(string.lower(tostring(value)), filter, 1, true)) then return true end
	end

	return false
end

function PANEL:RefreshRail()
	if (!IsValid(self.list)) then return end

	self.list:Clear()

	if (self.railMode == "dialogues") then
		self:RailDialogues()
	else
		self:RailNodes()
	end
end

function PANEL:RailRow(index)
	local row = self.list:Add("ixDlgRow")
	row:Dock(TOP)
	GC.DockMargin(row, 6, 0, 6, 0)
	row:SetEnterDelay(math.min(index, 14) * 0.012)

	return row
end

function PANEL:RailDialogues()
	local index = 0

	for _, id in ipairs(sortedKeys(self.defs)) do
		local def = self.defs[id]
		local summary = UI.Summary(def)

		if (self:Matches(id, def.start)) then
			local row = self:RailRow(index)
			row:SetTall(ss(48))
			row:SetRow(id, UI.SummaryLine(def))
			row:SetSelected(id == self.currentID)

			if (summary.badStart) then
				row:SetBadge(L("dlguTagNoStart"), "bad")
			elseif (self.dirty[id]) then
				row:SetBadge(L("dlguTagUnsaved"), "warn")
			elseif (id == self.currentID) then
				row:SetRight(L("dlguTagOpen"), "on")
			end

			row.DoClick = function() self:SelectDialogue(id) end
			index = index + 1
		end
	end

	if (index == 0) then
		self:RailEmpty(L("dlguNoDialogues"))
	end
end

function PANEL:RailNodes()
	if (!self.def) then
		self:RailEmpty(L("dlguNoDialogue"))

		return
	end

	local order = {}
	if (self.def.nodes[self.def.start]) then
		order[1] = self.def.start
	end

	for _, id in ipairs(sortedKeys(self.def.nodes)) do
		if (id != self.def.start) then
			order[#order + 1] = id
		end
	end

	local index = 0

	for _, id in ipairs(order) do
		local n = self.def.nodes[id]
		local body = string.Trim(ix.dialogues.StripMarkup(ix.dialogues:LocValue(n.text)))

		if (self:Matches(id, n.speaker, body)) then
			local dec = istable(n.options) and #n.options > 0
			local row = self:RailRow(index)
			row:SetTall(ss(44))
			row:SetRow(
				ix.dialogues:LocValue(n.speaker) != "" and ix.dialogues:LocValue(n.speaker) or L("dlgpYou"),
				body != "" and body or id
			)
			row:SetLead(dec and "◆" or "—", dec and C.amber or C.cyan)
			row:SetSelected(self.canvas.selected == id)

			local issue = self._issueNodes and self._issueNodes[id]
			if (issue) then
				row:SetBadge(L(issue == "bad" and "dlguTagError" or "dlguTagCheck"), issue)
			elseif (id == self.def.start) then
				row:SetRight(L("dlguTagStart"), "on")
			elseif (n.endNode) then
				row:SetRight(L("dlguTagFinal"), "bad")
			end

			row.DoClick = function() self:FocusNode(id) end
			row.DoRightClick = function()
				GC.editor.Menu(gui.MouseX(), gui.MouseY(), {
					{text = L("dlgbOpen"), fn = function() self:FocusNode(id) end},
					{text = L("dlgbMakeStart"), fn = function() self:SetStartNode(id) end},
					{text = L("dlgbDuplicate"), fn = function() self:DuplicateNode(id) end},
					{
						text = L("dlgbDelete"),
						accent = C.red,
						fn = function() self:DeleteNode(id) end
					}
				})
			end

			index = index + 1
		end
	end

	if (index == 0) then
		self:RailEmpty(L("dlguNothingFound"))
	end
end

function PANEL:RailEmpty(text)
	local panel = self.list:Add("EditablePanel")
	panel:Dock(TOP)
	panel:SetTall(ss(56))
	panel.Paint = function(_, w, h)
		GC.DrawText(
			text,
			GC.GetFont("label", 12),
			w * 0.5,
			h * 0.5,
			C.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
end

function PANEL:OpenDialogueBrowser()
	OPS.Browse({
		title = L("dlguBrowseDialogues"),
		items = CAT.Dialogues(self.defs, self.currentID),
		current = self.currentID,
		clearable = false,
		modal = true,
		onPick = function(id)
			if (id) then
				self:SelectDialogue(id)
			end
		end
	})
end

function PANEL:UniqueID(base)
	local i = 1

	while (self.def.nodes[base.."_"..i]) do
		i = i + 1
	end

	return base.."_"..i
end

function PANEL:NewDialogue()
	GC.editor.Prompt(L("dlgxNewTitle"), "", function(text)
		text = string.lower(string.Trim(text)):gsub("[^%w_]", "_")
		if (text == "" or self.defs[text]) then return end

		self.defs[text] = {
			start = "start",
			skippable = true,
			nodes = {
				start = {
					speaker = "NPC",
					speakerColor = "cyan",
					textColor = "white",
					text = L("dlgxNewLineText"),
					x = 160,
					y = 160
				}
			}
		}

		self:SelectDialogue(text)
		self:MarkDirty(true)
	end)
end

function PANEL:AddNode(bDecision)
	if (!self.def) then return end

	local id = self:UniqueID(bDecision and "choice" or "line")
	local w, h = self.canvas:GetSize()
	local wx, wy = self.canvas:ToWorld(w * 0.45, h * 0.4)

	local node = {
		speaker = bDecision and L("dlgpYou") or "NPC",
		speakerColor = bDecision and "blue" or "cyan",
		textColor = "white",
		text = L(bDecision and "dlgxNewDecisionText" or "dlgxNewLineText"),
		x = math.Round(wx),
		y = math.Round(wy)
	}
	if (bDecision) then
		node.options = {{text = L("dlgxNewAnswer")}}
	end

	self.def.nodes[id] = node
	self.canvas:AddNodePanel(id)
	self.canvas:SelectNode(id)
	self.canvas:CenterOn(id)
	self:MarkDirty(true)
end

function PANEL:AddOptionTo(id)
	local n = self.def and self.def.nodes[id]
	if (!n) then return end

	n.options = n.options or {}
	n.options[#n.options + 1] = {text = L("dlgxNewAnswer")}
	self:MarkDirty(true)
	self:RefreshRail()

	if (self.canvas.selected == id) then
		self.inspector:SetNode(self.def, id)
	end
end

function PANEL:NodeNexts(n)
	local out = {}
	if (n.next) then
		out[#out + 1] = n.next
	end

	for _, opt in ipairs(istable(n.options) and n.options or {}) do
		if (opt.next) then
			out[#out + 1] = opt.next
		end

		if (istable(opt.check) and istable(opt.check.to)) then
			out[#out + 1] = opt.check.to.ok
			out[#out + 1] = opt.check.to.fail
		end
	end

	return out
end

function PANEL:RemapEdges(oldID, newID)
	for _, n in pairs(self.def.nodes) do
		if (n.next == oldID) then
			n.next = newID
		end

		for _, opt in ipairs(istable(n.options) and n.options or {}) do
			if (opt.next == oldID) then
				opt.next = newID
			end

			if (istable(opt.check) and istable(opt.check.to)) then
				if (opt.check.to.ok == oldID) then
					opt.check.to.ok = newID
				end

				if (opt.check.to.fail == oldID) then
					opt.check.to.fail = newID
				end
			end
		end
	end
end

function PANEL:RenameNode(oldID, newID)
	newID = string.lower(string.Trim(tostring(newID or ""))):gsub("[^%w_]", "_")
	if (newID == "" or newID == oldID or self.def.nodes[newID]) then return end

	self.def.nodes[newID] = self.def.nodes[oldID]
	self.def.nodes[oldID] = nil
	if (self.def.start == oldID) then
		self.def.start = newID
	end

	self:RemapEdges(oldID, newID)

	self.canvas:RemoveNodePanel(oldID)
	self.canvas:AddNodePanel(newID)
	self.canvas:SelectNode(newID)
	self:MarkDirty(true)
end

function PANEL:DuplicateNode(id)
	if (!self.def or !self.def.nodes[id]) then return end

	local copy = table.Copy(self.def.nodes[id])
	copy.x, copy.y = (copy.x or 0) + 60, (copy.y or 0) + 60

	local newID = self:UniqueID(id.."_copy")
	self.def.nodes[newID] = copy
	self.canvas:AddNodePanel(newID)
	self.canvas:SelectNode(newID)
	self.canvas:CenterOn(newID)
	self:MarkDirty(true)
end

function PANEL:SetStartNode(id)
	if (!self.def or !self.def.nodes[id]) then return end

	self.def.start = id
	self:MarkDirty(true)
	self:RefreshRail()
end

function PANEL:DeleteNode(id)
	if (!self.def or !self.def.nodes[id]) then return end

	if (self.def.start == id) then
		self:Notify(L("dlgxCantDeleteStart"), C.red)

		return
	end

	self.def.nodes[id] = nil
	self.canvas:RemoveNodePanel(id)
	self:RefreshRail()
	self:MarkDirty(true)

	if (self.def.nodes[self.def.start]) then
		self.canvas:SelectNode(self.def.start)
	else
		self.inspector:SetNode(nil)
	end
end

function PANEL:DeleteSelected()
	if (!self.def) then return end

	local keptStart = false

	for id in pairs(self.canvas.selectedSet or {}) do
		if (id == self.def.start) then
			keptStart = true
		else
			self.def.nodes[id] = nil
		end
	end

	self.canvas:SetGraph(self.def)
	self:RefreshRail()
	self:MarkDirty(true)

	if (self.def.nodes[self.def.start]) then
		self.canvas:SelectNode(self.def.start)
	end

	if (keptStart) then
		self:Notify(L("dlgxStartKept"), C.amber)
	end
end

function PANEL:DeleteDialogue()
	if (!self.currentID) then return end

	local id = self.currentID

	GC.editor.Confirm(L("dlgxDeleteConfirm", id), function()
		if (!IsValid(self)) then return end

		netstream.Start("ixDlgEditorDelete", id)

		self.defs[id] = nil
		self.dirty[id] = nil
		self.currentID, self.def = nil, nil

		local keys = sortedKeys(self.defs)

		if (keys[1]) then
			self:SelectDialogue(keys[1])
		else
			self.canvas:SetGraph(nil)
			self.inspector:ShowDefinition(nil)
			self:SetRailMode("dialogues")
			self:RefreshRail()
			if (IsValid(self.pickBtn)) then
				self.pickBtn:SetLabel(L("dlgbNoDialogue"))
				self:LayoutBar()
			end
		end
	end)
end

function PANEL:AutoLayout()
	if (!self.def) then return end

	local d = self.def
	local depth, queue, head = {}, {}, 1

	if (d.nodes[d.start]) then
		depth[d.start] = 0
		queue[1] = d.start
	end

	while (queue[head]) do
		local id = queue[head]
		head = head + 1

		for _, nx in ipairs(self:NodeNexts(d.nodes[id])) do
			if (d.nodes[nx] and depth[nx] == nil) then
				depth[nx] = depth[id] + 1
				queue[#queue + 1] = nx
			end
		end
	end

	local maxDepth = 0

	for _, dp in pairs(depth) do
		maxDepth = math.max(maxDepth, dp)
	end

	local columns = {}

	for id in pairs(d.nodes) do
		local dp = depth[id] or (maxDepth + 1)
		columns[dp] = columns[dp] or {}
		columns[dp][#columns[dp] + 1] = id
	end

	for dp, ids in pairs(columns) do
		table.sort(ids)
		local y = 120

		for _, id in ipairs(ids) do
			d.nodes[id].x = 160 + dp * 460
			d.nodes[id].y = y
			y = y + self.canvas:NodeHeight(d.nodes[id]) + 70
		end
	end

	self:MarkDirty(true)
	timer.Simple(0, function()
		if (IsValid(self) and IsValid(self.canvas)) then
			self.canvas:FitView()
		end
	end)
end

function PANEL:InitHistory(id)
	self.history[id] = self.history[id] or {states = {table.Copy(self.defs[id])}, idx = 1, last = 0}
end

function PANEL:RecordEdit(bForce)
	local h = self.history[self.currentID]
	if (!h) then return end

	local now = CurTime()

	if (!bForce and now - h.last < 0.5 and h.idx == #h.states) then
		h.states[h.idx] = table.Copy(self.def)
	else
		for i = #h.states, h.idx + 1, -1 do
			h.states[i] = nil
		end

		h.states[#h.states + 1] = table.Copy(self.def)
		h.idx = #h.states
		if (#h.states > 60) then
			table.remove(h.states, 1)
			h.idx = h.idx - 1
		end
	end

	h.last = now
end

function PANEL:RestoreState(state)
	self.defs[self.currentID] = state
	self.def = state
	self.dirty[self.currentID] = true

	self.canvas:SetGraph(state)
	self:RefreshRail()

	if (state.nodes[state.start]) then
		self.canvas:SelectNode(state.start)
	else
		self.inspector:ShowDefinition(state, self.currentID)
	end
end

function PANEL:Undo()
	local h = self.history[self.currentID]
	if (!h or h.idx <= 1) then return end

	h.idx = h.idx - 1
	self:RestoreState(table.Copy(h.states[h.idx]))
end

function PANEL:Redo()
	local h = self.history[self.currentID]
	if (!h or h.idx >= #h.states) then return end

	h.idx = h.idx + 1
	self:RestoreState(table.Copy(h.states[h.idx]))
end

function PANEL:MarkDirty(bForce)
	if (!self.currentID) then return end

	self.dirty[self.currentID] = true
	self:RecordEdit(bForce)
end

function PANEL:IsDirty() return next(self.dirty) != nil end

function PANEL:CopySelected()
	if (!self.def) then return end

	self.clipboard = {}

	for id in pairs(self.canvas.selectedSet or {}) do
		local n = self.def.nodes[id]
		if (n) then
			self.clipboard[#self.clipboard + 1] = {id = id, node = table.Copy(n)}
		end
	end
end

function PANEL:Paste()
	if (!self.def or !self.clipboard or #self.clipboard == 0) then return end

	local map = {}

	for _, entry in ipairs(self.clipboard) do
		map[entry.id] = self:UniqueID(entry.id.."_copy")
	end

	local function Remap(target) return target and map[target] or target end

	local newSet = {}

	for _, entry in ipairs(self.clipboard) do
		local copy = table.Copy(entry.node)
		copy.x, copy.y = (copy.x or 0) + 80, (copy.y or 0) + 80
		copy.next = Remap(copy.next)

		for _, opt in ipairs(istable(copy.options) and copy.options or {}) do
			opt.next = Remap(opt.next)

			if (istable(opt.check) and istable(opt.check.to)) then
				opt.check.to.ok = Remap(opt.check.to.ok)
				opt.check.to.fail = Remap(opt.check.to.fail)
			end
		end

		local newID = map[entry.id]
		self.def.nodes[newID] = copy
		self.canvas:AddNodePanel(newID)
		newSet[newID] = true
	end

	self.canvas.selectedSet = newSet
	self.canvas.selected = next(newSet)
	self:OnNodeSelected(self.canvas.selected)
	self:MarkDirty(true)
end

function PANEL:GetIssues()
	local issues = {}
	local d = self.def
	if (!d) then return issues end

	local function Add(severity, node, text)
		issues[#issues + 1] = {severity = severity, node = node, text = text}
	end

	if (!d.nodes[d.start]) then
		Add("bad", d.start, L("dlgeStartMissing", tostring(d.start)))
	end

	if (d.presentation == "comlink" and istable(d.group)) then
		Add("warn", nil, L("dlgeComlinkGroup"))
	end

	if (d.presentation == "comlink" and d.lockMovement != false) then
		Add("warn", nil, L("dlgeComlinkFrozen"))
	end

	local function ScanHook(id, where, code)
		if (!isstring(code) or string.Trim(code) == "") then return end

		if (isstring(CompileString("return function(...)\n"..code.."\nend", "dlg_hook_check", false))) then
			issues[#issues + 1] = L("dlgeLuaError", id, where)
		end
	end

	local function Lint(id, where, text)
		if (!isstring(text) or text == "") then return end

		for _, m in ipairs(ix.dialogues.MarkupIssues(text)) do
			Add("warn", id, L("dlgeMarkup", id, where, m))
		end
	end

	local function CheckTarget(id, where, target)
		if (!isstring(target) or target == "") then return end

		local prefix = (where == "") and (id..": ") or (id.." · "..where..": ")
		local defID, nodeID = target:match("^([%w_]+):(.+)$")

		if (!defID) then
			if (!d.nodes[target]) then
				Add("bad", id, L("dlgeNextMissing", prefix, target))
			end

			return
		end

		local other = self.defs[defID]
		if (!other and ix.dialogues:Has(defID)) then
			other = ix.dialogues:Get(defID)
		end

		if (!other) then
			Add("bad", id, L("dlgeDefMissing", prefix, defID))
		elseif (istable(other.nodes) and !other.nodes[nodeID]) then
			Add("bad", id, L("dlgeNodeMissing", prefix, nodeID, defID))
		end
	end

	for id, n in pairs(d.nodes) do
		if (istable(n.options)) then
			if (#n.options == 0) then
				Add("bad", id, L("dlgeNoOptions", id))
			end

			for i, opt in ipairs(n.options) do
				local where = L("dlgeWhereAnswer", i)
				CheckTarget(id, where, opt.next)

				if (istable(opt.check) and istable(opt.check.to)) then
					CheckTarget(id, L("dlgeWhereOk", i), opt.check.to.ok)
					CheckTarget(id, L("dlgeWhereFail", i), opt.check.to.fail)
				end

				Lint(id, where, ix.dialogues:LocValue(opt.text))
				ScanHook(id, L("dlgeWhereCondition", where), opt.condition)
				ScanHook(id, L("dlgeWhereEffect", where), opt.effect)
			end
		else
			CheckTarget(id, "", n.next)
		end

		Lint(id, L("dlgeWhereText"), ix.dialogues:LocValue(n.text))
		ScanHook(id, "onEnter", n.onEnter)
		ScanHook(id, "onExit", n.onExit)

		for vi, voice in ipairs(istable(n.voices) and n.voices or {}) do
			Lint(id, L("dlgeWhereVoice", vi), ix.dialogues:LocValue(voice.tx))
			Lint(id, L("dlgeWhereVoiceFail", vi), ix.dialogues:LocValue(voice.txFail))
		end
	end

	local seen, queue, head = {}, {}, 1
	if (d.nodes[d.start]) then
		seen[d.start] = true
		queue[1] = d.start
	end

	while (queue[head]) do
		local n = d.nodes[ queue[head] ]
		head = head + 1

		for _, nx in ipairs(self:NodeNexts(n)) do
			if (d.nodes[nx] and !seen[nx]) then
				seen[nx] = true
				queue[#queue + 1] = nx
			end
		end
	end

	for id in pairs(d.nodes) do
		if (!seen[id]) then
			Add("warn", id, L("dlgeUnreachable", id))
		end
	end

	return issues
end

function PANEL:IssueSeverity(issue)
	return istable(issue) and issue.severity or "bad"
end

function PANEL:IssueCount()
	if (!self.def) then return 0 end

	if (self._issuesFor != self.def or !self._issuesAt or CurTime() - self._issuesAt > 1.5) then
		local issues = self:GetIssues()
		self._issuesCount = #issues
		self._issueNodes = {}

		for _, issue in ipairs(issues) do
			local id = issue.node

			if (id and self.def.nodes[id]) then
				local kind = issue.severity
				if (kind == "bad" or !self._issueNodes[id]) then
					self._issueNodes[id] = kind
				end
			end
		end

		self._issuesFor = self.def
		self._issuesAt = CurTime()
	end

	return self._issuesCount
end

function PANEL:Validate()
	if (!self.def) then return end

	local issues = self:GetIssues()
	self:RefreshRail()

	if (#issues == 0) then
		self:Notify(L("dlgxValidClean"), C.green)
		surface.PlaySound("buttons/button14.wav")

		return
	end

	surface.PlaySound("buttons/button10.wav")

	local items = {}

	for _, issue in ipairs(issues) do
		local nodeID = issue.node
		local jumpable = (nodeID and self.def.nodes[nodeID]) and true or false
		local warn = issue.severity == "warn"

		items[#items + 1] = {
			value = issue.text,
			label = issue.text,
			sub = jumpable and L("dlguIssueNode", nodeID) or nil,
			tag = L(warn and "dlguTagWarn" or "dlguTagError"),
			state = warn and "warn" or "bad",
			group = L(warn and "dlguWarningsGroup" or "dlguIssuesGroup"),
			jump = jumpable and nodeID or nil
		}
	end

	table.sort(items, function(a, b)
		if (a.group != b.group) then return a.group < b.group end
		return a.label < b.label
	end)

	local byIssue = {}

	for _, item in ipairs(items) do
		byIssue[item.value] = item
	end

	OPS.Browse({
		title = L("dlguBrowseValidate"),
		subtitle = L("dlguBrowseValidateSub", #issues, tostring(self.currentID)),
		items = items,
		clearable = false,
		modal = true,
		onPick = function(value)
			local item = value and byIssue[value]
			if (item and item.jump) then
				self:FocusNode(item.jump)
			end
		end
	})
end

function PANEL:Save()
	if (!self.def or !self.currentID) then return end

	netstream.Start("ixDlgEditorSave", self.currentID, self.def)
	self.dirty[self.currentID] = nil
	self:RefreshRail()
end

function PANEL:Export()
	if (!self.currentID) then return end

	netstream.Start("ixDlgEditorExport", self.currentID)
end

function PANEL:PlayTest(bGroup)
	if (!self.currentID) then return end

	self:Save()
	netstream.Start("ixDlgEditorPlay", self.currentID, bGroup and true or false)
	self:Remove()
end

function PANEL:TryClose()
	if (!self:IsDirty()) then
		self:Remove()

		return
	end

	GC.editor.Confirm(L("dlgxUnsavedConfirm"), function()
		if (IsValid(self)) then
			self:Remove()
		end
	end)
end

function PANEL:Notify(text, color)
	if (!IsValid(self.toast)) then
		self.toast = self:Add("EditablePanel")
		self.toast:SetZPos(30000)
		self.toast:SetMouseInputEnabled(false)
		self.toast.Paint = function(t, w, h)
			local fade = math.Clamp((t.expire - CurTime()) / 0.3, 0, 1)
			if (fade <= 0) then
				t:SetVisible(false)

				return
			end

			surface.SetDrawColor(Over(PALETTE.bg2, 1))
			surface.DrawRect(0, 0, w, h)
			surface.SetDrawColor(ColorAlpha(t.accent, 255 * fade))
			surface.DrawOutlinedRect(0, 0, w, h, math.max(1, ss(1)))
			GC.DrawText(
				t.text,
				GC.GetFont("label", 13),
				w * 0.5,
				h * 0.5,
				ColorAlpha(t.accent, 255 * fade),
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
		end
	end

	local toast = self.toast
	toast.text = tostring(text)
	toast.accent = color or C.amber
	toast.expire = CurTime() + 3.5

	surface.SetFont(GC.GetFont("label", 13))
	local tw = surface.GetTextSize(toast.text)
	local bw, bh = tw + ss(44), ss(40)

	toast:SetSize(bw, bh)
	toast:SetPos((self:GetWide() - bw) * 0.5, self:GetTall() - ss(52) - bh - ss(14))
	toast:SetVisible(true)
	toast:MoveToFront()
end

function PANEL:OnKeyCodePressed(key)
	local ctrl = input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)

	if (key == KEY_ESCAPE) then
		self:TryClose()

		return true
	elseif (ctrl and key == KEY_F) then
		if (IsValid(self.search)) then
			self.search:RequestFocus()
		end

		return true
	elseif (ctrl and key == KEY_S) then
		self:Save()

		return true
	elseif (ctrl and key == KEY_Z) then
		if (input.IsKeyDown(KEY_LSHIFT)) then
			self:Redo()
		else
			self:Undo()
		end

		return true
	elseif (ctrl and key == KEY_Y) then
		self:Redo()

		return true
	elseif (ctrl and key == KEY_C and self.canvas.selected) then
		self:CopySelected()

		return true
	elseif (ctrl and key == KEY_V) then
		self:Paste()

		return true
	elseif (key == KEY_F) then
		self.canvas:FitView()

		return true
	elseif (key == KEY_DELETE and self.canvas.selected) then
		if (self.canvas:CountSelected() > 1) then
			self:DeleteSelected()
		else
			self:DeleteNode(self.canvas.selected)
		end

		return true
	elseif (self.canvas.selected and self.def and self.def.nodes[self.canvas.selected]
		and (key == KEY_UP or key == KEY_DOWN or key == KEY_LEFT or key == KEY_RIGHT)) then
		local n = self.def.nodes[self.canvas.selected]
		local step = input.IsKeyDown(KEY_LSHIFT) and 2 or 12

		if (key == KEY_UP) then
			n.y = (n.y or 0) - step
		elseif (key == KEY_DOWN) then
			n.y = (n.y or 0) + step
		elseif (key == KEY_LEFT) then
			n.x = (n.x or 0) - step
		else
			n.x = (n.x or 0) + step
		end

		self:MarkDirty()
		self.canvas:InvalidateLayout()

		return true
	end
end

vgui.Register("ixDlgEditor", PANEL, "EditablePanel")

netstream.Hook("ixDlgEditorOpen", function(stored)
	local editor = ix.gui.dlgEditor

	if (!IsValid(editor)) then
		editor = vgui.Create("ixDlgEditor")
		ix.gui.dlgEditor = editor
	end

	editor:SetData(stored or {})
	editor:MakePopup()
end)

netstream.Hook("ixDlgEditorNotify", function(msg, bError)
	chat.AddText(
		bError and Color(223, 62, 50) or Color(95, 201, 76),
		"[Dialogue] ",
		color_white,
		tostring(msg)
	)
	surface.PlaySound(bError and "buttons/button10.wav" or "buttons/button14.wav")
end)
