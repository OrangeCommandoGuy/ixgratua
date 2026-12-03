ix.event = ix.event or {}
ix.event.editorUI = ix.event.editorUI or {}

local gc = ix.gratua
local UI = ix.event.editorUI

local function HexPoly(cx, cy, r)
	return {
		{x = cx, y = cy - r},
		{x = cx + r, y = cy - r * 0.5},
		{x = cx + r, y = cy + r * 0.5},
		{x = cx, y = cy + r},
		{x = cx - r, y = cy + r * 0.5},
		{x = cx - r, y = cy - r * 0.5}
	}
end

local function KindGlyph(kind, cx, cy, r, col)
	draw.NoTexture()
	surface.SetDrawColor(col.r, col.g, col.b, col.a or 255)

	if (kind == "nextbot") then
		surface.DrawPoly({
			{x = cx, y = cy - r},
			{x = cx + r, y = cy + r},
			{x = cx - r, y = cy + r}
		})
	elseif (kind == "maplogic") then
		surface.DrawRect(cx - r, cy - r, r * 2, r * 2)
	elseif (kind == "prop") then
		surface.DrawPoly(HexPoly(cx, cy, r))
	elseif (kind == "npc") then
		local p = {}

		for i = 0, 10 do
			local a = math.rad(i / 10 * 360)
			p[i + 1] = {x = cx + math.cos(a) * r, y = cy + math.sin(a) * r}
		end

		surface.DrawPoly(p)
	else
		surface.DrawPoly({
			{x = cx, y = cy - r},
			{x = cx + r, y = cy},
			{x = cx, y = cy + r},
			{x = cx - r, y = cy}
		})
	end
end

local ROW = {}

function ROW:Init()
	self:SetTall(gc.Scale(44))
	self:SetCursor("hand")
end

function ROW:Setup(editor, def, kind, name, class, num, selected, zoneId)
	self.editor = editor
	self.def = def
	self.zoneId = zoneId
	self.entID = def and def.id or (kind == "area" and zoneId)
	self.kind = kind
	self.name = name
	self.class = class
	self.num = num
	self.selected = selected
	self.hidden = def and def.hidden
end

function ROW:ToggleHidden()
	if (!self.def) then return end

	self.def.hidden = !self.def.hidden or nil

	if (IsValid(self.editor)) then
		self.editor:RefreshScene()

		if (IsValid(self.editor.viewport)) then
			self.editor.viewport:SyncPreviews()
		end
	end
end

function ROW:OnMousePressed(code)
	if (!IsValid(self.editor)) then return end

	if (code == MOUSE_LEFT and self.def and self.kind != "area"
		and self:CursorPos() > self:GetWide() - gc.Scale(30)) then
		self:ToggleHidden()
		return
	end

	if (code == MOUSE_RIGHT and self.kind == "area" and self.zoneId) then
		ix.gratua.editor.Menu(gui.MouseX(), gui.MouseY(), {
			{text = L("eventSelect"), fn = function() self.editor:SelectArea(self.zoneId) end},
			{
				text = L("eventDeleteZone2"),
				accent = gc.colors.red,
				fn = function() self.editor:DeleteZone(self.zoneId) end
			}
		})

		return
	end

	if (code == MOUSE_RIGHT and self.entID and self.kind != "area") then
		ix.gratua.editor.Menu(gui.MouseX(), gui.MouseY(), {
			{text = L("eventSelect"), fn = function() self.editor:SelectEntity(self.entID) end},
			{
				text = self.def and self.def.hidden and L("eventShow") or L("eventHide"),
				fn = function() self:ToggleHidden() end
			},
			{
				text = L("actorRemoveEntry"),
				accent = gc.colors.red,
				fn = function() self.editor:DeleteEntity(self.entID) end
			}
		})

		return
	end

	if (self.kind == "area") then
		self.editor:SelectArea(self.zoneId)
	else
		self.editor:SelectEntity(self.entID)
	end
end

