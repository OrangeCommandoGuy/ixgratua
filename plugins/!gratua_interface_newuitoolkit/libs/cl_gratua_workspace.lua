ix.gratua = ix.gratua or {}
ix.gratua.workspace = ix.gratua.workspace or {}

local GRAPHITE = Color(14, 14, 14)

ix.gratua.workspace.colors = {
	base = GRAPHITE,
	panel = GRAPHITE,
	rail = GRAPHITE,
	bar = Color(30, 30, 30),
	ruler = Color(22, 22, 22),
	control = Color(24, 24, 25),
	well = Color(9, 9, 9),
	line = Color(59, 59, 61),
	shadow = Color(12, 12, 13),
	grid = Color(40, 40, 42),
	hover = Color(46, 46, 48),
	selected = Color(40, 53, 69),
	text = Color(220, 220, 219),
	muted = Color(168, 168, 166),
	disabled = Color(129, 129, 129),
	accent = Color(128, 168, 209),
	warning = Color(215, 173, 101),
	camera = Color(111, 154, 180),
	actor = Color(113, 155, 135),
	cue = Color(158, 138, 174),
	shot = Color(117, 158, 176)
}

local WS = ix.gratua.workspace
local C = WS.colors
local FONT_SPEC = {
	body = {"Open Sans", 14, 500},
	heading = {"Open Sans", 14, 700},
	title = {"Open Sans", 17, 700},
	data = {"Consolas", 15, 500},
	menu = {"Open Sans", 13, 500}
}
local fonts = {}
local sheen = surface.GetTextureID("vgui/gradient-u")
local SHEEN = Color(255, 255, 255, 8)
local MIN_SCALE = 0.82
local MENU_FONT_MAX = 14
local MENU_COLUMN = 32
local DOCK = {
	top = 44,
	footer = 26,
	separator = 5,
	compactWidth = 1120,
	tree = 222,
	properties = 284,
	viewport = 600,
	minViewportHeight = 220,
	minTimelineHeight = 145
}

function ix.gratua.workspace.Scale(value)
	return math.max(1, math.floor(math.max(value * MIN_SCALE, ix.gratua.Scale(value)) + 0.5))
end

function ix.gratua.workspace.IsCompact(w)
	return w < math.max(DOCK.compactWidth, WS.Scale(DOCK.tree + DOCK.properties + DOCK.viewport))
end

function ix.gratua.workspace.DockLayout(w, h, fraction, active, focus, preferTree)
	local s = WS.Scale
	local top = math.min(h, s(DOCK.top))
	local footer = math.min(h - top, s(DOCK.footer))
	local gap = s(DOCK.separator)
	local body = math.max(0, h - top - footer)
	local tree, properties = 0, 0

	if (!focus and active != false) then
		if (!WS.IsCompact(w)) then
			tree = active != "propertiesOnly" and s(DOCK.tree) or 0
			properties = active != "treeOnly" and s(DOCK.properties) or 0
		elseif ((active == "properties" or active == "propertiesOnly") and !preferTree) then
			properties = math.min(s(DOCK.properties), math.floor(w * 0.36))
		else
			tree = math.min(s(DOCK.tree), math.floor(w * 0.34))
		end
	end

	local split = focus and 0 or math.min(body, gap)
	local minTimeline = math.min(body - split, s(DOCK.minTimelineHeight))
	local timeline = focus and 0 or math.Clamp(math.floor(body * fraction), minTimeline,
		math.max(minTimeline, body - s(DOCK.minViewportHeight) - split))
	local middle = math.max(0, body - timeline - split)
	local viewportX = tree > 0 and tree + gap or 0
	local viewportEnd = properties > 0 and w - properties - gap or w

	return {
		top = {x = 0, y = 0, w = w, h = top},
		tree = {x = 0, y = top, w = tree, h = middle},
		viewport = {x = viewportX, y = top, w = viewportEnd - viewportX, h = middle},
		properties = {x = w - properties, y = top, w = properties, h = middle},
		split = {x = 0, y = top + middle, w = w, h = split},
		timeline = {x = 0, y = top + middle + split, w = w, h = timeline},
		footer = {x = 0, y = h - footer, w = w, h = footer}
	}
end

function ix.gratua.workspace.ApplyBox(panel, box)
	local visible = box.w > 0 and box.h > 0
	if (panel:IsVisible() != visible) then panel:SetVisible(visible) end
	if (!visible) then return end

	panel:SetPos(box.x, box.y)
	panel:SetSize(box.w, box.h)
