local PLUGIN = PLUGIN

local function ScaleWidth(px)
	return ix.gratua.ScaleW(px)
end

local function ScaleSize(px)
	return ix.gratua.Scale(px)
end

local function ED()
	return ix.gratua.editor
end

local EDITOR_WIDE = 560

local PANEL = {}

local function KeyLess(a, b)
	local ae = a:find("%.enabled$") != nil
	local be = b:find("%.enabled$") != nil

	if (ae != be) then return ae end
	return a < b
end

function PANEL:Init()
	local GC = ix.gratua

	self.state = {universal = {}, map = {}, mapName = game.GetMap()}
	self.scope = "universal"
	self.query = ""
	self.catCounts = {}
	self.overrideTotal = 0

	self.collapsed = PLUGIN.editorCollapsed

	self:SetSize(ScaleWidth(EDITOR_WIDE), ScrH())
	self:SetPos(ScrW(), 0)
	self:MoveTo(ScrW() - ScaleWidth(EDITOR_WIDE), 0, 0.15, 0, 0.6)
	self:MakePopup()

	self.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {
			alpha = 250,
			border = GC.colors.red,
			notch = GC.Notch(ScaleSize(18), "tltr")
		})
	end

	local header = self:Add("EditablePanel")
	header:Dock(TOP)
	header:SetTall(ScaleSize(74))
	GC.DockPadding(header, 20, 0, 12, 0)
	header.Paint = function(_, w, h)
		GC.DrawHeaderBand(0, 0, w, h, "red", {
			border = GC.colors.red,
			borderT = math.max(1, GC.Scale(3)),
			outline = true,
			notch = GC.Notch(ScaleSize(18), "tltr")
		})

		local inset = ScaleSize(20)
		GC.DrawGlowText(
			L("shaderCfgTitle"),
			GC.GetFont("disp", 26),
			GC.GetFont("disp", 26, 5),
			inset,
			h * 0.5 - ScaleSize(11),
			GC.colors.red,
			GC.colors.redGlow,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		GC.DrawAurText(
			"SHADER CONTROL · "..tostring(self.state.mapName):utf8upper(),
			GC.GetFont("aur", 11),
			inset,
			h * 0.5 + ScaleSize(15),
			GC.WithAlpha(GC.colors.redMid, 200),
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
	end

	local close = header:Add("ixGratuaButton")
	close:Dock(RIGHT)
	GC.DockMargin(close, 8, 18, 0, 18)
	close:SetButtonStyle("outline")
	close:SetAccent(GC.colors.red)
	close:SetActiveText("✕")
	close:SetWide(ScaleSize(44))
	close.DoClick = function() self:TryClose() end

	local scopeBar = self:Add("EditablePanel")
	scopeBar:Dock(TOP)
	scopeBar:SetTall(ScaleSize(54))
	GC.DockPadding(scopeBar, 16, 8, 16, 8)

	self.scopeButtons = {}

	local scopeWide = math.floor((ScaleWidth(EDITOR_WIDE) - ScaleSize(32) - ScaleSize(8)) * 0.5)

	for i, scope in ipairs({"universal", "map"}) do
		local btn = scopeBar:Add("ixGratuaButton")
		btn:Dock(LEFT)
		btn:SetWide(scopeWide)
		if (i > 1) then
			GC.DockMargin(btn, 8, 0, 0, 0)
		end
		btn:SetTextSizeRef(17)
		btn.DoClick = function() self:SetScope(scope) end
		self.scopeButtons[scope] = btn
	end

	local searchBar = self:Add("EditablePanel")
	searchBar:Dock(TOP)
	searchBar:SetTall(ScaleSize(52))
	GC.DockPadding(searchBar, 16, 6, 16, 10)

	local search = searchBar:Add("ixGratuaEntry")
	search:Dock(FILL)
	search:SetPlaceholderText(L("gcSearch"))
	search:SetUpdateOnType(true)
	search.OnValueChange = function(entry)
		self.query = string.lower(string.Trim(entry:GetValue() or ""))
		self:ApplyFilter()
	end

	local baseTyped = search.OnKeyCodeTyped
	search.OnKeyCodeTyped = function(entry, key)
		if (key == KEY_ESCAPE) then
			self:TryClose()
			return true
		end

		return baseTyped(entry, key)
	end

	self.search = search

	local footer = self:Add("EditablePanel")
	footer:Dock(BOTTOM)
	footer:SetTall(ScaleSize(64))
	GC.DockPadding(footer, 16, 10, 16, 12)
	footer.Paint = function(_, w, h)
		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(0, 0, w, math.max(1, GC.Scale(2)))

		GC.DrawText(
			L("shaderOverrideCount", self.overrideTotal),
			GC.GetFont("cond", 17),
			0,
			ScaleSize(14),
			GC.colors.txDim,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)

		GC.DrawText(
			L("shaderHint"),
			GC.GetFont("cond", 14),
			0,
			h - ScaleSize(14),
			GC.colors.txFaint,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	local reset = footer:Add("ixGratuaButton")
	reset:Dock(RIGHT)
	reset:SetWide(ScaleSize(110))
	reset:SetButtonStyle("outline")
	reset:SetAccent(GC.colors.red)
	reset:SetTextSizeRef(16)
	reset:SetActiveText(L("shaderResetScope"))
	reset.DoClick = function()
		local message = (self.scope == "map")
			and L("shaderResetConfirmMap", self.state.mapName)
			or L("shaderResetConfirmUniversal")

		ED().Confirm(message, function()
			if (IsValid(self)) then
				self:SendEdit({scope = self.scope, reset = true})
			end
		end)
	end

	self.scroll = self:Add("ixGratuaScroll")
	self.scroll:Dock(FILL)
	GC.DockMargin(self.scroll, 4, 0, 4, 0)

	self:BuildRows()
	self:RefreshAll()
	self:ApplyFilter()
end

function PANEL:BuildRows()
	local byCategory = {}
	local categoryKeys = {}

	for key, def in pairs(PLUGIN:GetOptionDefinitions()) do
		local cat = def.category or "Misc"
		byCategory[cat] = byCategory[cat] or {}
		table.insert(byCategory[cat], key)
		categoryKeys[cat] = def.categoryKey or categoryKeys[cat]
	end

	local cats = {}
	for cat in pairs(byCategory) do
		cats[#cats + 1] = cat
	end

	table.sort(cats)

	if (!self.collapsed) then
		self.collapsed = {}

		for _, cat in ipairs(cats) do
			self.collapsed[cat] = true
		end

		PLUGIN.editorCollapsed = self.collapsed
	end

	self.sections = {}

	for _, cat in ipairs(cats) do
		table.sort(byCategory[cat], KeyLess)

		local section = {category = cat, rows = {}}
		section.head = self:BuildSectionHead(cat, categoryKeys[cat])

		for _, key in ipairs(byCategory[cat]) do
			local row = self:BuildRow(key, PLUGIN.optionDefs[key])
			if (row) then
				section.rows[#section.rows + 1] = row
			end
		end

		self.sections[#self.sections + 1] = section
	end
end

function PANEL:BuildSectionHead(cat, categoryKey)
	local GC = ix.gratua
	local caption = categoryKey and L(categoryKey) or cat

	local head = self.scroll:Add("EditablePanel")
	head:Dock(TOP)
	GC.DockMargin(head, 12, 20, 12, 8)
	head:SetMouseInputEnabled(true)
	head:SetCursor("hand")

	local font = GC.GetFont("label", 19)
	surface.SetFont(font)
	local _, th = surface.GetTextSize(caption)
	head:SetTall(th + ScaleSize(10))

	head.Paint = function(_, w, h)
		local collapsed = self.collapsed[cat] and self.query == ""
		local base = h - ScaleSize(6)
		local chevW = ScaleSize(22)
		local count = self.catCounts[cat] or 0

		GC.DrawText(
			ED().Ellipsize(caption:utf8upper(), font, w - chevW - ScaleSize(56)),
			font,
			0,
			base,
			collapsed and GC.colors.redMid or GC.colors.red,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_BOTTOM
		)

		if (count > 0) then
			GC.DrawAurText(
				tostring(count),
				GC.GetFont("aur", 12),
				w - chevW - ScaleSize(8),
				base - ScaleSize(2),
				GC.colors.amber,
				TEXT_ALIGN_RIGHT,
				TEXT_ALIGN_BOTTOM
			)
		end

		local s = ScaleSize(5)
		local px, py = w - ScaleSize(8), base - s
		if (collapsed) then
			GC.DrawPoly({
				{x = px - s, y = py - s, u = 0, v = 0},
				{x = px, y = py, u = 0, v = 0},
				{x = px - s, y = py + s, u = 0, v = 0}
			}, GC.colors.redMid)
		else
			GC.DrawPoly({
				{x = px - s * 1.6, y = py - s * 0.5, u = 0, v = 0},
				{x = px + s * 0.2, y = py - s * 0.5, u = 0, v = 0},
				{x = px - s * 0.7, y = py + s, u = 0, v = 0}
			}, GC.colors.redMid)
		end

		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(0, h - math.max(1, GC.Scale(2)), w, math.max(1, GC.Scale(2)))
	end

	head.OnMousePressed = function()
		self.collapsed[cat] = !self.collapsed[cat]
		self:ApplyFilter()
		surface.PlaySound("ui/buttonrollover.wav")
	end

	return head
end

function PANEL:LayerValue(key)
	local layer = (self.scope == "map") and self.state.map or self.state.universal
	local explicit = layer[key]
	local value = explicit

	if (value == nil and self.scope == "map") then
		value = self.state.universal[key]
	end

	if (value == nil) then
		local def = PLUGIN.optionDefs[key]
		value = def and def.default
	end

	return value, explicit != nil
end

function PANEL:BuildRow(key, def)
	local GC = ix.gratua
	local bNumber = (def.type == "int" or def.type == "float" or def.type == "number")
	local help = def.helpKey and L(def.helpKey) or def.help

	local row = self.scroll:Add("EditablePanel")
	row:Dock(TOP)
	GC.DockMargin(row, 12, 2, 12, 2)
	row:SetTall(bNumber and ScaleSize(64) or ScaleSize(44))
	row:SetMouseInputEnabled(true)
	row:SetTooltip(help)
	row.searchText = string.lower(key.." "..tostring(help or "").." "..tostring(def.category or ""))

	local keyFont = GC.GetFont("cond", 16)
	local helpFont = GC.GetFont("cond", 13)

	row.Paint = function(s, w, h)
		if (s.bOverridden) then
			surface.SetDrawColor(GC.colors.red)
			surface.DrawRect(0, ScaleSize(3), math.max(1, GC.Scale(2)), h - ScaleSize(6))
		end

		local keyCol = s.bOverridden and GC.colors.tx or GC.colors.txDim

		if (bNumber) then
			GC.DrawText(key, keyFont, ScaleSize(10), ScaleSize(3), keyCol, TEXT_ALIGN_LEFT, TEXT_ALIGN_TOP)

			surface.SetFont(keyFont)
			local kw = surface.GetTextSize(key)
			local avail = w - kw - ScaleSize(56)
			if (avail > ScaleSize(60)) then
				GC.DrawText(
					ED().Ellipsize(tostring(help or ""), helpFont, avail),
					helpFont,
					w - ScaleSize(38),
					ScaleSize(5),
					GC.colors.txFaint,
					TEXT_ALIGN_RIGHT,
					TEXT_ALIGN_TOP
				)
			end
		else
			local reserved = (def.type == "bool") and ScaleSize(126) or ScaleSize(234)
			GC.DrawText(
				ED().Ellipsize(key, keyFont, w - reserved),
				keyFont,
				ScaleSize(10),
				h * 0.5,
				keyCol,
				TEXT_ALIGN_LEFT,
				TEXT_ALIGN_CENTER
			)
		end
	end

	local reset = row:Add("ixGratuaButton")
	reset:SetButtonStyle("outline")
	reset:SetAccent(GC.colors.red)
	reset:SetTextSizeRef(13)
	reset:SetActiveText("✕")
	reset:SetTooltip(L("shaderClearOverride"))
	reset.DoClick = function()
		self:SendEdit({scope = self.scope, key = key, clear = true})
	end
	row.reset = reset

	local control

	if (def.type == "bool") then
		control = row:Add("ixGratuaToggle")
		control.OnChanged = function(_, state)
			self:SendEdit({scope = self.scope, key = key, value = state})
		end
	elseif (bNumber) then
		control = row:Add("ixGratuaNumberSlider")
		control:SetRange(def.min or 0, def.max or 100, def.decimals or 0)
		control:SetUnbounded(def.min == nil or def.max == nil)
		control:SetAllowEmpty(true)
		control.OnValueFinal = function(_, value)
			if (value == nil) then
				self:SendEdit({scope = self.scope, key = key, clear = true})
			else
				self:SendEdit({scope = self.scope, key = key, value = value})
			end
		end
	else
		control = row:Add("ixGratuaEntry")

		local function Commit(entry)
			local value = string.Trim(entry:GetValue() or "")
			if (value == entry.ixLastShown) then return end

			entry.ixLastShown = value
			self:SendEdit({scope = self.scope, key = key, value = value})
		end

		control.OnEnter = Commit

		local baseLose = control.OnLoseFocus
		control.OnLoseFocus = function(entry)
			if (baseLose) then
				baseLose(entry)
			end
			Commit(entry)
		end
	end

	row.control = control

	row.PerformLayout = function(s, w, h)
		local rw = ScaleSize(26)
		reset:SetSize(rw, rw)

		if (bNumber) then
			local ch = ScaleSize(34)
			control:SetPos(ScaleSize(10), h - ch)
			control:SetSize(w - rw - ScaleSize(18), ch)
			reset:SetPos(w - rw, h - ch + (ch - rw) * 0.5)
		else
			local ch = ScaleSize(32)
			local cw = (def.type == "bool") and ScaleSize(72) or ScaleSize(180)
			control:SetSize(cw, ch)
			control:SetPos(w - rw - ScaleSize(8) - cw, (h - ch) * 0.5)
			reset:SetPos(w - rw, (h - rw) * 0.5)
		end
	end

	row.Refresh = function(s)
		local value, bOverridden = self:LayerValue(key)

		s.bOverridden = bOverridden
		reset:SetVisible(bOverridden)
		control:SetAlpha((self.scope == "map" and !bOverridden) and 150 or 255)

		if (def.type == "bool") then
			control:SetState(value and true or false)
		elseif (bNumber) then
			if (!control.dragging and !IsValid(control.entry)) then
				control:SetValue(tonumber(value) or 0, true)
			end
		else
			if (!control:HasFocus()) then
				local text = tostring(value or "")
				control:SetText(text)
				control.ixLastShown = text
			end
		end
	end

	return row
end

function PANEL:SendEdit(payload)
	local layer = (payload.scope == "map") and self.state.map or self.state.universal

	if (payload.reset) then
		table.Empty(layer)
	elseif (payload.clear) then
		layer[payload.key] = nil
	elseif (payload.key != nil) then
		layer[payload.key] = payload.value
	end

	netstream.Start("ixShaderEdit", payload)
	self:RefreshAll()
end

function PANEL:SetScope(scope)
	if (self.scope == scope) then return end

	self.scope = scope
	self:RefreshAll()
end

function PANEL:SetState(payload)
	self.state.universal = istable(payload.universal) and payload.universal or {}
	self.state.map = istable(payload.map) and payload.map or {}
	self.state.mapName = tostring(payload.mapName or game.GetMap())

	self:RefreshAll()
end

function PANEL:RefreshAll()
	local layer = (self.scope == "map") and self.state.map or self.state.universal

	self.catCounts = {}
	self.overrideTotal = 0

	for key in pairs(layer) do
		local def = PLUGIN.optionDefs[key]
		local cat = def and def.category or "Misc"
		self.catCounts[cat] = (self.catCounts[cat] or 0) + 1
		self.overrideTotal = self.overrideTotal + 1
	end

	for scope, btn in pairs(self.scopeButtons) do
		local active = self.scope == scope
		btn.bSelected = active
		btn:SetButtonStyle(active and "solid" or "outline")
		btn:SetActiveText(scope == "map" and L("shaderScopeMap") or L("shaderScopeUniversal"))
	end

	for _, section in ipairs(self.sections) do
		for _, row in ipairs(section.rows) do
			row:Refresh()
		end
	end
end

function PANEL:ApplyFilter()
	local searching = self.query != ""

	for _, section in ipairs(self.sections) do
		local collapsed = !searching and self.collapsed[section.category]
		local any = false

		for _, row in ipairs(section.rows) do
			local match = !searching or row.searchText:find(self.query, 1, true) != nil
			row:SetVisible(match and !collapsed or false)
			any = any or match
		end

		section.head:SetVisible(any)
	end

	self.scroll:InvalidateLayout()

	local canvas = self.scroll.GetCanvas and self.scroll:GetCanvas()
	if (IsValid(canvas)) then
		canvas:InvalidateLayout(true)
	end
end

function PANEL:TryClose()
	if (self.bClosing) then return end
	self.bClosing = true

	self:MoveTo(ScrW(), 0, 0.15, 0, 0.6, function()
		if (IsValid(self)) then
			self:Remove()
		end
	end)
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE) then
		self:TryClose()
		return true
	end
end

function PANEL:OnRemove()
	netstream.Start("ixShaderEditorClosed")

	if (ix.gui.shaderConfig == self) then
		ix.gui.shaderConfig = nil
	end
end

vgui.Register("ixShaderConfig", PANEL, "EditablePanel")

netstream.Hook("ixShaderEditorState", function(payload)
	if (!istable(payload)) then return end

	local panel = ix.gui.shaderConfig

	if (!IsValid(panel)) then
		if (!payload.open) then return end

		panel = vgui.Create("ixShaderConfig")
		ix.gui.shaderConfig = panel
	end

	panel:SetState(payload)
end)