function ROW:Paint(w, h)
	local col = UI.EntKindColor(self.kind)

	if (self.selected) then
		surface.SetDrawColor(col.r, col.g, col.b, 26)
		surface.DrawRect(0, 0, w, h)
		surface.SetDrawColor(col.r, col.g, col.b, 255)
		surface.DrawRect(0, 0, gc.Scale(4), h)
	elseif (self:IsHovered()) then
		local c = gc.colors.red
		surface.SetDrawColor(c.r, c.g, c.b, 13)
		surface.DrawRect(0, 0, w, h)
	end

	surface.SetDrawColor(gc.colors.redGhost)
	surface.DrawRect(0, h - 1, w, 1)

	local bcx, bcy = gc.Scale(33), h * 0.5
	draw.NoTexture()

	if (self.selected) then
		surface.SetDrawColor(col.r, col.g, col.b, 255)
		surface.DrawPoly(HexPoly(bcx, bcy, gc.Scale(13)))
		gc.DrawText(
			self.num and tostring(self.num) or "·",
			gc.GetFont("disp", 14),
			bcx,
			bcy,
			gc.colors.ink,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	else
		local st = gc.colors.surfaceTop
		surface.SetDrawColor(st.r, st.g, st.b, 255)
		surface.DrawPoly(HexPoly(bcx, bcy, gc.Scale(13)))
		gc.DrawText(
			self.num and tostring(self.num) or "·",
			gc.GetFont("disp", 14),
			bcx,
			bcy,
			gc.WithAlpha(col, 200),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	KindGlyph(self.kind, gc.Scale(56), h * 0.5, gc.Scale(6), gc.WithAlpha(col, self.selected and 255 or 190))

	local tx = gc.Scale(72)
	local rightPad = gc.Scale(28)
	local nameFont = gc.GetFont("label", 15)
	local maxWidth = w - tx - rightPad
	local name = UI.Ellipsize(tostring(self.name or "?"), nameFont, maxWidth)

	gc.DrawText(
		name,
		nameFont,
		tx,
		h * 0.34,
		self.selected and col or gc.colors.txDim,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	local classFont = gc.GetFont("cond", 11)
	local class = UI.Ellipsize(tostring(self.class or ""), classFont, maxWidth)
	gc.DrawText(
		class,
		classFont,
		tx,
		h * 0.70,
		gc.colors.txFaint,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)

	if (self.num) then
		gc.DrawText(
			"◆",
			gc.GetFont("cond", 12),
			w - gc.Scale(14),
			h * 0.5,
			gc.colors.cyan,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	if (self.hidden) then
		surface.SetDrawColor(8, 6, 5, 140)
		surface.DrawRect(0, 0, w, h)
	end

	if (self.kind != "area") then
		gc.DrawText(
			self.hidden and "◌" or "◉",
			gc.GetFont("cond", 13),
			w - gc.Scale(30),
			h * 0.5,
			self.hidden and gc.colors.amber or gc.WithAlpha(gc.colors.txFaint, self:IsHovered() and 220 or 90),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
end

vgui.Register("ixEventSceneRow", ROW, "EditablePanel")

local GROUPS = {
	{title = "eventNextbotBots", kinds = {nextbot = true}},
	{title = "eventPropsNpc", kinds = {prop = true, npc = true, sent = true}},
	{title = "eventMapLogic", kinds = {maplogic = true, marker = true}}
}

local function Header(list, title, count)
	local h = list:Add("EditablePanel")
	h:Dock(TOP)
	h:DockMargin(0, gc.Scale(10), 0, gc.Scale(2))
	h:SetTall(gc.Scale(26))
	h.Paint = function(_, w, hh)
		local dcx, dcy, dr = gc.Scale(14), hh * 0.5, gc.Scale(3.5)
		draw.NoTexture()
		surface.SetDrawColor(gc.colors.red)
		surface.DrawPoly({
			{x = dcx, y = dcy - dr},
			{x = dcx + dr, y = dcy},
			{x = dcx, y = dcy + dr},
			{x = dcx - dr, y = dcy}
		})

		gc.DrawText(
			title,
			gc.GetFont("label", 12),
			gc.Scale(26),
			hh * 0.5,
			gc.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		gc.DrawText(
			tostring(count),
			gc.GetFont("cond", 12),
			w - gc.Scale(14),
			hh * 0.5,
			gc.colors.txFaint,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_CENTER
		)
	end
end

local function Matches(filter, def)
	if (!filter or filter == "") then return true end

	local hay = string.lower((def.name or "").." "..(def.class or "").." "..(def.id or ""))

	return string.find(hay, filter, 1, true) != nil
end

function ix.event.editorUI.RefreshScene(editor)
	local list = editor.list
	if (!IsValid(list)) then return end
	list:Clear()

	local ev = editor.eventDef
	local placed = (ev and ev.placedEntities) or {}
	local filter = editor.sceneFilter

	for _, grp in ipairs(GROUPS) do
		local rows = {}

		for _, def in ipairs(placed) do
			if (grp.kinds[def.kind] and Matches(filter, def)) then
				rows[#rows + 1] = def
			end
		end

		if (#rows > 0) then
			Header(list, L(grp.title), #rows)

			for _, def in ipairs(rows) do
				local row = list:Add("ixEventSceneRow")
				row:Dock(TOP)
				row:Setup(
					editor,
					def,
					def.kind,
					def.name or def.id,
					def.class,
					def.num,
					editor.selEntity == def.id
				)
			end
		end
	end

	local zones = ev and ix.event.NormalizeZones(ev) or {}
	if (#zones > 0) then
		Header(list, L("eventZonesAreas"), #zones)

		for i, z in ipairs(zones) do
			local verts = z.regionVerts
			local row = list:Add("ixEventSceneRow")
			row:Dock(TOP)
			row:Setup(
				editor,
				nil,
				"area",
				z.name or (L("eventZoneS2", i)),
				L("eventPolygonSPoints", (istable(verts) and #verts or 0)),
				i,
				editor.selType == "area" and editor.selZone == z.id,
				z.id
			)
		end
	end
end