end

function ix.gratua.workspace.Font(role)
	local spec = FONT_SPEC[role] or FONT_SPEC.body
	local size = math.max(12, WS.Scale(spec[2]))
	if (role == "menu") then size = math.min(size, MENU_FONT_MAX) end

	local id = "ixWorkspace."..(role or "body").."."..size

	if (!fonts[id]) then
		surface.CreateFont(id, {font = spec[1], size = size, weight = spec[3], extended = true})
		fonts[id] = true
	end

	return id
end

function ix.gratua.workspace.Rect(color, x, y, w, h)
	if (w <= 0 or h <= 0) then return end

	surface.SetDrawColor(color)
	surface.DrawRect(x, y, w, h)
end

function ix.gratua.workspace.Band(w, h, fill)
	WS.Rect(fill or C.bar, 0, 0, w, h)
	if (w <= 0 or h < 2) then return end

	WS.Rect(C.grid, 0, h - 1, w, 1)
end

function ix.gratua.workspace.CommandBand(w, h)
	WS.Band(w, h)
	if (!sheen or w <= 0 or h < 2) then return end

	surface.SetTexture(sheen)
	surface.SetDrawColor(SHEEN)
	surface.DrawTexturedRect(0, 0, w, h - 1)
end

function ix.gratua.workspace.Recess(w, h)
	WS.Rect(C.well, 0, 0, w, h)
	if (w <= 0 or h < 2) then return end

	WS.Rect(C.shadow, 0, 0, w, 1)
	WS.Rect(C.line, 0, h - 1, w, 1)
end

local function ControlEdge(w, h, color)
	if (w < 2 or h < 2) then return end

	surface.SetDrawColor(color)
	surface.DrawOutlinedRect(0, 0, w, h)
end

local function MenuInk(option)
	return option:IsEnabled() and C.text or C.disabled
end

local function MenuOptionColours(option)
	option:SetTextStyleColor(MenuInk(option))
end

local function PaintMenuOption(option, w, h)
	if (option:IsEnabled() and (option:IsHovered() or option:IsDown() or option.Highlight)) then
		WS.Rect(C.selected, 0, 0, w, h)
	end

	if (option:GetChecked()) then
		local x, y = math.floor(MENU_COLUMN / 2), math.floor(h / 2)
		surface.SetDrawColor(MenuInk(option))
		surface.DrawLine(x - 4, y, x - 1, y + 3)
		surface.DrawLine(x - 1, y + 3, x + 4, y - 3)
	end

	return false
end

local function PaintSubmenuArrow(arrow, w, h)
	local x, y = math.floor(w / 2), math.floor(h / 2)
	surface.SetDrawColor(MenuInk(arrow:GetParent()))
	surface.DrawLine(x - 2, y - 4, x + 2, y)
	surface.DrawLine(x + 2, y, x - 2, y + 4)
end

local function PaintMenu(menu, w, h)
	if (!menu:GetPaintBackground()) then return end

	WS.Rect(C.panel, 0, 0, w, h)
	if (menu:GetDrawColumn()) then
		WS.Rect(C.well, 0, 0, math.min(MENU_COLUMN, w), h)
	end

	return true
end

local function PaintMenuBorder(menu, w, h)
	if (menu:GetPaintBackground() and menu:GetDrawBorder()) then ControlEdge(w, h, C.line) end
end

local function StyleMenu(menu, stock)
	if (stock and menu.ixGratuaStyled) then
		menu.AddOption = stock.AddOption
		menu.AddSubMenu = stock.AddSubMenu
		menu.AddSpacer = stock.AddSpacer
		menu:SetMinimumWidth(stock.width)
		menu:DockPadding(stock.left, stock.top, stock.right, stock.bottom)
	end

	menu.ixGratuaStyled = true
	menu.Paint = PaintMenu
	menu.PaintOver = PaintMenuBorder

	local addPanel = menu.AddPanel
	menu.AddPanel = function(parent, item)
		addPanel(parent, item)
		if (!item.GetMenu or !item.GetChecked) then return end

		item.ixGratuaStyled = true
		item.Paint = PaintMenuOption
		item.UpdateColours = MenuOptionColours
		item:SetFont(WS.Font("menu"))

		if (IsValid(item.SubMenuArrow)) then item.SubMenuArrow.Paint = PaintSubmenuArrow end
		if (IsValid(item.SubMenu)) then StyleMenu(item.SubMenu, stock) end
	end

	return menu
