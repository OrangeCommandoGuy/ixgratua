local PANEL = {}

local function GC() return ix.gratua end
local function TR() return ix.cinematic.tree end

function PANEL:Init()
	self.timeline = false
	self.provider = {}
	self.state = TR().NewState()
	self.rows = {}
	self.selected = false
	self:SetMouseInputEnabled(true)
	self:BuildHeader()
end

function PANEL:RowH() return GC().Scale(TR().ROW_H_REF) end
function PANEL:Indent() return GC().Scale(TR().INDENT_REF) end
function PANEL:HeaderH() return GC().Scale(TR().HEADER_H_REF) end

function PANEL:BuildHeader()
	local gc = GC()

	self.header = self:Add("EditablePanel")
	self.header:Dock(TOP)
	self.header:SetTall(self:HeaderH())
	gc.DockPadding(self.header, 10, 8, 10, 6)
	self.header.Paint = function(_, w, h) self:PaintHeader(w, h) end

	self.filter = self.header:Add("ixGratuaEntry")
	self.filter:Dock(TOP)
	self.filter:SetTall(gc.Scale(22))
	if (self.filter.SetPlaceholder) then
		self.filter:SetPlaceholder("filter channels")
	end

	self.filter.OnChange = function(entry)
		self.state.filter = entry:GetValue() or ""
		self:Rebuild()
	end

	local toggles = self.header:Add("EditablePanel")
	toggles:Dock(FILL)
	gc.DockMargin(toggles, 0, 6, 0, 0)

	local function Chip(text, field)
		local b = toggles:Add("ixGratuaButton")
		b:Dock(LEFT)
		gc.DockMargin(b, 0, 0, 6, 0)
		b:SetTextSizeRef(11)
		b:SetActiveText(text)
		b:SetAccent(gc.colors.red)
		b:SizeToContents()
		b:SetKeyboardInputEnabled(false)
		b.DoClick = function()
			self.state[field] = !self.state[field]
			self:Rebuild()
		end
		b.IsToggledOn = function() return self.state[field] == true end

		return b
	end

	self.btnAnimated = Chip("ANIMATED", "onlyAnimated")
	self.btnHidden = Chip("HIDDEN", "showHidden")
end

function PANEL:SetTimeline(tl)
	self.timeline = tl
	self.selected = false
	self.state.scrollY = 0
	self:Rebuild()
end

function PANEL:SetState(state)
	self.state = state or TR().NewState()
	self:Rebuild()
end

function PANEL:GetScroll() return self.state.scrollY or 0 end

function PANEL:SetProvider(provider)
	self.provider = provider or {}
	self:Rebuild()
end

function PANEL:Rebuild()
	if (!self.timeline) then
		self.rows = {}

		return
	end

	self.rows = TR().Build(self.timeline, self.state, self.provider)
	self:ClampScroll()

	if (self.OnRowsChanged) then
		self:OnRowsChanged(self.rows)
	end
end

function PANEL:GetRows() return self.rows end

function PANEL:ViewH() return math.max(0, self:GetTall() - self:HeaderH()) end

