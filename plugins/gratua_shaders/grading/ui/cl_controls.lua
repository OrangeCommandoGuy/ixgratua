ix.colorgrade = ix.colorgrade or {}
ix.colorgrade.ui = ix.colorgrade.ui or {}

ix.colorgrade.ui.colors = {
	background = Color(15, 15, 15),
	panel = Color(25, 25, 25),
	raised = Color(34, 34, 34),
	hover = Color(46, 46, 46),
	line = Color(62, 62, 62),
	text = Color(230, 230, 230),
	muted = Color(166, 166, 166),
	disabled = Color(110, 110, 110),
	accent = Color(175, 53, 53),
	warning = Color(230, 181, 108),
	red = Color(226, 107, 107),
	green = Color(119, 205, 140),
	blue = Color(114, 160, 231),
	grid = Color(43, 43, 43),
	scrim = Color(0, 0, 0, 190)
}

local GC = ix.gratua
local UI = ix.colorgrade.ui
local C = UI.colors
local CURVE_LIMIT = ix.colorgrade.MAX_CURVE_POINTS
local CURVE_EPSILON = 0.001
local CURVE_SAMPLES = 128
local BUTTON_MARK_INSET = 8
local BUTTON_MARK_BOTTOM = 4
local WHEEL_SEGMENTS = 48
local WHEEL_RINGS = 8
local CHANNELS = ix.colorgrade.CURVE_CHANNELS
local SCOPE_TITLES = {
	histogram = "gradeHistogram",
	waveform = "gradeWaveform",
	vectorscope = "gradeVectorscope"
}
local SCOPE_INKS = {}
local SCOPE_LEVELS = 16

for index = 1, SCOPE_LEVELS do
	SCOPE_INKS[index] = Color(199, 221, 204, 40 + index / SCOPE_LEVELS * 215)
end

function ix.colorgrade.ui.Scale(value)
	return math.Round(GC.Scale(value))
end

function ix.colorgrade.ui.ApplyMetrics(panel)
	if (panel.gradeHeightRef) then
		panel:SetTall(UI.Scale(panel.gradeHeightRef))
	end

	local margin = panel.gradeMarginRef
	if (margin) then
		panel:DockMargin(UI.Scale(margin[1]), UI.Scale(margin[2]), UI.Scale(margin[3]), UI.Scale(margin[4]))
	end

	local padding = panel.gradePaddingRef
	if (padding) then
		panel:DockPadding(UI.Scale(padding[1]), UI.Scale(padding[2]), UI.Scale(padding[3]), UI.Scale(padding[4]))
	end

	if (panel.gradeTextSizeRef) then
		panel:SetFont(GC.GetFont("body", panel.gradeTextSizeRef))
	end
end

function ix.colorgrade.ui.RescaleTree(panel)
	UI.ApplyMetrics(panel)
	local height = 0

	for _, child in ipairs(panel:GetChildren()) do
		if (!IsValid(child)) then continue end

		UI.RescaleTree(child)

		if (child.gradePageChild) then
			height = height + UI.Scale(child.gradeHeightRef) + UI.Scale(child.gradeGapRef or 0)
		end
	end

	if (panel.gradeAutoHeight) then
		panel.childrenHeight = height
		panel:SetTall(height)
	end

	panel:InvalidateLayout()
end

function ix.colorgrade.ui.Text(text, x, y, width, size, color, align)
	local font = GC.GetFont("body", size or 20)
	local fitted = GC.editor.Ellipsize(tostring(text or ""), font, math.max(0, width))

	GC.DrawText(fitted, font, x, y, color or C.text, align or TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER, true)
end

function ix.colorgrade.ui.Fill(x, y, w, h, color)
	GC.DrawNotchedRect(x, y, w, h, color)
end

function ix.colorgrade.ui.Line(x1, y1, x2, y2, color)
	surface.SetDrawColor(color or C.line)
	surface.DrawLine(x1, y1, x2, y2)
end

function ix.colorgrade.ui.ClearTooltips(panel)
	if (!IsValid(panel)) then return end

	panel:SetTooltip(nil)
	panel.ixTooltip = nil
	panel.gradeHintText = nil
	panel.gradeHintPopulate = nil
	panel.gradeHintBound = nil

	for _, child in ipairs(panel:GetChildren()) do
		UI.ClearTooltips(child)
	end

	return panel
