local WS = ix.gratua.workspace
local C = WS.colors
local TL = ix.cinematic.timeline
local BETA = ix.cinematic.workspace
ix.cinematic.workspace.methods = BETA.methods or {}
local PANEL = BETA.methods
local RANGE_MIN, RANGE_PAD, TIME_LIMIT = 5, 1, 36000
local HISTORY_LIMIT = 32

local function FindNamedTransform(name)
	local entity = ents.FindByName(name)[1]
	if (IsValid(entity)) then return entity:GetPos(), entity:GetAngles() end
end

local SHORTCUTS = {
	{KEY_ESCAPE, "Escape"}, {KEY_SPACE, "TogglePlay"}, {KEY_J, "CaptureCamera"},
	{KEY_F, "FrameSelected"}, {KEY_DELETE, "DeleteShortcut"}, {KEY_HOME, "Home"},
	{KEY_F2, "RenameSelected"},
	{KEY_S, "Save", true}, {KEY_Z, "Undo", true}, {KEY_Y, "Redo", true},
	{KEY_C, "CopyObject", true}, {KEY_V, "PasteObject", true}
}

function PANEL:Init()
	self:SetSize(ScrW(), ScrH())
	self:SetKeyboardInputEnabled(true)
	self:SetMouseInputEnabled(true)
	self.fraction = 0.31
	self.activeRail = "tree"
	self.snapEnabled = true
	self.previewSet = ix.cinematic.previews.New()
	ix.cinematic.previews.SetVisible(self.previewSet, false)
	self:BuildViewContext()
	self.keys = {}
	self:BuildChrome()
end

function PANEL:OwnsInput()
	if (!self:IsVisible() or !system.HasFocus() or gui.IsGameUIVisible() or gui.IsConsoleVisible()
		or IsValid(self.modal) or IsValid(self.assetBrowser)) then return false end
	if (IsValid(self.contextMenu) and self.contextMenu:IsVisible()) then return false end

	local focus = vgui.GetKeyboardFocus()
	return focus == self or (IsValid(focus) and focus:HasParent(self))
end

function PANEL:Paint(w, h)
	WS.Rect(C.base, 0, 0, w, h)
end

function PANEL:SetStatus(key)
	self.status = key
end

function PANEL:SetDocument(timeline, persisted)
	self:CloseAssetBrowser()
	self:CancelPosePreview()
	self.viewport:ReleaseLook()
	self.lanes:CancelDrag()
	self.curves:CancelDrag()
	self.timeline = timeline
	local client = LocalPlayer()
	self.anchor = IsValid(client) and ix.cinematic.runtime.NewAnchor(client:GetPos(), client:EyeAngles()) or nil
	self.cameraID = (TL.FirstCamera(timeline) or {}).id
	self.objectID, self.track, self.item, self.openRequest = nil, nil, nil, nil
	self.itemField = nil
	self.renameTrack = nil
	self.objectClipboard = nil
	self.saveRequest, self.history, self.redo = nil, {}, {}
	self.saved = persisted and TL.ToJSON(timeline) or nil
	self.snapshot = TL.ToJSON(timeline)
	self.snapshotBindings = BETA.ClipboardBindings(timeline)
	self.dirty = false
	self.folded = {}
	self.timelineFolds, self.sceneGroupFolds = {}, {}
	self.selectedObjects, self.poseMode = {}, nil
	self.library = false
	self.time, self.playing, self.playUntil = 0, false, nil
	self.viewport:SetMode(false)
	self.lanes.scroll = 0
	self:SetStatus(persisted and "cineWLoaded" or "cineWReady")
	self:Refresh()
	self.lanes:Fit()
	self.needsFit = true
end

function PANEL:Range()
	return math.min(TIME_LIMIT, math.max(RANGE_MIN, self.duration + RANGE_PAD))
end

function PANEL:SceneDuration()
	return TL.SceneDuration(self.timeline)
end

function PANEL:CutEnd()
	return TL.CutEnd(self.timeline)
end

