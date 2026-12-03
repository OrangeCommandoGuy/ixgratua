local gc = ix.gratua
local function UI() return ix.event.editorUI end

local CMDBAR_H, STATUS_H, PTBAR_H = 74, 44, 64
local RAIL_L, RAIL_R = 322, 340
local DOCK_MIN, DOCK_MAX = 96, 558
local RAIL_HEAD = 56

local PANEL = {}

function PANEL:Init()
	self.logTag = L("event")
	self.tool = "select"
	self.expanded = false
	self.defs = self.defs or {}
	self.dirty = self.dirty or {}
	self.history = self.history or {}

	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)
	self:MakePopup()

	self:BuildShell()
	ix.gui.eventEditor = self
end

function PANEL:BuildShell()
	self.cmdbar = self:Add("EditablePanel")
	self.cmdbar:Dock(TOP)
	self.cmdbar.Paint = function(_, w, h) self:PaintCmdbar(w, h) end

	self.status = self:Add("EditablePanel")
	self.status:Dock(BOTTOM)
	self.status.Paint = function(_, w, h) self:PaintStatus(w, h) end
	self.status.OnMousePressed = function(pnl, code)
		if (code == MOUSE_LEFT and self._validX) then
			local mx = pnl:CursorPos()
			if (mx >= self._validX and mx <= self._validX + (self._validW or 0)) then
				self:Validate()
			end
		end
	end

	self.ptBar = self:Add("EditablePanel")
	self.ptBar:Dock(BOTTOM)
	self.ptBar:SetVisible(false)
	self.ptBar.Paint = function(_, w, h) self:PaintPtBar(w, h) end

	self.ptStop = self:MakeButton(self.ptBar, L("eventStopReset"), "solid", gc.colors.red, function()
		if (self.testing) then
			self:PlayTest()
		end
	end)
	self.ptStop:Dock(RIGHT)
	self.ptStop:DockMargin(gc.Scale(6), gc.Scale(14), gc.Scale(20), gc.Scale(14))

	self.dock = self:Add("EditablePanel")
	self.dock:Dock(BOTTOM)
	self.dock.Paint = function(_, w, h) self:PaintDock(w, h) end

	self.leftRail = self:Add("EditablePanel")
	self.leftRail:Dock(LEFT)
	self.leftRail:DockPadding(0, gc.Scale(RAIL_HEAD), 0, 0)
	self.leftRail.Paint = function(_, w, h) self:PaintRail(w, h, L("eventScene"), "SCENE", true) end

	self.rightRail = self:Add("EditablePanel")
	self.rightRail:Dock(RIGHT)
	self.rightRail:DockPadding(0, gc.Scale(RAIL_HEAD), 0, 0)
	self.rightRail.Paint = function(_, w, h) self:PaintRail(w, h, L("eventInspector"), "INSPECTOR", false) end

	self.viewport = self:Add("ixEventViewport")
	self.viewport:Dock(FILL)
	self.viewport:SetEditor(self)

	self:BuildCmdbar()
	self:BuildLeftRail()
	self:BuildRightRail()
	self:BuildDock()
end

function PANEL:PerformLayout(w, h)
	if (!IsValid(self.cmdbar)) then return end
	self.cmdbar:SetTall(gc.Scale(CMDBAR_H))
	self.status:SetTall(gc.Scale(STATUS_H))
	self.ptBar:SetTall(gc.Scale(PTBAR_H))
	self.dock:SetTall(self.expanded and gc.Scale(DOCK_MAX) or gc.Scale(DOCK_MIN))
	self.leftRail:SetWide(gc.Scale(RAIL_L))
	self.rightRail:SetWide(gc.Scale(RAIL_R))
end

function PANEL:Paint(w, h) end

function PANEL:MakeButton(parent, text, style, accent, onClick)
	local b = parent:Add("ixEventBtn")
	b:SetButtonStyle(style or "outline")
	b:SetActiveText(text)

	if (accent) then
		b:SetAccent(accent)
	end

	b:SetTextSizeRef(15)
	b.DoClick = onClick
	b:SizeToContents()

	return b
end

function PANEL:CmdCell(wide, paint)
	local c = self.cmdbar:Add("EditablePanel")
	c:Dock(LEFT)
	c:SetWide(gc.Scale(wide))
	c.Paint = paint

	return c
end

