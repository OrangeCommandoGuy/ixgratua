local GC = ix.gratua
local function ED() return ix.gratua.editor end

local NODE = {}

function NODE:Init()
	self:SetMouseInputEnabled(true)
	self:SetCursor("hand")
end

function NODE:Setup(graph, id)
	self.graph = graph
	self.nodeID = id
end

function NODE:GetNode()
	return self.graph and self.graph.def and self.graph.def.nodes[self.nodeID] or nil
end

function NODE:OpenContextMenu()
	if (!self.GetContextItems) then return end

	local items = self:GetContextItems()
	if (items and #items > 0) then
		ED().Menu(gui.MouseX(), gui.MouseY(), items)
	end
end

function NODE:OnMousePressed(code)
	if (code == MOUSE_RIGHT) then
		self.graph:SelectNode(self.nodeID)
		self:OpenContextMenu()
		return
	end

	if (code != MOUSE_LEFT) then return end

	local g = self.graph
	local n = self:GetNode()
	if (!n) then return end

	if (input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_LCONTROL)) then
		g:SelectNode(self.nodeID, true)
		return
	end

	if (g.selectedSet and g.selectedSet[self.nodeID] and g:CountSelected() > 1) then
		g.selected = self.nodeID
		if (g.OnNodeSelected) then
			g:OnNodeSelected(self.nodeID)
		end
	else
		g:SelectNode(self.nodeID)
	end

	local port = self:PortAtCursor()
	if (port) then
		g.connectFrom = self.nodeID
		g.connectOpt = isnumber(port) and port or nil
		self.connecting = true
		self:MouseCapture(true)
		return
	end

	local wx, wy = g:ToWorldCursor()
	self.dragOX = wx - (n.x or 0)
	self.dragOY = wy - (n.y or 0)
	self.dragging = true
	self.dragMoved = false
	self.pressX, self.pressY = gui.MousePos()

	self.groupDrag = nil
	if (g.selectedSet and g.selectedSet[self.nodeID] and g:CountSelected() > 1) then
		self.groupDrag = {
			sx = wx,
			sy = wy,
			origins = {}
		}

		for sid in pairs(g.selectedSet) do
			local sn = g.def.nodes[sid]
			if (sn) then
				self.groupDrag.origins[sid] = {
					x = sn.x or 0,
					y = sn.y or 0
				}
			end
		end
	end

	self:MouseCapture(true)
end

function NODE:FinishConnect()
	self.connecting = false
	self:MouseCapture(false)

	self.graph:ApplyConnect(self.graph.connectFrom, self.graph.connectOpt, self.graph:NodeAtCursor())
	self.graph.connectFrom = nil
	self.graph.connectOpt = nil
end

function NODE:OnMouseReleased()
	if (self.connecting) then
		self:FinishConnect()

		return
	end

	self.dragging = false
	self.groupDrag = nil
	self:MouseCapture(false)
end

function NODE:Think()
	if (self.connecting) then
		if (!input.IsMouseDown(MOUSE_LEFT)) then
			self:FinishConnect()
		end

		return
	end

	if (!self.dragging) then return end

	if (!input.IsMouseDown(MOUSE_LEFT)) then
		self:OnMouseReleased()

		return
	end

	if (!self.dragMoved) then
		local mx, my = gui.MousePos()
		if (math.abs(mx - (self.pressX or mx)) + math.abs(my - (self.pressY or my)) < GC.Scale(4)) then return end
		self.dragMoved = true

		if (IsValid(self.graph.editor)) then
			self.graph.editor:MarkDirty(true)
		end
	end

	local g = self.graph
	local snap = !input.IsKeyDown(KEY_LALT)

	if (self.groupDrag) then
		local wx, wy = g:ToWorldCursor()
		local dx, dy = wx - self.groupDrag.sx, wy - self.groupDrag.sy
		if (snap) then
			dx = math.Round(dx / 20) * 20
			dy = math.Round(dy / 20) * 20
		end

		for sid, o in pairs(self.groupDrag.origins) do
			local sn = g.def.nodes[sid]
			if (sn) then
				sn.x = o.x + dx
				sn.y = o.y + dy
			end
		end
	else
		local n = self:GetNode()
		if (!n) then return end

		local wx, wy = g:ToWorldCursor()
		local nx, ny = wx - (self.dragOX or 0), wy - (self.dragOY or 0)
		if (snap) then
			nx = math.Round(nx / 20) * 20
			ny = math.Round(ny / 20) * 20
		end

		n.x, n.y = nx, ny
	end

	if (IsValid(g.editor)) then
		g.editor:MarkDirty()
	end