function PANEL:FPS()
	return math.Clamp(math.floor(tonumber(self.timeline.fps) or 30), 1, 120)
end

function PANEL:Snap(time)
	if (!self.snapEnabled or input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)) then return time end

	local fps = self:FPS()
	return math.floor(time * fps + 0.5) / fps
end

function PANEL:Seek(time, snap)
	local nextTime = math.Clamp(snap and self:Snap(time) or time, 0, TIME_LIMIT)
	self:CancelPosePreview()
	self.playing, self.playUntil = false, nil
	if (nextTime == self.time) then return end

	self.time = nextTime
	self.viewport.solve = {}
	self.needsPreview = true
end

function PANEL:Home()
	self:Seek(0)
	self.lanes.start = 0
end

function PANEL:JumpCameraBoundary(direction, mode)
	local cuts = mode == "cuts"
	local track = cuts and TL.ShotsTrack(self.timeline) or TL.ObjectXform(self.timeline, self.cameraID)
	if (!track or track.muted) then return end

	local target, distance
	local epsilon = TL.KeyEpsilon(self.timeline)
	for _, item in ipairs((cuts and track.clips or track.keys) or {}) do
		local delta = (item.t - self.time) * direction
		if (delta > epsilon and (!distance or delta < distance)) then
			target, distance = item, delta
		end
	end

	if (!target) then return end
	self:SelectTrack(track, target)
	self:Seek(target.t)
	self.lanes:RevealTime(target.t)
end

function PANEL:TogglePlay()
	if (self.duration <= 0) then
		self:SetStatus("cineWNoDuration")
		return
	end

	if (self.playing) then
		self.playing, self.playUntil = false, nil
		return
	end

	self:CancelPosePreview()
	if (self.time >= self.duration) then self:Seek(0) end
	self.viewport:SetMode(true)
	self.playing = true
end

function PANEL:AuditionCue(item)
	self:Seek(item.t)
	local params = item.params or {}
	local ramp = math.max(0, tonumber(params.time) or (item.action == "char_poseparam" and 1 or 0))
	local effect = ramp
	if (item.action == "char_poseparam") then
		effect = ramp * 2 + math.max(0, tonumber(params.hold) or 0)
	end

	local tail = math.max(item.dur or 0, effect, 1 / self:FPS())
	self.playUntil = math.min(self.duration, item.t + tail)
	self.playing = self.playUntil > self.time
	self:RequestFocus()
end

function PANEL:Think()
	if (!self.timeline) then return end
	if (self:GetWide() != ScrW() or self:GetTall() != ScrH()) then self:SetSize(ScrW(), ScrH()) end

	local ctrl = input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)
	for _, binding in ipairs(SHORTCUTS) do
		local code, method, modifier = binding[1], binding[2], binding[3] == true
		local down = input.IsKeyDown(code)
		local pressed = down and !self.keys[code]
		self.keys[code] = down

		if (!pressed) then continue end

		local focus = vgui.GetKeyboardFocus()
		local camera = self.viewport.capture
		local text = IsValid(focus) and (focus.ixWorkspaceText or focus.AllowInput != nil)
		local shortcutModifier = modifier == ctrl or (camera and (code == KEY_J or code == KEY_ESCAPE))
		if (!text and shortcutModifier and (!camera or code == KEY_ESCAPE or code == KEY_J or code == KEY_SPACE)
			and self:OwnsInput()) then
			self[method](self)
			if (!IsValid(self)) then return end
		end
	end

	if (self.playing) then
		local finish = math.min(self.duration, self.playUntil or self.duration)
		self.time = math.min(finish, self.time + FrameTime())
		self.playing = self.time < finish
		if (!self.playing) then self.playUntil = nil end
		self.needsPreview = true
	end

	if (self.needsPreview) then
		ix.cinematic.previews.Sync(self.previewSet, self.previewTimeline or self.timeline, self.time, self:ViewContext())
		ix.cinematic.previews.SetVisible(self.previewSet, false)
		self.needsPreview = false
		if (self.refreshVariants and self.refreshVariants == self.objectID) then
			self:BuildInspector()
		end
	end

	self:UpdateChrome()
	self:ExpireRequests()