function PANEL:BuildCmdbar()
	self.cmdbar:DockPadding(gc.Scale(18), 0, gc.Scale(14), 0)

	self:CmdCell(150, function(_, w, h)
		gc.DrawText(
			L("gcLogColText"),
			gc.GetFont("disp", 27),
			0,
			h * 0.40,
			gc.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		gc.DrawText(
			"EVENT · SET-PIECE EDITOR",
			gc.GetFont("aur", 10),
			gc.Scale(2),
			h * 0.74,
			gc.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end)

	self:CmdCell(230, function(_, w, h)
		local ev = self.eventDef
		if (!ev) then return end

		gc.DrawText(
			UI().Ellipsize(tostring(ev.name or ev.id or "—"), gc.GetFont("val", 20), w),
			gc.GetFont("val", 20),
			0,
			h * 0.40,
			gc.colors.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		gc.DrawText(
			"MAP",
			gc.GetFont("label", 11),
			0,
			h * 0.72,
			gc.colors.cyan,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
		gc.DrawText(
			(ev.map and ev.map != "") and ev.map or "*",
			gc.GetFont("cond", 12),
			gc.Scale(32),
			h * 0.72,
			gc.colors.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end)

	self:CmdCell(96, function(_, w, h)
		local d = self:IsDirty()
		gc.DrawText(
			d and L("eventUnsaved") or L("eventSaved"),
			gc.GetFont("label", 12),
			0,
			h * 0.5,
			d and gc.colors.amber or gc.colors.green,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end)

	self.toolPalette = self.cmdbar:Add("ixEventToolPalette")
	self.toolPalette:Dock(LEFT)
	self.toolPalette:DockMargin(gc.Scale(8), gc.Scale(12), 0, gc.Scale(12))
	self.toolPalette:SetEditor(self)

	local function ActBtn(text, style, accent, fn)
		local b = self:MakeButton(self.cmdbar, text, style, accent, fn)
		b:Dock(RIGHT)
		b:DockMargin(gc.Scale(4), gc.Scale(12), 0, gc.Scale(12))

		return b
	end

	self.btnClose = ActBtn(L("codexClose"), "outline", gc.colors.red, function() self:TryClose() end)
	self.btnTest = ActBtn(L("eventTest"), "solid", gc.colors.green, function() self:PlayTest() end)
	self.btnExport = ActBtn(L("eventExport"), "outline", gc.colors.cyan, function() self:Export() end)
	self.btnSave = ActBtn(L("codexSave"), "solid", gc.colors.green, function() self:Save() end)
	self.btnValidate = ActBtn(L("dlgbValidate"), "outline", gc.colors.amber, function() self:Validate() end)
	self.btnNew = ActBtn(L("eventEvent2"), "outline", gc.colors.green, function() self:NewEvent() end)
	self.btnEvents = ActBtn(L("eventEvents"), "outline", gc.colors.cyan, function() self:OpenEventMenu() end)
end

function PANEL:PaintCmdbar(w, h)
	local t = math.max(2, gc.Scale(3))
	surface.SetDrawColor(gc.WithAlpha(gc.colors.surfaceBot, 235))
	surface.DrawRect(0, 0, w, h)
	gc.DrawGradient(0, 0, w, h, gc.WithAlpha(gc.colors.surfaceTop, 245))

	surface.SetDrawColor(gc.colors.red)
	surface.DrawRect(0, h - t, w, t)
	gc.DrawHazardStripes(0, h - t, w, t, gc.WithAlpha(gc.colors.surfaceBot, 128))
end

function PANEL:BuildLeftRail()
	local band = self.leftRail:Add("EditablePanel")
	band:Dock(TOP)
	band:SetTall(gc.Scale(52))
	band:DockPadding(gc.Scale(40), gc.Scale(6), gc.Scale(12), gc.Scale(8))
	band.Paint = function(_, w, h)
		surface.SetDrawColor(gc.WithAlpha(gc.colors.red, 8))
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(gc.colors.redLine)
		surface.DrawRect(0, h - math.max(1, gc.Scale(1)), w, math.max(1, gc.Scale(1)))

		local r = gc.Scale(7)
		local cx, cy = gc.Scale(20), h * 0.5 - gc.Scale(2)
		gc.DrawRing(cx, cy, r, math.max(1, gc.Scale(2)), gc.colors.redMid)
		draw.NoTexture()
		surface.SetDrawColor(gc.colors.redMid)
		surface.DrawTexturedRectRotated(
			cx + r + gc.Scale(2),
			cy + r + gc.Scale(1),
			gc.Scale(8),
			math.max(1, gc.Scale(2)),
			45
		)
	end

	self.search = band:Add("ixEventField")
	self.search:Dock(FILL)
	self.search:Setup(L("gcSearchLbl"), "", {
		placeholder = L("eventSearchEntity"),
		onSet = function(v)
			self.sceneFilter = string.lower(string.Trim(v or ""))
			self:RefreshScene()
		end
	})

	local foot = self.leftRail:Add("EditablePanel")
	foot:Dock(BOTTOM)
	foot:SetTall(gc.Scale(48))
	foot:DockPadding(gc.Scale(12), gc.Scale(7), gc.Scale(12), gc.Scale(7))
	foot.Paint = function(_, w, h)
		surface.SetDrawColor(gc.colors.redLine)
		surface.DrawRect(0, 0, w, math.max(1, gc.Scale(2)))
	end
	self.footRow = foot
	self.footProp = self:MakeButton(foot, L("eventProp"), "outline", gc.colors.txDim, function()
		self:BeginPlace("prop", "prop_physics")
	end)
	self.footBot = self:MakeButton(foot, "+ NEXTBOT", "outline", gc.colors.green, function()
		self:BeginPlace("nextbot", (self.nextbotClasses and self.nextbotClasses[1]) or "nb_darver_boy")
	end)
	self.footMarker = self:MakeButton(foot, L("eventMarker"), "outline", gc.colors.amber, function()
		self:BeginPlace("marker", "gc_nb_idlespot")
	end)
	self.footArea = self:MakeButton(foot, L("eventZone"), "outline", UI().hot, function() self:SetTool("area") end)

	for _, b in ipairs({self.footProp, self.footBot, self.footMarker, self.footArea}) do
		b:Dock(LEFT)
		b:DockMargin(0, 0, gc.Scale(6), 0)
	end

	self.list = self.leftRail:Add("ixGratuaScroll")
	self.list:Dock(FILL)
	self.list:DockMargin(0, gc.Scale(4), 0, 0)
end

function PANEL:PaintRail(w, h, title, aur, bLeft)
	surface.SetDrawColor(gc.WithAlpha(gc.colors.surface, 218))
	surface.DrawRect(0, 0, w, h)
	gc.DrawGradient(0, 0, w, h, gc.WithAlpha(gc.colors.surfaceTop, 120))

	local head = gc.Scale(RAIL_HEAD)
	local rule = math.max(1, gc.Scale(2))
	surface.SetDrawColor(gc.colors.red)
	surface.DrawRect(0, head - rule, w, rule)

	local cy = head * 0.5
	gc.DrawText(
		title,
		gc.GetFont("disp", 26),
		gc.Scale(18),
		cy - gc.Scale(3),
		gc.colors.red,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	gc.DrawText(
		aur,
		gc.GetFont("aur", 10),
		w - gc.Scale(16),
		cy,
		gc.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)

	local edge = math.max(2, gc.Scale(3))
	surface.SetDrawColor(gc.colors.red)
	surface.DrawRect(bLeft and (w - edge) or 0, 0, edge, h)
end

function PANEL:BuildRightRail()
	self.inspector = self.rightRail:Add("ixEventInspector")
	self.inspector:Dock(FILL)
	self.inspector.editor = self
end

function PANEL:BuildDock()
	self.dockHead = self.dock:Add("EditablePanel")
	self.dockHead:Dock(TOP)
	self.dockHead:SetTall(gc.Scale(46))
	self.dockHead:SetCursor("hand")
	self.dockHead.Paint = function(_, w, h) self:PaintDockHead(w, h) end
	self.dockHead.OnMousePressed = function() self:ToggleDock() end

	self.dockRail = self.dock:Add("EditablePanel")
	self.dockRail:Dock(FILL)
	self.dockRail:DockPadding(gc.Scale(16), gc.Scale(12), gc.Scale(16), gc.Scale(12))

	self.graph = self.dock:Add("ixEventGraph")
	self.graph:Dock(FILL)
	self.graph:SetVisible(false)
	self.graph.editor = self
	self.graph.OnNodeSelected = function(_, id) self:SelectNode(id) end
end

function PANEL:ToggleDock()
	self.expanded = !self.expanded
	self.graph:SetVisible(self.expanded)
	self.dockRail:SetVisible(!self.expanded)

	if (self.expanded and self.def) then
		self.graph:SetGraph(self.def)

		if (self.selNode) then
			self.graph:SelectNode(self.selNode)
		end
	else
		self:RefreshRail()
	end

	self:InvalidateLayout()
end

function PANEL:PaintDock(w, h)
	surface.SetDrawColor(gc.WithAlpha(gc.colors.surfaceBot, 250))
	surface.DrawRect(0, 0, w, h)
	gc.DrawGradient(0, 0, w, h, gc.WithAlpha(gc.colors.surfaceTop, 150))

	local t = math.max(2, gc.Scale(3))
	surface.SetDrawColor(gc.colors.red)
	surface.DrawRect(0, 0, w, t)
	gc.DrawHazardStripes(0, t, w, t, gc.WithAlpha(gc.colors.red, 96))
end

function PANEL:PaintDockHead(w, h)
	surface.SetDrawColor(gc.colors.redLine)
	surface.DrawRect(0, h - gc.Scale(2), w, gc.Scale(2))

	local cy = h * 0.5
	gc.DrawText(
		self.expanded and "▾" or "▸",
		gc.GetFont("disp", 16),
		gc.Scale(16),
		cy,
		gc.colors.red,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	gc.DrawText(
		L("eventGraph"),
		gc.GetFont("disp", 22),
		gc.Scale(38),
		cy,
		gc.colors.red,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	gc.DrawText(
		"EVENT LOGIC",
		gc.GetFont("aur", 10),
		gc.Scale(120),
		cy,
		gc.WithAlpha(gc.colors.redMid, 180),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	gc.DrawText(
		self.expanded and L("eventTabCollapse") or L("eventTabExpand"),
		gc.GetFont("cond", 12),
		gc.Scale(210),
		cy,
		gc.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	local n = self.def and table.Count(self.def.nodes) or 0
	gc.DrawText(
		L("eventNodesS", n),
		gc.GetFont("cond", 13),
		w - gc.Scale(20),
		cy,
		gc.colors.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)

	gc.DrawText(
		self.expanded and L("eventExpandedGraph") or L("eventCollapsedChain"),
		gc.GetFont("cond", 12),
		w - gc.Scale(120),
		cy,
		gc.colors.txDim,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_CENTER
	)
end

function PANEL:RefreshRail()
	if (!IsValid(self.dockRail)) then return end
	self.dockRail:Clear()
	if (!self.def) then return end

	local ids = UI().SortedKeys(self.def.nodes)
	for i, id in ipairs(ids) do
		local node = self.def.nodes[id]
		local kind = node.kind or node.type
		local accent = UI().NodeColor(kind)
		local title = UI().KindTitle(kind)

		local chip = self.dockRail:Add("EditablePanel")
		chip:Dock(LEFT)
		chip:DockMargin(0, 0, gc.Scale(6), 0)
		chip:SetCursor("hand")
		chip:SetMouseInputEnabled(true)

		local tf = gc.GetFont("label", 13)
		local sf = gc.GetFont("cond", 10)
		surface.SetFont(tf)
		local tw = surface.GetTextSize(title)
		surface.SetFont(sf)
		local sw = surface.GetTextSize(id)
		chip:SetWide(gc.Scale(40) + math.max(tw, sw) + gc.Scale(14))

		chip.Paint = function(pnl, w, h)
			pnl.hoverFrac = gc.Approach(pnl.hoverFrac, pnl:IsHovered() and 1 or 0)
			local notch = gc.Notch(gc.Scale(9), "tr")
			gc.DrawSurfacePanel(0, 0, w, h, {
				notch = notch,
				border = gc.WithAlpha(accent, 77),
				hot = pnl.hoverFrac,
				sel = self.selNode == id and 1 or 0,
				selColor = accent,
				glow = 10
			})

			local bs = gc.Scale(22)
			gc.DrawNotchedRect(gc.Scale(8), h * 0.5 - bs * 0.5, bs, bs, accent, gc.Notch(gc.Scale(6), "all"))
			gc.DrawText(
				tostring(i),
				gc.GetFont("disp", 12),
				gc.Scale(8) + bs * 0.5,
				h * 0.5,
				gc.colors.ink,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)

			gc.DrawText(title, tf, gc.Scale(36), h * 0.36, gc.colors.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

			gc.DrawText(id, sf, gc.Scale(36), h * 0.70, gc.colors.txFaint, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		end
		chip.OnMousePressed = function(_, code)
			if (code != MOUSE_LEFT) then return end

			if (!self.expanded) then
				self:ToggleDock()
			end

			self:SelectNode(id)
		end

		if (i < #ids) then
			local arrow = self.dockRail:Add("EditablePanel")
			arrow:Dock(LEFT)
			arrow:SetWide(gc.Scale(18))
			arrow:SetMouseInputEnabled(false)
			arrow.Paint = function(_, w, h)
				gc.DrawText(
					"→",
					gc.GetFont("disp", 15),
					w * 0.5,
					h * 0.5,
					gc.colors.redDim,
					TEXT_ALIGN_CENTER,
					TEXT_ALIGN_CENTER
				)
			end
			arrow:DockMargin(0, 0, gc.Scale(6), 0)
		end
	end
end

function PANEL:PaintStatus(w, h)
	surface.SetDrawColor(gc.WithAlpha(gc.colors.surfaceBot, 250))
	surface.DrawRect(0, 0, w, h)
	gc.DrawGradient(0, 0, w, h, gc.WithAlpha(gc.colors.surfaceTop, 170))
	surface.SetDrawColor(gc.colors.redLine)
	surface.DrawRect(0, 0, w, gc.Scale(2))

	local f = gc.GetFont("cond", 13)
	local lbl = gc.GetFont("label", 12)
	local cy = h * 0.5
	local pad = gc.Scale(16)
	local gap = gc.Scale(8)

	local x = pad
	local function Cell(label, value, valCol, maxValW)
		gc.DrawText(label, lbl, x, cy, gc.colors.red, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		x = x + UI().TextWidth(lbl, label) + gap
		local vt = maxValW and UI().Ellipsize(value, f, maxValW) or value
		gc.DrawText(vt, f, x, cy, valCol or gc.colors.tx, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
		x = x + UI().TextWidth(f, vt) + math.floor(pad * 1.4)
	end

	Cell(
		L("storyAdminPhaseDecision"),
		tostring(self.selEntity or self.selNode or "—"),
		gc.colors.tx,
		gc.Scale(150)
	)

	local posStr = "—"
	if (self.selEntity) then
		local e = self:FindEntity(self.selEntity)
		if (e and istable(e.pos)) then
			local p = e.pos
			posStr = math.Round(p.x or p[1] or 0).." · "..math.Round(p.y or p[2] or 0).." · "
				..math.Round(p.z or p[3] or 0)
		end
	end

	Cell("POS", posStr, gc.colors.tx)
	Cell(L("eventGrid"), "32u", gc.colors.cyan)

	local n = self.issueCount or 0
	self._validX, self._validW = x, gc.Scale(170)

	local mx, my = self.status:CursorPos()
	if (mx >= x and mx <= x + self._validW and my >= 0 and my <= h) then
		surface.SetDrawColor(gc.WithAlpha(gc.colors.red, 15))
		surface.DrawRect(x - gc.Scale(8), 0, self._validW + gc.Scale(8), h)
	end

	local col = n > 0 and gc.colors.red or gc.colors.green
	local d = math.max(3, gc.Scale(9))
	local pulse = n > 0 and (0.6 + 0.4 * math.sin(CurTime() * 4)) or 1
	draw.NoTexture()
	surface.SetDrawColor(gc.WithAlpha(col, 255 * pulse))
	surface.DrawTexturedRectRotated(x + d * 0.5, cy, d, d, 45)
	gc.DrawText(
		n > 0 and (L("eventSRemarks", n)) or L("eventCheckOk"),
		lbl,
		x + d + gap,
		cy,
		col,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	local hintF = gc.GetFont("cond", 12)
	local hint = L("eventTabGraphQET")
	if (w - pad - UI().TextWidth(hintF, hint) > x + self._validW + pad) then
		gc.DrawText(hint, hintF, w - pad, cy, gc.colors.txFaint, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
	end
end

function PANEL:PaintPtBar(w, h)
	surface.SetDrawColor(gc.WithAlpha(gc.colors.surfaceBot, 250))
	surface.DrawRect(0, 0, w, h)
	gc.DrawGradient(0, 0, w, h, gc.WithAlpha(gc.colors.greenGhost, 200))

	local t = math.max(2, gc.Scale(3))
	surface.SetDrawColor(gc.colors.green)
	surface.DrawRect(0, 0, w, t)
	gc.DrawHazardStripes(0, t, w, t, gc.WithAlpha(gc.colors.green, 96))

	gc.DrawText(
		L("eventTest2"),
		gc.GetFont("disp", 22),
		gc.Scale(24),
		h * 0.5,
		gc.colors.green,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	local elapsed = self.testStart and math.max(0, math.floor(CurTime() - self.testStart)) or 0
	gc.DrawText(
		string.format("%02d:%02d", math.floor(elapsed / 60), elapsed % 60),
		gc.GetFont("disp", 24),
		gc.Scale(150),
		h * 0.5,
		gc.colors.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	gc.DrawText(
		"ELAPSED",
		gc.GetFont("cond", 10),
		gc.Scale(150),
		h * 0.78,
		gc.colors.txFaint,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	gc.DrawText(
		L("eventEventRunningTestToStop"),
		gc.GetFont("cond", 13),
		gc.Scale(260),
		h * 0.5,
		gc.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

function PANEL:SetData(payload)
	payload = payload or {}
	ix.event.clientNodeSchema = payload.nodeSchema or {}
	self.doorTargets = payload.doorTargets or {}
	self.escortTags = payload.escortTags or {}
	self.nextbotClasses = payload.nextbotClasses or {}
	self.nbModels = payload.nextbotModels or {}
	self.factions = payload.factions or {}

	self.events = {}
	self.defs = {}

	for id, def in pairs(payload.defs or {}) do
		self:CacheEvent(id, def)
	end

	self:ClearEventSelection()
end

function PANEL:CacheEvent(id, def)
	def.id = id
	def.graph = def.graph or {nodes = {}}
	def.graph.nodes = def.graph.nodes or {}
	def.placedEntities = def.placedEntities or {}
	ix.event.NormalizeZones(def)
	self.events[id] = def
	self.defs[id] = def.graph
end

function PANEL:ClearEventSelection()
	self.currentID, self.eventDef, self.def = nil, nil, nil
	self.selEntity, self.selNode, self.selType, self.selZone = nil, nil, nil, nil
	self.areaDraft, self.posPick = nil, nil
	self.tool = "select"
	self.inspector.eventDef, self.inspector.def = nil, nil
	self.graph:SetGraph(nil)
	self:RefreshScene()
	self:RefreshRail()
	self.inspector:ShowDefinition()
end

function PANEL:SelectEvent(id)
	local ev = self.events and self.events[id]
	if (!ev) then return end

	if (self.testing and self.currentID != id) then
		self:PlayTest()
	end

	self.currentID = id
	self.eventDef = ev
	self.def = self.defs[id]
	self.selEntity, self.selNode, self.selType = nil, nil, nil
	self.selZone = nil
	self.areaDraft = nil
	self.inspector.eventDef = ev
	self.inspector.def = self.def
	self:InitHistory(id)

	if (self.expanded) then
		self.graph:SetGraph(self.def)
	end

	self:RefreshScene()
	self:RefreshRail()
	self.inspector:ShowDefinition()
end

function PANEL:InitHistory(id)
	self.history = self.history or {}
	self.history[id] = self.history[id] or {
		states = {table.Copy(self.events[id] or {})},
		idx = 1,
		last = 0
	}
end

function PANEL:RecordEdit(bForce)
	local h = self.history and self.history[self.currentID]
	if (!h or !self.eventDef) then return end

	local now = CurTime()
	if (!bForce and now - h.last < 0.5 and h.idx == #h.states) then
		h.states[h.idx] = table.Copy(self.eventDef)
	else
		for i = #h.states, h.idx + 1, -1 do
			h.states[i] = nil
		end

		h.states[#h.states + 1] = table.Copy(self.eventDef)
		h.idx = #h.states

		if (#h.states > 60) then
			table.remove(h.states, 1)
			h.idx = h.idx - 1
		end
	end

	h.last = now
end

function PANEL:RestoreState(state)
	local id = self.currentID
	if (!id or !istable(state)) then return end

	state.graph = state.graph or {nodes = {}}
	self.events[id] = state
	self.eventDef = state
	self.def = state.graph
	self.defs[id] = state.graph
	self.dirty[id] = true
	self.inspector.eventDef = state
	self.inspector.def = state.graph

	if (self.expanded) then
		self.graph:SetGraph(state.graph)
	end

	self:RefreshScene()
	self:RefreshRail()

	if (self.selNode and state.graph.nodes[self.selNode]) then
		self.inspector:SetNode(state.graph, self.selNode)
	elseif (self.selEntity and self:FindEntity(self.selEntity)) then
		self.inspector:SetEntity(state, self.selEntity)
	elseif (self.selType == "area" and self.selZone and self:FindZone(self.selZone)) then
		self.inspector:SetArea(state, self.selZone)
	else
		self.selEntity, self.selNode, self.selType = nil, nil, nil
		self.inspector:ShowDefinition()
	end
end

function PANEL:CurrentEvent()
	local ev = self.events and self.events[self.currentID]
	if (!ev) then return end
	ev.graph = self.def

	return ev
end

function PANEL:SelectedNode()
	return self.selNode and self.def and self.def.nodes and self.def.nodes[self.selNode]
end

function PANEL:SelectNode(id)
	self.selType = id and "node" or nil
	self.selNode = id
	self.selEntity = nil

	if (id) then
		self.inspector:SetNode(self.def, id)
	else
		self.inspector:ShowDefinition()
	end

	if (id and self.expanded and IsValid(self.graph) and self.graph.selected != id) then
		self.graph:SelectNode(id)
	end

	self:RefreshRail()
	self:RefreshScene()
end

function PANEL:SelectEntity(id)
	if (!id) then
		self.selEntity, self.selType = nil, nil
		self.inspector:ShowDefinition()
		self:RefreshScene()

		return
	end

	self.selType, self.selEntity, self.selNode = "entity", id, nil
	self:ClearGraphSelection()
	self.inspector:SetEntity(self.eventDef, id)
	self:RefreshScene()
end

function PANEL:Zones()
	return self.eventDef and ix.event.NormalizeZones(self.eventDef) or {}
end

function PANEL:FindZone(zoneId)
	for _, z in ipairs(self:Zones()) do
		if (z.id == zoneId) then return z end
	end
end

function PANEL:SelectArea(zoneId)
	local zones = self:Zones()
	zoneId = zoneId or (self.selZone and self:FindZone(self.selZone) and self.selZone) or (zones[1] and zones[1].id)
	if (!zoneId) then return end

	self.selType, self.selEntity, self.selNode = "area", nil, nil
	self.selZone = zoneId
	self:ClearGraphSelection()
	self.inspector:SetArea(self.eventDef, zoneId)
	self:RefreshScene()
end

function PANEL:DeleteZone(zoneId)
	local zones = self:Zones()

	for i = #zones, 1, -1 do
		if (zones[i].id == zoneId) then
			table.remove(zones, i)
		end
	end

	if (self.selZone == zoneId) then
		self.selZone = nil

		if (self.selType == "area") then
			self:SelectArea()
		end
	end

	if (self.selType == "area" and #zones == 0) then
		self.selType = nil
		self.inspector:ShowDefinition()
	end

	self:MarkDirty(true)
	self:RefreshScene()
end

function PANEL:ClearGraphSelection()
	if (IsValid(self.graph)) then
		self.graph.selected = nil
		self.graph.selectedSet = {}
	end
end

function PANEL:OnNodeSelected(id) self:SelectNode(id) end

function PANEL:FocusNode(id)
	if (!self.def or !self.def.nodes[id]) then return end

	if (!self.expanded) then
		self:ToggleDock()
	end

	self.graph:SelectNode(id)
	self.graph:CenterOn(id)
end

local DEFAULT_PARAMS = {
	prop = function() return {model = "models/props_junk/wood_crate001a.mdl"} end,
	nextbot = function() return {faction = "friendly", health = 100} end,
	npc = function() return {} end,
	sent = function() return {} end,
	maplogic = function() return {} end,
	marker = function() return {slotType = "guard"} end
}

function PANEL:PlaceAt(pos)
	local ev = self.eventDef
	if (!ev) then return end
	ev.placedEntities = ev.placedEntities or {}
	local kind = self.placeKind or "prop"
	local id = kind.."_"..(#ev.placedEntities + 1)

	while (self:FindEntity(id)) do
		id = kind.."_"..math.random(1000, 9999)
	end

	ev.placedEntities[#ev.placedEntities + 1] = {
		id = id,
		kind = kind,
		class = self.placeClass or "prop_physics",
		pos = {x = pos.x, y = pos.y, z = pos.z},
		ang = {p = 0, y = 0, r = 0},
		params = (DEFAULT_PARAMS[kind] or DEFAULT_PARAMS.prop)()
	}
	self:MarkDirty(true)
	self:SelectEntity(id)
	self:SetTool("select")
end

function PANEL:StartPosPick(apply)
	self.posPick = apply
	self:SetTool("select")

	if (IsValid(self.viewport)) then
		surface.PlaySound("ui/buttonrollover.wav")
	end
end

function PANEL:DoPosPick(pos)
	local apply = self.posPick
	self.posPick = nil
	if (!apply or !pos) then return end

	apply(pos)
	self:MarkDirty(true)
	self:RefreshScene()

	if (IsValid(self.inspector) and self.inspector.OnRebuild) then
		self.inspector:OnRebuild()
	end

	surface.PlaySound("buttons/button14.wav")
end

function PANEL:FindEntity(id)
	if (!self.eventDef or !istable(self.eventDef.placedEntities)) then return end

	for _, e in ipairs(self.eventDef.placedEntities) do
		if (e.id == id) then return e end
	end
end

function PANEL:DeleteEntity(id)
	local list = self.eventDef and self.eventDef.placedEntities
	if (!istable(list)) then return end

	for i = #list, 1, -1 do
		if (list[i].id == id) then
			table.remove(list, i)
		end
	end

	if (self.def and istable(self.def.nodes)) then
		for _, node in pairs(self.def.nodes) do
			if (istable(node.refs)) then
				for r = #node.refs, 1, -1 do
					if (node.refs[r] == id) then
						table.remove(node.refs, r)
					end
				end
			end
		end
	end

	if (self.selEntity == id) then
		self.selEntity = nil
		self.inspector:ShowDefinition()
	end

	self:MarkDirty(true)
	self:RefreshScene()
end

function PANEL:StartAreaDraw()
	self.areaDraft = {regionVerts = {}, zMin = 0, zMax = 160}
end

function PANEL:AreaPoint(pos)
	if (!self.areaDraft) then
		self:StartAreaDraw()
	end

	if (#self.areaDraft.regionVerts == 0) then
		self.areaDraft.zMin = math.floor(pos.z)
		self.areaDraft.zMax = self.areaDraft.zMin + 160
	end

	self.areaDraft.regionVerts[#self.areaDraft.regionVerts + 1] = {x = pos.x, y = pos.y}
end

function PANEL:StartAreaRedraw(zoneId)
	self.redrawZone = zoneId
	self:SetTool("area")
end

function PANEL:AreaClose()
	local draft = self.areaDraft
	if (!draft or #draft.regionVerts < 3) then
		self:SetTool("select")

		return
	end

	local zones = self:Zones()
	local target = self.redrawZone and self:FindZone(self.redrawZone)

	if (target) then
		target.regionVerts = draft.regionVerts
		target.zMin, target.zMax = draft.zMin, draft.zMax
	else
		local taken = {}

		for _, z in ipairs(zones) do
			taken[z.id] = true
		end

		local id = "zone_"..(#zones + 1)

		while (taken[id]) do
			id = "zone_"..math.random(1000, 9999)
		end

		target = {
			id = id,
			name = L("eventZoneS2", (#zones + 1)),
			shape = "poly",
			regionVerts = draft.regionVerts,
			zMin = draft.zMin,
			zMax = draft.zMax
		}
		zones[#zones + 1] = target
	end

	local selId = target.id
	self.areaDraft = nil
	self.redrawZone = nil
	self.tool = "select"
	self:MarkDirty(true)
	self:SelectArea(selId)
end

function PANEL:SetTool(t)
	if (t != "area") then
		self.areaDraft = nil
		self.redrawZone = nil
	end

	self.tool = t

	if (t == "area") then
		self:StartAreaDraw()
	end
end

function PANEL:BeginPlace(kind, class)
	self.placeKind, self.placeClass = kind, class
	self:SetTool("place")
end

function PANEL:AssignNums()
	local ev = self.eventDef
	if (!ev or !self.def) then return end

	for _, e in ipairs(ev.placedEntities or {}) do
		e.num = nil
	end

	for _, node in pairs(self.def.nodes) do
		node._badgeNum = nil
	end

	local n, seen, visited = 0, {}, {}
	local function Number(rid)
		if (seen[rid]) then return end

		seen[rid] = true
		n = n + 1

		local e = self:FindEntity(rid)
		if (e) then
			e.num = n
		end
	end

	local function BadgeFor(node)
		local first = istable(node.refs) and node.refs[1]
		local e = first and self:FindEntity(first)

		return e and e.num
	end

	local queue, head = {self.def.start}, 1

	while (queue[head]) do
		local id = queue[head]
		head = head + 1

		local node = self.def.nodes[id]
		if (node and !visited[id]) then
			visited[id] = true

			if (istable(node.refs)) then
				for _, rid in ipairs(node.refs) do
					Number(rid)
				end
			end

			node._badgeNum = BadgeFor(node)

			for _, nx in ipairs(self:NodeNexts(node)) do
				if (self.def.nodes[nx] and !visited[nx]) then
					queue[#queue + 1] = nx
				end
			end
		end
	end
end

function PANEL:RefreshScene()
	self:AssignNums()
	local ev = self:CurrentEvent()
	local issues = ev and ix.event:GetIssues(ev)
	self.issueCount = istable(issues) and #issues or 0

	if (UI().RefreshScene) then
		UI().RefreshScene(self)
	end
end

function PANEL:OpenAddMenu()
	if (!self.def) then return end

	local schema = ix.event.clientNodeSchema or {}
	local order = {
		"spawnEntities",
		"wave",
		"despawn",
		"mapIO",
		"doorControl",
		"wait",
		"waitForSignal",
		"waitForCleared",
		"escort",
		"branch",
		"setVar",
		"kickPlayers",
		"music",
		"particle",
		"sound",
		"fireHook",
		"onStop",
		"end"
	}
	local listed = {}

	for _, kind in ipairs(order) do
		listed[kind] = true
	end

	for _, kind in ipairs(UI().SortedKeys(schema)) do
		if (!listed[kind] and kind != "start") then
			order[#order + 1] = kind
		end
	end

	local wx, wy = self.graph:ToWorldCursor()
	local items = {}
	local stopID, duplicateStop = ix.event.FindStopNode(self.def)

	for _, kind in ipairs(order) do
		if (schema[kind] and (kind != "onStop" or !(stopID or duplicateStop))) then
			items[#items + 1] = {
				text = "+ "..UI().KindTitle(kind),
				accent = UI().NodeColor(kind),
				fn = function() self:AddNodeAt(kind, wx, wy) end
			}
		end
	end

	UI().Menu(gui.MouseX(), gui.MouseY(), items)
end

function PANEL:AddNodeAt(kind, wx, wy)
	if (!self.def) then return end
	if (kind == "onStop") then
		local stopID, duplicateStop = ix.event.FindStopNode(self.def)
		if (stopID or duplicateStop) then return end
	end

	local id = self:UniqueID(kind)
	local node = {kind = kind, x = math.Round(wx or 200), y = math.Round(wy or 200)}
	if (UI().IsBranching(kind)) then
		node.branch = {}
		node.conditions = {}
	end

	self.def.nodes[id] = node
	self.graph:AddNodePanel(id)
	self:SelectNode(id)
	self.graph:CenterOn(id)
	self:MarkDirty(true)
end

function PANEL:NodeNexts(n)
	local nexts = {}

	if (n.next) then
		nexts[#nexts + 1] = n.next
	end

	if (istable(n.branch)) then
		if (n.branch.t) then
			nexts[#nexts + 1] = n.branch.t
		end

		if (n.branch.f) then
			nexts[#nexts + 1] = n.branch.f
		end
	end

	return nexts
end

function PANEL:RemapEdges(oldID, newID)
	for _, n in pairs(self.def.nodes) do
		if (n.next == oldID) then
			n.next = newID
		end

		if (istable(n.branch)) then
			if (n.branch.t == oldID) then
				n.branch.t = newID
			end

			if (n.branch.f == oldID) then
				n.branch.f = newID
			end
		end
	end
end

function PANEL:Validate()
	local ev = self:CurrentEvent()
	if (!ev) then return end
	local issues = ix.event:GetIssues(ev)

	if (#issues == 0) then
		chat.AddText(gc.colors.green, L("eventEvent3"), color_white, L("eventCheckPassed"))

		return
	end

	local items = {}

	for _, iss in ipairs(issues) do
		local col = iss.level == "err" and gc.colors.red or gc.colors.amber
		local node = iss.node
		items[#items + 1] = {
			text = (iss.level == "err" and "✕ " or "⚠ ")..iss.msg,
			accent = col,
			fn = function()
				if (node) then
					self:FocusNode(node)
				end
			end
		}
	end
	UI().Menu(gui.MouseX(), gui.MouseY(), items)
end

function PANEL:Save()
	local ev = self:CurrentEvent()
	if (ev) then
		netstream.Start("ixEventEditorSave", self.currentID, ev)
	end
end

function PANEL:Export()
	local ev = self:CurrentEvent()
	if (!ev) then return end

	local copy = table.Copy(ev)

	for _, e in ipairs(copy.placedEntities or {}) do
		e.num = nil
	end

	for _, n in pairs((copy.graph and copy.graph.nodes) or {}) do
		n._badgeNum = nil
	end

	SetClipboardText(util.TableToJSON(copy, true))
	chat.AddText(gc.colors.cyan, L("eventEvent3"), color_white, L("eventEventJsonCopiedToThe"))
end

function PANEL:SetTesting(testing)
	self.testing = testing
	self.testStart = testing and CurTime() or nil
	self.status:SetVisible(!testing)
	self.ptBar:SetVisible(testing)
	self:InvalidateLayout()
end

function PANEL:PlayTest()
	local ev = self:CurrentEvent()
	if (!ev) then return end

	if (!self.testing) then
		local _, stopError = ix.event:GetIssues(ev)
		if (stopError) then
			self:Validate()
			return
		end
	end

	self:SetTesting(!self.testing)

	if (self.testing) then
		netstream.Start("ixEventEditorPlay", self.currentID, ev)
	else
		netstream.Start("ixEventEditorStop", self.currentID)
	end
end

function PANEL:NewEvent()
	UI().Prompt(L("eventNewEventId"), "", function(id)
		if (!IsValid(self) or !id or id == "") then return end
		self.pendingEventID = ix.event.NormalizeID(id)
		netstream.Start("ixEventEditorNew", id)
	end)
end

function PANEL:DeleteEvent()
	local id = self.currentID
	if (!id) then return end

	UI().Confirm(L("eventDeleteEventS", id), function()
		if (!IsValid(self)) then return end

		netstream.Start("ixEventEditorDelete", id)

		self.events[id] = nil
		self.defs[id] = nil
		self.dirty[id] = nil

		if (self.history) then
			self.history[id] = nil
		end

		if (self.currentID == id) then
			self:SetTesting(false)
			self:ClearEventSelection()
		end
	end)
end

function PANEL:OpenEventMenu()
	local items = {}
	for _, id in ipairs(UI().SortedKeys(self.events or {})) do
		items[#items + 1] = {
			text = (id == self.currentID and "● " or "")..id,
			fn = function() self:SelectEvent(id) end
		}
	end

	if (self.currentID) then
		items[#items + 1] = {
			text = L("eventRemoveCurrent"),
			accent = gc.colors.red,
			fn = function() self:DeleteEvent() end
		}
	elseif (#items == 0) then
		items[1] = {text = L("eventNewEventId"), fn = function() self:NewEvent() end}
	end
	UI().Menu(gui.MouseX(), gui.MouseY(), items)
end

local HOTKEYS = {
	KEY_TAB,
	KEY_Q,
	KEY_E,
	KEY_T,
	KEY_F,
	KEY_G,
	KEY_ESCAPE,
	KEY_DELETE,
	KEY_S,
	KEY_Z,
	KEY_Y,
	KEY_C,
	KEY_V
}

function PANEL:Think()
	local down = {}

	for _, k in ipairs(HOTKEYS) do
		down[k] = input.IsKeyDown(k)
	end

	self._down = self._down or {}
	local function Hit(k) return down[k] and !self._down[k] end

	local focused = vgui.GetKeyboardFocus()
	local typing = IsValid(focused) and focused != self and isfunction(focused.IsMultiline)
	local looking = IsValid(self.viewport) and self.viewport:Looking()
	local ctrl = input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)

	if (looking and typing and focused.KillFocus) then
		focused:KillFocus()
		typing = false
	end

	if (!typing) then
		if (Hit(KEY_TAB)) then
			self:ToggleDock()
		end

		if (Hit(KEY_ESCAPE)) then
			if (self.posPick) then
				self.posPick = nil
			elseif (self.tool == "area") then
				self:SetTool("select")
			else
				self:TryClose()
			end
		end

		if (Hit(KEY_DELETE)) then
			if (self.selEntity) then
				self:DeleteEntity(self.selEntity)
			elseif (self.selNode) then
				self:DeleteNode(self.selNode)
			elseif (self.selType == "area" and self.selZone) then
				self:DeleteZone(self.selZone)
			end
		end

		if (!looking) then
			if (Hit(KEY_Q)) then
				self:SetTool("select")
			end

			if (Hit(KEY_E)) then
				self:SetTool("place")
			end

			if (Hit(KEY_T)) then
				self:SetTool("area")
			end

			if (Hit(KEY_F)) then
				self:FocusCamOnSelection()
			end

			if (Hit(KEY_G)) then
				self:ResetSelAngles()
			end
		end

		if (ctrl) then
			if (Hit(KEY_S)) then
				self:Save()
			end

			if (Hit(KEY_C)) then
				self:CopySelection()
			end

			if (Hit(KEY_V)) then
				self:PasteSelection()
			end

			if (Hit(KEY_Z)) then
				if (input.IsKeyDown(KEY_LSHIFT)) then
					self:Redo()
				elseif (!self:UndoAreaPoint()) then
					self:Undo()
				end
			end

			if (Hit(KEY_Y)) then
				self:Redo()
			end
		end
	end

	self._down = down
end

function PANEL:UndoAreaPoint()
	local draft = self.tool == "area" and self.areaDraft
	if (!istable(draft) or #draft.regionVerts == 0) then return false end

	table.remove(draft.regionVerts)
	surface.PlaySound("buttons/button19.wav")

	return true
end

function PANEL:FocusCamOnSelection()
	local fc = IsValid(self.viewport) and self.viewport.fc
	if (!fc or !self.selEntity) then return end
	local e = self:FindEntity(self.selEntity)
	local p = e and e.pos
	if (!p) then return end
	fc.pos = Vector(p.x or p[1] or 0, p.y or p[2] or 0, p.z or p[3] or 0) - fc.ang:Forward() * 150
end

function PANEL:ResetSelAngles()
	local e = self.selEntity and self:FindEntity(self.selEntity)
	if (!e) then return end
	e.ang = {p = 0, y = 0, r = 0}
	self:MarkDirty(true)
	if (IsValid(self.inspector) and self.inspector.entityID == self.selEntity) then
		self.inspector:SetEntity(self.eventDef, self.selEntity)
	end

	surface.PlaySound("buttons/button14.wav")
end

function PANEL:CopySelection()
	if (self.selEntity) then
		local e = self:FindEntity(self.selEntity)
		if (e) then
			self.entityClipboard = table.Copy(e)
			ix.util.Notify(L("eventEntityCopied"))
		end
	elseif (self.selNode) then
		self:CopySelected()
		for i = #self.clipboard, 1, -1 do
			if (ix.event.NodeKind(self.clipboard[i].node) == "onStop") then
				table.remove(self.clipboard, i)
			end
		end

		if (#self.clipboard > 0) then
			ix.util.Notify(L("eventNodeCopied"))
		end
	end
end

function PANEL:PasteSelection()
	if (!self.eventDef) then return end

	if (self.selEntity or (self.entityClipboard and !self.selNode)) then
		local c = self.entityClipboard
		if (!c) then return end
		local ev = self.eventDef
		ev.placedEntities = ev.placedEntities or {}
		local copy = table.Copy(c)
		copy.num = nil
		copy.id = copy.kind.."_"..(#ev.placedEntities + 1)

		while (self:FindEntity(copy.id)) do
			copy.id = copy.kind.."_"..math.random(1000, 9999)
		end

		copy.pos = {
			x = (c.pos and (c.pos.x or c.pos[1]) or 0) + 40,
			y = (c.pos and (c.pos.y or c.pos[2]) or 0) + 40,
			z = (c.pos and (c.pos.z or c.pos[3]) or 0)
		}

		ev.placedEntities[#ev.placedEntities + 1] = copy
		self:MarkDirty(true)
		self:SelectEntity(copy.id)
		ix.util.Notify(L("eventEntityPasted"))
	else
		self:Paste()
		ix.util.Notify(L("eventNodePasted"))
	end
end

function PANEL:OnRemove()
	if (IsValid(self.viewport)) then
		self.viewport:Deactivate()
	end

	if (self.testing and self.currentID) then
		netstream.Start("ixEventEditorStop", self.currentID)
	end

	if (ix.gui.eventEditor == self) then
		ix.gui.eventEditor = nil
	end
end

vgui.Register("ixEventEditor", PANEL, "ixGratuaGraphEditor")

netstream.Hook("ixEventEditorOpen", function(payload)
	if (IsValid(ix.gui.eventEditor)) then
		ix.gui.eventEditor:Remove()
	end

	local ed = vgui.Create("ixEventEditor")
	ed:SetData(payload)

	if (IsValid(ed.viewport)) then
		ed.viewport:Activate()
	end
end)

netstream.Hook("ixEventEditorCreated", function(def)
	local ed = ix.gui.eventEditor
	if (!IsValid(ed) or !ed.events or !istable(def) or !isstring(def.id)) then return end

	local id = def.id
	if (!ed.events[id]) then
		ed:CacheEvent(id, def)
	end

	if (ed.pendingEventID == id) then
		ed.pendingEventID = nil
		ed:SelectEvent(id)
	end
end)

netstream.Hook("ixEventEditorNotify", function(text, bWarn)
	chat.AddText(
		bWarn and ix.gratua.colors.amber or ix.gratua.colors.green,
		L("eventEvent3"),
		color_white,
		tostring(text)
	)
end)

netstream.Hook("ixEventEditorSaved", function(id)
	local ed = ix.gui.eventEditor
	if (IsValid(ed) and ed.dirty) then
		ed.dirty[id] = nil
	end
end)
