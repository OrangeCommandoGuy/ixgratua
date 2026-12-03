local GC = ix.gratua
local function ED() return ix.gratua.editor end

local PANEL = {}

function PANEL:BuildShell(opts)
	opts = opts or {}
	self.graphClass = opts.graphClass or "ixGratuaGraph"
	self.inspectorClass = opts.inspectorClass or "ixGratuaForm"
	self.title = opts.title or L("gcEditor")
	self.subtitle = opts.subtitle or "GRAPH EDITOR"

	self.defs = self.defs or {}
	self.dirty = self.dirty or {}
	self.history = self.history or {}

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)
	self:MakePopup()

	self.toolbarItems = {}

	self.toolbar = self:Add("EditablePanel")
	self.toolbar:Dock(TOP)
	self.toolbar.Paint = function(_, w, h) self:PaintToolbar(w, h) end
	self.toolbar.PerformLayout = function()
		self:LayoutToolbarReserve()
		self:LayoutToolbarFit()
	end

	self.bottom = self:Add("EditablePanel")
	self.bottom:Dock(BOTTOM)
	self.bottom.Paint = function(_, w, h) self:PaintBottom(w, h) end

	self.listCol = self:Add("EditablePanel")
	self.listCol:Dock(LEFT)
	self.listCol.Paint = function(_, w, h) self:PaintRail(w, h, true) end

	self.search = self.listCol:Add("ixGratuaField")
	self.search:Dock(TOP)
	self.search:DockMargin(GC.Scale(12), GC.Scale(10), GC.Scale(12), GC.Scale(2))
	self.search:SetLabel(L("gcSearchLbl"))
	self.search:SetPlaceholder(L("gcNodeFilter"))
	self.search:SetEntryTall(40)
	self.search:SizeToContents()

	local entry = self.search:GetEntry()
	local origOnChange = entry.OnChange
	entry.OnChange = function(s)
		if (origOnChange) then
			origOnChange(s)
		end

		self.listFilter = string.lower(string.Trim(s:GetValue() or ""))
		self:RefreshList()
	end

	self.list = self.listCol:Add("ixGratuaScroll")
	self.list:Dock(FILL)

	self.inspector = self:Add(self.inspectorClass)
	self.inspector:Dock(RIGHT)
	self.inspector.editor = self

	self.graph = self:Add(self.graphClass)
	self.graph:Dock(FILL)
	self.graph.editor = self
	self.graph.OnNodeSelected = function(_, id) self:OnNodeSelected(id) end
end

function PANEL:PerformLayout(w, h)
	if (!IsValid(self.toolbar)) then return end

	self.toolbar:SetTall(GC.Scale(58))
	self.bottom:SetTall(GC.Scale(118))
	self.listCol:SetWide(GC.Scale(250))
	self.inspector:SetWide(GC.Scale(384))
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(GC.colors.ink.r, GC.colors.ink.g, GC.colors.ink.b, 246)
	surface.DrawRect(0, 0, w, h)
end

