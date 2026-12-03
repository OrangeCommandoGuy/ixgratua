local WS = ix.gratua.workspace
local C = WS.colors
local TL = ix.cinematic.timeline
local S = WS.Scale
local PANEL = {}
local MODES = {
	{"original", "cineWCurveOriginal"},
	{"smooth", "cineWCurveSmooth"},
	{"linear", "cineWCurveLinear"},
	{"easeIn", "cineWCurveEaseIn"},
	{"easeOut", "cineWCurveEaseOut"},
	{"bezier", "cineWCurveCustom"}
}
local GRAPH_INSET, PROGRESS_GUTTER, MARKER_RADIUS, HIT_RADIUS = 12, 78, 3, 8
local GRAPH_STEPS, GRID_DIVISIONS, DRAG_THRESHOLD = 32, 4, 3
local PERCENT = 100
local INLINE_CONTROLS_WIDTH, INLINE_NAV_WIDTH = 560, 230

local function Line(color, x1, y1, x2, y2)
	surface.SetDrawColor(color)
	surface.DrawLine(x1, y1, x2, y2)
end

local function ModeIndex(mode)
	for index, option in ipairs(MODES) do
		if (option[1] == mode) then return index end
	end

	return 1
end

local function PercentText(value)
	return string.format("%.6g", value * PERCENT)
end

local function HandleEntry(owner, parent, label, field)
	local entry = WS.Entry(parent, "")
	entry:SetTooltip(L(label))
	entry.OnEnter = function(control)
		local text = control:GetText()
		local number = tonumber(text)
		if (number and number >= 0 and number <= PERCENT) then
			owner:CommitHandle(field, number / PERCENT, text)
		end

		owner:UpdateControls()
	end

	return entry
end

function PANEL:Init()
	self.source = {}
	self.toolbar = vgui.Create("EditablePanel", self)
	self.title = WS.Label(self.toolbar, L("cineWCurveTiming"), "heading")
	self.modeButton = WS.Button(self.toolbar, "", function(button) self:ShowMenu(button) end)
	self.modeButton:SetTooltip(L("cineWCurvePreset"))
	self:BindPresetKeys()

	self.footer = vgui.Create("EditablePanel", self)
	self.previous = WS.Button(self.footer, "<", function() self:StepKey(-1) end)
	self.previous:SetTooltip(L("cineWCurvePrevious"))
	self.next = WS.Button(self.footer, ">", function() self:StepKey(1) end)
	self.next:SetTooltip(L("cineWCurveNext"))
	self.timeLabel = WS.Label(self.footer, "", "data", C.muted)

	self.tangents = vgui.Create("EditablePanel", self)
	self.handleEntries = {}
	for side, caption in ipairs({"cineWCurveOut", "cineWCurveIn"}) do
		local pair = vgui.Create("EditablePanel", self.tangents)
		local label = WS.Label(pair, L(caption), "body", C.muted)
		local time = HandleEntry(self, pair, "cineWCurveHandleTime", "x"..side)
		local value = HandleEntry(self, pair, "cineWCurveHandleValue", "y"..side)
		self.handleEntries[side] = {pair = pair, label = label, time = time, value = value}
	end

	self.graph = vgui.Create("EditablePanel", self)
	self.graph:SetMouseInputEnabled(true)
	self.graph:SetKeyboardInputEnabled(true)
	self.graph.Paint = function(_, w, h) self:PaintGraph(w, h) end
	self.graph.OnMousePressed = function(_, code) self:PressGraph(code) end
	self.graph.OnMouseReleased = function(_, code) self:ReleaseGraph(code) end
	self.graph.OnFocusChanged = function(_, gained)
		if (!gained) then self:CancelDrag() end
	end
	self.graph.OnKeyCodePressed = function(_, code)
		if (code == KEY_LEFT) then self:StepKey(-1) end
		if (code == KEY_RIGHT) then self:StepKey(1) end
	end
	self.graph:SetTooltip(L("cineWCurveGraph"))
	self:UpdateControls()
end

function PANEL:ApplyMenuChoice(button, request, mode)
	if (!IsValid(button) or self.presetRequest != request) then return end

	self.presetRequest = nil
	if (self.drag or !self:CanEdit(true) or !self:IsCurrent()) then return end

	button:RequestFocus()
	self:SetMode(mode, true)
end