end

function NODE:Paint(w, h)
	if (self.PaintCard) then
		self:PaintCard(w, h)
	end
end

function NODE:PaintCardShell(w, h, opts)
	opts = opts or {}
	local accent = opts.accent or GC.colors.red
	local notch = opts.notch or GC.Notch(math.max(2, h * 0.05), "trbl")
	local selected = self.graph and self.graph.selected == self.nodeID
	local multi = opts.multi
	if (multi == nil and self.graph) then
		multi = self.graph.selectedSet and self.graph.selectedSet[self.nodeID]
	end

	self.hoverFrac = GC.Approach(self.hoverFrac, self:IsHovered() and 1 or 0)
	self.selFrac = GC.Approach(self.selFrac, selected and 1 or 0, GC.PRESS_SPEED)

	local border = (multi and GC.colors.amber) or (opts.issue and GC.colors.hot) or opts.border or GC.WithAlpha(accent, 77)
	GC.DrawSurfacePanel(0, 0, w, h, {
		notch = notch,
		alpha = 242,
		border = border,
		borderT = GC.Scale(multi and 3 or 2),
		hot = self.hoverFrac,
		sel = self.selFrac,
		selColor = accent
	})

	if (opts.headerH and opts.headerH > 0) then
		GC.DrawGradient(0, 0, w, opts.headerH, GC.WithAlpha(accent, 26))
	end

	if (selected) then
		local b = math.max(4, h * 0.11)
		local t = math.max(1, GC.Scale(3))
		surface.SetDrawColor(accent)
		for _, c in ipairs({
			{0, 0, 1, 1},
			{w, 0, -1, 1},
			{0, h, 1, -1},
			{w, h, -1, -1}
		}) do
			surface.DrawRect(c[1] - (c[3] < 0 and t or 0), c[2] - (c[4] < 0 and t or 0), c[3] * b, t)
			surface.DrawRect(c[1] - (c[3] < 0 and t or 0), c[2] - (c[4] < 0 and t or 0), t, c[4] * b)
		end
	end
end

NODE.LOD_COMPACT = 0.55

function NODE:IsCompact()
	return (self.graph and self.graph.scale or 1) < NODE.LOD_COMPACT
end

