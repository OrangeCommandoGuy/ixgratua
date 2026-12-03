local WS = ix.gratua.workspace
local C = WS.colors
local TL = ix.cinematic.timeline
local S = WS.Scale

local function Scroll(parent)
	local scroll = vgui.Create("DScrollPanel", parent)
	scroll:Dock(FILL)
	return scroll
end

local function Bar(parent, dock)
	local bar = vgui.Create("EditablePanel", parent)
	bar.Paint = function(_, w, h) WS.Band(w, h) end
	bar:Dock(dock or TOP)
	bar:SetTall(S(34))
	return bar
end

local function BuildButtons(parent, owner, specs)
	local buttons, widths = {}, {}
	for _, spec in ipairs(specs) do
		local method = spec[3]
		local button = WS.Button(parent, L(spec[2]), function() owner[method](owner) end)
		owner[spec[1]] = button
		buttons[#buttons + 1] = button
		widths[#widths + 1] = spec[4]
	end

	return buttons, widths
end

local function FlowBar(parent, owner, specs)
	local buttons, widths = BuildButtons(parent, owner, specs)
	parent.PerformLayout = function(_, w, h) WS.Flow(buttons, w, h, widths) end
end

local TRACK_INK = {shots = C.shot, camera = C.camera, actor = C.actor}
local TRACK_LABEL = {
	shots = "cineWShots",
	audio = "cineWAudio",
	subtitle = "cineWSubtitle",
	focus = "cineWLookAt",
	fade = "cineWFade",
	marker = "cineWMarker",
	event = "cineWEvent",
	xform = "cineWTransform",
	particle = "cineWParticle",
	subscene = "cineWSubscene",
	light = "cineWLight"
}

function ix.cinematic.workspace.methods:BuildChrome()
	self.top = WS.Fill(vgui.Create("EditablePanel", self), C.bar)
	self.tree = WS.Fill(vgui.Create("EditablePanel", self), C.rail)
	self.properties = WS.Fill(vgui.Create("EditablePanel", self), C.rail)
	self.viewport = WS.Fill(vgui.Create("EditablePanel", self), C.well)
	self.timelineDock = WS.Fill(vgui.Create("EditablePanel", self), C.well)
	self.footer = WS.Fill(vgui.Create("EditablePanel", self), C.bar)
	self.split = WS.Fill(vgui.Create("EditablePanel", self), C.grid)
	self:BuildTop()
	self:BuildOutliner()
	self:BuildProperties()
	self:BuildViewport()
	self:BuildTimeline()
	self:BuildFooter()
	self:BuildSplit()
end

function ix.cinematic.workspace.methods:BuildTop()
	local close = WS.Button(self.top, "×", function() self:RequestClose() end)
	close:SetTooltip(L("cineWClose"))
	local buttons, widths = BuildButtons(self.top, self, {
		{"treeButton", "cineWScene", "ToggleTree", 83},
		{"inspectButton", "cineWInspect", "ToggleInspector", 96},
		{"focusButton", "cineWFocus", "ToggleFocus", 83}
	})
	local document, documentWidths = BuildButtons(self.top, self, {
		{"saveButton", "cineWSave", "Save", 88},
		{"openButton", "cineWOpen", "ToggleLibrary", 93},
		{"newButton", "cineWNew", "NewDocument", 82}
	})
	self.saveButton.primary = true
	self.top.Paint = function(_, w, h)
		WS.CommandBand(w, h)
		if (!self.timeline) then return end

		local x = S(12)
		WS.Text(L("cineWTitle"), "title", x, h * 0.34, self.titleWidth - x)
		local name = (self.timeline.name or self.timeline.uniqueID)..(self.dirty and "  *" or "")
		WS.Text(name, "body", x, h * 0.72, self.titleWidth - x, self.dirty and C.warning or C.muted)
	end
	self.titleWidth = S(192)
	self.top.PerformLayout = function(_, w, h)
		local closeWidth, margin, gap = S(34), S(6), S(4)
		local closeX = math.max(0, w - closeWidth - margin)
		local used = gap
		for _, width in ipairs(documentWidths) do used = used + S(width) + gap end
		local documentX = math.max(margin, closeX - used)
		local leftWidth = gap
		for _, width in ipairs(widths) do leftWidth = leftWidth + S(width) + gap end
		self.titleWidth = math.max(S(72), math.min(S(222), documentX - leftWidth - gap))
		WS.Flow(buttons, documentX - gap, h, widths, self.titleWidth)
		WS.Flow(document, closeX, h, documentWidths, documentX)
		close:SetPos(closeX, margin)
		close:SetSize(closeWidth, h - S(12))
	end
end

function ix.cinematic.workspace.methods:BuildOutliner()
	local heading = Bar(self.tree)
	WS.Heading(heading, L("cineWOutliner"))
	self.treeHeading = heading
	local add = WS.Button(heading, "+", function(button) self:ObjectMenu(button) end)
	add:SetTooltip(L("cineWAddObject"))
	heading.PerformLayout = function(_, w, h)
		add:SetSize(S(28), h - S(8))
		add:SetPos(w - S(33), S(4))
	end
	self.addObjectButton = add
	self.search = WS.Entry(self.tree, "", L("cineWSearch"))
	self.search:Dock(TOP)
	self.search:DockMargin(S(6), S(6), S(6), S(6))
	self.search:SetTall(S(27))
	self.search.OnValueChange = function() self:BuildHierarchy() end
	self.search:SetUpdateOnType(true)
	self.treeScroll = Scroll(self.tree)
end

function ix.cinematic.workspace.methods:BuildProperties()
	local title = WS.Label(self.properties, L("cineWInspect"), "body", C.muted)
	title:Dock(TOP)
	title:DockMargin(S(10), 0, S(10), 0)
	title:SetTall(S(25))
	self.propertyScroll = Scroll(self.properties)
end

function ix.cinematic.workspace.methods:BuildViewport()
	local shell = self.viewport
	local tools = Bar(shell)
	FlowBar(tools, self, {
		{"workButton", "cineWWork", "ShowWork", 110},
		{"programButton", "cineWProgram", "ShowProgram", 88},
		{"moveButton", "cineWMove", "UseMoveGizmo", 78},
		{"rotateButton", "cineWRotate", "UseRotateGizmo", 78},
		{"frameButton", "cineWFrame", "FrameSelected", 82},
		{"guidesButton", "cineWGuides", "ToggleGuides", 78}
	})
	self.viewportShell = shell
	self.viewport = vgui.Create("ixCineWorkspaceViewport", shell)
	self.viewport.editor = self
	self.viewport:Dock(FILL)
end

function ix.cinematic.workspace.methods:BuildTimeline()
	local header = Bar(self.timelineDock)
	local buttons, widths = BuildButtons(header, self, {
		{"homeButton", "cineWHome", "Home", 58},
		{"playButton", "cineWPlay", "TogglePlay", 69},
		{"shotButton", "cineWAddShot", "AddShot", 83},
		{"keyButton", "cineWAddKey", "CaptureCamera", 90},
		{"curvesButton", "cineWCurves", "ToggleCurves", 76},
		{"addTrackButton", "cineWAddCue", "ShowCueMenu", 87},
		{"snapButton", "cineWSnap", "ToggleSnap", 66},
		{"fitButton", "cineWFit", "Fit", 66}
	})
	self.timecode = WS.Label(header, "", "data", C.accent)
	local navigate = WS.Button(header, L("cineWNavigateCamera"), function(button)
		local menu = WS.Menu()
		menu:AddOption(L("cineWPrevCut"), function() self:JumpCameraBoundary(-1, "cuts") end)
		menu:AddOption(L("cineWNextCut"), function() self:JumpCameraBoundary(1, "cuts") end)
		menu:AddOption(L("cineWPrevCameraKey"), function() self:JumpCameraBoundary(-1, "keys") end)
		menu:AddOption(L("cineWNextCameraKey"), function() self:JumpCameraBoundary(1, "keys") end)
		local x, y = button:LocalToScreen(0, button:GetTall())
		menu:Open(x, y)
	end)
	navigate:SetTooltip(L("cineWNavigateCameraHint"))
	header.PerformLayout = function(_, w, h)
		local stamp, navWidth = S(105), S(108)
		self.timecode:SetPos(S(10), 0)
		self.timecode:SetSize(stamp - S(10), h)
		WS.Flow(buttons, w - navWidth - S(10), h, widths, stamp)
		navigate:SetPos(w - navWidth - S(6), S(5))
		navigate:SetSize(navWidth, h - S(10))
	end
	self.lanes = vgui.Create("ixCineWorkspaceLanes", self.timelineDock)
	self.lanes.editor = self
	self.lanes:Dock(FILL)
	self.lanes:SetTooltip(L("cineWLaneControls"))
	self.curves = vgui.Create("ixCineWorkspaceCurves", self.timelineDock)
	self.curves.editor = self
	self.curves:Dock(FILL)
	self.curves:SetVisible(false)
end

function ix.cinematic.workspace.methods:ToggleCurves()
	self.lanes:CancelDrag()
	self.curves:CancelDrag()
	self.showCurves = !self.showCurves
	self.lanes:SetVisible(!self.showCurves)
	self.curves:SetVisible(self.showCurves)
	self:RequestFocus()
	self.timelineDock:InvalidateLayout(true)
end

function ix.cinematic.workspace.methods:UseMoveGizmo()
	self:ShowWork()
	self:SetGizmoMode("move")
end

function ix.cinematic.workspace.methods:UseRotateGizmo()
	self:ShowWork()
	self:SetGizmoMode("rotate")
end

function ix.cinematic.workspace.methods:BuildFooter()
	self.footer.Paint = function(_, w, h)
		local inset = S(10)
		local status = self.status and L(self.status) or ""
		local right = self.viewport.program and "cineWProgramHint" or "cineWWorkHint"
		local division = math.floor(w * 0.36)

		WS.Rect(C.rail, 0, 0, w, h)
		WS.Rect(C.grid, 0, 0, w, math.min(1, h))

		WS.Text(status, "body", inset, h / 2, division - inset * 2, C.muted)
		WS.Text(L(right), "body", w - inset, h / 2, w - division - inset, C.muted, TEXT_ALIGN_RIGHT)
	end
end

function ix.cinematic.workspace.methods:BuildSplit()
	local split = self.split
	split:SetMouseInputEnabled(true)
	split:SetCursor("sizens")
	split.Paint = function(panel, w, h)
		local grip = math.min(w, S(40))

		WS.Rect(C.rail, 0, 0, w, h)
		WS.Rect(panel.drag and C.accent or C.line, math.floor((w - grip) / 2), math.floor(h / 2), grip, 1)
	end
	split.OnMousePressed = function(panel, code)
		if (code != MOUSE_LEFT) then return end

		self:RequestFocus()
		panel.drag = true
		panel:MouseCapture(true)
	end
	split.OnMouseReleased = function(panel, code)
		if (code != MOUSE_LEFT) then return end

		panel.drag = false
		panel:MouseCapture(false)
	end
	split.Think = function(panel)
		if (!panel.drag) then return end
		if (!self:OwnsInput() or !input.IsMouseDown(MOUSE_LEFT)) then
			panel:OnMouseReleased(MOUSE_LEFT)
			return
		end

		local _, y = self:CursorPos()
		local height = self:GetTall()
		self.fraction = math.Clamp((height - y - S(26)) / math.max(1, height - S(70)), 0.18, 0.72)
		self:InvalidateLayout(true)
	end
end

function ix.cinematic.workspace.methods:PerformLayout(w, h)
	local boxes = WS.DockLayout(w, h, self.fraction, self.activeRail, self.focusView, self.library)
	WS.ApplyBox(self.top, boxes.top)
	WS.ApplyBox(self.tree, boxes.tree)
	WS.ApplyBox(self.properties, boxes.properties)
	WS.ApplyBox(self.viewportShell, boxes.viewport)
	WS.ApplyBox(self.split, boxes.split)
	WS.ApplyBox(self.timelineDock, boxes.timeline)
	WS.ApplyBox(self.footer, boxes.footer)
end

function ix.cinematic.workspace.methods:UpdateChrome()
	local fps = self:FPS()
	local frame = math.floor(self.time * fps + 0.001)
	local seconds = math.floor(frame / fps)
	self.timecode.caption = string.format("%02d:%02d:%02d", math.floor(seconds / 60), seconds % 60, frame % fps)
	local camera = TL.GetObject(self.timeline, self.cameraID)
	self.keyButton:SetTooltip(camera and (L("cineWAddKey").." · "..(camera.label or camera.id)) or L("cineWAddKey"))
	self.playButton.caption = L(self.playing and "cineWPause" or "cineWPlay")
	self.keyButton:SetEnabled(!self.viewport.program and camera != nil)
	self.saveButton:SetEnabled(!self.saveRequest and !self.openRequest)
	self.saveButton.caption = L(self.saveRequest and "cineWSaving" or "cineWSave")
	self.treeButton.selected = self.tree:IsVisible()
	self.inspectButton.selected = self.properties:IsVisible()
	self.openButton.selected = self.library
	self.focusButton.selected = self.focusView
	self.workButton.selected = !self.viewport.program
	self.programButton.selected = self.viewport.program
	self.guidesButton.selected = self.viewport.guides
	self.snapButton.selected = self.snapEnabled
	self.curvesButton.selected = self.showCurves
	self.moveButton.selected = !self.viewport.program and self.gizmoMode != "rotate"
	self.rotateButton.selected = !self.viewport.program and self.gizmoMode == "rotate"

	if (self.needsFit and self.lanes:GetWide() > S(200)) then
		self.needsFit = false
		self.lanes:Fit()
	end
end

function ix.cinematic.workspace.methods:ToggleTree()
	self.focusView, self.library = false, false
	if (WS.IsCompact(self:GetWide())) then
		if (self.tree:IsVisible()) then self.activeRail = false else self.activeRail = "tree" end
	else
		self.activeRail = self.tree:IsVisible() and "propertiesOnly" or "tree"
	end

	self:BuildHierarchy()
	self:InvalidateLayout(true)
end

function ix.cinematic.workspace.methods:ToggleInspector()
	self.focusView, self.library = false, false
	if (WS.IsCompact(self:GetWide())) then
		if (self.properties:IsVisible()) then self.activeRail = false else self.activeRail = "properties" end
	else
		self.activeRail = self.properties:IsVisible() and "treeOnly" or "properties"
	end

	self:InvalidateLayout(true)
	self:BuildHierarchy()
end

function ix.cinematic.workspace.methods:ToggleFocus()
	self.viewport:ReleaseLook()
	self.lanes:CancelDrag()
	self.curves:CancelDrag()
	self:CancelGizmo()
	self.focusView = !self.focusView
	self:RequestFocus()
	self:InvalidateLayout(true)
end

function ix.cinematic.workspace.methods:ShowWork()
	self.playing = false
	self.viewport:SetMode(false)
	self:RequestFocus()
end

function ix.cinematic.workspace.methods:ShowProgram()
	self.viewport:SetMode(true)
	self:RequestFocus()
end

function ix.cinematic.workspace.methods:ToggleGuides() self.viewport.guides = !self.viewport.guides end
function ix.cinematic.workspace.methods:ToggleSnap() self.snapEnabled = !self.snapEnabled end
function ix.cinematic.workspace.methods:Fit() self.lanes:Fit() end
function ix.cinematic.workspace.methods:AddShot() self:AddClip("shots") end

function ix.cinematic.workspace.methods:ObjectMenu(button)
	local menu = WS.Menu()
	menu:AddOption(L("cineWCamera"), function() self:AddCamera() end)
	menu:AddOption(L("cineWActor"), function() self:AddActor() end)
	menu:AddOption(L("cineWNewGroup"), function() self:NewWorkspaceGroup("scene") end)
	local x, y = button:LocalToScreen(0, button:GetTall())
	menu:Open(x, y)
end

function ix.cinematic.workspace.methods:ShowCueMenu()
	local menu = WS.Menu()
	for _, kind in ipairs({"focus", "audio", "subtitle", "fade", "marker", "particle", "light", "subscene"}) do
		menu:AddOption(L(TRACK_LABEL[kind]), function() self:AddClip(kind) end)
	end
	local track = self.track and self.track.kind == "event" and self.track or nil
	menu:AddOption(L("cineWAddEvent"), function() self:OpenActionPicker(track) end)
	menu:AddOption(L("cineWNewGroup"), function() self:NewWorkspaceGroup("timeline") end)
	local x, y = self.addTrackButton:LocalToScreen(0, self.addTrackButton:GetTall())
	menu:Open(x, y)
end

function ix.cinematic.workspace.methods:TrackLabel(track)
	local object = TL.GetObject(self.timeline, track.object)
	local label = TRACK_LABEL[track.kind] and L(TRACK_LABEL[track.kind]) or track.kind
	if (object) then return (object.label or object.id).." / "..(track.label or track.name or label) end

	return track.label or track.name or track.channel or label
end

function ix.cinematic.workspace.methods:ItemLabel(track, item)
	if (isstring(item.label) and item.label != "") then return item.label, true end

	if (track.kind == "shots") then
		local camera = TL.GetObject(self.timeline, item.camera)
		return camera and (camera.label or camera.id) or L("cineWMissingCamera")
	end

	local text = item.text or (item.action and self:CueLabel(item)) or item.sound
	if (isstring(text) and text != "") then return text, true end

	return self:TrackLabel(track)
end

function ix.cinematic.workspace.methods:BuildTracks()
	local rows = ix.cinematic.workspace.TimelineRows(self.timeline, self.timelineFolds)
	for _, row in ipairs(rows) do
		local track, object = row.track, row.object
		if (track) then
			object = TL.GetObject(self.timeline, track.object)
			local label = TRACK_LABEL[track.kind] and L(TRACK_LABEL[track.kind]) or track.kind
			row.label = row.inObject and (track.label or track.name or label) or self:TrackLabel(track)
			if (row.captionKey) then row.label = L(row.captionKey) end
			row.ink = TRACK_INK[track.kind] or (object and TRACK_INK[object.kind]) or C.cue
		elseif (object) then
			row.label = object.label or object.id
			row.ink = TRACK_INK[object.kind] or C.actor
		elseif (row.folder) then
			row.label = row.folder.label
		else
			local section = row.section
			local key = section == "actor" and "cineWActors" or section == "camera" and "cineWCameras"
				or TRACK_LABEL[section]
			row.label = key and L(key) or section
			row.ink = TRACK_INK[section]
		end
	end

	self.lanes:SetRows(rows)
end

function ix.cinematic.workspace.methods:BuildHierarchy()
	if (!self.timeline) then return end

	self.treeScroll:Clear()
	self.addObjectButton:SetVisible(!self.library)
	WS.Heading(self.treeHeading, L(self.library and "cineWLibrary" or "cineWOutliner"))
	if (self.library) then
		self:BuildLibrary()
		return
	end

	local rows = ix.cinematic.workspace.SceneRows(self.timeline, self.folded, self.search:GetText(), self.sceneGroupFolds)
	local canvas = self.treeScroll:GetCanvas()
	local scene = WS.Row(canvas, self.timeline.name or self.timeline.uniqueID, nil, nil, function()
		self:SelectObject(nil)
	end)
	scene:Dock(TOP)
	scene:SetTall(S(30))
	scene.strong = true
	scene.Think = function(panel) panel.selected = self.objectID == nil and self.track == nil end

	for _, entry in ipairs(rows) do
		local object, folder = entry.object, entry.folder
		local ink = object and (TRACK_INK[object.kind] or C.actor) or TRACK_INK[entry.group]
		local group = entry.group == "camera" and "cineWCameras" or "cineWActors"
		local caption = object and (object.label or object.id) or folder and folder.label or L(group)
		if (entry.foldKey) then caption = (entry.folded and "+  " or "−  ")..caption end
		local detail = entry.count and tostring(entry.count)
		local row = WS.Row(canvas, caption, detail, ink, function()
			if (object) then
				self:SelectOutlinerObject(object)
			elseif (entry.foldKey) then
				self.sceneGroupFolds = self.sceneGroupFolds or {}
				self.sceneGroupFolds[entry.foldKey] = !entry.folded or nil
				self:BuildHierarchy()
			end
		end)
		row:Dock(TOP)
		row:SetTall(S(26))
		row.strong = !object
		row.DoRightClick = function()
			if (object) then
				self:ShowGroupMemberMenu("scene", object)
			else
				self:ShowGroupMenu("scene", folder)
			end
		end
		if (!object) then continue end

		row.inset = S(23 + math.min(6, entry.depth) * 13)
		row.Think = function(panel)
			panel.selected = self.objectID == object.id or (self.selectedObjects and self.selectedObjects[object.id])
		end
		row.DoDoubleClick = function()
			self:SelectObject(object)
			self:FrameSelected()
		end
		if (entry.branch) then
			local fold = WS.Button(row, entry.folded and "+" or "−", function()
				self.folded[object.id] = !self.folded[object.id]
				self:BuildHierarchy()
			end)
			fold:SetSize(S(17), S(18))
			fold:SetPos(row.inset - S(20), S(4))
		end
	end

	if (#rows == 0) then
		local empty = WS.Label(canvas, L("cineWNoMatches"), "body", C.muted)
		empty:Dock(TOP)
		empty:DockMargin(S(9), 0, S(9), 0)
		empty:SetTall(S(30))
	end
end