function PANEL:AddPresetOption(menu, button, request, option)
	menu:AddOption(L(option[2]), function()
		timer.Simple(0, function()
			if (IsValid(self)) then self:ApplyMenuChoice(button, request, option[1]) end
		end)
	end)
end

function PANEL:ShowMenu(button)
	if (!self.first or self.drag or !self:CanEdit() or !self:IsCurrent()) then return end

	local request = {}
	self.presetRequest = request
	local menu = WS.Menu()
	for _, option in ipairs(MODES) do
		self:AddPresetOption(menu, button, request, option)
	end

	local x, y = button:LocalToScreen(0, button:GetTall())
	menu:Open(x, y)
end

function PANEL:BindPresetKeys()
	local base = self.modeButton.OnKeyCodePressed
	self.modeButton.OnKeyCodePressed = function(button, code)
		if (code != KEY_UP and code != KEY_DOWN) then
			if (base) then return base(button, code) end
			return
		end

		if (!button:IsEnabled()) then return end

		local step = code == KEY_UP and -1 or 1
		local option = MODES[ModeIndex(self.mode) + step]
		if (option) then self:SetMode(option[1]) end

		return true
	end
end

function PANEL:PerformLayout(w, h)
	local pad, row, nav = S(6), S(26), S(28)
	local half = math.floor((w - pad) / 2)
	local bottom = math.max(row + pad, h - row)
	local custom = self.tangents:IsVisible()
	local inline = custom and w >= S(INLINE_CONTROLS_WIDTH)
	local tangentY = inline and bottom or math.max(row + pad, bottom - row - pad)
	local graphEnd = custom and tangentY or bottom
	local footerW = inline and S(INLINE_NAV_WIDTH) or w

	self.toolbar:SetSize(w, row)
	self.title:SetSize(half, row)
	self.modeButton:SetPos(half + pad, 0)
	self.modeButton:SetSize(w - half - pad, row)

	self.graph:SetPos(0, row + pad)
	self.graph:SetSize(w, math.max(0, graphEnd - row - pad * 2))

	self.footer:SetPos(0, bottom)
	self.footer:SetSize(footerW, row)
	self.previous:SetSize(nav, row)
	self.next:SetPos(nav + pad, 0)
	self.next:SetSize(nav, row)
	local offset = (nav + pad) * 2
	self.timeLabel:SetPos(offset, 0)
	self.timeLabel:SetSize(math.max(0, footerW - offset), row)

	if (!custom) then return end

	local tangentX = inline and footerW + pad or 0
	local tangentW = w - tangentX
	local pairW = math.floor((tangentW - pad) / 2)
	self.tangents:SetPos(tangentX, tangentY)
	self.tangents:SetSize(tangentW, row)
	for side, controls in ipairs(self.handleEntries) do
		controls.pair:SetPos((side - 1) * (pairW + pad), 0)
		controls.pair:SetSize(pairW, row)
		local fieldW = math.floor(pairW * 0.34)
		local labelWidth = math.max(0, pairW - fieldW * 2 - pad * 2)
		controls.label:SetSize(labelWidth, row)
		controls.time:SetPos(labelWidth + pad, 0)
		controls.time:SetSize(fieldW, row)
		controls.value:SetPos(labelWidth + fieldW + pad * 2, 0)
		controls.value:SetSize(fieldW, row)
	end
end

function PANEL:CanEdit(fromMenu)
	local editor = self.editor
	if (!IsValid(editor) or !self:IsVisible() or !editor:IsVisible()) then return false end
	if (editor.viewport and editor.viewport.capture) then return false end
	if (!fromMenu) then return editor:OwnsInput() end

	return system.HasFocus() and !gui.IsGameUIVisible() and !gui.IsConsoleVisible()
		and !IsValid(editor.modal) and !IsValid(editor.assetBrowser)
end

function PANEL:Target()
	local editor = self.editor
	if (!IsValid(editor) or !editor.timeline) then return end

	local track, item = editor.track, editor.item
	local objectID
	if (track and track.kind == "xform" and !track.channel) then
		objectID = track.object
	elseif (track and track.kind == "shots" and item) then
		objectID = item.camera
	elseif (!track) then
		objectID = editor.objectID or editor.cameraID
	end

	local camera = objectID and TL.GetObject(editor.timeline, objectID)
	if (!camera or camera.kind != "camera") then return end

	return TL.ObjectXform(editor.timeline, objectID), item
end