function NODE:PaintCompactCard(w, h, accent, title, issue, pips)
	self:PaintCardShell(w, h, {
		accent = accent,
		issue = issue,
		notch = GC.Notch(math.max(2, h * 0.045), "trbl")
	})

	surface.SetDrawColor(accent)
	surface.DrawRect(0, 0, math.max(2, w * 0.035), h)

	local pad = w * 0.09
	local font = GC.GetFontExact("cond", h * 0.30)
	local avail = w - pad * 2

	if (issue) then
		local mark = GC.GetFontExact("cond", h * 0.26)
		GC.DrawText("⚠", mark, w - pad * 0.6, h * 0.5, GC.colors.hot, TEXT_ALIGN_RIGHT, TEXT_ALIGN_CENTER)
		avail = avail - GC.Scale(18)
	end

	local ED = ix.gratua.editor
	GC.DrawText(
		ED.Ellipsize(tostring(title or ""), font, avail),
		font,
		pad,
		h * 0.44,
		GC.colors.tx,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	if (pips and pips > 0) then
		local size = math.max(2, h * 0.055)
		local gap = size * 0.8
		for i = 1, math.min(pips, 8) do
			surface.SetDrawColor(accent)
			surface.DrawRect(pad + (i - 1) * (size + gap), h * 0.76, size, size)
		end
	end
end

function NODE:PaintInPort(w, h, color)
	local frac = (self.graph and self.graph.inPortFrac) or 0.18
	surface.SetDrawColor(color or GC.colors.tx)
	surface.DrawRect(-GC.Scale(3), h * frac - GC.Scale(3), GC.Scale(6), GC.Scale(6))
end

function NODE:OnMouseDoublePressed(code)
	if (code == MOUSE_LEFT and IsValid(self.graph)) then
		self.graph:CenterOn(self.nodeID)
	end
end

vgui.Register("ixGratuaGraphNode", NODE, "EditablePanel")

local PANEL = {}

PANEL.nodeClass = "ixGratuaGraphNode"
PANEL.nodeW = 280
PANEL.inPortFrac = 0.18

function PANEL:Init()
	self.nodePanels = {}
	self.tx, self.ty, self.scale = GC.ScaleW(140), GC.ScaleH(120), 0.9
	self.selected = nil
	self.selectedSet = {}
	self.connectFrom = nil
	self.connectOpt = nil

	self.minimap = self:Add("ixGratuaMinimap")
	self.minimap.graph = self
	self.minimap:SetZPos(100)
end

function PANEL:NodeW() return self.nodeW end
function PANEL:NodeHeight(n) return 112 end

function PANEL:CountSelected()
	local count = 0

	for _ in pairs(self.selectedSet or {}) do
		count = count + 1
	end

	return count
end

function PANEL:ToScreen(wx, wy) return wx * self.scale + self.tx, wy * self.scale + self.ty end
function PANEL:ToWorld(sx, sy) return (sx - self.tx) / self.scale, (sy - self.ty) / self.scale end

function PANEL:ToWorldCursor()
	local mx, my = self:ScreenToLocal(gui.MousePos())
	return self:ToWorld(mx, my)
end

function PANEL:SetGraph(def)
	self.def = def
	self.selected = nil
	self.selectedSet = {}
	self.connectFrom = nil
	self.connectOpt = nil

	for _, p in pairs(self.nodePanels) do
		if (IsValid(p)) then
			p:Remove()
		end
	end

	self.nodePanels = {}

	if (!def) then return end

	for id in pairs(def.nodes or {}) do
		self:AddNodePanel(id)
	end
end

function PANEL:AddNodePanel(id)
	local p = self:Add(self.nodeClass)
	p:Setup(self, id)
	self.nodePanels[id] = p

	return p
end

function PANEL:RemoveNodePanel(id)
	if (IsValid(self.nodePanels[id])) then
		self.nodePanels[id]:Remove()
	end

	self.nodePanels[id] = nil
end

function PANEL:SelectNode(id, bAdd)
	if (bAdd) then
		self.selectedSet = self.selectedSet or {}
		self.selectedSet[id] = !self.selectedSet[id] or nil
		self.selected = self.selectedSet[id] and id or next(self.selectedSet)
	else
		self.selectedSet = { [id] = true }
		self.selected = id
	end

	if (self.OnNodeSelected) then
		self:OnNodeSelected(self.selected)
	end
end

function PANEL:FinishBox()
	self.boxSelecting = false
	if (!self.boxStart) then return end

	local mx, my = self:ScreenToLocal(gui.MousePos())
	local lx, ly = math.min(self.boxStart[1], mx), math.min(self.boxStart[2], my)
	local hx, hy = math.max(self.boxStart[1], mx), math.max(self.boxStart[2], my)

	local set, first = {}, nil
	for id, p in pairs(self.nodePanels) do
		if (IsValid(p)) then
			local px, py = p:GetPos()
			local pw, ph = p:GetSize()
			if (px < hx and px + pw > lx and py < hy and py + ph > ly) then
				set[id] = true
				first = first or id
			end
		end
	end

	self.selectedSet = set
	self.selected = first
	if (self.OnNodeSelected) then
		self:OnNodeSelected(first)
	end
end

function PANEL:CenterOn(id)
	local n = self.def and self.def.nodes[id]
	if (!n) then return end

	local w, h = self:GetSize()
	if (w < 4) then
		w = ScrW() * 0.45
	end

	if (h < 4) then
		h = ScrH() * 0.6
	end

	self.tx = w * 0.5 - (n.x or 0) * self.scale - self:NodeW() * self.scale * 0.5
	self.ty = h * 0.42 - (n.y or 0) * self.scale
end

function PANEL:FitView()
	if (!self.def) then return end

	local minx, miny, maxx, maxy = math.huge, math.huge, -math.huge, -math.huge
	local any = false
	for _, n in pairs(self.def.nodes) do
		any = true
		local nx, ny = n.x or 0, n.y or 0
		minx = math.min(minx, nx)
		miny = math.min(miny, ny)
		maxx = math.max(maxx, nx + self:NodeW())
		maxy = math.max(maxy, ny + self:NodeHeight(n))
	end
	if (!any) then return end

	local w, h = self:GetSize()
	if (w < 4) then
		w = ScrW() * 0.45
	end

	if (h < 4) then
		h = ScrH() * 0.6
	end

	local cw, ch = maxx - minx, maxy - miny
	local pad = GC.Scale(90)
	self.scale = math.Clamp(math.min((w - pad) / cw, (h - pad) / ch), 0.3, 1.3)
	self.tx = w * 0.5 - (minx + cw * 0.5) * self.scale
	self.ty = h * 0.5 - (miny + ch * 0.5) * self.scale
end

function PANEL:OnMouseWheeled(delta)
	local mx, my = self:ScreenToLocal(gui.MousePos())
	local wx, wy = self:ToWorld(mx, my)
	self.scale = math.Clamp(self.scale * (delta > 0 and 1.12 or 1 / 1.12), 0.3, 2.2)
	self.tx = mx - wx * self.scale
	self.ty = my - wy * self.scale

	return true
end

function PANEL:OnMousePressed(code)
	if (code == MOUSE_RIGHT) then
		if (self.OpenCanvasMenu) then
			self:OpenCanvasMenu()
		end

		return
	end

	if (code != MOUSE_LEFT) then return end

	local mx, my = self:ScreenToLocal(gui.MousePos())

	if (input.IsKeyDown(KEY_LSHIFT)) then
		self.boxSelecting = true
		self.boxStart = { mx, my }

		return
	end

	local now = CurTime()
	if (self.lastClick and now - self.lastClick < 0.25) then
		self:FitView()
		self.panning = false
		return
	end
	self.lastClick = now

	self.panning = true
	self.panMX, self.panMY = mx, my
	self.panTX, self.panTY = self.tx, self.ty
end

function PANEL:Think()
	if (self.boxSelecting and !input.IsMouseDown(MOUSE_LEFT)) then
		self:FinishBox()
	end

	if (self.panning) then
		if (!input.IsMouseDown(MOUSE_LEFT)) then
			self.panning = false
		else
			local mx, my = self:ScreenToLocal(gui.MousePos())
			self.tx = self.panTX + (mx - self.panMX)
			self.ty = self.panTY + (my - self.panMY)
		end
	end

	if (!self.def) then return end

	for id, p in pairs(self.nodePanels) do
		local n = self.def.nodes[id]
		if (n and IsValid(p)) then
			local sx, sy = self:ToScreen(n.x or 0, n.y or 0)
			p:SetPos(sx, sy)
			p:SetSize(self:NodeW() * self.scale, self:NodeHeight(n) * self.scale)
		end
	end
end

function PANEL:NodeRect(id)
	local p = self.nodePanels[id]
	if (!IsValid(p)) then return end

	local x, y = p:GetPos()
	local w, h = p:GetSize()

	return x, y, w, h
end

function PANEL:NodeAtCursor()
	local mx, my = gui.MousePos()
	for id, p in pairs(self.nodePanels) do
		if (IsValid(p)) then
			local px, py = p:LocalToScreen(0, 0)
			local pw, ph = p:GetSize()
			if (mx >= px and mx <= px + pw and my >= py and my <= py + ph) then
				return id
			end
		end
	end
end

function PANEL:InAnchor(id)
	local ax, ay, aw, ah = self:NodeRect(id)
	if (!ax) then return end

	return ax, ay + ah * self.inPortFrac
end

function PANEL:ConnectAnchor(id, opt)
	local ax, ay, aw, ah = self:NodeRect(id)
	if (!ax) then return end

	for _, port in ipairs(self:GetOutPorts(id, self.def.nodes[id], ax, ay, aw, ah)) do
		if (port.opt == opt) then return port.x, port.y end
	end

	return ax + aw, ay + ah * 0.5
end

function PANEL:GetOutPorts(id, n, ax, ay, aw, ah) return {} end

function PANEL:DrawEdge(fx, fy, targetID, color, width)
	local tx, ty = self:InAnchor(targetID)
	if (!tx) then return end

	ED().Bezier({ x = fx, y = fy }, { x = tx, y = ty }, color, width, true)
end

function PANEL:PaintEdges(sel, baseW)
	for id, n in pairs(self.def.nodes) do
		local ax, ay, aw, ah = self:NodeRect(id)
		if (ax) then
			for _, port in ipairs(self:GetOutPorts(id, n, ax, ay, aw, ah)) do
				if (port.target and self.def.nodes[port.target]) then
					local hot = (id == sel or port.target == sel)
					local col = hot and port.color or GC.WithAlpha(port.color, sel and 60 or 150)
					self:DrawEdge(port.x, port.y, port.target, col, hot and baseW * 1.4 or baseW)
				end
			end
		end
	end
end

function PANEL:PaintGrid(w, h)
	local step = 60 * self.scale
	if (step < 16) then return end

	local c = GC.colors.red
	surface.SetDrawColor(c.r, c.g, c.b, 12)
	for x = self.tx % step, w, step do
		surface.DrawLine(x, 0, x, h)
	end

	for y = self.ty % step, h, step do
		surface.DrawLine(0, y, w, y)
	end
end

function PANEL:EmptyText() return "" end
function PANEL:HintText() return "" end

function PANEL:Paint(w, h)
	local c = GC.colors

	surface.SetDrawColor(c.ink.r, c.ink.g, c.ink.b, 255)
	surface.DrawRect(0, 0, w, h)
	GC.DrawGradient(0, 0, w, h * 0.55, GC.WithAlpha(c.red, 12))
	self:PaintGrid(w, h)

	if (!self.def) then
		GC.DrawText(
			self:EmptyText(),
			GC.GetFont("disp", 30),
			w * 0.5,
			h * 0.5,
			c.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)

		return
	end

	local sx, sy = self:LocalToScreen(0, 0)
	render.SetScissorRect(sx, sy, sx + w, sy + h, true)

	local sel = self.selected
	local baseW = math.max(1, GC.Scale(2.2) * self.scale)

	local srx, sry, _, srh
	if (!self.noStartMarker) then
		srx, sry, _, srh = self:NodeRect(self.def.start)
	end

	if (srx) then
		local cw = GC.Scale(96) * self.scale
		local ch = GC.Scale(34) * self.scale
		local my = sry + srh * self.inPortFrac
		local mx = srx - cw - GC.Scale(44) * self.scale
		GC.DrawStartChevron(mx, my - ch * 0.5, cw, ch)
		ED().Bezier({ x = mx + cw, y = my }, { x = srx, y = my }, c.green, baseW, true)
	end

	self:PaintEdges(sel, baseW)

	if (self.connectFrom) then
		local fx, fy = self:ConnectAnchor(self.connectFrom, self.connectOpt)
		if (fx) then
			local cmx, cmy = self:ScreenToLocal(gui.MousePos())
			ED().Bezier({ x = fx, y = fy }, { x = cmx, y = cmy }, c.green, baseW * 1.3, true)
		end
	end

	render.SetScissorRect(0, 0, 0, 0, false)
end

local MM = {}

function MM:Init()
	self:SetMouseInputEnabled(true)
	self:SetCursor("hand")
end

function MM:Think()
	local g = self.graph
	if (!IsValid(g)) then return end

	local count = 0
	if (istable(g.def) and istable(g.def.nodes)) then
		for _ in pairs(g.def.nodes) do
			count = count + 1
		end
	end

	self:SetVisible(count >= 3)
	if (count < 3) then return end

	local mw, mh = GC.ScaleW(190), GC.ScaleH(126)
	self:SetSize(mw, mh)
	self:SetPos(g:GetWide() - mw - GC.Scale(14), GC.Scale(14))
end

function MM:ComputeMap(w, h)
	local g = self.graph
	if (!IsValid(g) or !istable(g.def)) then return end

	local minx, miny, maxx, maxy = math.huge, math.huge, -math.huge, -math.huge
	for _, n in pairs(g.def.nodes) do
		minx = math.min(minx, n.x or 0)
		miny = math.min(miny, n.y or 0)
		maxx = math.max(maxx, (n.x or 0) + g:NodeW())
		maxy = math.max(maxy, (n.y or 0) + g:NodeHeight(n))
	end
	if (minx == math.huge) then return end

	local cw, ch = math.max(1, maxx - minx), math.max(1, maxy - miny)
	local pad = GC.Scale(10)
	local ms = math.min((w - pad * 2) / cw, (h - pad * 2) / ch)

	return {
		ox = (w - cw * ms) * 0.5 - minx * ms,
		oy = (h - ch * ms) * 0.5 - miny * ms,
		ms = ms
	}
end

function MM:Paint(w, h)
	local g = self.graph
	if (!IsValid(g)) then return end

	local map = self:ComputeMap(w, h)
	self.map = map
	if (!map) then return end

	GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.surfaceBot, 235), GC.Notch(GC.Scale(8), "tr"))

	local vx0, vy0 = g:ToWorld(0, 0)
	local vx1, vy1 = g:ToWorld(g:GetWide(), g:GetTall())
	local rx, ry = map.ox + vx0 * map.ms, map.oy + vy0 * map.ms
	local rw, rh = (vx1 - vx0) * map.ms, (vy1 - vy0) * map.ms
	surface.SetDrawColor(GC.colors.green.r, GC.colors.green.g, GC.colors.green.b, 36)
	surface.DrawRect(rx, ry, rw, rh)
	surface.SetDrawColor(GC.colors.green)
	surface.DrawOutlinedRect(rx, ry, rw, rh, math.max(1, GC.Scale(1)))

	local ds = math.max(2, GC.Scale(3))
	for id, n in pairs(g.def.nodes) do
		local dx = map.ox + ((n.x or 0) + g:NodeW() * 0.5) * map.ms
		local dy = map.oy + ((n.y or 0) + g:NodeHeight(n) * 0.5) * map.ms
		surface.SetDrawColor(id == g.selected and GC.colors.green or GC.colors.redMid)
		surface.DrawRect(dx - ds * 0.5, dy - ds * 0.5, ds, ds)
	end

	GC.DrawNotchedBorder(0, 0, w, h, GC.colors.redLine, math.max(1, GC.Scale(1)), GC.Notch(GC.Scale(8), "tr"))