end

function PANEL:BuildViewContext()
	local function ResolveTarget(id, bone)
		local removed = self.previewSet and self.previewSet.removed
		if (removed and removed[id]) then return end

		local preview = ix.cinematic.previews.Get(self.previewSet, id)
		if (IsValid(preview)) then
			local pos = preview:GetPos()
			local point = ix.cinematic.util.ResolveAimBase(preview, bone, pos)
			return point, pos, preview:GetAngles(), preview:BoundingRadius()
		end

		local states = ix.cinematic.runtime.EvalAllActors(self.previewTimeline or self.timeline, self.viewTime, self.viewContext)
		local target = states[id]
		if (!target or !target.pos) then return end

		return target.pos, target.pos, target.ang or self.viewport.neutralAngle, 0
	end

	self.viewContext = {
		mode = "engine",
		ObjectTransform = FindNamedTransform,
		RootBone = function(id) return ix.cinematic.previews.RootBone(self.previewSet, id) end,
		Resolve = function(clip, time)
			self.viewTime = time
			return ix.cinematic.vcam.ResolveClipTargets(clip, ResolveTarget)
		end
	}
end

function PANEL:ViewContext(aspect)
	local context = self.viewContext
	context.anchor = self.anchor
	context.aspect = aspect or ScrW() / ScrH()
	context.dt = self.playing and FrameTime() or 1
	context.aimSmooth = ix.cinematic.monitor.AimSmooth()

	return context
end

function PANEL:SetPreviewTimeline(timeline)
	self.previewTimeline = timeline
	self.previewOwner = nil
	self.needsPreview = true
	self.viewport.solve = {}
end

function PANEL:Refresh()
	self.duration = self:SceneDuration()
	self:SetPreviewTimeline(nil)
	self:BuildHierarchy()
	self:BuildTracks()
	self:BuildInspector()
end