function PANEL:PaintToolbar(w, h)
	local t = math.max(2, GC.Scale(3))
	surface.SetDrawColor(GC.WithAlpha(GC.colors.surfaceBot, 235))
	surface.DrawRect(0, 0, w, h)
	GC.DrawGradient(0, 0, w, h, GC.WithAlpha(GC.colors.surfaceTop, 245))

	surface.SetDrawColor(GC.colors.red)
	surface.DrawRect(0, h - t, w, t)
	GC.DrawHazardStripes(0, h - t, w, t, GC.WithAlpha(GC.colors.surfaceBot, 128))

	local titleFont = GC.GetFont("disp", 26)
	GC.DrawText(
		ED().Ellipsize(self.title, titleFont, GC.Scale(300)),
		titleFont,
		GC.Scale(20),
		h * 0.5,
		GC.colors.red,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	GC.DrawText(
		self.subtitle,
		GC.GetFont("aur", 12),
		GC.Scale(22),
		h * 0.78,
		GC.colors.txFaint,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

function PANEL:PaintRail(w, h, bLeft)
	surface.SetDrawColor(GC.WithAlpha(GC.colors.surface, 215))
	surface.DrawRect(0, 0, w, h)
	GC.DrawGradient(0, 0, w, h, GC.WithAlpha(GC.colors.surfaceTop, 130))

	local t = math.max(2, GC.Scale(3))
	surface.SetDrawColor(GC.colors.red)
	surface.DrawRect(bLeft and (w - t) or 0, 0, t, h)
end

function PANEL:PaintStatusChrome(w, h)
	surface.SetDrawColor(GC.WithAlpha(GC.colors.surfaceBot, 250))
	surface.DrawRect(0, 0, w, h)
	GC.DrawGradient(0, 0, w, h, GC.WithAlpha(GC.colors.surfaceTop, 170))

	surface.SetDrawColor(GC.colors.redLine)
	surface.DrawRect(0, 0, w, math.max(1, GC.Scale(2)))
end

function PANEL:PaintBottom(w, h)
	self:PaintStatusChrome(w, h)
end

function PANEL:RefreshList() end

function PANEL:ListMatches(text)
	local f = self.listFilter
	if (!f or f == "") then return true end

	return string.find(string.lower(tostring(text or "")), f, 1, true) != nil
end

function PANEL:Notify(text, color)
	color = color or GC.colors.amber

	if (!IsValid(self.toast)) then
		self.toast = self:Add("EditablePanel")
		self.toast:SetZPos(30000)
		self.toast:SetMouseInputEnabled(false)
		self.toast.Paint = function(t, w, h)
			local fade = math.Clamp((t.expire - CurTime()) / 0.25, 0, 1)
			if (fade <= 0) then
				t:SetVisible(false)

				return
			end

			GC.DrawPanelShadow(0, 0, w, h, "raised")
			GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.surfaceTop, 245 * fade))
			GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(t.accent, 255 * fade), math.max(1, GC.Scale(2)))

			GC.DrawText(
				t.text,
				GC.GetFont("label", 16),
				w * 0.5,
				h * 0.5,
				GC.WithAlpha(t.accent, 255 * fade),
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
		end
	end

	local toast = self.toast
	toast.text = tostring(text)
	toast.accent = color
	toast.expire = CurTime() + 3

	local f = GC.GetFont("label", 16)
	surface.SetFont(f)
	local tw = surface.GetTextSize(toast.text)
	local bw, bh = tw + GC.Scale(40), GC.Scale(42)
	toast:SetSize(bw, bh)
	toast:SetPos((self:GetWide() - bw) * 0.5, self:GetTall() - GC.Scale(118) - bh - GC.Scale(14))
	toast:SetVisible(true)
	toast:MoveToFront()
end

function PANEL:ToolbarButton(text, style, accent, onClick, bRight, priority)
	local b = self.toolbar:Add("ixGratuaButton")
	b:SetButtonStyle(style or "outline")
	b:SetActiveText(text)

	if (accent) then
		b:SetAccent(accent)
	end

	b.DoClick = onClick
	b:SizeToContents()
	b:Dock(bRight != false and RIGHT or LEFT)
	b:DockMargin(GC.Scale(4), GC.Scale(12), GC.Scale(4), GC.Scale(12))

	self.toolbarItems = self.toolbarItems or {}
	self.toolbarItems[#self.toolbarItems + 1] = {
		panel = b,
		text = text,
		fn = onClick,
		accent = accent,
		priority = priority or ED().TOOLBAR_PRIORITY[style or "outline"]
	}

	return b
end

function PANEL:ToolbarSeparator(bRight)
	local sep = self.toolbar:Add("Panel")
	sep:SetWide(GC.Scale(1))
	sep:Dock(bRight != false and RIGHT or LEFT)
	sep:DockMargin(GC.Scale(7), GC.Scale(18), GC.Scale(7), GC.Scale(18))
	sep.Paint = function(_, w, h)
		surface.SetDrawColor(GC.WithAlpha(GC.colors.red, 64))
		surface.DrawRect(0, 0, w, h)
	end

	self.toolbarItems = self.toolbarItems or {}
	self.toolbarItems[#self.toolbarItems + 1] = {
		panel = sep,
		priority = ED().TOOLBAR_PRIORITY.separator,
		bSeparator = true
	}

	return sep
end

PANEL.selectorMaxRef = 230

function PANEL:SetSelectorText(text)
	local btn = self.selBtn
	if (!IsValid(btn)) then return end

	local font = btn.GetFontName and btn:GetFontName() or GC.GetFont("cond", 18)
	local maxW = GC.Scale(self.selectorMaxRef)

	btn:SetActiveText(ED().Ellipsize(tostring(text or ""), font, maxW))
	btn:SizeToContents()

	if (btn:GetWide() > maxW) then
		btn:SetWide(maxW)
	end

	if (IsValid(self.toolbar)) then
		self.toolbar:InvalidateLayout()
	end

	return btn
end

function PANEL:ToolbarOverflow(items)
	self.overflowStatic = items or {}

	local btn = self:ToolbarButton("•••", "outline", nil, function()
		local built = {}

		for i, it in ipairs(self.toolbarItems) do
			if (self.overflowHidden and self.overflowHidden[i] and !it.bSeparator and it.fn) then
				built[#built + 1] = {text = it.text, accent = it.accent, fn = it.fn}
			end
		end

		for _, it in ipairs(self.overflowStatic) do
			built[#built + 1] = {text = it[1], accent = it[3], fn = it[2]}
		end

		local x, y = self.overflowBtn:LocalToScreen(0, self.overflowBtn:GetTall())
		ED().Menu(x, y, built)
	end)

	if (self.toolbarItems) then
		table.remove(self.toolbarItems)
	end

	self.overflowBtn = btn

	return btn
end

local function DockedWidth(panel)
	if (!IsValid(panel)) then return 0 end

	local ml, _, mr = panel:GetDockMargin()

	return panel:GetWide() + (ml or 0) + (mr or 0)
end

function PANEL:LayoutToolbarFit()
	if (!IsValid(self.toolbar) or !self.toolbarItems) then return end

	local specs = {}
	for i, it in ipairs(self.toolbarItems) do
		specs[i] = {w = DockedWidth(it.panel), priority = it.priority, fixed = it.fixed}
	end

	local available = self.toolbar:GetWide() - DockedWidth(self.overflowBtn)
	local hidden = ED().FitToolbar(specs, available, 0)

	self.overflowHidden = hidden

	local bChanged = false

	for i, it in ipairs(self.toolbarItems) do
		local bShow = !hidden[i]
		if (IsValid(it.panel) and it.panel:IsVisible() != bShow) then
			it.panel:SetVisible(bShow)
			bChanged = true
		end
	end

	if (bChanged) then
		self.toolbar:InvalidateLayout()
	end
end

function PANEL:ToolbarTitleWidth()
	local titleFont = GC.GetFont("disp", 26)
	local titleW = ED().TextWidth(titleFont, ED().Ellipsize(self.title, titleFont, GC.Scale(300)))
	local subW = ED().TextWidth(GC.GetFont("aur", 12), GC.AurText(self.subtitle))

	return math.max(GC.Scale(20) + titleW, GC.Scale(22) + subW)
end

function PANEL:ReserveToolbarTitle(btn)
	self.toolbarReserveBtn = btn
	self.toolbarReserveW = nil

	for _, it in ipairs(self.toolbarItems or {}) do
		if (it.panel == btn) then
			it.fixed = true
			break
		end
	end

	self:LayoutToolbarReserve()

	return btn
end

function PANEL:LayoutToolbarReserve()
	local btn = self.toolbarReserveBtn
	if (!IsValid(btn)) then return end

	local reserve = math.ceil(self:ToolbarTitleWidth() + GC.Scale(24))
	if (self.toolbarReserveW == reserve) then return end

	self.toolbarReserveW = reserve
	btn:DockMargin(reserve, GC.Scale(12), GC.Scale(4), GC.Scale(12))
end

function PANEL:UniqueID(base)
	local i = 1
	while (self.def.nodes[base.."_"..i]) do
		i = i + 1
	end

	return base.."_"..i
end

function PANEL:NodeNexts(n)
	local nexts = {}

	if (n.next) then
		nexts[#nexts + 1] = n.next
	end

	if (istable(n.options)) then
		for _, o in ipairs(n.options) do
			if (o.next) then
				nexts[#nexts + 1] = o.next
			end
		end
	end

	if (istable(n.branches)) then
		for _, br in ipairs(n.branches) do
			if (br.next) then
				nexts[#nexts + 1] = br.next
			end
		end
	end

	return nexts
end

function PANEL:RemapEdges(oldID, newID)
	for _, n in pairs(self.def.nodes) do
		if (n.next == oldID) then
			n.next = newID
		end

		if (istable(n.options)) then
			for _, o in ipairs(n.options) do
				if (o.next == oldID) then
					o.next = newID
				end
			end
		end

		if (istable(n.branches)) then
			for _, br in ipairs(n.branches) do
				if (br.next == oldID) then
					br.next = newID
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

	self.graph:RemoveNodePanel(oldID)
	self.graph:AddNodePanel(newID)
	self.graph:SelectNode(newID)
	self:MarkDirty(true)
end

function PANEL:DuplicateNode(id)
	if (!self.def or !self.def.nodes[id]) then return end

	local copy = table.Copy(self.def.nodes[id])
	copy.x = (copy.x or 0) + 40
	copy.y = (copy.y or 0) + 40

	local newID = self:UniqueID(id.."_copy")
	self.def.nodes[newID] = copy
	self.graph:AddNodePanel(newID)
	self.graph:SelectNode(newID)
	self.graph:CenterOn(newID)
	self:MarkDirty(true)
end

function PANEL:SetStartNode(id)
	if (!self.def or !self.def.nodes[id]) then return end

	self.def.start = id
	self:MarkDirty(true)
	self:RefreshList()

	if (self.graph.selected == id) then
		self.inspector:SetNode(self.def, id)
	end
end

function PANEL:DeleteNode(id)
	if (!self.def or !self.def.nodes[id]) then return end

	if (self.def.start == id) then
		self:Notify(L("gcCantDeleteStart"), GC.colors.red)
		return
	end

	self.def.nodes[id] = nil
	self.graph:RemoveNodePanel(id)
	self.inspector:SetNode(nil)
	self:RefreshList()
	self:MarkDirty(true)

	if (self.def.nodes[self.def.start]) then
		self.graph:SelectNode(self.def.start)
	end
end

function PANEL:DeleteSelected()
	if (!self.def) then return end

	local keptStart = false
	for id in pairs(self.graph.selectedSet or {}) do
		if (id == self.def.start) then
			keptStart = true
		else
			self.def.nodes[id] = nil
		end
	end

	self.graph:SetGraph(self.def)
	self:RefreshList()
	self.inspector:SetNode(nil)
	self:MarkDirty(true)

	if (self.def.nodes[self.def.start]) then
		self.graph:SelectNode(self.def.start)
	end

	if (keptStart) then
		self:Notify(L("gcStartKept"), GC.colors.amber)
	end
end

function PANEL:CopySelected()
	if (!self.def) then return end

	self.clipboard = {}

	for nodeID in pairs(self.graph.selectedSet or {}) do
		local n = self.def.nodes[nodeID]
		if (n) then
			self.clipboard[#self.clipboard + 1] = { id = nodeID, node = table.Copy(n) }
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
		copy.x = (copy.x or 0) + 60
		copy.y = (copy.y or 0) + 60

		copy.next = Remap(copy.next)

		if (istable(copy.options)) then
			for _, o in ipairs(copy.options) do
				o.next = Remap(o.next)
			end
		end

		if (istable(copy.branches)) then
			for _, br in ipairs(copy.branches) do
				br.next = Remap(br.next)
			end
		end

		local newID = map[entry.id]
		self.def.nodes[newID] = copy
		self.graph:AddNodePanel(newID)
		newSet[newID] = true
	end

	self.graph.selectedSet = newSet
	self.graph.selected = next(newSet)
	self:OnNodeSelected(self.graph.selected)
	self:MarkDirty(true)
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

	local maxd = 0

	for _, dp in pairs(depth) do
		maxd = math.max(maxd, dp)
	end

	local cols = {}

	for id in pairs(d.nodes) do
		local dp = depth[id] or (maxd + 1)
		cols[dp] = cols[dp] or {}
		cols[dp][#cols[dp] + 1] = id
	end

	local colW = self.layoutColW or 420
	local rowGap = self.layoutRowGap or 60

	for dp, ids in pairs(cols) do
		table.sort(ids)
		local y = 120

		for _, id in ipairs(ids) do
			d.nodes[id].x = 160 + dp * colW
			d.nodes[id].y = y
			y = y + self.graph:NodeHeight(d.nodes[id]) + rowGap
		end
	end

	self:MarkDirty(true)

	timer.Simple(0, function()
		if (IsValid(self) and IsValid(self.graph)) then
			self.graph:FitView()
		end
	end)
end

function PANEL:OnNodeSelected(id)
	self.inspector:SetNode(self.def, id)
	self:RefreshList()
end

function PANEL:FocusNode(id)
	if (!self.def or !self.def.nodes[id]) then return end
	self.graph:SelectNode(id)
	self.graph:CenterOn(id)
end

function PANEL:InitHistory(id)
	self.history[id] = self.history[id] or {
		states = { table.Copy(self.defs[id]) },
		idx = 1,
		last = 0
	}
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

	self.graph:SetGraph(state)
	self:RefreshList()

	if (state.nodes[state.start]) then
		self.graph:SelectNode(state.start)
	else
		self.inspector:SetNode(nil)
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

function PANEL:IsDirty()
	return next(self.dirty) != nil
end

function PANEL:TryClose()
	if (!self:IsDirty()) then
		self:Remove()

		return
	end

	ED().Confirm(L("gcUnsavedClose"), function()
		if (IsValid(self)) then
			self:Remove()
		end
	end)
end

PANEL.shortcuts = {
	{"gcScDragZoomK", "gcScDragZoomV"},
	{"gcScFitDblK", "gcScFitDblV"},
	{"gcScFitK", "gcScFitV"},
	{"gcScFindK", "gcScFindV"},
	{"gcScFoldK", "gcScFoldV"},
	{"gcScSaveK", "gcScSaveV"},
	{"gcScUndoK", "gcScUndoV"},
	{"gcScRedoK", "gcScRedoV"},
	{"gcScCopyK", "gcScCopyV"},
	{"gcScDeleteK", "gcScDeleteV"},
	{"gcScNudgeK", "gcScNudgeV"},
	{"gcScWireK", "gcScWireV"},
	{"gcScCloseK", "gcScCloseV"}
}

function PANEL:ShowShortcuts()
	ED().ShortcutMenu(self.shortcuts)
end

function PANEL:OnKeyCodePressed(key)
	local ctrl = input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)

	if (key == KEY_F1) then
		self:ShowShortcuts()

		return true
	elseif (key == KEY_ESCAPE) then
		self:TryClose()

		return true
	elseif (ctrl and key == KEY_F) then
		if (IsValid(self.search)) then
			local e = self.search:GetEntry()
			if (IsValid(e)) then
				e:RequestFocus()
			end
		end

		return true
	elseif (ctrl and key == KEY_E) then
		if (IsValid(self.inspector) and self.inspector.ToggleAllSections) then
			self.inspector:ToggleAllSections()
		end

		return true
	elseif (key == KEY_F) then
		if (IsValid(self.graph)) then
			self.graph:FitView()
		end

		return true
	elseif (key == KEY_DELETE and self.graph and self.graph.selected) then
		if (self.graph:CountSelected() > 1) then
			self:DeleteSelected()
		else
			self:DeleteNode(self.graph.selected)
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
	elseif (ctrl and key == KEY_C and self.graph and self.graph.selected) then
		self:CopySelected()

		return true
	elseif (ctrl and key == KEY_V) then
		self:Paste()

		return true
	elseif (self.graph and self.graph.selected and self.def and self.def.nodes[self.graph.selected]
		and (key == KEY_UP or key == KEY_DOWN or key == KEY_LEFT or key == KEY_RIGHT)) then
		local n = self.def.nodes[self.graph.selected]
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

		if (IsValid(self.graph)) then
			self.graph:InvalidateLayout()
		end

		return true
	end
end

function PANEL:Save() end

vgui.Register("ixGratuaGraphEditor", PANEL, "EditablePanel")