end

function MM:PanTo(lx, ly)
	local g, map = self.graph, self.map
	if (!IsValid(g) or !map) then return end

	local wx, wy = (lx - map.ox) / map.ms, (ly - map.oy) / map.ms
	g.tx = g:GetWide() * 0.5 - wx * g.scale
	g.ty = g:GetTall() * 0.5 - wy * g.scale
end

function MM:OnMousePressed(code)
	if (code != MOUSE_LEFT) then return end
	self.dragging = true
	self:MouseCapture(true)
	self:PanTo(self:CursorPos())
end

function MM:OnCursorMoved(lx, ly)
	if (self.dragging) then
		self:PanTo(lx, ly)
	end
end

function MM:OnMouseReleased()
	self.dragging = false
	self:MouseCapture(false)
end

vgui.Register("ixGratuaMinimap", MM, "EditablePanel")

function PANEL:PaintOver(w, h)
	if (self.boxSelecting and self.boxStart) then
		local mx, my = self:ScreenToLocal(gui.MousePos())
		local x, y = math.min(self.boxStart[1], mx), math.min(self.boxStart[2], my)
		local bw, bh = math.abs(mx - self.boxStart[1]), math.abs(my - self.boxStart[2])
		surface.SetDrawColor(GC.colors.cyan.r, GC.colors.cyan.g, GC.colors.cyan.b, 28)
		surface.DrawRect(x, y, bw, bh)
		surface.SetDrawColor(GC.colors.cyan)
		surface.DrawOutlinedRect(x, y, bw, bh, GC.Scale(1))
	end

	local hintFont = GC.GetFont("sub", 12)
	GC.DrawText(
		ED().Ellipsize(self:HintText(), hintFont, w - GC.Scale(90)),
		hintFont,
		GC.Scale(12),
		h - GC.Scale(12),
		GC.colors.txFaint,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_BOTTOM
	)

	GC.DrawText(
		math.Round(self.scale * 100).."%",
		GC.GetFont("val", 16),
		w - GC.Scale(12),
		h - GC.Scale(12),
		GC.colors.txDim,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_BOTTOM
	)
end

vgui.Register("ixGratuaGraph", PANEL, "EditablePanel")