function PANEL:Change(status, keepInspector)
	local current = TL.ToJSON(self.timeline)
	if (current != self.snapshot) then
		self.history[#self.history + 1] = {json = self.snapshot, bindings = self.snapshotBindings}
		if (#self.history > HISTORY_LIMIT) then table.remove(self.history, 1) end
		self.redo = {}
		self.snapshot = current
		self.snapshotBindings = BETA.ClipboardBindings(self.timeline)
		self.dirty = current != self.saved
	end

	if (status) then self:SetStatus(status) end
	if (keepInspector) then
		self:SetPreviewTimeline(nil)
		return
	end

	self:Refresh()
end

function PANEL:Restore(source, destination)
	local entry = table.remove(source)
	if (!entry) then return end

	local snapshot = istable(entry) and entry.json or entry
	local timeline = TL.FromJSON(snapshot)
	if (!timeline) then return end

	destination[#destination + 1] = {json = self.snapshot, bindings = self.snapshotBindings}

	self.lanes:CancelDrag()
	self.curves:CancelDrag()
	self:CancelGizmo()
	self:CancelPosePreview()

	self.timeline, self.snapshot = timeline, snapshot
	self.snapshotBindings = BETA.ClipboardBindings(timeline, istable(entry) and entry.bindings or nil)
	self.dirty = snapshot != self.saved
	self.track, self.item, self.itemField = nil, nil, nil
	self.renameTrack = nil
	self.objectID = TL.GetObject(timeline, self.objectID) and self.objectID or nil
	self.selectedObjects = self.objectID and {[self.objectID] = true} or {}
	self.cameraID = TL.GetObject(timeline, self.cameraID) and self.cameraID or (TL.FirstCamera(timeline) or {}).id
	self:Refresh()
end

function PANEL:Undo() self:Restore(self.history, self.redo) end
function PANEL:Redo() self:Restore(self.redo, self.history) end

local function CanUseObjectClipboard(editor)
	return !editor.library and !editor.playing and !editor.previewTimeline and !editor.gizmoDrag
		and !editor.composerPick and !editor.composerDrag and !(editor.lanes and editor.lanes.drag)
		and !(editor.curves and editor.curves.drag)
end

function PANEL:CopyObject()
	if (!CanUseObjectClipboard(self) or self.track or !self.objectID) then return end

	local snapshot = BETA.CopyClipboardObject(self.timeline, self.objectID)
	if (!snapshot) then return end

	self.objectClipboard = snapshot
	self.snapshotBindings = self.snapshotBindings or snapshot.bindings
	self:SetStatus("cineWObjectCopied")
end

function PANEL:PasteObject()
	local snapshot = self.objectClipboard
	if (!snapshot or !CanUseObjectClipboard(self)) then return end

	local object = BETA.PasteClipboardObject(self.timeline, snapshot)
	if (!object) then return end

	self:SelectObject(object)
	self:RequestFocus()
	self:Change("cineWObjectPasted")
end

function PANEL:SelectObject(object)
	self:CancelPosePreview()
	self.objectID = object and object.id or nil
	self.selectedObjects = object and {[object.id] = true} or {}
	self.poseMode = nil
	self.track, self.item, self.itemField = nil, nil, nil
	self.renameTrack = nil
	if (object and object.kind == "camera") then self.cameraID = object.id end
	self:BuildInspector()
end

function PANEL:SelectOutlinerObject(object)
	if (!input.IsKeyDown(KEY_LSHIFT) and !input.IsKeyDown(KEY_RSHIFT)) then
		self:SelectObject(object)
		return
	end

	local selected = table.Copy(self.selectedObjects or {})
	selected[object.id] = !selected[object.id] or nil
	local primary = selected[object.id] and object
	if (!primary) then
		for _, candidate in ipairs(self.timeline.objects) do
			if (!selected[candidate.id]) then continue end

			primary = candidate
			break
		end
	end

	self:SelectObject(primary or nil)
	self.selectedObjects = selected
end

function PANEL:SelectTrack(track, item, field)
	self:CancelPosePreview()
	self.poseMode = nil
	local objectID = track.kind == "shots" and item and item.camera or track.object
	self.track, self.item, self.objectID = track, item, objectID
	self.itemField = field
	self.selectedObjects = objectID and {[objectID] = true} or {}
	self.renameTrack = nil
	local object = TL.GetObject(self.timeline, objectID)
	if (object and object.kind == "camera") then self.cameraID = object.id end
	if (item and WS.IsCompact(self:GetWide()) and self.activeRail != "properties") then
		self:ShowProperties()
	end

	self:BuildInspector()
end

function PANEL:CaptureCamera(camera)
	camera = camera or TL.GetObject(self.timeline, self.cameraID) or TL.FirstCamera(self.timeline)
	if (!camera or self.viewport.program) then
		self:SetStatus("cineWUseWork")
		return
	end

	local viewport = self.viewport
	local time = self:Snap(self.time)
	local runtime = ix.cinematic.runtime
	local context = self:ViewContext()
	local anchor = runtime.AnchorFor(self.timeline, context)
	local pos, ang = runtime.ToLocal(anchor, viewport.workPos, viewport.workAng)
	pos, ang = runtime.ToParentLocal(self.timeline, camera, time, context, pos, ang)

	local track = TL.ObjectXform(self.timeline, camera.id)
	if (!track) then track = TL.AddTrack(self.timeline, {kind = "xform", object = camera.id}) end

	local key = TL.SetKeyAt(self.timeline, track, time, pos, "pos")
	TL.SetKeyAt(self.timeline, track, time, ang, "ang")
	key.fov = viewport.workFov
	self:SelectTrack(track, key)
	self:Change("cineWKeyed")
end

function PANEL:FrameSelected()
	local object = TL.GetObject(self.timeline, self.objectID)
	if (!object) then object = TL.GetObject(self.timeline, self.cameraID) end
	if (!object) then return end

	local viewport = self.viewport
	if (object.kind == "camera") then
		local track = TL.ObjectXform(self.timeline, object.id)
		local pos, ang, fov = TL.EvalXform(track, self.time)
		if (!pos) then
			self:SetStatus("cineWNoCamera")
			return
		end

		local runtime = ix.cinematic.runtime
		local context = self:ViewContext()
		pos, ang = runtime.ToParentWorld(self.timeline, object, self.time, context, pos, ang)
		pos, ang = runtime.ToWorld(runtime.AnchorFor(self.timeline, context), pos, ang)
		viewport.workPos = Vector(pos)
		viewport.workAng = ang and Angle(ang) or Angle()
		viewport.workFov = fov or BETA.lensDefault
	else
		local model = ix.cinematic.previews.Get(self.previewSet, object.id)
		if (!IsValid(model)) then return end

		local center = model:WorldSpaceCenter()
		local distance = math.max(72, model:BoundingRadius() * 3)
		viewport.workPos = center - viewport.workAng:Forward() * distance
	end

	self.playing = false
	viewport:SetMode(false)
end

function PANEL:AddCamera()
	local camera = TL.AddObject(self.timeline, {kind = "camera", label =
		L("cineWCameraNumber", TL.CountObjects(self.timeline, "camera") + 1)})
	self.viewport:SetMode(false)
	self:CaptureCamera(camera)
end

function PANEL:AddActor()
	local document = self.timeline
	self:OpenAssetBrowser("model", {onConfirm = function(path)
		if (self.timeline == document) then self:PlaceActor(path) end
	end})
end

function PANEL:PlaceActor(model)
	model = string.Trim(model)
	if (!util.IsValidModel(model)) then
		self:SetStatus("cineWInvalidValue")
		return
	end

	local runtime = ix.cinematic.runtime
	local anchor = runtime.AnchorFor(self.timeline, self:ViewContext())
	local position = self.viewport.workPos + self.viewport.workAng:Forward() * 120
	local pos, ang = runtime.ToLocal(anchor, position, Angle(0, self.viewport.workAng.y, 0))
	local object = TL.AddObject(self.timeline, {
		kind = "actor",
		model = model,
		pos = {x = pos.x, y = pos.y, z = pos.z},
		ang = {p = ang.p, y = ang.y, r = ang.r},
		label = string.GetFileFromFilename(model):gsub("%.mdl$", "")
	})
	self:SelectObject(object)
	self:Change("cineWActorAdded")
	self:RequestFocus()
end

function PANEL:AddClip(kind)
	local time = self:Snap(self.time)
	local track = TL.EnsureGlobalTrack(self.timeline, kind)
	local clip = TL.NewClipFor(self.timeline, track, time)
	if (kind == "shots") then clip.camera = self.cameraID end
	if (kind == "marker") then clip.dur = 0 end
	self:SelectTrack(track, clip)
	self:Change("cineWClipAdded")
	self.lanes:RevealTime(time)
end

function PANEL:Retime(track, item, time, trim)
	if (!item or !track or TL.GetTrack(self.timeline, track.id) != track) then return end

	time = math.Clamp(time, 0, TIME_LIMIT)
	if (trim) then
		item.dur = math.max(1 / self:FPS(), time - item.t)
	else
		if (track.keys) then
			local existing = TL.KeyAt(track, time, TL.KeyEpsilon(self.timeline))
			if (existing and existing != item) then
				self:SetStatus("cineWKeyCollision")
				self:BuildInspector()
				return
			end
		end

		item.t = time
		table.sort(track.keys or track.clips, function(a, b) return a.t < b.t end)
	end

	self:Seek(item.t)
	self:Change()
end

function PANEL:DeleteShortcut()
	local curves = self.curves
	if (IsValid(curves) and curves:HandlesDeleteFocus(vgui.GetKeyboardFocus())) then
		if (!curves:CanDeleteKey()) then return end
	end

	PANEL.DeleteSelected(self)
end

function PANEL:DeleteItem(track, target)
	if (!track or !target or TL.GetTrack(self.timeline, track.id) != track) then return end

	local list = track.keys or track.clips
	for index, item in ipairs(list or {}) do
		if (item != target) then continue end

		table.remove(list, index)
		if (self.track == track and self.item == target) then self.item, self.itemField = nil, nil end
		self:RequestFocus()
		self:Change("cineWRemoved")
		return
	end
end

local function ShotsUseCamera(document, id)
	for _, track in ipairs(TL.GetTracks(document, "shots")) do
		for _, clip in ipairs(track.clips or {}) do
			if (clip.camera == id) then return true end
		end
	end

	return false
end

function PANEL:DeleteMemberBlock(scope, member)
	if (scope == "timeline") then
		if (member.kind == "shots" and #TL.GetTracks(self.timeline, "shots") <= 1) then return "cineWKeepShots" end
		return
	end

	if (member.kind == "camera") then
		if (TL.CountObjects(self.timeline, "camera") <= 1) then return "cineWKeepCamera" end
		if (ShotsUseCamera(self.timeline, member.id)) then return "cineWCameraInUse" end
	end

	for _, object in ipairs(self.timeline.objects) do
		if (object.parent == member.id) then return "cineWObjectHasChildren" end
	end
end

function PANEL:DeleteMember(scope, member)
	local lookup = scope == "timeline" and TL.GetTrack or TL.GetObject
	if (!member or lookup(self.timeline, member.id) != member) then return end

	local blocked = PANEL.DeleteMemberBlock(self, scope, member)
	if (blocked) then
		self:SetStatus(blocked)
		return
	end

	local remove = scope == "timeline" and TL.RemoveTrack or TL.RemoveObject
	if (!remove(self.timeline, member.id)) then return end

	if (scope == "scene" and self.selectedObjects) then self.selectedObjects[member.id] = nil end
	local lostTrack = self.track and TL.GetTrack(self.timeline, self.track.id) != self.track
	local lostObject = self.objectID and !TL.GetObject(self.timeline, self.objectID)
	if (lostTrack or lostObject) then self:SelectObject(nil) end
	if (self.cameraID and !TL.GetObject(self.timeline, self.cameraID)) then
		self.cameraID = (TL.FirstCamera(self.timeline) or {}).id
	end

	self:RequestFocus()
	self:Change("cineWRemoved")
end

function PANEL:DeleteSelected()
	if (self.library or self.poseMode or self.itemField) then return end
	if (self.track) then return PANEL.DeleteItem(self, self.track, self.item) end

	PANEL.DeleteMember(self, "scene", TL.GetObject(self.timeline, self.objectID))
end

function PANEL:Escape()
	if (IsValid(self.assetBrowser)) then
		self:CloseAssetBrowser()
	elseif (self.composerPick or self.composerDrag) then
		self:CancelComposerTool()
	elseif (self:CancelGizmo() or (IsValid(self.curves) and self.curves:CancelDrag()) or self:CancelPosePreview()) then
		return
	elseif (self.poseMode) then
		self:TogglePoseMode()
	elseif (self.viewport.capture) then
		self.viewport:ReleaseLook()
	elseif (self.lanes.drag) then
		self.lanes:CancelDrag()
	elseif (self.focusView) then
		self:ToggleFocus()
	elseif (self.library) then
		self:ToggleLibrary()
	else
		self:RequestClose()
	end
end

function PANEL:OnRemove()
	self:CancelGizmo()
	if (self.composerPick or self.composerDrag) then self:CancelComposerTool() end
	if (IsValid(self.contextMenu)) then self.contextMenu:Remove() end
	if (IsValid(self.assetBrowser)) then self.assetBrowser:Dispose() end
	if (IsValid(self.curves)) then self.curves:CancelDrag() end
	if (IsValid(self.viewport)) then self.viewport:ReleaseLook() end
	if (IsValid(self.lanes)) then self.lanes:CancelDrag() end
	if (IsValid(self.modal)) then self.modal:Remove() end
	ix.cinematic.previews.Clear(self.previewSet)
	if (BETA.active == self) then ix.cinematic.workspace.active = nil end
end

