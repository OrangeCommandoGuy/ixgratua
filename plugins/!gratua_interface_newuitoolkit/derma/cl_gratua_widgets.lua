local playHover, playPress = ix.gratua.PlayHover, ix.gratua.PlayPress
local function ED() return ix.gratua.editor end
local NODE_PULSE = 0.08
local NODE_HOVER = 0.1

local function ThickLine(x1, y1, x2, y2, t, color)
	local dx, dy = x2 - x1, y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)
	if (len == 0) then return end

	local nx, ny = -dy / len * t * 0.5, dx / len * t * 0.5
	ix.gratua.DrawPoly({
		{x = x1 + nx, y = y1 + ny, u = 0, v = 0},
		{x = x2 + nx, y = y2 + ny, u = 0, v = 0},
		{x = x2 - nx, y = y2 - ny, u = 0, v = 0},
		{x = x1 - nx, y = y1 - ny, u = 0, v = 0}
	}, color)
end

local function DashedLine(x1, y1, x2, y2, t, color, dash, gap)
	local dx, dy = x2 - x1, y2 - y1
	local len = math.sqrt(dx * dx + dy * dy)
	if (len == 0) then return end

	dx, dy = dx / len, dy / len
	dash = dash or ix.gratua.Scale(9)
	gap = gap or ix.gratua.Scale(7)

	local pos = 0
	while (pos < len) do
		local segEnd = math.min(pos + dash, len)
		ThickLine(x1 + dx * pos, y1 + dy * pos, x1 + dx * segEnd, y1 + dy * segEnd, t, color)
		pos = pos + dash + gap
	end
end

local PANEL = {}

function PANEL:Init()
	self:SetCursor("hand")
	self:SetTall(ix.gratua.Scale(90))

	self.data = {}
	self.selected = false
	self.newSlot = false
	self.hoverFrac = 0
	self.selFrac = 0
	self:SetMouseInputEnabled(true)

	self.thumb = self:Add("ixGratuaImageSlot")
end

function PANEL:SetCharacter(data)
	self.data = data or {}
	if (data and data.thumb) then
		self.thumb:SetImage(data.thumb)
	end

	return self
end

function PANEL:SetSelected(b)
	self.selected = b != false

	return self
end

function PANEL:GetSelected() return self.selected end

function PANEL:SetNewSlot(b)
	self.newSlot = b != false
	self.thumb:SetVisible(!self.newSlot)

	return self
end