end

function ix.gratua.workspace.Menu(keepOpen, parent)
	local factory = ix.gratua.baseDermaMenu
	if (!factory) then return StyleMenu(DermaMenu(keepOpen, parent)) end

	local menu = factory(keepOpen, parent)
	local left, top, right, bottom = menu:GetDockPadding()
	local stock = {
		AddOption = menu.AddOption,
		AddSubMenu = menu.AddSubMenu,
		AddSpacer = menu.AddSpacer,
		width = menu:GetMinimumWidth(),
		left = left,
		top = top,
		right = right,
		bottom = bottom
	}

	return StyleMenu(menu, stock)
end

function ix.gratua.workspace.Text(text, role, x, y, width, color, align)
	if (width <= 0) then return end

	local font = WS.Font(role)
	local label = ix.gratua.editor.Ellipsize(tostring(text or ""), font, width)
	draw.SimpleText(label, font, x, y, color or C.text, align or TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

function ix.gratua.workspace.Heading(panel, title)
	panel.Paint = function(_, w, h)
		WS.Band(w, h, C.rail)
		WS.Text(title, "heading", WS.Scale(10), h / 2, w - WS.Scale(20))
	end
end

function ix.gratua.workspace.Fill(panel, color)
	panel.Paint = function(_, w, h) WS.Rect(color, 0, 0, w, h) end
	return panel
end

function ix.gratua.workspace.Button(parent, caption, action)
	local button = vgui.Create("DButton", parent)
	button:SetText("")
	button.caption = caption
	button.DoClick = action
	local press, release = button.OnKeyCodePressed, button.OnKeyCodeReleased
	button.OnKeyCodePressed = function(panel, code)
		if (code == KEY_SPACE) then return true end
		if (press) then return press(panel, code) end
	end
	button.OnKeyCodeReleased = function(panel, code)
		if (code == KEY_SPACE) then return true end
		if (release) then return release(panel, code) end
	end
	button.Paint = function(panel, w, h)
		local enabled = panel:IsEnabled()
		local active = enabled and (panel.Depressed or panel.selected)
		local fill = C.panel
		local edge = enabled and (panel.primary or panel:HasFocus()) and C.accent or C.grid

		if (enabled) then
			fill = active and C.selected or (panel:IsHovered() and C.hover or C.control)
		end

		WS.Rect(fill, 0, 0, w, h)
		ControlEdge(w, h, edge)

		if (w > 2 and h > 2 and enabled and panel.selected) then
			WS.Rect(C.accent, 1, h - 2, w - 2, 1)
		end

		local ink = enabled and (panel.ink or (panel.primary and C.accent) or C.text) or C.disabled
		WS.Text(panel.caption, "body", w / 2, h / 2, w - WS.Scale(8), ink, TEXT_ALIGN_CENTER)
	end

	return button
end

function ix.gratua.workspace.Choice(parent, caption, populate, commit, capture, hint)
	local button = WS.Button(parent, caption, function(control)
		if (!IsValid(control) or !control:IsEnabled()) then return end
		local current = capture()
		if (!current) then return end

		local menu = WS.Menu()
		populate(function(label, value)
			menu:AddOption(label, function()
				if (IsValid(control) and control:IsEnabled() and current()) then commit(value) end
			end)
		end)

		local x, y = control:LocalToScreen(0, control:GetTall())
		menu:Open(x, y)
	end)
	button:Dock(TOP)
	button:DockMargin(WS.Scale(8), WS.Scale(4), WS.Scale(8), WS.Scale(3))
	button:SetTall(WS.Scale(27))
	button:SetTooltip(hint or caption)

	return button
end

function ix.gratua.workspace.Row(parent, caption, detail, ink, action)
	local row = WS.Button(parent, caption, action)
	row.detail = detail
	row.ink = ink
	row.Paint = function(panel, w, h)
		local inset = panel.inset or WS.Scale(9)
		local mark = WS.Scale(5)
		local fill = panel.selected and C.selected or (panel:IsHovered() and C.hover or C.panel)
		WS.Rect(fill, 0, 0, w, h)
		WS.Rect(C.grid, 0, h - 1, w, 1)

		if (panel.selected or panel:HasFocus()) then
			WS.Rect(C.accent, 0, 0, 1, h)
		end

		if (panel.ink) then
			WS.Rect(panel.ink, inset, math.floor((h - mark) / 2), mark, mark)
			inset = inset + WS.Scale(12)
		end

		local reserve = panel.detail and WS.Scale(42) or WS.Scale(8)
		WS.Text(panel.caption, panel.strong and "heading" or "body", inset, h / 2, w - inset - reserve)

		if (panel.detail) then
			WS.Text(panel.detail, "data", w - WS.Scale(8), h / 2, reserve - WS.Scale(12), C.muted, TEXT_ALIGN_RIGHT)
		end
	end

	return row
end

function ix.gratua.workspace.Entry(parent, text, placeholder)
	local entry = vgui.Create("DTextEntry", parent)
	entry:SetFont(WS.Font("body"))
	entry:SetText(tostring(text or ""))
	entry:SetPlaceholderText(placeholder or "")
	entry:SetPlaceholderColor(C.muted)
	entry.ixWorkspaceText = true
	entry.Paint = function(panel, w, h)
		WS.Recess(w, h)
		if (panel:HasFocus()) then ControlEdge(w, h, C.accent) end
		if (!panel:HasFocus() and panel:GetText() == "") then
			WS.Text(panel:GetPlaceholderText(), "body", WS.Scale(5), h / 2, w - WS.Scale(10), C.muted)
			return
		end

		panel:DrawTextEntryText(C.text, C.selected, C.accent)
	end

	return entry
end

local SLIDER = {}
local SLIDER_TRACK_MIN = 32
local SLIDER_INSET = 4
local SLIDER_GAP = 10
local SLIDER_ENTRY_MIN = 44
local SLIDER_TRACK_HEIGHT = 4
local SLIDER_THUMB_WIDTH = 7
local SLIDER_THUMB_HEIGHT = 12
local SLIDER_MAX_DECIMALS = 6

local function SliderNumber(value)
	local number = tonumber(value)
	if (!number or number != number or math.abs(number) == math.huge) then return end

	return number
end

local function SliderValue(slider, value)
	local number = SliderNumber(value)
	if (!number) then return end
	if (number <= slider.minimum) then return slider.minimum end
	if (number >= slider.maximum) then return slider.maximum end

	return math.Clamp(math.Round(number, slider.decimals), slider.minimum, slider.maximum)
end

local function SliderCanEdit(slider)
	if (!IsValid(slider) or !system.HasFocus() or gui.IsGameUIVisible() or gui.IsConsoleVisible()) then return false end

	local panel = slider
	while (IsValid(panel)) do
		if (!panel:IsVisible() or !panel:IsEnabled()) then return false end
		panel = panel:GetParent()
	end

	return !slider.canEdit or slider.canEdit()
end

local function SliderGeometry(slider, width)
	local readout = math.max(WS.Scale(SLIDER_ENTRY_MIN), (slider.readoutWidth or 0) + WS.Scale(SLIDER_GAP))
	if (width < readout + WS.Scale(SLIDER_TRACK_MIN) or slider.minimum == slider.maximum) then return 0, 0, 0 end

	local entryX = width - readout

	return WS.Scale(SLIDER_INSET), entryX - WS.Scale(SLIDER_GAP), entryX
end

local function SliderAtCursor(slider, left, right)
	if (right <= left) then return end

	local fraction = math.Clamp((slider:CursorPos() - left) / (right - left), 0, 1)

	return SliderValue(slider, slider.minimum + fraction * (slider.maximum - slider.minimum))
end

local function UpdateSliderEntry(slider)
	slider.resetEntry = false
	if (!IsValid(slider.entry)) then return end

	local text = string.format(slider.format, slider.previewValue or slider.value)
	if (text != slider.entry:GetText()) then
		slider.entry:SetText(text)
	end
end

local function CommitSlider(slider, value)
	local candidate = SliderValue(slider, value)
	slider.value = candidate or slider.value
	UpdateSliderEntry(slider)
	if (candidate != nil and slider.onCommit) then
		slider.onCommit(candidate)
	end
end

local function PreviewSlider(slider, value)
	if (value == slider.previewValue) then return end

	slider.previewValue = value
	UpdateSliderEntry(slider)
	if (slider.onPreview) then
		slider.onPreview(value)
	end
end

function SLIDER:GetValue()
	return self.value
end

function SLIDER:SetValue(value)
	local candidate = SliderValue(self, value)
	if (candidate == nil) then return end

	self.value = candidate
	self:CancelDrag()
	if (IsValid(self)) then
		UpdateSliderEntry(self)
	end
end

function SLIDER:CancelDrag()
	if (!self.dragging) then return end

	self.dragging = false
	self:MouseCapture(false)
	PreviewSlider(self, nil)
end

function SLIDER:OnMousePressed(code)
	if (code != MOUSE_LEFT or self.dragging or !SliderCanEdit(self)) then return end

	local left, right, entryX = SliderGeometry(self, self:GetWide())
	if (right <= left or self:CursorPos() >= entryX) then return end

	self:RequestFocus()
	self.dragging = true
	self:MouseCapture(true)
	PreviewSlider(self, SliderAtCursor(self, left, right))
end

function SLIDER:OnMouseReleased(code)
	if (code != MOUSE_LEFT or !self.dragging) then return end

	local allowed = SliderCanEdit(self)
	local left, right = SliderGeometry(self, self:GetWide())
	local candidate = allowed and SliderAtCursor(self, left, right)
	self:CancelDrag()

	if (candidate and SliderCanEdit(self)) then
		CommitSlider(self, candidate)
	end
end

function SLIDER:OnFocusChanged(gained)
	if (!gained) then
		self:CancelDrag()
	end
end

function SLIDER:OnKeyCodePressed(code)
	if ((code != KEY_LEFT and code != KEY_RIGHT) or self.dragging or !SliderCanEdit(self)) then return end

	local step = (code == KEY_LEFT and -1 or 1) * 10 ^ -self.decimals
	CommitSlider(self, self.value + step)

	return true
end

function SLIDER:OnRemove()
	self:CancelDrag()
end

function SLIDER:Think()
	if (self.resetEntry) then
		UpdateSliderEntry(self)
	end

	if (!self.dragging) then return end

	local left, right = SliderGeometry(self, self:GetWide())
	if (right <= left or !SliderCanEdit(self) or !input.IsMouseDown(MOUSE_LEFT)) then
		self:CancelDrag()
		return
	end

	PreviewSlider(self, SliderAtCursor(self, left, right))
end

function SLIDER:PerformLayout(w, h)
	if (!IsValid(self.entry)) then return end

	local font = WS.Font("data")
	if (self.entry:GetFont() != font) then
		self.entry:SetFont(font)
		self.entry:SetFontInternal(font)
		surface.SetFont(font)
		local minWidth = surface.GetTextSize(string.format(self.format, self.minimum))
		local maxWidth = surface.GetTextSize(string.format(self.format, self.maximum))
		self.readoutWidth = math.max(minWidth, maxWidth)
	end

	local _, _, entryX = SliderGeometry(self, w)
	self.entry:SetPos(entryX, 0)
	self.entry:SetSize(w - entryX, h)
end

function SLIDER:Paint(w, h)
	local left, right = SliderGeometry(self, w)
	if (right <= left or h <= 0) then return end

	local ratio = ((self.previewValue or self.value) - self.minimum) / (self.maximum - self.minimum)
	local thumbX = left + math.Round(ratio * (right - left))
	local trackHeight = math.min(h, WS.Scale(SLIDER_TRACK_HEIGHT))
	local trackY = math.floor((h - trackHeight) / 2)
	local thumbWidth = math.min(left * 2, WS.Scale(SLIDER_THUMB_WIDTH))
	local thumbHeight = math.min(h, WS.Scale(SLIDER_THUMB_HEIGHT))
	local enabled = self:IsEnabled()
	local active = enabled and (self.dragging or self:HasFocus())

	WS.Rect(C.line, left, trackY, right - left, trackHeight)
	WS.Rect(enabled and C.accent or C.grid, left, trackY, thumbX - left, trackHeight)
	WS.Rect(active and C.accent or (enabled and C.text or C.disabled),
		thumbX - math.floor(thumbWidth / 2), math.floor((h - thumbHeight) / 2), thumbWidth, thumbHeight)
end

vgui.Register("ixGratuaWorkspaceSlider", SLIDER, "EditablePanel")

function ix.gratua.workspace.Slider(parent, value, minimum, maximum, decimals, onCommit, onPreview, canEdit)
	local slider = vgui.Create("ixGratuaWorkspaceSlider", parent)
	slider:SetMouseInputEnabled(true)
	slider:SetKeyboardInputEnabled(true)
	slider:SetCursor("sizewe")
	slider.minimum = SliderNumber(minimum) or 0
	slider.maximum = math.max(slider.minimum, SliderNumber(maximum) or 1)
	slider.decimals = math.floor(math.Clamp(SliderNumber(decimals) or 0, 0, SLIDER_MAX_DECIMALS))
	slider.format = "%."..slider.decimals .."f"
	slider.onCommit = onCommit
	slider.onPreview = onPreview
	slider.canEdit = canEdit
	slider.entry = WS.Entry(slider)
	slider.entry:SetEnterAllowed(false)
	slider:SetValue(SliderNumber(value) or slider.minimum)

	slider.entry.OnKeyCode = function(entry, code)
		if (code == KEY_ENTER and !slider.dragging and SliderCanEdit(slider)) then
			CommitSlider(slider, entry:GetText())
		elseif (code == KEY_ESCAPE) then
			UpdateSliderEntry(slider)
		end
	end
	slider.entry.OnFocusChanged = function(_, gained)
		slider.resetEntry = !gained
	end
	slider:SetTall(WS.Scale(26))

	return slider
end

local SECTION_INSET, SECTION_GAP, SECTION_HEIGHT = 10, 12, 26
local DISCLOSURE_HEIGHT, DISCLOSURE_TEXT_INSET, DISCLOSURE_ARM = 28, 26, 3

local function SectionLine(w, inset)
	WS.Rect(C.grid, inset, 0, w - inset * 2, 1)
end

function ix.gratua.workspace.Section(parent, caption)
	local row = WS.Label(parent, caption, "heading")
	row:Dock(TOP)
	row:DockMargin(0, WS.Scale(SECTION_GAP), 0, 0)
	row:SetTall(WS.Scale(SECTION_HEIGHT))

	row.Paint = function(panel, w, h)
		local inset = WS.Scale(SECTION_INSET)
		SectionLine(w, inset)
		WS.Text(panel.caption, "heading", inset, h / 2, w - inset * 2)
	end

	return row
end

function ix.gratua.workspace.Disclosure(parent, caption, expanded, action)
	local row = WS.Button(parent, caption, action)
	row:Dock(TOP)
	row:DockMargin(0, WS.Scale(SECTION_GAP), 0, 0)
	row:SetTall(WS.Scale(DISCLOSURE_HEIGHT))
	row:SetTooltip(caption)

	row.Paint = function(panel, w, h)
		local inset, pad = WS.Scale(SECTION_INSET), WS.Scale(DISCLOSURE_TEXT_INSET)
		local focused = panel:HasFocus()

		if (panel:IsHovered() or focused) then WS.Rect(C.hover, 0, 1, w, h - 1) end

		SectionLine(w, inset)
		WS.Text(panel.caption, "heading", pad, h / 2, w - pad - inset)

		local arm = WS.Scale(DISCLOSURE_ARM)
		local x, y = inset + arm, math.floor(h / 2)
		surface.SetDrawColor(focused and C.accent or C.muted)
		if (expanded) then
			surface.DrawLine(x - arm, y - 1, x, y + arm - 1)
			surface.DrawLine(x, y + arm - 1, x + arm, y - 1)
		else
			surface.DrawLine(x - 1, y - arm, x + arm - 1, y)
			surface.DrawLine(x + arm - 1, y, x - 1, y + arm)
		end
	end

	return row
end

function ix.gratua.workspace.Label(parent, caption, role, color)
	local label = vgui.Create("Panel", parent)
	label:SetMouseInputEnabled(false)
	label.caption = caption
	label.Paint = function(panel, w, h)
		WS.Text(panel.caption, role or "body", 0, h / 2, w, color)
	end

	return label
end

function ix.gratua.workspace.Flow(panels, w, h, widths, x, padding)
	local gap = WS.Scale(4)
	local y = padding or WS.Scale(5)
	x = x or WS.Scale(6)

	for i, panel in ipairs(panels) do
		local width = WS.Scale(widths[i])
		local fits = x + width + gap <= w
		panel:SetVisible(fits)

		if (fits) then
			panel:SetPos(x, y)
			panel:SetSize(width, h - y * 2)
			x = x + width + gap
		end
	end

	return x
end