function PANEL:Sync()
	local track, item = self:Target()
	local editor = self.editor
	local document = IsValid(editor) and editor.timeline
	local revision = document and editor.snapshot
	local switched = track != self.track or item != self.item or document != self.document
	if (!switched and revision == self.revision) then return end

	self:CancelDrag()
	self.presetRequest = nil
	if (switched) then self.pickedKey = nil end

	self.track, self.item, self.document, self.revision = track, item, document, revision
	self.source = track and track.keys or {}
	self:LoadSegment(switched and item or self.activeKey)
end

function PANEL:LoadSegment(selection)
	local active
	for index, key in ipairs(self.source) do
		if (key == selection) then
			active = index
			break
		end
	end

	if (!active and #self.source > 0) then
		local start, finish, fraction = TL.FindSegment(self.source, self.editor.time or 0)
		active = fraction == 1 and finish or start
	end

	self.active = active
	self.activeKey = active and self.source[active]
	if (self.pickedKey != self.activeKey) then self.pickedKey = nil end

	self.first, self.last = TL.EaseSegment(self.source, active)
	self.curve = self.first and TL.NormalizeCurve(self.source[self.first].segmentEase)
	self.mode = self.curve and self.curve.mode or "original"
	self:SampleGraph(self.curve)
	self:UpdateControls()
end

function PANEL:UpdateControls()
	local key, curve = self.activeKey, self.curve
	local option = MODES[ModeIndex(self.mode)]
	local custom = curve and curve.mode == "bezier"
	self.modeButton.caption = L(option[2])
	self.modeButton:SetEnabled(self.first != nil)
	self.footer:SetVisible(key != nil)
	self.previous:SetEnabled(key != nil and self.active > 1)
	self.next:SetEnabled(key != nil and self.active < #self.source)
	self.timeLabel.caption = key and L("cineWCurveTime", key.t) or ""
	if (self.first) then
		self.timeLabel.caption = L("cineWCurveSpan", self.source[self.first].t, self.source[self.last].t)
	end

	self.tangents:SetVisible(custom == true)
	self:InvalidateLayout()
	if (!custom) then return end

	self.handleEntries[1].time:SetText(PercentText(curve.x1))
	self.handleEntries[1].value:SetText(PercentText(curve.y1))
	self.handleEntries[2].time:SetText(PercentText(curve.x2))
	self.handleEntries[2].value:SetText(PercentText(curve.y2))
end

function PANEL:IsCurrent()
	local track, item = self:Target()
	return track == self.track and item == self.item
		and self.editor.timeline == self.document and self.editor.snapshot == self.revision
end

function PANEL:HandlesDeleteFocus(focus)
	if (!self:IsVisible() or !IsValid(focus)) then return false end
	if (focus == self.editor) then return self.graphPressFrame == FrameNumber() end

	return focus == self or focus:HasParent(self)
end

function PANEL:CanDeleteKey()
	local key = self.pickedKey
	return key != nil and key == self.activeKey and key == self.editor.item and !self.drag
		and !self.editor.itemField and self:CanEdit() and self:IsCurrent()
end

function PANEL:SetActive(index)
	local key = self.source[index]
	if (!key or !self:CanEdit() or !self:IsCurrent()) then return end

	self.presetRequest = nil
	local editor = self.editor
	if (editor.track != self.track or editor.item != key or editor.itemField) then
		editor:SelectTrack(self.track, key)
		self.item = key
	end

	self.pickedKey = key
	self:LoadSegment(key)
	editor:Seek(key.t)
end

function PANEL:StepKey(delta)
	if (!self.active) then return end

	self:CancelDrag()
	self:SetActive(self.active + delta)
end

local function SameCurve(current, record)
	if (!record) then return current == nil end
	if (type(current) != "table" or current.mode != record.mode) then return false end
	if (record.mode != "bezier") then return true end

	return current.x1 == record.x1 and current.y1 == record.y1
		and current.x2 == record.x2 and current.y2 == record.y2
end

local function WriteCurve(keys, first, record)
	local changed = !SameCurve(keys[first].segmentEase, record)
	local time = keys[first].t
	for index = first - 1, 1, -1 do
		local key = keys[index]
		if (key.t != time) then break end
		if (key.segmentEase == nil) then continue end

		key.segmentEase = nil
		changed = true
	end

	if (changed) then keys[first].segmentEase = record end

	return changed
end

function PANEL:Commit(record, fromMenu)
	if (!self.first or self.drag or !self:CanEdit(fromMenu) or !self:IsCurrent()) then return end
	if (!WriteCurve(self.source, self.first, record)) then return end

	self.presetRequest = nil
	self.editor:Change(nil, true)
	self.revision = self.editor.snapshot
	self:LoadSegment(self.activeKey)
end

function PANEL:SetMode(mode, fromMenu)
	if (mode == "original") then return self:Commit(nil, fromMenu) end
	if (mode != "bezier") then
		local curve = TL.NormalizeCurve({mode = mode})
		if (curve) then return self:Commit(curve, fromMenu) end
		return
	end

	local x1, y1, x2, y2 = TL.CurveControlPoints(self.curve)
	self:Commit({mode = mode, x1 = x1, y1 = y1, x2 = x2, y2 = y2}, fromMenu)
end

function PANEL:CommitHandle(field, value, text)
	if (self.mode != "bezier" or text == PercentText(self.curve[field])) then return end

	local curve = TL.NormalizeCurve(self.curve)
	curve[field] = value
	self:Commit(curve)
end

function PANEL:SampleGraph(curve)
	self.points = {}
	if (!self.first) then return end

	for step = 0, GRAPH_STEPS do
		self.points[step + 1] = TL.CurveWeight(curve, step / GRAPH_STEPS)
	end
end

function PANEL:PlotSize()
	local insetX = S(PROGRESS_GUTTER)
	local height = self.graph:GetTall()
	local insetY = math.Clamp(math.floor(height * 0.2), S(MARKER_RADIUS), S(GRAPH_INSET))
	return insetX, insetY, math.max(1, self.graph:GetWide() - insetX - S(GRAPH_INSET)),
		math.max(1, height - insetY * 2)
end

function PANEL:Point(fraction, progress)
	local insetX, insetY, w, h = self:PlotSize()
	return insetX + fraction * w, insetY + (1 - progress) * h
end

function PANEL:GraphValue(x, y)
	local insetX, insetY, w, h = self:PlotSize()
	return (x - insetX) / w, 1 - (y - insetY) / h
end

function PANEL:PaintGrid()
	local insetX, insetY, w, h = self:PlotSize()
	for division = 0, GRID_DIVISIONS do
		local frac = division / GRID_DIVISIONS
		local x, y = insetX + w * frac, insetY + h * frac
		Line(C.grid, x, insetY, x, insetY + h)
		Line(C.grid, insetX, y, insetX + w, y)
	end

	local width = insetX - S(10)
	WS.Text("100%", "data", S(5), insetY, width, C.muted)
	WS.Text(L("cineWCurveProgress"), "body", S(5), insetY + h / 2, width, C.muted)
	WS.Text("0%", "data", S(5), insetY + h, width, C.muted)
end

function PANEL:PaintGraph(w, h)
	WS.Rect(C.well, 0, 0, w, h)
	if (!self.first) then
		local message = self.active and (#self.source == 1 and "cineWCurveSingle" or "cineWCurveNoOutgoing")
			or "cineWCurveEmpty"
		WS.Text(L(message), "body", w / 2, h / 2, w - S(12), C.muted, TEXT_ALIGN_CENTER)
		return
	end

	self:PaintGrid()
	local previousX, previousY = self:Point(0, 0)
	local color = self.curve and C.accent or C.muted
	for index = 2, #self.points do
		local x, y = self:Point((index - 1) / GRAPH_STEPS, self.points[index])
		Line(color, previousX, previousY, x, y)
		previousX, previousY = x, y
	end

	local from, to = self.source[self.first].t, self.source[self.last].t
	local time = self.editor.time or 0
	if (time >= from and time <= to) then
		local x, bottom = self:Point((time - from) / (to - from), 0)
		local _, top = self:Point(0, 1)
		Line(C.selected, x, top, x, bottom)
	end

	local radius = S(MARKER_RADIUS)
	local x1, y1 = self:Point(0, 0)
	local x2, y2 = self:Point(1, 1)
	WS.Rect(C.accent, x1 - radius, y1 - radius, radius * 2, radius * 2)
	WS.Rect(C.text, x2 - radius, y2 - radius, radius * 2, radius * 2)

	local curve = self.drag and self.drag.value or self.curve
	if (curve and curve.mode == "bezier") then
		self:PaintHandle(0, curve.x1, curve.y1)
		self:PaintHandle(1, curve.x2, curve.y2)
	end
end

function PANEL:PaintHandle(anchor, fraction, progress)
	local x, y = self:Point(anchor, anchor)
	local hx, hy = self:Point(fraction, progress)
	local radius = S(MARKER_RADIUS)
	Line(C.muted, x, y, hx, hy)
	surface.SetDrawColor(C.text)
	surface.DrawOutlinedRect(hx - radius, hy - radius, radius * 2, radius * 2)
end

function PANEL:DistanceToPoint(x, y, fraction, progress)
	local px, py = self:Point(fraction, progress)
	return (x - px) ^ 2 + (y - py) ^ 2
end

function PANEL:PressGraph(code)
	if (code != MOUSE_LEFT or self.drag) then return end

	self.graphPressFrame = FrameNumber()
	self.graph:RequestFocus()
	if (!self:CanEdit() or !self:IsCurrent()) then return end

	self.pickedKey = nil
	if (!self.first) then return end

	local x, y = self.graph:CursorPos()
	local radius = S(HIT_RADIUS) ^ 2
	local curve = self.curve
	if (curve and curve.mode == "bezier") then
		local outgoing = self:DistanceToPoint(x, y, curve.x1, curve.y1)
		local incoming = self:DistanceToPoint(x, y, curve.x2, curve.y2)
		if (math.min(outgoing, incoming) <= radius) then
			self:BeginDrag(outgoing <= incoming and 1 or 2, x, y)
			return
		end
	end

	if (self:DistanceToPoint(x, y, 0, 0) <= radius) then return self:SetActive(self.active) end
	if (self:DistanceToPoint(x, y, 1, 1) <= radius) then return self:SetActive(self.last) end

	local fraction = self:GraphValue(x, y)
	local from, to = self.source[self.first].t, self.source[self.last].t
	self.editor:Seek(from + (to - from) * math.Clamp(fraction, 0, 1), true)
end

function PANEL:BeginDrag(side, x, y)
	self.drag = {side = side, x = x, y = y, token = {}}
	local from, to = self.source[self.first].t, self.source[self.last].t
	local time = self.editor.time
	if (!time or time <= from or time >= to) then
		self.editor:Seek(from + (to - from) * 0.5)
	end

	self.graph:MouseCapture(true)
end

function PANEL:PreviewDrag(x, y)
	local drag = self.drag
	if (x == drag.lastX and y == drag.lastY) then return end
	if (!drag.draft and math.abs(x - drag.x) + math.abs(y - drag.y) < S(DRAG_THRESHOLD)) then return end

	if (!drag.draft) then
		drag.draft = table.Copy(self.document)
		drag.track = TL.GetTrack(drag.draft, self.track.id)
	end

	local fraction, progress = self:GraphValue(x, y)
	local curve = TL.NormalizeCurve(self.curve)
	curve["x"..drag.side] = math.Clamp(fraction, 0, 1)
	curve["y"..drag.side] = math.Clamp(progress, 0, 1)
	drag.lastX, drag.lastY, drag.value = x, y, curve

	WriteCurve(drag.track.keys, self.first, curve)
	self:SampleGraph(curve)
	self.editor:SetPreviewTimeline(drag.draft)
	self.editor.previewOwner = drag.token
end

function PANEL:CancelDrag()
	local drag = self.drag
	if (!drag) then return end

	self.drag = nil
	if (IsValid(self.graph)) then self.graph:MouseCapture(false) end
	if (IsValid(self.editor) and self.editor.previewOwner == drag.token) then
		self.editor:SetPreviewTimeline(nil)
	end

	self:SampleGraph(self.curve)
	return true
end

function PANEL:ReleaseGraph(code)
	local drag = self.drag
	if (code != MOUSE_LEFT or !drag) then return end

	if (!self:CanEdit() or !self:IsCurrent()) then
		self:CancelDrag()
		return
	end

	self:PreviewDrag(self.graph:CursorPos())
	self:CancelDrag()
	if (drag.value) then self:Commit(drag.value) end
end

function PANEL:Think()
	self:Sync()
	if (!self.drag) then return end

	if (!self:CanEdit() or !input.IsMouseDown(MOUSE_LEFT)) then
		self:CancelDrag()
		return
	end

	self:PreviewDrag(self.graph:CursorPos())
end

function PANEL:OnRemove()
	self:CancelDrag()
end

vgui.Register("ixCineWorkspaceCurves", PANEL, "EditablePanel")