end

ix.colorgrade.ui.SetHint = ix.colorgrade.ui.ClearTooltips

function ix.colorgrade.ui.Button(parent, phrase, callback, primary)
	local button = parent:Add("ixGratuaButton")
	button:SetActiveText(L(phrase))
	button:SetTextSizeRef(19)
	UI.ClearTooltips(button)
	button.primary = primary
	button.DoClick = callback
	button.GetButtonFont = function(control)
		return GC.GetFont("body", control:GetTextSizeRef())
	end
	local basePaint = button.Paint
	button.Paint = function(control, w, h)
		control:SetButtonStyle(control.primary and "solid" or "outline")
		control:SetAccent(control.primary and C.accent or (control.selected and C.text or C.muted))
		control:SetAccentHot(control.primary and C.accent or C.text)
		local result = basePaint(control, w, h)

		if (control.selected and !control.primary) then
			local inset = UI.Scale(BUTTON_MARK_INSET)
			local bottom = h - UI.Scale(BUTTON_MARK_BOTTOM)
			UI.Line(inset, bottom, w - inset, bottom, C.accent)
		end

		return result
	end

	return button
end

function ix.colorgrade.ui.Label(parent, text, size, muted)
	local label = parent:Add("DLabel")
	label.gradeTextSizeRef = size or 20
	UI.ApplyMetrics(label)
	label:SetTextColor(muted and C.muted or C.text)
	label:SetText(text)
	label:SetMouseInputEnabled(false)

	return label
end

function ix.colorgrade.ui.Entry(parent, multiline)
	local entry = parent:Add("ixGratuaEntry")
	entry:SetEntryFont("body", 20)
	entry:SetTextColor(C.text)
	entry:SetPlaceholderColor(C.muted)
	entry:SetCursorColor(C.text)
	entry:SetHighlightColor(C.accent)
	entry:SetTextInsetRef(8)
	entry:SetTextInsetTopRef(4)
	entry:SetMultiline(multiline == true)
	entry:SetFlat(true, function(control, w, h)
		UI.Fill(0, 0, w, h, C.background)
		GC.DrawNotchedBorder(
			0,
			0,
			w,
			h,
			control:HasFocus() and C.muted or C.line,
			math.max(1, UI.Scale(1))
		)
	end)
	local baseThink = entry.Think
	entry.Think = function(control)
		baseThink(control)
		control:SetTextColor(C.text)
	end
	UI.ClearTooltips(entry)

	return entry
end

local PANEL = {}

function PANEL:Init()
	self:SetTall(UI.Scale(44))
	self.slider = self:Add("ixGratuaNumberSlider")
	self.slider:SetAccent(C.muted)
	self.slider.OnValueChanged = function(_, value)
		if (!self.syncing and self.OnValueChanged) then
			self:OnValueChanged(value, false)
		end
	end
	self.slider.OnValueFinal = function(_, value)
		if (!self.syncing and self.OnValueChanged) then
			self:OnValueChanged(value, true)
		end
	end

	self.commitEdit = self.slider.CommitEdit
	self.slider.CommitEdit = function() return self:TryCommitInput() end

	local baseBeginEdit = self.slider.BeginEdit

	self.slider.BeginEdit = function(control)
		baseBeginEdit(control)

		local entry = control.entry
		if (!IsValid(entry) or entry.gradeCancelBound) then return end

		entry.gradeCancelBound = true
		UI.ClearTooltips(entry)
		entry:SetFlat(true)
		local baseKeyTyped = entry.OnKeyCodeTyped
		entry.OnKeyCodeTyped = function(owner, key)
			if (key == KEY_ESCAPE and self.OnCancelEdit) then
				self:OnCancelEdit()
			end

			return baseKeyTyped(owner, key)
		end
	end

	local basePressed = self.slider.OnMousePressed
	self.slider.OnMousePressed = function(control, code)
		if (code == MOUSE_RIGHT and self.definition) then
			if (!self:TryCommitInput()) then return end

			control:SetValue(self.definition.default, true)
			self:OnValueChanged(self.definition.default, true)

			return
		end

		if (code == MOUSE_LEFT and control:CursorPos() < control:TrackW() and !self:TryCommitInput()) then
			return
		end

		return basePressed(control, code)
	end

	local baseWheeled = self.slider.OnMouseWheeled
	self.slider.OnMouseWheeled = function(control, delta)
		local modifying = input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_LCONTROL)
		if (modifying and !self:TryCommitInput()) then return false end

		return baseWheeled(control, delta)
	end