function PANEL:PerformLayout(w, h)
	local GC = ix.gratua
	local pad = GC.Scale(14)
	local size = h - pad * 2
	self.thumb:SetPos(pad, pad)
	self.thumb:SetSize(size, size)
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local notch = GC.Notch(GC.Scale(16), "tr")

	if (self.newSlot) then
		GC.DrawDashedRect(0, 0, w, h, c.red, GC.Scale(2))
		GC.DrawText(L("gcNewHero"), GC.GetFont("label", 24), w * 0.5, h * 0.5, c.red, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)

		return
	end

	local on = self.selected
	self.hoverFrac = GC.Approach(self.hoverFrac, (self:IsHovered() or on) and 1 or 0)
	self.selFrac = GC.Approach(self.selFrac, on and 1 or 0)
	local sf = self.selFrac

	GC.DrawSurfacePanel(0, 0, w, h, {
		notch = notch,
		alpha = 190,
		ghost = (sf > 0.01) and GC.WithAlpha(c.red, 30 * sf) or nil,
		hot = self.hoverFrac,
		sel = sf
	})

	if (sf > 0.01) then
		surface.SetDrawColor(GC.WithAlpha(c.red, 255 * sf))
		surface.DrawRect(0, 0, GC.Scale(6) * sf, h)
	end

	local d = self.data
	local tx = GC.Scale(14) + (h - GC.Scale(28)) + GC.Scale(16)
	local nameFont, metaFont = GC.GetFont("disp", 30), GC.GetFont("sub", 14)
	local levelW = d.level and (GC.Scale(20) + ED().TextWidth(nameFont, tostring(d.level)) + GC.Scale(16)) or GC.Scale(20)
	local textW = w - tx - levelW

	GC.DrawText(
		ED().Ellipsize((d.name or ""):utf8upper(), nameFont, textW),
		nameFont,
		tx,
		h * 0.32,
		GC.LerpColor(sf, c.tx, c.redHot),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	GC.DrawText(
		ED().Ellipsize((d.meta or ""):utf8upper(), metaFont, textW),
		metaFont,
		tx,
		h * 0.66,
		c.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	if (d.level) then
		GC.DrawText(
			tostring(d.level),
			nameFont,
			w - GC.Scale(20),
			h * 0.5,
			c.red,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end
end

function PANEL:OnCursorEntered()
	if (!self.newSlot) then
		playHover()
	end
end

function PANEL:OnMousePressed()
	playPress()
	if (self.DoClick) then
		self:DoClick(self)
	end
end

vgui.Register("ixGratuaCharCard", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self.cards = {}
end

function PANEL:AddCharacter(data)
	local card = self:Add("ixGratuaCharCard")
	card:SetCharacter(data)
	card:Dock(TOP)
	card:DockMargin(0, 0, 0, ix.gratua.Scale(12))

	card.DoClick = function()
		self:Select(card)
	end

	self.cards[#self.cards + 1] = card

	return card
end

function PANEL:AddNewSlot(onClick)
	local card = self:Add("ixGratuaCharCard")
	card:SetNewSlot(true)
	card:Dock(TOP)
	card:DockMargin(0, 0, 0, ix.gratua.Scale(12))
	card.DoClick = onClick

	return card
end

function PANEL:Select(card)
	for i, v in ipairs(self.cards) do
		v:SetSelected(v == card)
	end

	if (self.OnSelected) then
		self:OnSelected(card, card.data)
	end
end

vgui.Register("ixGratuaRoster", PANEL, "Panel")

PANEL = {}

AccessorFunc(PANEL, "activeText", "ActiveText")
AccessorFunc(PANEL, "state", "State")

function PANEL:Init()
	self:SetActiveText("")
	self:SetState("normal")
	self:SetCursor("hand")
	self.hoverFrac = 0
	self.selFrac = 0
	self.selected = false
	self:SetMouseInputEnabled(true)
end

function PANEL:SetSelected(b)
	self.selected = b != false

	return self
end

function PANEL:GetSelected() return self.selected end

function PANEL:SizeToContents()
	local GC = ix.gratua
	self.baseH = GC.Scale(26)
	surface.SetFont(GC.GetFontExact("cond", self.baseH * 0.7))
	local tw = surface.GetTextSize(self:GetActiveText():utf8upper())
	self.baseW = self.baseH + tw
	self:SetSize(self.baseW, self.baseH)

	return self
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local state = self:GetState()
	local sel = self.selected

	self.hoverFrac = GC.Approach(self.hoverFrac, self:IsHovered() and 1 or 0)
	self.selFrac = GC.Approach(self.selFrac, sel and 1 or 0)
	local sf = self.selFrac

	local color = c.cyan

	if (state == "here") then
		color = c.red
	elseif (state == "dim") then
		color = GC.LerpColor(sf, c.txFaint, c.cyan)
	end

	local pulse = 1
	if (state == "here" or sel) then
		pulse = 1 + NODE_PULSE * (0.5 + 0.5 * math.sin(CurTime() * 3))
	end

	local cx, cy = math.min(h * 0.35, w * 0.5), h * 0.5
	local room = math.max(0, math.min(cx, w - cx, cy, h - cy)) * 2
	local diamond = room / ((1 + NODE_PULSE) * (1 + NODE_HOVER))
		* pulse * (1 + self.hoverFrac * NODE_HOVER)

	if (state == "here") then
		GC.DrawGlowCircle(cx, cy, diamond * 1.1, GC.WithAlpha(c.red, 125), h * 0.45)
	elseif (sf > 0.01) then
		GC.DrawGlowCircle(cx, cy, diamond * 1.1, GC.WithAlpha(c.cyan, 125 * sf), h * 0.45)
	elseif (self.hoverFrac > 0.01) then
		GC.DrawGlowCircle(cx, cy, diamond * 1.1, GC.WithAlpha(color, 125 * self.hoverFrac), h * 0.35)
	end

	GC.DrawPoly({
		{x = cx, y = cy - diamond * 0.5, u = 0, v = 0},
		{x = cx + diamond * 0.5, y = cy, u = 0, v = 0},
		{x = cx, y = cy + diamond * 0.5, u = 0, v = 0},
		{x = cx - diamond * 0.5, y = cy, u = 0, v = 0}
	}, color)

	local labelCol
	if (state == "here") then
		labelCol = c.red
	else
		local base = self:IsHovered() and color or (state == "dim" and c.txFaint or c.tx)
		labelCol = GC.LerpColor(sf, base, c.cyan)
	end

	GC.DrawText(
		self:GetActiveText():utf8upper(),
		GC.GetFontExact("cond", h * 0.7),
		h,
		h * 0.5,
		labelCol,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
end

function PANEL:OnCursorEntered() playHover() end

function PANEL:OnMousePressed()
	playPress()
	if (self.DoClick) then
		self:DoClick(self)
	end
end

vgui.Register("ixGratuaMapNode", PANEL, "EditablePanel")

DEFINE_BASECLASS("ixGratuaViewport")
PANEL = {}

AccessorFunc(PANEL, "viewW", "ViewW")
AccessorFunc(PANEL, "viewH", "ViewH")

function PANEL:Init()
	BaseClass.Init(self)
	self.nodes = {}
	self.nodeByID = {}
	self.links = {}
	self.pathLinks = {}
	self:SetViewW(1180)
	self:SetViewH(870)
end

function PANEL:AddNode(data)
	local node = self:Add("ixGratuaMapNode")
	node:SetActiveText(data.text)
	node:SetState(data.state or "normal")
	node:SizeToContents()
	node.nodeID = data.id
	node.refX = data.x
	node.refY = data.y

	node.DoClick = function()
		self:Select(node)
	end

	self.nodes[#self.nodes + 1] = node
	self.nodeByID[data.id] = node

	return node
end

function PANEL:AddLink(fromID, toID, dashed)
	self.links[#self.links + 1] = {from = fromID, to = toID, dashed = dashed}
end

function PANEL:Select(node)
	for i, n in ipairs(self.nodes) do
		n:SetSelected(n == node)
	end

	self:ComputePath()

	if (self.OnSelected) then
		self:OnSelected(node)
	end
end

function PANEL:ComputePath()
	self.pathLinks = {}

	local hereID, selID
	for i, n in ipairs(self.nodes) do
		if (n:GetState() == "here") then
			hereID = n.nodeID
		end

		if (n:GetSelected()) then
			selID = n.nodeID
		end
	end

	if (!hereID or !selID or hereID == selID) then return end

	local adj = {}
	for i, link in ipairs(self.links) do
		adj[link.from] = adj[link.from] or {}
		adj[link.to] = adj[link.to] or {}
		adj[link.from][#adj[link.from] + 1] = link.to
		adj[link.to][#adj[link.to] + 1] = link.from
	end

	local prev, visited, queue, head = {}, {[hereID] = true}, {hereID}, 1

	while (head <= #queue) do
		local cur = queue[head]
		head = head + 1

		if (cur == selID) then break end

		for i, nb in ipairs(adj[cur] or {}) do
			if (!visited[nb]) then
				visited[nb] = true
				prev[nb] = cur
				queue[#queue + 1] = nb
			end
		end
	end

	if (!visited[selID]) then return end

	local cur = selID
	while (prev[cur]) do
		local p = prev[cur]
		self.pathLinks[p.."|"..cur] = true
		self.pathLinks[cur.."|"..p] = true
		cur = p
	end
end

function PANEL:NodeAnchor(node, w, h)
	return self:ToScreen(node.refX / self:GetViewW() * w, node.refY / self:GetViewH() * h)
end

function PANEL:LayoutWorld()
	local w, h = self:GetSize()
	local z = self:GetZoom()

	for i, node in ipairs(self.nodes) do
		local ax, ay = self:NodeAnchor(node, w, h)
		local bh = node.baseH or ix.gratua.Scale(26)
		local bw = node.baseW or bh
		node:SetSize(bw * z, bh * z)
		node:SetPos(ax - bh * 0.35 * z, ay - bh * 0.5 * z)
	end
end

function PANEL:PaintWorld(w, h)
	local GC = ix.gratua
	local z = self:GetZoom()

	local ringColor = GC.WithAlpha(GC.colors.cyan, 8)
	local rcx, rcy = self:ToScreen(w * 0.47, h * 0.5)
	local rr = math.min(w, h) * 0.46 * z
	local factors = {1, 0.61, 0.36, 1.75, 1.2, 1.25}
	local segments = {72, 60, 48}
	for i = 1, #factors do
		GC.DrawRing(rcx, rcy, rr * factors[i], math.max(1, GC.Scale(5)), ringColor, segments[i])
	end

	local t = math.max(1, GC.Scale(2) * z)
	for i, link in ipairs(self.links) do
		local a, b = self.nodeByID[link.from], self.nodeByID[link.to]
		if (IsValid(a) and IsValid(b)) then
			local ax, ay = self:NodeAnchor(a, w, h)
			local bx, by = self:NodeAnchor(b, w, h)
			local lit = self.pathLinks and self.pathLinks[link.from.."|"..link.to]
			local color = GC.WithAlpha(GC.colors.cyan, lit and 215 or 45)
			if (lit) then
				ThickLine(ax, ay, bx, by, t * 1.4, color)
			elseif (link.dashed) then
				DashedLine(ax, ay, bx, by, t, color)
			else
				ThickLine(ax, ay, bx, by, t, color)
			end
		end
	end
end

vgui.Register("ixGratuaMapChart", PANEL, "ixGratuaViewport")

PANEL = {}

AccessorFunc(PANEL, "glyph", "Glyph")
AccessorFunc(PANEL, "nodeName", "NodeName")
AccessorFunc(PANEL, "state", "State")

function PANEL:Init()
	self:SetGlyph("")
	self:SetNodeName("")
	self:SetState("locked")
	self:SetCursor("hand")
	self:SetSize(ix.gratua.Scale(140), ix.gratua.Scale(110))
	self.hoverFrac = 0
	self.litFrac = 0
	self.ownFrac = 0
	self:SetMouseInputEnabled(true)
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local state = self:GetState()

	self.hoverFrac = GC.Approach(self.hoverFrac, self:IsHovered() and 1 or 0)
	self.litFrac = GC.Approach(self.litFrac, (state != "locked") and 1 or 0)
	self.ownFrac = GC.Approach(self.ownFrac, (state == "owned") and 1 or 0)
	local lit, own = self.litFrac, self.ownFrac

	local discSize = h * 0.56 * (1 + self.hoverFrac * 0.06)
	local cx = w * 0.5
	local discCY = h * 0.36

	local pulse = 0.5 + 0.5 * math.sin(CurTime() * 3)
	local ringColor = GC.LerpColor(own, GC.LerpColor(lit, c.txFaint, GC.WithAlpha(c.amber, Lerp(pulse, 150, 255))), c.green)
	local glyphColor = GC.LerpColor(own, GC.LerpColor(lit, c.txDim, c.amber), c.ink)
	local nameColor = GC.LerpColor(own, GC.LerpColor(lit, c.txDim, c.amber), c.green)

	if (lit > 0.01) then
		GC.DrawGlowCircle(cx, discCY, discSize, GC.WithAlpha(GC.LerpColor(own, c.amber, c.green), 130 * lit), h * 0.14)
	end

	local ringPoly = ix.gratua.HexPoly(cx - discSize * 0.56, discCY - discSize * 0.56, discSize * 1.12, discSize * 1.12)
	GC.DrawPoly(ringPoly, ringColor)

	local discPoly = ix.gratua.HexPoly(cx - discSize * 0.5, discCY - discSize * 0.5, discSize, discSize)
	GC.DrawPoly(discPoly, GC.LerpColor(own, c.bg2, c.green))

	GC.DrawText(
		self:GetGlyph(),
		GC.GetFontExact("disp", discSize * 0.42),
		cx,
		discCY,
		glyphColor,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	GC.DrawText(
		self:GetNodeName():utf8upper(),
		GC.GetFontExact("cond", h * 0.135),
		cx,
		h * 0.68,
		nameColor,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)

	self:SetAlpha(Lerp(lit, 110, 255))
end

function PANEL:OnCursorEntered()
	playHover()
	if (self.OnHovered) then
		self:OnHovered()
	end
end

function PANEL:OnMousePressed()
	playPress()
	if (self.DoClick) then
		self:DoClick(self)
	end
end

vgui.Register("ixGratuaSkillNode", PANEL, "EditablePanel")

DEFINE_BASECLASS("ixGratuaViewport")
PANEL = {}

AccessorFunc(PANEL, "points", "Points")
AccessorFunc(PANEL, "viewW", "ViewW")
AccessorFunc(PANEL, "viewH", "ViewH")

function PANEL:Init()
	BaseClass.Init(self)
	self.nodes = {}
	self.nodeByID = {}
	self.links = {}
	self:SetPoints(0)
	self:SetViewW(1290)
	self:SetViewH(800)
end

function PANEL:SetPoints(n)
	self.points = n
	if (self.OnPointsChanged) then
		self:OnPointsChanged(n)
	end
end

function PANEL:GetPoints() return self.points end

function PANEL:AddNode(data)
	local node = self:Add("ixGratuaSkillNode")
	node:SetGlyph(data.glyph or "")
	node:SetNodeName(data.name or "")
	node:SetState(data.state or "locked")
	node.nodeID = data.id
	node.need = data.need
	node.refX = data.x
	node.refY = data.y
	node.desc = data.desc

	node.OnHovered = function()
		if (self.OnHover) then
			self:OnHover(data.name, data.desc)
		end
	end

	node.DoClick = function()
		self:NodeClicked(node)
	end

	self.nodes[#self.nodes + 1] = node
	self.nodeByID[data.id] = node

	return node
end

function PANEL:AddLink(fromID, toID)
	self.links[#self.links + 1] = {from = fromID, to = toID}
end

function PANEL:NodeClicked(node)
	if (node:GetState() != "avail" or self.points <= 0) then return end

	self:SetPoints(self.points - 1)
	node:SetState("owned")

	for i, other in ipairs(self.nodes) do
		if (other.need == node.nodeID and other:GetState() == "locked") then
			other:SetState("avail")
		end
	end
end

function PANEL:NodeAnchor(node, w, h)
	return self:ToScreen(node.refX / self:GetViewW() * w, node.refY / self:GetViewH() * h)
end

function PANEL:LayoutWorld()
	local w, h = self:GetSize()
	local z = self:GetZoom()
	local nodeW, nodeH = ix.gratua.Scale(140) * z, ix.gratua.Scale(110) * z

	for i, node in ipairs(self.nodes) do
		local ax, ay = self:NodeAnchor(node, w, h)
		node:SetSize(nodeW, nodeH)
		node:SetPos(ax - nodeW * 0.5, ay - nodeH * 0.36)
	end
end

function PANEL:PaintWorld(w, h)
	local GC = ix.gratua
	local t = math.max(1, GC.Scale(3) * self:GetZoom())

	for i, link in ipairs(self.links) do
		local a, b = self.nodeByID[link.from], self.nodeByID[link.to]
		if (IsValid(a) and IsValid(b)) then
			local ax, ay = self:NodeAnchor(a, w, h)
			local bx, by = self:NodeAnchor(b, w, h)
			local color = (b:GetState() == "owned") and GC.colors.green or GC.colors.redDim
			ThickLine(ax, ay, bx, by, t, color)
		end
	end
end

vgui.Register("ixGratuaSkillTree", PANEL, "ixGratuaViewport")

PANEL = {}

AccessorFunc(PANEL, "number", "Number")
AccessorFunc(PANEL, "activeText", "ActiveText")

function PANEL:Init()
	self:SetNumber(1)
	self:SetActiveText("")
	self:SetCursor("hand")
	self.hoverFrac = 0
	self:SetMouseInputEnabled(true)
end

function PANEL:Layout(w)
	local GC = ix.gratua
	local pad = GC.Scale(20)
	local font = GC.GetFont("cond", 22)
	local textX = pad + GC.Scale(34)
	local lines = GC.WrapText(self:GetActiveText(), font, (w or self:GetWide()) - textX - pad)
	surface.SetFont(font)
	local lh = select(2, surface.GetTextSize("A"))

	return pad, font, textX, lines, lh
end

function PANEL:SizeToContents()
	local GC = ix.gratua
	local _, _, _, lines, lh = self:Layout()
	self:SetTall(math.max(GC.Scale(40), #lines * lh + GC.Scale(18)))

	return self
end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local hovered = self:IsHovered()

	self.hoverFrac = GC.Approach(self.hoverFrac, hovered and 1 or 0)

	GC.DrawSurfacePanel(0, 0, w, h, {
		alpha = 200,
		ghost = (self.hoverFrac > 0.01) and GC.WithAlpha(c.cyan, 26 * self.hoverFrac) or nil,
		border = c.cyanDim,
		hot = self.hoverFrac,
		selColor = c.cyan
	})

	local pad, font, textX, lines, lh = self:Layout(w)
	GC.DrawText(
		tostring(self:GetNumber()),
		GC.GetFont("disp", 20),
		pad,
		h * 0.5,
		GC.WithAlpha(c.cyan, 150),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	local startY = h * 0.5 - (#lines * lh) * 0.5

	for i, line in ipairs(lines) do
		GC.DrawText(line, font, textX, startY + (i - 1) * lh, c.cyan, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)
	end
end

function PANEL:OnCursorEntered() playHover() end

function PANEL:OnMousePressed()
	playPress()
	if (self.DoClick) then
		self:DoClick(self)
	end
end

vgui.Register("ixGratuaDialogueChoice", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self:SetCursor("hand")
	self.data = {}
	self.selected = false
	self.hoverFrac = 0
	self.selFrac = 0
	self:SetMouseInputEnabled(true)
end

function PANEL:SetItem(data)
	self.data = data or {}
	self:SetPreviewModel(self.data.model)
	return self
end

function PANEL:SetPreviewModel(model)
	if (self._modelPath == model) then return end

	self._modelPath = model

	if (!model or model == "") then
		if (IsValid(self.modelPanel)) then
			self.modelPanel:Remove()
			self.modelPanel = nil
		end

		return
	end

	if (!IsValid(self.modelPanel)) then
		local mdl = vgui.Create("DModelPanel", self)
		mdl:SetMouseInputEnabled(false)
		mdl.LayoutEntity = function(_, ent) return ent end

		self.modelPanel = mdl
	end

	self.modelPanel:SetModel(model)
	self:FitPreviewModel()
	self:InvalidateLayout()
end

function PANEL:FitPreviewModel()
	local mdl = self.modelPanel
	if (!IsValid(mdl)) then return end

	local ent = mdl:GetEntity()
	if (!IsValid(ent)) then return end

	local mins, maxs = ent:GetRenderBounds()
	local size = math.max(maxs.x - mins.x, maxs.y - mins.y, maxs.z - mins.z, 8)
	local center = (mins + maxs) * 0.5

	mdl:SetCamPos(center + Vector(size * 1.05, size * 1.05, size * 0.5))
	mdl:SetLookAt(center)
	mdl:SetFOV(40)
end

function PANEL:PerformLayout(w, h)
	if (IsValid(self.modelPanel)) then
		local GC = ix.gratua
		local pad = GC.Scale(16) + GC.Scale(3)
		local thumbH = h * 0.5 - GC.Scale(6)
		self.modelPanel:SetPos(pad, pad)
		self.modelPanel:SetSize(w - pad * 2, thumbH)
	end
end

function PANEL:SetSelected(b)
	self.selected = b != false

	return self
end

function PANEL:GetSelected() return self.selected end

function PANEL:Paint(w, h)
	local GC = ix.gratua
	local c = GC.colors
	local d = self.data
	local on = self.selected

	self.hoverFrac = GC.Approach(self.hoverFrac, (self:IsHovered() or on) and 1 or 0)
	self.selFrac = GC.Approach(self.selFrac, on and 1 or 0)
	local sf = self.selFrac

	local notch = GC.Notch(GC.Scale(20), "tr")

	GC.DrawSurfacePanel(0, 0, w, h, {
		notch = notch,
		alpha = 210 + 10 * sf,
		ghost = (sf > 0.01) and GC.WithAlpha(c.amber, 28 * sf) or nil,
		border = GC.WithAlpha(c.red, Lerp(self.hoverFrac, 160, 255)),
		sel = sf,
		selColor = c.amber
	})

	if (sf > 0.01) then
		GC.DrawBrackets(0, 0, w, h, GC.Scale(20), GC.Scale(3), GC.WithAlpha(c.amber, 255 * sf), "tltr brbl")
	end

	local pad = GC.Scale(16)
	local thumbH = h * 0.5
	GC.DrawDashedRect(pad, pad, w - pad * 2, thumbH, c.redLine, GC.Scale(2))

	if (!IsValid(self.modelPanel)) then
		GC.DrawText(
			"▤",
			GC.GetFont("disp", 30),
			w * 0.5,
			pad + thumbH * 0.5,
			GC.WithAlpha(c.redDim, 150),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	local nameFont, typeFont = GC.GetFont("label", 22), GC.GetFont("sub", 12)
	GC.DrawText(
		ED().Ellipsize((d.name or ""):utf8upper(), nameFont, w - pad * 2),
		nameFont,
		pad,
		pad + thumbH + GC.Scale(14),
		GC.LerpColor(sf, c.red, c.amber),
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	GC.DrawText(
		ED().Ellipsize((d.type or ""):utf8upper(), typeFont, w - pad * 2),
		typeFont,
		pad,
		pad + thumbH + GC.Scale(40),
		c.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)

	if (d.price) then
		local priceFont, crFont = GC.GetFont("disp", 24), GC.GetFont("aur", 12)
		local crW = ED().TextWidth(crFont, GC.AurText("CR")) + GC.Scale(8)
		GC.DrawText(
			ED().Ellipsize(tostring(d.price), priceFont, w - pad * 2 - crW),
			priceFont,
			pad,
			h - pad,
			c.amber,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_BOTTOM
		)

		GC.DrawText("CR", crFont, w - pad, h - pad, c.amber, TEXT_ALIGN_RIGHT, TEXT_ALIGN_BOTTOM)
	end
end

function PANEL:OnCursorEntered() playHover() end

function PANEL:OnMousePressed()
	playPress()
	if (self.DoClick) then
		self:DoClick(self)
	end
end

vgui.Register("ixGratuaItemCard", PANEL, "EditablePanel")