function PANEL:MaxScroll()
	return TR().MaxScroll(#self.rows, self:RowH(), self:ViewH())
end

function PANEL:ClampScroll()
	return TR().SetScroll(self.state, self.state.scrollY, #self.rows, self:RowH(), self:ViewH())
end

function PANEL:SetScroll(y)
	TR().SetScroll(self.state, y, #self.rows, self:RowH(), self:ViewH())
end

function PANEL:PerformLayout()
	self:ClampScroll()
	if (self.pendingReveal) then
		local id = self.pendingReveal
		self.pendingReveal = nil
		self:Reveal(id)
	end
end

function PANEL:OnMouseWheeled(delta)
	if (self:MaxScroll() <= 0) then return false end
	self:SetScroll(self:GetScroll() - delta * self:RowH() * 3)

	return true
end

function PANEL:RowIndexAt(y)
	return TR().RowAt(y - self:HeaderH(), self:RowH(), self:GetScroll(), #self.rows)
end

function PANEL:Reveal(id, clearFilter)
	local index = TR().IndexOf(self.rows, id)
	if (!index) then
		TR().RevealPath(self.state, self.timeline, self.provider, id)
		self:Rebuild()
		index = TR().IndexOf(self.rows, id)
	end

	if (!index and clearFilter and self.state.filter != "") then
		self.state.filter = ""
		self.filter:SetValue("")
		self:Rebuild()
		index = TR().IndexOf(self.rows, id)
	end

	if (!index) then return end

	self.selected = id

	if (self:ViewH() <= 0) then
		self.pendingReveal = id

		return index
	end

	TR().ScrollTo(self.state, index, #self.rows, self:RowH(), self:ViewH())

	return index
end

function PANEL:SelectRow(row)
	self.selected = row.id

	if (self.OnSelectRow) then
		self:OnSelectRow(row)
	end
end

function PANEL:OnMousePressed(code)
	local mx, my = self:CursorPos()

	if (code == MOUSE_RIGHT) then
		local index = self:RowIndexAt(my)
		local row = index and self.rows[index]
		if (row) then
			self:SelectRow(row)
		end

		local menu = ix.cinematic.trackmenu.ForTree(self.editor or self:GetParent(), row)
		if (menu) then
			menu:Open(gui.MouseX(), gui.MouseY())
		end

		return
	end

	if (code != MOUSE_LEFT) then return end
	local index = self:RowIndexAt(my)
	if (!index) then return end

	local row = self.rows[index]
	local twistyEnd = GC().Scale(8) + row.depth * self:Indent() + GC().Scale(14)

	if (row.kind == "group" or ((row.kind != "channel" or row.expandable) and mx <= twistyEnd)) then
		TR().Toggle(self.state, row.id, row.expanded)
		self:Rebuild()
		surface.PlaySound("ui/buttonrollover.wav")

		return
	end

	self:SelectRow(row)
	surface.PlaySound("ui/buttonrollover.wav")
end

function PANEL:PaintHeader(w, h)
	local gc, c = GC(), GC().colors

	surface.SetDrawColor(c.bg1)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(c.red)
	surface.DrawRect(0, h - math.max(1, gc.Scale(2)), w, math.max(1, gc.Scale(2)))

	if (IsValid(self.filter) and (self.filter:GetValue() or "") == "") then
		local x, y = self.filter:GetPos()
		gc.DrawText(
			"filter channels",
			gc.GetFont("cond", 12),
			x + gc.Scale(8),
			y + self.filter:GetTall() * 0.5,
			c.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end
end

local function RowAccent(row)
	local c = ix.gratua.colors
	if (row.kind == "object") then return c.redHot end
	if (row.kind == "group") then return c.redMid end
	if (row.channel == "motion") then return c.red end
	if (row.kind == "channel" and !row.keyed) then return c.redDim end
	return c.red
end

function PANEL:PaintRow(row, index, w)
	local gc, c = GC(), GC().colors
	local rowH = self:RowH()
	local y = self:HeaderH() + TR().RowY(index, rowH, self:GetScroll())
	if (y + rowH < self:HeaderH() or y > self:GetTall()) then return end

	local sel = (self.selected == row.id)
	local _, my = self:CursorPos()
	local hovered = self:IsHovered() and my >= y and my < y + rowH

	if (sel) then
		surface.SetDrawColor(gc.WithAlpha(c.red, 55))
		surface.DrawRect(0, y, w, rowH)

		surface.SetDrawColor(c.redHot)
		surface.DrawRect(0, y, gc.Scale(3), rowH)
	elseif (hovered) then
		surface.SetDrawColor(c.redGhost)
		surface.DrawRect(0, y, w, rowH)
	elseif (index % 2 == 0) then
		surface.SetDrawColor(c.bg2.r, c.bg2.g, c.bg2.b, 255)
		surface.DrawRect(0, y, w, rowH)
	end

	local x = gc.Scale(8) + row.depth * self:Indent()
	local cy = y + rowH * 0.5
	local accent = RowAccent(row)

	if (row.kind != "channel" or row.expandable) then
		draw.NoTexture()
		surface.SetDrawColor(accent)
		if (row.expanded) then
			surface.DrawPoly({
				{x = x, y = cy - gc.Scale(2)},
				{x = x + gc.Scale(8), y = cy - gc.Scale(2)},
				{x = x + gc.Scale(4), y = cy + gc.Scale(4)}
			})
		else
			surface.DrawPoly({
				{x = x + gc.Scale(1), y = cy - gc.Scale(4)},
				{x = x + gc.Scale(7), y = cy},
				{x = x + gc.Scale(1), y = cy + gc.Scale(4)}
			})
		end
		x = x + gc.Scale(14)
	else
		local r = gc.Scale(3)
		surface.SetDrawColor(row.keyed and accent or gc.WithAlpha(accent, 70))
		surface.DrawRect(x + gc.Scale(1), cy - r, r * 2, r * 2)
		x = x + gc.Scale(12)
	end

	local font = (row.kind == "object") and gc.GetFont("disp", 15) or gc.GetFont("cond", 13)
	local col = c.txFaint

	if (row.kind == "object") then
		col = c.tx
	elseif (row.kind == "group") then
		col = c.txDim
	elseif (row.keyed) then
		col = c.tx
	end

	gc.DrawText(row.label, font, x, cy, col, TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)

	local badge

	if (row.kind == "object" and row.sub) then
		badge = row.sub
	elseif (row.kind == "group") then
		badge = (row.animated > 0) and (row.animated.."/"..row.count) or tostring(row.count)
	elseif (row.keys and row.keys > 0) then
		badge = tostring(row.keys)
	end

	if (badge) then
		gc.DrawText(
			badge,
			gc.GetFont("cond", 11),
			w - gc.Scale(10),
			cy,
			(row.kind == "group" and row.animated > 0) and c.redHot or c.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end
end

function PANEL:Paint(w, h)
	local gc = GC()
	if (!gc or !gc.colors) then return end
	local c = gc.colors

	local bg = c.surface or c.bg1
	surface.SetDrawColor(bg.r, bg.g, bg.b, 255)
	surface.DrawRect(0, 0, w, h)

	if (!self.timeline) then
		gc.DrawText(
			"NO TIMELINE",
			gc.GetFont("label", 15),
			w * 0.5,
			h * 0.5,
			c.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)

		return
	end

	if (#self.rows == 0) then
		gc.DrawText(
			"NO MATCHES",
			gc.GetFont("cond", 13),
			w * 0.5,
			self:HeaderH() + gc.Scale(20),
			c.txFaint,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	local sx, sy = self:LocalToScreen(0, self:HeaderH())
	render.SetScissorRect(sx, sy, sx + w, sy + h, true)

	for index, row in ipairs(self.rows) do
		self:PaintRow(row, index, w)
	end

	render.SetScissorRect(0, 0, 0, 0, false)

	local maxS = self:MaxScroll()
	if (maxS > 0) then
		local view = self:ViewH()
		local thumbH = math.max(gc.Scale(20), view * (view / (#self.rows * self:RowH())))
		local thumbY = self:HeaderH() + (self:GetScroll() / maxS) * (view - thumbH)
		surface.SetDrawColor(gc.WithAlpha(c.red, 150))
		surface.DrawRect(w - gc.Scale(3), thumbY, gc.Scale(2), thumbH)
	end

	surface.SetDrawColor(c.red)
	surface.DrawRect(w - math.max(2, gc.Scale(3)), 0, math.max(2, gc.Scale(3)), h)
end

vgui.Register("ixCineTree", PANEL, "EditablePanel")