end

function PANEL:SetDefinition(definition)
	self.definition = definition
	self.caption = L(definition.label)
	self.slider:SetRange(definition.min, definition.max, definition.decimals or 0)
end

function PANEL:SetValue(value)
	if (self.slider.dragging or IsValid(self.slider.entry)) then return end

	self.syncing = true
	self.slider:SetValue(value, true)
	self.syncing = false
end

function PANEL:TryCommitInput()
	local entry = self.slider.entry
	if (!IsValid(entry)) then return true end

	local text = string.Trim(entry:GetValue() or "")
	local value = tonumber((text:gsub("[%s,]", "")))

	if (!ix.colorgrade.IsFinite(value)) then
		return false, "gradeInvalidParameter", entry
	end

	self.commitEdit(self.slider, text)

	return true
end

function PANEL:PerformLayout(w, h)
	local labelW = math.floor(w * 0.44)
	self.slider:SetPos(labelW, 0)
	self.slider:SetSize(math.max(0, w - labelW), h)
end

function PANEL:Paint(w, h)
	UI.Text(self.caption, 0, h * 0.5, w * 0.43 - UI.Scale(6), 20, C.text)
end

vgui.Register("ixColorGradeParameter", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self.channel = "master"
	self.points = {{0, 0}, {1, 1}}
	self:SetMouseInputEnabled(true)
	self:SetKeyboardInputEnabled(true)
	self:SetCursor("crosshair")

	self:BuildSamples()
end

function PANEL:SetSession(session)
	self.session = session
	self:Refresh()
end

function PANEL:SetChannel(channel)
	self.channel = channel
	self.selected = nil
	self:Refresh()
end

function PANEL:Refresh()
	if (self.dragging or !self.session) then return end

	local source = self.session:GetDocument().curves[self.channel]
	if (self.sourceCurve == source and self.sourceChannel == self.channel
		and self.sourceSession == self.session) then return end

	self.sourceCurve = source
	self.sourceChannel = self.channel
	self.sourceSession = self.session
	self.points = table.Copy(source)
	self:BuildSamples()
end

function PANEL:BuildSamples()
	self.samples = self.samples or {}

	for index = 0, CURVE_SAMPLES do
		local x = index / CURVE_SAMPLES
		self.samples[index + 1] = ix.colorgrade.SampleCurve(self.points, x)
	end
end

function PANEL:GetPlot()
	local inset = UI.Scale(22)

	return inset, inset, math.max(1, self:GetWide() - inset * 2), math.max(1, self:GetTall() - inset * 2)
end

function PANEL:PointAtCursor()
	local x, y = self:CursorPos()
	local left, top, w, h = self:GetPlot()

	return math.Clamp((x - left) / w, 0, 1), math.Clamp(1 - (y - top) / h, 0, 1)
end

function PANEL:NearestPoint()
	local mx, my = self:CursorPos()
	local left, top, w, h = self:GetPlot()
	local distance = UI.Scale(13) ^ 2
	local nearest

	for index, point in ipairs(self.points) do
		local dx = left + point[1] * w - mx
		local dy = top + (1 - point[2]) * h - my
		local current = dx * dx + dy * dy

		if (current < distance) then
			distance = current
			nearest = index
		end
	end

	return nearest
end

function PANEL:Submit(final)
	if (!self.session) then return end

	local changed = self.session:SetCurve(self.channel, self.points, false)

	if (!changed) then
		self.points = table.Copy(self.session:GetDocument().curves[self.channel])
		self.sourceCurve = nil
	end

	self:BuildSamples()

	if (final and self.session:Commit() and self.OnCommitted) then
		self:OnCommitted()
	end
end

function PANEL:OnMousePressed(code)
	if (!self.session) then return end

	local nearest = self:NearestPoint()

	if (code == MOUSE_RIGHT) then
		if (nearest and nearest > 1 and nearest < #self.points) then
			table.remove(self.points, nearest)
			self.selected = nil
			self:Submit(true)
		end

		return
	end

	if (code != MOUSE_LEFT) then return end

	self:RequestFocus()

	if (!nearest and #self.points < CURVE_LIMIT) then
		local x, y = self:PointAtCursor()

		for index = 2, #self.points do
			local previous = self.points[index - 1][1]
			local following = self.points[index][1]

			if (x > previous + CURVE_EPSILON and x < following - CURVE_EPSILON) then
				table.insert(self.points, index, {x, y})
				nearest = index

				break
			end
		end
	end

	if (!nearest) then return end

	self.selected = nearest
	self.dragging = true
	self:MouseCapture(true)
	self:MovePoint()
end

function PANEL:MovePoint()
	if (!self.selected) then return end

	local x, y = self:PointAtCursor()
	local index = self.selected

	if (index == 1) then
		x = 0
	elseif (index == #self.points) then
		x = 1
	else
		local previous = self.points[index - 1][1]
		local following = self.points[index + 1][1]
		local spacing = math.min(CURVE_EPSILON, (following - previous) * 0.25)
		x = math.Clamp(x, previous + spacing, following - spacing)

		if (x <= previous or x >= following) then
			x = self.points[index][1]
		end
	end

	self.points[index] = {x, y}
	self:Submit(false)
end

function PANEL:OnMouseReleased()
	if (!self.dragging) then return end

	self.dragging = false
	self:MouseCapture(false)
	self:Submit(true)
	self:Refresh()
end

function PANEL:OnKeyCodeTyped(key)
	if ((key == KEY_DELETE or key == KEY_BACKSPACE) and self.selected
		and self.selected > 1 and self.selected < #self.points) then
		table.remove(self.points, self.selected)
		self.selected = nil
		self:Submit(true)
	end
end

function PANEL:Think()
	if (!self.dragging) then return end

	if (!input.IsMouseDown(MOUSE_LEFT)) then
		self:OnMouseReleased()

		return
	end

	self:MovePoint()
end

function PANEL:Paint(w, h)
	UI.Fill(0, 0, w, h, C.background)

	local left, top, plotW, plotH = self:GetPlot()

	for index = 0, 4 do
		local fraction = index / 4
		UI.Line(left + plotW * fraction, top, left + plotW * fraction, top + plotH, C.grid)
		UI.Line(left, top + plotH * fraction, left + plotW, top + plotH * fraction, C.grid)
	end

	UI.Line(left, top + plotH, left + plotW, top, C.line)

	local color = C[self.channel] or C.text
	local stroke = math.max(1, UI.Scale(1))

	for index = 1, #self.samples - 1 do
		UI.Line(
			left + (index - 1) / CURVE_SAMPLES * plotW,
			top + (1 - self.samples[index]) * plotH,
			left + index / CURVE_SAMPLES * plotW,
			top + (1 - self.samples[index + 1]) * plotH,
			color
		)
	end

	for index, point in ipairs(self.points) do
		local x = left + point[1] * plotW
		local y = top + (1 - point[2]) * plotH
		local radius = UI.Scale(index == self.selected and 5 or 4)
		UI.Fill(x - radius, y - radius, radius * 2, radius * 2, color)
		UI.Fill(
			x - radius + stroke,
			y - radius + stroke,
			radius * 2 - stroke * 2,
			radius * 2 - stroke * 2,
			C.background
		)
	end

	UI.Text("0", left, h - UI.Scale(10), UI.Scale(30), 15, C.muted)
	UI.Text("1", left + plotW, h - UI.Scale(10), UI.Scale(30), 15, C.muted, TEXT_ALIGN_RIGHT)

	if (self.selected and self.points[self.selected]) then
		local point = self.points[self.selected]
		UI.Text(
			string.format("%.3f / %.3f", point[1], point[2]),
			w * 0.5,
			UI.Scale(11),
			w - UI.Scale(30),
			16,
			C.text,
			TEXT_ALIGN_CENTER
		)
	end
end

vgui.Register("ixColorGradeCurve", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self.hue = 0
	self.saturation = 0
	self.geometry = {}
	self:SetMouseInputEnabled(true)
	self:SetCursor("crosshair")
end

function PANEL:SetSession(session, prefix)
	self.session = session
	self.prefix = prefix
	self:Refresh()
end

function PANEL:Refresh()
	if (!self.session or self.dragging) then return end

	local params = self.session:GetDocument().params
	self.hue = params[self.prefix.."Hue"]
	self.saturation = params[self.prefix.."Sat"]
end

function PANEL:PerformLayout(w, h)
	self.radius = math.max(1, math.min(w, h) * 0.5 - UI.Scale(7))
	self.geometry = {}

	for ring = 1, WHEEL_RINGS do
		local inner = self.radius * (ring - 1) / WHEEL_RINGS
		local outer = self.radius * ring / WHEEL_RINGS

		for segment = 0, WHEEL_SEGMENTS - 1 do
			local a = segment / WHEEL_SEGMENTS * math.pi * 2
			local b = (segment + 1) / WHEEL_SEGMENTS * math.pi * 2
			self.geometry[#self.geometry + 1] = {
				color = HSVToColor((segment + 0.5) / WHEEL_SEGMENTS * 360, ring / WHEEL_RINGS, 0.72),
				vertices = {
					{x = w * 0.5 + math.cos(a) * inner, y = h * 0.5 + math.sin(a) * inner},
					{x = w * 0.5 + math.cos(a) * outer, y = h * 0.5 + math.sin(a) * outer},
					{x = w * 0.5 + math.cos(b) * outer, y = h * 0.5 + math.sin(b) * outer},
					{x = w * 0.5 + math.cos(b) * inner, y = h * 0.5 + math.sin(b) * inner}
				}
			}
		end
	end
end

function PANEL:MoveWheel()
	local x, y = self:CursorPos()
	local dx = x - self:GetWide() * 0.5
	local dy = y - self:GetTall() * 0.5
	local distance = math.sqrt(dx * dx + dy * dy)
	local hue = math.deg(math.atan2(dy, dx)) % 360
	local saturation = math.Clamp(distance / (self.radius or 1), 0, 1) * 100

	if (input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)) then
		saturation = math.Round(saturation)
		hue = math.Round(hue)
	end

	self.hue = hue
	self.saturation = saturation

	self.session:SetParameter(self.prefix.."Hue", hue, false)
	self.session:SetParameter(self.prefix.."Sat", saturation, false)
end

function PANEL:OnMousePressed(code)
	if (!self.session) then return end

	if (code == MOUSE_RIGHT) then
		if (self.OnBeforeEdit and !self:OnBeforeEdit()) then return end

		self.session:SetParameter(self.prefix.."Hue", 0, false)
		self.session:SetParameter(self.prefix.."Sat", 0, false)

		if (self.session:Commit() and self.OnCommitted) then
			self:OnCommitted()
		end

		self:Refresh()

		return
	end

	if (code != MOUSE_LEFT) then return end
	if (self.OnBeforeEdit and !self:OnBeforeEdit()) then return end

	self.dragging = true
	self:MouseCapture(true)
	self:MoveWheel()
end

function PANEL:OnMouseReleased()
	if (!self.dragging) then return end

	self.dragging = false
	self:MouseCapture(false)

	if (self.session:Commit() and self.OnCommitted) then
		self:OnCommitted()
	end

	self:Refresh()
end

function PANEL:Think()
	if (!self.dragging) then return end

	if (!input.IsMouseDown(MOUSE_LEFT)) then
		self:OnMouseReleased()

		return
	end

	self:MoveWheel()
end

function PANEL:Paint(w, h)
	draw.NoTexture()

	for _, wedge in ipairs(self.geometry) do
		surface.SetDrawColor(wedge.color)
		surface.DrawPoly(wedge.vertices)
	end

	local radius = self.radius or 1
	local angle = math.rad(self.hue)
	local distance = radius * self.saturation / 100
	local x = w * 0.5 + math.cos(angle) * distance
	local y = h * 0.5 + math.sin(angle) * distance
	local marker = UI.Scale(4)
	local stroke = math.max(1, UI.Scale(1))

	UI.Line(w * 0.5 - UI.Scale(4), h * 0.5, w * 0.5 + UI.Scale(4), h * 0.5, C.line)
	UI.Line(w * 0.5, h * 0.5 - UI.Scale(4), w * 0.5, h * 0.5 + UI.Scale(4), C.line)
	UI.Fill(
		x - marker - stroke,
		y - marker - stroke,
		marker * 2 + stroke * 2,
		marker * 2 + stroke * 2,
		C.background
	)
	UI.Fill(x - marker, y - marker, marker * 2, marker * 2, C.text)
end

vgui.Register("ixColorGradeWheel", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self:SetMouseInputEnabled(true)
	self:SetCursor("arrow")
end

function PANEL:SetSession(session)
	self.session = session
end

function PANEL:GetImageBounds(w, h)
	local aspect = ScrW() / math.max(1, ScrH())
	local imageW = math.min(w, h * aspect)
	local imageH = imageW / aspect

	return (w - imageW) * 0.5, (h - imageH) * 0.5, imageW, imageH
end

function PANEL:MoveSplit()
	if (!self.session) then return end

	local x = self:CursorPos()
	local left, _, width = self:GetImageBounds(self:GetWide(), self:GetTall())
	self.session.split = math.Clamp((x - left) / math.max(1, width), 0, 1)
end

function PANEL:OnMousePressed(code)
	if (code != MOUSE_LEFT or !self.session or self.session.compare != "split") then return end

	self.dragging = true
	self:MouseCapture(true)
	self:MoveSplit()
end

function PANEL:OnMouseReleased()
	self.dragging = false
	self:MouseCapture(false)
end

function PANEL:Think()
	if (!self.dragging) then return end

	if (!input.IsMouseDown(MOUSE_LEFT)) then
		self:OnMouseReleased()

		return
	end

	self:MoveSplit()
end

function PANEL:Paint(w, h)
	UI.Fill(0, 0, w, h, C.background)

	if (!self.session) then return end

	local left, top, imageW, imageH = self:GetImageBounds(w, h)
	local mode = self.session.compare or "graded"
	local doc = self.session.preview and self.session:GetDocument() or ix.colorgrade.published

	local drawn = ix.colorgrade.DrawPreview
		and ix.colorgrade.DrawPreview(left, top, imageW, imageH, mode, self.session.split, doc)
	local ready, errorKey = false, "gradeUnavailable"

	if (ix.colorgrade.DrawPreview and ix.colorgrade.GetRenderStatus) then
		ready, errorKey = ix.colorgrade.GetRenderStatus()
	end

	if (!drawn) then
		UI.Text(
			L(errorKey or "gradePreviewWarming"),
			w * 0.5,
			h * 0.5,
			w - UI.Scale(40),
			22,
			C.muted,
			TEXT_ALIGN_CENTER
		)

		return
	end

	if (!ready or errorKey) then
		UI.Fill(0, 0, w, UI.Scale(36), C.panel)
		UI.Text(
			L(errorKey or "gradePreviewWarming"),
			w * 0.5,
			UI.Scale(18),
			w - UI.Scale(40),
			18,
			C.warning,
			TEXT_ALIGN_CENTER
		)
	end

	if (mode == "split") then
		local splitX = left + imageW * self.session.split
		UI.Line(splitX, top, splitX, top + imageH, C.text)
		UI.Fill(splitX - UI.Scale(7), top + imageH * 0.5 - UI.Scale(13), UI.Scale(14), UI.Scale(26), C.text)
		UI.Text(L("gradeOriginal"), left + UI.Scale(12), top + UI.Scale(20), imageW * 0.4, 18, C.text)
		UI.Text(
			L("gradeGraded"),
			left + imageW - UI.Scale(12),
			top + UI.Scale(20),
			imageW * 0.4,
			18,
			C.text,
			TEXT_ALIGN_RIGHT
		)
	end

	if (self.session.freeze) then
		UI.Text(L("gradeFrozen"), w - UI.Scale(16), h - UI.Scale(20), w * 0.5, 18, C.warning, TEXT_ALIGN_RIGHT)
	end
end

vgui.Register("ixColorGradePreview", PANEL, "EditablePanel")

PANEL = {}

function PANEL:Init()
	self.kind = "histogram"
	self:SetMouseInputEnabled(false)
end

function PANEL:SetKind(kind)
	self.kind = kind
end

function PANEL:Paint(w, h)
	UI.Fill(0, 0, w, h, C.background)

	local left = UI.Scale(28)
	local top = UI.Scale(45)
	local plotW = math.max(1, w - left - UI.Scale(12))
	local plotH = math.max(1, h - top - UI.Scale(20))
	UI.Text(L(SCOPE_TITLES[self.kind]), UI.Scale(10), UI.Scale(14), w - UI.Scale(20), 18, C.muted)
	UI.Text(L("gradeScopesSource"), UI.Scale(10), UI.Scale(32), w - UI.Scale(20), 13, C.muted)

	for index = 0, 4 do
		local fraction = index / 4
		UI.Line(left, top + fraction * plotH, left + plotW, top + fraction * plotH, C.grid)
		UI.Line(left + fraction * plotW, top, left + fraction * plotW, top + plotH, C.grid)
	end

	local scopes = ix.colorgrade.GetScopes and ix.colorgrade.GetScopes()
	local data = scopes and scopes[self.kind]

	if (!data) then
		UI.Text(
			L("gradeScopesWarming"),
			w * 0.5,
			top + plotH * 0.5,
			w - UI.Scale(30),
			17,
			C.muted,
			TEXT_ALIGN_CENTER
		)

		return
	end

	if (self.kind == "histogram") then
		local maximum = 1

		for _, channel in ipairs(CHANNELS) do
			for _, value in ipairs(data[channel] or {}) do
				maximum = math.max(maximum, value)
			end
		end

		for _, channel in ipairs(CHANNELS) do
			local bins = data[channel] or {}

			for index = 2, #bins do
				UI.Line(
					left + (index - 2) / math.max(1, #bins - 1) * plotW,
					top + (1 - bins[index - 1] / maximum) * plotH,
					left + (index - 1) / math.max(1, #bins - 1) * plotW,
					top + (1 - bins[index] / maximum) * plotH,
					C[channel] or C.text
				)
			end
		end
	elseif (self.kind == "waveform") then
		local columns = scopes.width or #data
		local rows = scopes.height or 1
		local maximum = 1

		for _, column in ipairs(data) do
			for _, count in ipairs(column) do
				maximum = math.max(maximum, count)
			end
		end

		local logarithm = math.log(1 + maximum)

		for x, column in ipairs(data) do
			for y, count in ipairs(column) do
				if (count > 0) then
					local level = math.Clamp(math.ceil(math.log(1 + count) / logarithm * SCOPE_LEVELS), 1, SCOPE_LEVELS)
					UI.Fill(
						left + (x - 1) / columns * plotW,
						top + (1 - y / rows) * plotH,
						math.min(math.max(1, plotW / columns), (columns - x + 1) / columns * plotW),
						math.min(math.max(1, plotH / rows), y / rows * plotH),
						SCOPE_INKS[level]
					)
				end
			end
		end
	else
		local diameter = math.min(plotW, plotH)
		local centerX = left + plotW * 0.5
		local centerY = top + plotH * 0.5
		UI.Line(centerX - diameter * 0.5, centerY, centerX + diameter * 0.5, centerY, C.line)
		UI.Line(centerX, centerY - diameter * 0.5, centerX, centerY + diameter * 0.5, C.line)

		local size = scopes.vectorSize or 64
		local maximum = 1

		for _, count in ipairs(data) do
			maximum = math.max(maximum, count)
		end

		local logarithm = math.log(1 + maximum)

		for index, count in ipairs(data) do
			if (count > 0) then
				local x = (index - 1) % size
				local y = math.floor((index - 1) / size)
				local level = math.Clamp(math.ceil(math.log(1 + count) / logarithm * SCOPE_LEVELS), 1, SCOPE_LEVELS)
				UI.Fill(
					centerX + (x / size - 0.5) * diameter,
					centerY - ((y + 1) / size - 0.5) * diameter,
					math.min(math.max(1, diameter / size), (size - x) / size * diameter),
					math.min(math.max(1, diameter / size), (y + 1) / size * diameter),
					SCOPE_INKS[level]
				)
			end
		end
	end

	UI.Text("0", UI.Scale(5), top + plotH, left - UI.Scale(8), 14, C.muted)
	UI.Text(
		self.kind == "histogram" and "255" or "1",
		left + plotW,
		h - UI.Scale(9),
		UI.Scale(35),
		14,
		C.muted,
		TEXT_ALIGN_RIGHT
	)
end

vgui.Register("ixColorGradeScope", PANEL, "EditablePanel")

if (ix.gui and IsValid(ix.gui.colorGradeEditor)) then
	UI.ClearTooltips(ix.gui.colorGradeEditor)
	RemoveTooltip()
end
