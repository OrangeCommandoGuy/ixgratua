local PANEL = {}

local function GC() return ix.gratua end
local function TL() return ix.cinematic.timeline end
local function TR() return ix.cinematic.tree end
local function TP() return ix.cinematic.transport end

function PANEL:Init()
	self:SetSize(ScrW(), ScrH())
	self:SetPos(0, 0)

	self.timeline = false
	self.state = TR().NewState()
	self.state.snap = ix.cinematic.edit.NewSnapState()
	self.play = TP().NewState()
	self.history = ix.cinematic.history.New()
	self.showMonitor = false
	self.gizmoMode = "move"
	self.previewSet = ix.cinematic.previews.New()

	self:Build()

	local FC = ix.cinematic.flycam
	if (FC and !FC:IsActive()) then
		FC:Activate()
	end
end

function PANEL:Metrics()
	local gc = GC()

	return {
		toolbar = gc.Scale(52),
		transport = gc.Scale(46),
		dock = self:GetTall() * 0.42,
		tree = gc.Scale(270),
		inspector = gc.Scale(330)
	}
end

function PANEL:Build()
	local gc = GC()
	local m = self:Metrics()

	self.toolbar = self:Add("EditablePanel")
	self.toolbar:Dock(TOP)
	self.toolbar:SetTall(m.toolbar)
	gc.DockPadding(self.toolbar, 0, 0, 12, 0)
	self.toolbar.Paint = function(_, w, h) self:PaintToolbar(w, h) end

	local function ToolButton(text, accent, onClick)
		local b = self.toolbar:Add("ixGratuaButton")
		b:Dock(RIGHT)
		gc.DockMargin(b, 8, 10, 0, 10)
		b:SetTextSizeRef(14)
		b:SetActiveText(text)
		b:SetAccent(accent or gc.colors.red)
		b:SizeToContents()
		b:SetKeyboardInputEnabled(false)
		b.DoClick = onClick

		return b
	end

	self.btnClose = ToolButton("CLOSE", gc.colors.redHot, function() self:RequestClose() end)
	ToolButton("CURVE", gc.colors.red, function() self:ToggleCurve() end)
	self.btnTest = ToolButton("PLAY TEST", gc.colors.red, function()
		if (self:IsTesting()) then
			if (self.OnStopTest) then
				self:OnStopTest()
				self:SetStatus("Stopping test...")
			end
		elseif (self.OnPlayTest) then
			self:OnPlayTest()
			self:SetStatus("Play test running \xE2\x80\x94 press again to stop")
		end
	end)
	ToolButton("SAVE", gc.colors.red, function()
		if (self.OnSave) then
			self:OnSave()
		end
	end)
	ToolButton("OPEN", gc.colors.red, function()
		if (self.OnOpenScene) then
			self:OnOpenScene()
		end
	end)
	ToolButton("NEW", gc.colors.red, function()
		if (self.OnNewScene) then
			self:OnNewScene()
		end
	end)
	self.btnCam = ToolButton(
		self.showMonitor and "CAM: ON" or "CAM: OFF",
		gc.colors.red,
		function() self:ToggleMonitor() end
	)

	self.bottom = self:Add("EditablePanel")
	self.bottom:Dock(BOTTOM)
	self.bottom:SetTall(m.dock)

	self.transport = self.bottom:Add("ixCineTransport")
	self.transport:Dock(TOP)
	self.transport:SetTall(m.transport)
	self.transport:SetState(self.play)
	self.transport:SetSnap(self.state.snap)
	self.transport.OnGetDuration = function() return self:Duration() end
	self.transport.OnGetFPS = function() return (self.timeline and self.timeline.fps) or 30 end
	self.transport.OnPlayheadMoved = function(_, t) self:Seek(t) end
	self.transport.OnStateChanged = function() self:PushContext() end
	self.transport.OnToggleRange = function() self:ToggleRange() end
	self.transport.OnJump = function(_, dir)
		TP().Jump(self.play, self.timeline, dir)
		self:Seek(self.play.playhead)
	end

	self.tree = self.bottom:Add("ixCineTree")
	self.tree:Dock(LEFT)
	self.tree:SetWide(m.tree)

	self.inspector = self.bottom:Add("ixCineInspector")
	self.inspector:Dock(RIGHT)
	self.inspector:SetWide(m.inspector)

	self.curve = self.bottom:Add("ixCineCurve")
	self.curve:Dock(BOTTOM)
	self.curve:SetTall(0)

	self.lanes = self.bottom:Add("ixCineLanes")
	self.lanes:Dock(FILL)

	self.tree.editor = self
	self.lanes.editor = self

	self.viewport = self:Add("EditablePanel")
	self.viewport:Dock(FILL)
	self.viewport:SetMouseInputEnabled(true)
	self.viewport.Paint = function(_, vw, vh)
		if (ix.cinematic.flycam:IsLooking() or self:IsTesting()) then return end
		ix.cinematic.monitor.Paint(self, vw, vh)
	end
	self.viewport.Think = function()
		if (ix.cinematic.flycam:IsLooking() or self:IsTesting()) then return end
		ix.cinematic.monitor.Think(self)
		ix.cinematic.scenegizmo.Think(self)
	end
	self.viewport.OnMousePressed = function(_, code)
		if (ix.cinematic.flycam:IsLooking() or self:IsTesting()) then return end
		if (code != MOUSE_LEFT) then return end
		if (ix.cinematic.monitor.Press(self)) then return end
		ix.cinematic.scenegizmo.Press(self)
	end
	self.viewport.OnMouseWheeled = function(_, delta)
		return self:WheelFOV(delta)
	end

	self:Wire()
end

function PANEL:Wire()
	self.tree:SetState(self.state)
	self.lanes:SetState(self.state)

	self.tree.OnRowsChanged = function(_, rows) self.lanes:SetRows(rows) end
	self.tree.OnSelectRow = function(_, row)
		self.inspector:SetContext(self.play.playhead, self.play.record)
		self.inspector:SetSelection(row, nil)
		self.lanes:SetSelection({})
		self:SyncCurve()
	end

	self.lanes.OnSelectRow = function(_, row)
		self.tree.selected = row and row.id or false
		self.inspector:SetContext(self.play.playhead, self.play.record)
		self.inspector:SetSelection(row, nil)
		self:SyncCurve()
	end
	self.lanes.OnSelectionChanged = function(_, selection)
		local first = selection and selection[1]
		if (first) then
			if (first.row) then
				self.tree.selected = first.row.id or false
			end

			self.inspector:SetContext(self.play.playhead, self.play.record)
			self.inspector:SetSelection(first.row, first.item)
			self:SyncCurve()
		end
	end
	self.lanes.OnPlayheadMoved = function(_, t)
		self.play.playhead = t
		self.play.playing = false
		self.transport:Sync()
		self:PushContext()
	end
	self.lanes.OnEdit = function() self:Refresh() end

	self.curve:SetState(self.state)
	self.curve.OnEdit = function() self:Refresh() end

	self.inspector.OnEdit = function() self:Refresh() end
	self.inspector.OnStatus = function(_, text) self:SetStatus(text) end
	self.inspector.OnViewCameraKey = function(_, row, key) self:ViewCameraKey(row, key) end

	self.inspector.OnImport = function(_, imported)
		self:SetTimeline(imported)
		self.unsaved = true
	end

	self.inspector.OnPickObject = function(_, id)
		self.tree.selected = id or false

		if (id) then
			self.tree:Reveal(id)
		end

		self.tree:Rebuild()
		self.lanes:SetRows(self.tree:GetRows())
	end
	self.inspector.OnKeyChannel = function(_, row)
		if (self.OnKeyChannel) then
			self:OnKeyChannel(row, self.play.playhead)
		end
	end
	self.inspector.OnDeleteChannel = function(_, _, track)
		for i, t in ipairs(self.timeline.tracks or {}) do
			if (t == track) then
				table.remove(self.timeline.tracks, i)
				break
			end
		end
		self:Refresh()
	end
end

function PANEL:SetProvider(provider)
	self.provider = provider
	self.tree:SetProvider(provider)
end

function PANEL:ToggleCurve()
	local m = self:Metrics()
	local open = (self.curve:GetTall() <= 1)
	self.curve:SetTall(open and math.floor(m.dock * 0.42) or 0)
	self.curve:SetVisible(open)
	self:SyncCurve()
	self.bottom:InvalidateLayout(true)

	return open
end

function PANEL:SyncCurve()
	if (!IsValid(self.curve)) then return end
	self.curve:SetTimeline(self.timeline)
	self.curve:SetPlayhead(self.play.playhead)

	local rows, selectedId = {}, self.tree.selected
	for _, row in ipairs(self.tree:GetRows()) do
		if (row.kind == "channel" and row.trackId and row.id == selectedId) then
			rows[#rows + 1] = row
		end
	end

	if (#rows == 0) then
		for _, entry in ipairs(self.lanes:Selection()) do
			if (entry.row and entry.row.trackId) then
				rows[#rows + 1] = entry.row
			end
		end
	end

	if (#rows == 0 and selectedId) then
		for _, row in ipairs(self.tree:GetRows()) do
			if (row.kind == "channel" and row.trackId and row.object == selectedId) then
				rows[#rows + 1] = row
			end
		end
	end

	if (#rows == 0) then
		for _, row in ipairs(self.tree:GetRows()) do
			if (#rows >= 6) then break end
			local track = row.kind == "channel" and row.trackId
				and TL().GetTrack(self.timeline, row.trackId)
			if (track and track.keys and #track.keys > 0) then
				rows[#rows + 1] = row
			end
		end
	end

	self.curve:SetChannels(rows)
end

function PANEL:SetTimeline(tl)
	if (self.timeline and self.timeline.uniqueID) then
		ix.cinematic.viewstate.Capture(self.timeline.uniqueID)
	end

	self.timeline = tl
	self.actorClipboard = nil
	self.curve:SetTimeline(tl)
	self.tree:SetTimeline(tl)
	self.lanes:SetTimeline(tl)
	self.lanes:SetRows(self.tree:GetRows())
	self.inspector:SetTimeline(tl)
	self.play.playhead = 0
	self.transport:Sync()

	ix.cinematic.history.Reset(self.history)
	self.baseline = self:Snapshot()
	self.dirty = false
	self.unsaved = false

	if (tl and tl.uniqueID) then
		if (ix.cinematic.viewstate.Restore(tl.uniqueID)) then
			self:SetStatus("Camera restored to where you left "..tl.uniqueID)
		end
	end
end

PANEL.CLOSE_ARM_TIME = 4

function PANEL:DisarmClose()
	self.closeArmed = nil

	if (IsValid(self.btnClose)) then
		self.btnClose:SetActiveText("CLOSE")
	end
end

function PANEL:RequestClose(fromEscape)
	if (!self.unsaved) then
		self:Remove()

		return true
	end

	if (self.closeArmed) then
		if (fromEscape) then
			self:DisarmClose()
			self:SetStatus("Close cancelled \xE2\x80\x94 the scene is still open")

			return false
		end

		self:Remove()

		return true
	end

	self.closeArmed = true
	self:SetStatus("Unsaved changes \xE2\x80\x94 CLOSE again to discard, or SAVE first")
	if (IsValid(self.btnClose)) then
		self.btnClose:SetActiveText("DISCARD?")
	end

	timer.Simple(self.CLOSE_ARM_TIME, function()
		if (IsValid(self)) then
			self:DisarmClose()
		end
	end)

	return false
end

function PANEL:IsTesting()
	local view = ix.cinematic.view

	return view != nil and view.session != nil
end

function PANEL:SyncTestButton()
	if (!IsValid(self.btnTest)) then return end

	local testing = self:IsTesting()
	if (testing == self._wasTesting) then return end

	self._wasTesting = testing
	self.btnTest:SetActiveText(testing and "STOP TEST" or "PLAY TEST")

	local FC = ix.cinematic.flycam
	if (testing) then
		self._flyBeforeTest = FC:IsActive()

		if (FC:IsActive()) then
			FC:Deactivate()
		end

		self:StopAudioPreview()
		self:SetStatus("Play test running \xE2\x80\x94 ESC to stop")
	else
		if (self._flyBeforeTest and !FC:IsActive()) then
			FC:Activate()
			self._flyBeforeTest = nil
		end

		self:SetStatus("Play test ended")
	end
end

function PANEL:StopAudioPreview()
	for _, entry in pairs(self._audioCues or {}) do
		if (IsValid(entry.ent)) then
			entry.ent:StopSound(entry.sound)
		end
	end

	self._audioCues = {}
end

function PANEL:SyncAudioPreview()
	local A = ix.cinematic.audio
	self._audioCues = self._audioCues or {}

	if (!self.timeline or self:IsTesting() or !self.play.playing) then
		if (next(self._audioCues)) then
			self:StopAudioPreview()
		end

		return
	end

	local t = self.play.playhead
	local want = {}

	for _, track in ipairs(self.timeline.tracks or {}) do
		if (track.kind == "audio" and !track.muted and !track.hidden) then
			for _, clip in ipairs(track.clips or {}) do
				local path = A.Sanitise(clip.sound)
				local from = clip.t or 0
				local dur = clip.dur or 0
				local inside = t >= from - 0.01 and (dur <= 0 or t <= from + dur + 0.05)

				if (path and inside) then
					want[path.."|"..string.format("%.3f", from)] = {path = path, clip = clip}
				end
			end
		end
	end

	for key, entry in pairs(self._audioCues) do
		if (!want[key]) then
			if (IsValid(entry.ent)) then
				entry.ent:StopSound(entry.sound)
			end

			self._audioCues[key] = nil
		end
	end

	for key, w in pairs(want) do
		if (!self._audioCues[key]) then
			local p = A.Params(w.clip)
			local ent = p.spatial and self.previewSet and self.previewSet.models[p.target] or nil
			if (!IsValid(ent)) then
				ent = LocalPlayer()
			end

			ent:EmitSound(w.path, (ent == LocalPlayer()) and 0 or p.level, p.pitch, p.volume, CHAN_STATIC)
			self._audioCues[key] = {sound = w.path, ent = ent}
		end
	end
end

function PANEL:SyncMonitorButton()
	if (IsValid(self.btnCam)) then
		self.btnCam:SetActiveText(self.showMonitor and "CAM: ON" or "CAM: OFF")
	end
end

function PANEL:ToggleMonitor()
	self.showMonitor = !self.showMonitor
	self.gizmoDrag = nil
	self:SyncMonitorButton()

	return self.showMonitor
end

function PANEL:ToggleRange()
	local play = self.play
	if (play.rangeOn) then
		play.rangeOn = false
		self.lanes:SetRange(nil)

		return false
	end

	local selection = self.lanes:Selection()
	if (#selection > 0 and TP().SetRangeFromSelection(play, selection)) then
		self.lanes:SetRange(play)

		return true
	end

	local duration = self:Duration()
	play.rangeIn = 0
	play.rangeOut = duration
	play.rangeOn = duration > 0
	self.lanes:SetRange(play.rangeOn and play or nil)

	return play.rangeOn
end

function PANEL:Prompt(title, default, onConfirm)
	local frame = GC().editor.Prompt(title, default, onConfirm)
	if (IsValid(frame)) then
		frame:SetDrawOnTop(true)
		frame.Think = function(s) s:MoveToFront() end
	end

	return frame
end

function PANEL:Duration()
	if (!self.timeline) then return 0 end
	local d = self.timeline.duration
	if (!d or d <= 0) then
		d = TL().ComputeDuration(self.timeline)
	end

	return d
end

local HS = function() return ix.cinematic.history end

function PANEL:Snapshot()
	return HS().Snapshot(self.timeline, HS().EncodeSelection(self.lanes:Selection()))
end

function PANEL:MarkDirty()
	self.dirty = true
end

function PANEL:IsTimelineEditInProgress()
	return input.IsMouseDown(MOUSE_LEFT) or input.IsMouseDown(MOUSE_RIGHT)
		or self.lanes.drag or self.lanes.marquee or self.lanes.scaling or self.curve.drag
end

function PANEL:CommitHistory()
	if (!self.dirty or !self.baseline) then return end
	if (self:IsTimelineEditInProgress()) then return end

	HS().Push(self.history, self.baseline)
	self.baseline = self:Snapshot()
	self.dirty = false
end

function PANEL:Restore(snapshot)
	if (!snapshot) then return end

	self.timeline = snapshot.data
	self.tree:SetTimeline(self.timeline)
	self.lanes:SetTimeline(self.timeline)
	self.curve:SetTimeline(self.timeline)
	self.inspector:SetTimeline(self.timeline)
	self.tree:Rebuild()
	self.lanes:SetRows(self.tree:GetRows())

	self.lanes:SetSelection(HS().RebindSelection(
		self.timeline,
		snapshot.selection,
		function(tl, id) return ix.cinematic.timeline.GetTrack(tl, id) end
	))

	self:SyncCurve()
	self.baseline = self:Snapshot()
	self.dirty = false
	self.unsaved = true

	self.inspectorStale = true
end

function PANEL:Undo()
	local snapshot = HS().Undo(self.history, self:Snapshot())
	if (!snapshot) then
		self:SetStatus("Nothing to undo")

		return
	end
	self:Restore(snapshot)
	self:SetStatus("Undo  ("..HS().Depth(self.history).." left)")
end

function PANEL:Redo()
	local snapshot = HS().Redo(self.history, self:Snapshot())
	if (!snapshot) then
		self:SetStatus("Nothing to redo")

		return
	end
	self:Restore(snapshot)
	self:SetStatus("Redo")
end

function PANEL:SetStatus(text)
	self.status, self.statusUntil = text, CurTime() + 5
end

function PANEL:Refresh()
	self.unsaved = true
	self:MarkDirty()
	self.tree:Rebuild()
	self.lanes:SetRows(self.tree:GetRows())
	self:SyncCurve()
	self.inspectorStale = true

	if (self.OnChanged) then
		self:OnChanged()
	end
end

function PANEL:SyncInspector()
	if (!self.inspectorStale or !IsValid(self.inspector)) then return end
	if (input.IsMouseDown(MOUSE_LEFT) or input.IsMouseDown(MOUSE_RIGHT)) then return end

	local focus = vgui.GetKeyboardFocus()
	if (IsValid(focus) and focus != self and focus:HasParent(self.inspector)) then return end

	self.inspector:Rebuild()
	self.inspectorStale = false
end

function PANEL:SyncPreviews()
	if (!self.timeline) then return end

	if (self:IsTesting()) then
		ix.cinematic.previews.SetVisible(self.previewSet, false)
		ix.cinematic.onion.ClearGhosts(self.ghosts)

		return
	end

	ix.cinematic.lights.Sync(
		ix.cinematic.light.LiveAt(self.timeline, self.play.playhead),
		function(objectID, bone)
			local model = self.previewSet and self.previewSet.models[objectID]
			if (!IsValid(model)) then return nil end

			return ix.cinematic.util.ResolveAimBase(model, bone, model:GetPos())
		end
	)

	if (self.previewSet and self.previewSet.hidden) then
		ix.cinematic.previews.SetVisible(self.previewSet, true)
	end

	ix.cinematic.previews.Sync(self.previewSet, self.timeline, self.play.playhead)

	local ON = ix.cinematic.onion
	self.onion = self.onion or ON.NewState()
	self.ghosts = self.ghosts or ON.NewGhosts()

	local selected = self:SelectedObject()
	ON.Sync(
		self.ghosts,
		self.onion,
		self.timeline,
		self.play.playhead,
		self:Duration(),
		selected and selected.id or nil
	)
end

function PANEL:GetPreviewModel(id)
	return ix.cinematic.previews.Get(self.previewSet, id)
end

function PANEL:Seek(t)
	TP().Seek(self.play, t, self:Duration())
	self.lanes:SetPlayhead(self.play.playhead)
	self.transport:Sync()
	self:PushContext()
end

function PANEL:PushContext()
	if (!IsValid(self.inspector)) then return end
	local record = self.play.record
	local changed = (self._ctxRec != record)
	self.inspector:SetContext(self.play.playhead, record)
	if (changed) then
		self._ctxRec = record
		self.inspector:Rebuild()
	end
end

function PANEL:Think()
	if (self.play.playing) then
		TP().Advance(self.play, FrameTime(), self:Duration())
		self.lanes.playhead = self.play.playhead
		if (self.play.lockPlayhead) then
			self.lanes.scroll = TP().ScrollForLock(
				self.play,
				self.lanes:GetWide(),
				self.lanes.pps,
				self.lanes.scroll
			)
		end
	end

	local hide = ix.cinematic.flycam:IsLooking() or self:IsTesting()
	if (hide != self._chromeHidden) then
		self._chromeHidden = hide
		self.toolbar:SetVisible(!hide)
		self.bottom:SetVisible(!hide)
	end

	self:SyncPreviews()
	self:SyncAudioPreview()
	self:CommitHistory()
	self:SyncInspector()
	self:SyncTestButton()

	local prompt = ix.cinematic.activePrompt
	local focus = vgui.GetKeyboardFocus()
	local typing = IsValid(prompt) or (IsValid(focus) and focus != self and focus.AllowInput != nil)

	if (!typing and IsValid(focus) and focus != self and focus.KillFocus
		and focus.HasParent and focus:HasParent(self)) then
		focus:KillFocus()
		focus = nil
	end

	local ctrl = input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)
	local shift = input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)

	local KM = ix.cinematic.keymap
	self.keys = self.keys or KM.NewState()

	local fired = KM.Poll(self.keys, PANEL.KeyDown, {
		mode = ix.cinematic.flycam:IsLooking() and "fly" or "edit",
		ctrl = ctrl,
		shift = shift,
		typing = typing
	})

	for _, id in ipairs(fired) do
		self:RunAction(id, shift)
	end
end

function PANEL.KeyDown(name)
	local code = _G["KEY_"..name]

	return code != nil and input.IsKeyDown(code)
end

PANEL.ACTIONS = {
	undo = function(self) self:Undo() end,
	redo = function(self) self:Redo() end,
	copyActor = function(self) self:CopyActor() end,
	pasteActor = function(self) self:PasteActor() end,
	save = function(self)
		if (self.OnSave) then
			self:OnSave()
			self:SetStatus("Saved "..(self.timeline.uniqueID or ""))
		end
	end,
	play = function(self)
		TP().TogglePlay(self.play, self:Duration())
		self.transport:Sync()
	end,
	delete = function(self)
		if (self.lanes:DeleteSelection() > 0) then
			self:Refresh()
		end
	end,
	nudgeLeft = function(self, shift) self.lanes:NudgeSelection(shift, -1) end,
	nudgeRight = function(self, shift) self.lanes:NudgeSelection(shift, 1) end,
	gizmoMove = function(self) ix.cinematic.scenegizmo.SetMode(self, "move") end,
	gizmoRotate = function(self) ix.cinematic.scenegizmo.SetMode(self, "rotate") end,
	toggleCam = function(self) self:ToggleMonitor() end,
	toggleFly = function(self) self:ToggleFly() end,
	toggleOnion = function(self)
		local ON = ix.cinematic.onion
		self.onion = self.onion or ON.NewState()

		if (!ON.Toggle(self.onion)) then
			ON.ClearGhosts(self.ghosts)
		end

		self:SetStatus(ON.Describe(self.onion))
	end,
	fovWiden = function(self) self:AdjustFOV(40 * FrameTime()) end,
	fovNarrow = function(self) self:AdjustFOV(-40 * FrameTime()) end,
	keyCamera = function(self) self:CaptureCameraKey() end,
	keyPose = function(self) self:KeyObjectAtPlayhead() end,
	frameSel = function(self) self:FrameSelection() end,
	help = function(self) self.showHelp = !self.showHelp end
}

function PANEL:RunAction(id, shift)
	local fn = PANEL.ACTIONS[id]
	if (fn) then
		fn(self, shift)
	end
end

function PANEL:SelectedObject()
	local id = self.tree and self.tree.selected
	if (!id or !self.timeline) then return nil end

	return TL().GetObject(self.timeline, string.Explode("/", tostring(id))[1])
end

function PANEL:CopyActor()
	if (self:IsTesting()) then return end

	local obj = self:SelectedObject()
	local snapshot = obj and TL().CopyActor(self.timeline, obj.id)
	if (!snapshot) then return end

	self.actorClipboard = snapshot
	self:SetStatus(L("cineActorCopied", obj.label or obj.id))
end

function PANEL:PasteActor()
	local snapshot = self.actorClipboard
	if (!snapshot or !self.timeline or self:IsTesting()) then return end
	if (self:IsTimelineEditInProgress() or self.gizmoDrag) then return end

	local source = snapshot.actor
	local obj = TL().PasteActor(self.timeline, snapshot, L("cineActorCopyLabel", source.label or source.id))

	self:Refresh()

	local index = self.tree:Reveal(obj.id, true)
	if (index) then
		self.tree:SelectRow(self.tree:GetRows()[index])
	end

	self:SetStatus(L("cineActorPasted", obj.label))
end

function PANEL:AdjustFOV(delta)
	local FC = ix.cinematic.flycam
	if (!FC:IsActive()) then return end

	FC:AdjustFOV(delta)
	self:SetStatus(string.format("FOV %.0f", FC.fov))
end

function PANEL:IsPreviewing()
	return self.play.playing == true and self.timeline != nil and !self:IsTesting()
end

function PANEL:PreviewView()
	if (!self:IsPreviewing()) then return nil end

	self._previewState = self._previewState or {}
	local pos, ang, fov = ix.cinematic.runtime.EvalView(
		self.timeline,
		self.play.playhead,
		ix.cinematic.monitor.Context(self),
		self._previewState
	)
	if (!pos) then return nil end

	return {
		origin = pos,
		angles = ang or Angle(),
		fov = fov or 60,
		drawviewer = true
	}
end

function PANEL:WheelFOV(delta)
	local FC = ix.cinematic.flycam
	if (!FC:IsActive()) then return end

	self:AdjustFOV(delta > 0 and -2.5 or 2.5)

	return true
end

function PANEL:OnMouseWheeled(delta)
	return self:WheelFOV(delta)
end

function PANEL:OnMousePressed()
	if (IsValid(ix.cinematic.activePrompt)) then return end

	local focus = vgui.GetKeyboardFocus()
	if (IsValid(focus) and focus != self and focus.KillFocus
		and focus.HasParent and focus:HasParent(self)) then
		focus:KillFocus()
	end
end

function PANEL:ToggleFly()
	local FC = ix.cinematic.flycam
	if (FC:IsActive()) then
		FC:Deactivate()
		self:SetStatus("Flycam off")
	else
		FC:Activate()
		self:SetStatus("Flycam on  \xC2\xB7  hold ALT to look, WASD/QE to move, J to key the camera")
	end
end

function PANEL:ViewCameraKey(row, key)
	local tl = self.timeline
	if (!tl or !row or !key or self:IsTesting()) then return end

	local camera = TL().GetObject(tl, row.object)
	local track = camera and camera.kind == "camera" and TL().ObjectXform(tl, camera.id)
	if (!track or row.trackId != track.id or !table.HasValue(track.keys or {}, key)) then return end

	local runtime = ix.cinematic.runtime
	local cineUtil = ix.cinematic.util
	local t = key.t or 0
	local pos, ang, fov = TL().EvalXform(track, t)
	pos = key.pos and cineUtil.ToVector(key.pos) or pos or (camera.pos and cineUtil.ToVector(camera.pos))
	ang = key.ang and cineUtil.ToAngle(key.ang) or ang or (camera.ang and cineUtil.ToAngle(camera.ang)) or Angle()

	if (!pos) then return end

	pos, ang = runtime.ToParentWorld(tl, camera, t, nil, pos, ang)

	self.lanes:SetPlayhead(t)

	if (self.showMonitor) then
		self:ToggleMonitor()
	end

	local flycam = ix.cinematic.flycam
	flycam:Activate()
	flycam.pos = Vector(pos)
	flycam.ang = Angle(ang)
	flycam.fov = tonumber(key.fov) or fov

	self:SetStatus(L("cineViewingCameraKey", t))
end

function PANEL:CaptureCameraKey()
	if (!self.timeline) then return end

	local FC = ix.cinematic.flycam
	local pos, ang, fov

	if (FC:IsActive()) then
		pos, ang, fov = FC:GetTransform()
	else
		local ply = LocalPlayer()
		if (!IsValid(ply)) then return end
		pos, ang, fov = ply:EyePos(), ply:EyeAngles(), 75
	end

	local obj = self:SelectedObject()
	if (!obj or obj.kind != "camera") then
		obj = TL().FirstCamera(self.timeline)
	end

	if (!obj) then
		self:SetStatus("No camera in this scene")

		return
	end

	local track = ix.cinematic.scenegizmo.BaseTrack(self.timeline, obj.id)
		or TL().AddTrack(self.timeline, {kind = "xform", object = obj.id})

	local t = self.play.playhead

	local lpos, lang = ix.cinematic.runtime.ToParentLocal(
		self.timeline,
		obj,
		t,
		ix.cinematic.scenegizmo.Ctx(self),
		pos,
		Angle(ang.p, ang.y, ang.r)
	)

	local key = TL().SetKeyAt(self.timeline, track, t, lpos, "pos")
	TL().SetKeyAt(self.timeline, track, t, lang, "ang")
	if (key) then
		key.fov = fov
	end

	self:Refresh()
	self:SetStatus(string.format(
		"%s keyed @ %.2fs  \xC2\xB7  fov %d%s",
		obj.label or obj.id,
		t,
		fov,
		obj.parent and ("  \xC2\xB7  relative to "..tostring(obj.parent)) or ""
	))
end

function PANEL:KeyObjectAtPlayhead()
	local obj = self:SelectedObject()
	if (!obj) then
		self:SetStatus("Select an object to key it")

		return
	end

	local t, n = self.play.playhead, 0

	for _, track in ipairs(self.timeline.tracks or {}) do
		if (track.object != obj.id) then continue end

		if (!track.channel) then
			local p, a = TL().EvalXform(track, t)

			if (!p and obj.pos) then
				p = ix.cinematic.util.ToVector(obj.pos)
				a = a or (obj.ang and ix.cinematic.util.ToAngle(obj.ang)) or Angle()
			end

			if (p) then
				TL().SetKeyAt(self.timeline, track, t, p, "pos")
				n = n + 1
			end

			if (a) then
				TL().SetKeyAt(self.timeline, track, t, a, "ang")
			end
		else
			local field = TL().ChannelField(track.channel, track.name)
			local value = TL().EvalChannel(track, t, field)
			if (value != nil) then
				TL().SetKeyAt(self.timeline, track, t, value, field)
				n = n + 1
			end
		end
	end

	if (n == 0) then
		self:SetStatus("Nothing keyed \xE2\x80\x94 "..(obj.label or obj.id).." has no channels yet")

		return
	end

	self:Refresh()
	self:SetStatus(string.format("Keyed %d channel(s) on %s @ %.2fs", n, obj.label or obj.id, t))
end

function PANEL:FrameSelection()
	local FC = ix.cinematic.flycam
	if (!FC:IsActive()) then
		self:SetStatus("Frame selection needs the flycam (O)")

		return
	end

	local target = ix.cinematic.scenegizmo.Target(self)
	if (!target) then
		self:SetStatus("Nothing selected to frame")

		return
	end

	local back = FC.ang:Forward() * -180
	FC.pos = target.pos + back + Vector(0, 0, 60)
	FC.ang = (target.pos - FC.pos):Angle()
	self:SetStatus("Framed "..(target.label or "selection"))
end

function PANEL:OnRemove()
	if (self.timeline and self.timeline.uniqueID) then
		ix.cinematic.viewstate.Capture(self.timeline.uniqueID)
	end

	ix.cinematic.previews.Clear(self.previewSet)
	ix.cinematic.onion.ClearGhosts(self.ghosts)
	self:StopAudioPreview()

	if (!ix.cinematic.view.session) then
		ix.cinematic.lights.StopAll()
	end

	if (ix.cinematic.editor == self or !IsValid(ix.cinematic.editor)) then
		if (ix.cinematic.flycam:IsActive()) then
			ix.cinematic.flycam:Deactivate()
		end

		if (self.OnClosed) then
			self:OnClosed()
		end

		if (ix.cinematic.editor == self) then
			ix.cinematic.editor = nil
		end
	end
end

function PANEL:PaintToolbar(w, h)
	local gc, c = GC(), GC().colors

	surface.SetDrawColor(c.surfaceBot.r, c.surfaceBot.g, c.surfaceBot.b, 255)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(c.red)
	surface.DrawRect(0, h - math.max(2, gc.Scale(3)), w, math.max(2, gc.Scale(3)))

	local cy = h * 0.5
	gc.DrawText(
		"CINEMATIC",
		gc.GetFont("disp", 24),
		gc.Scale(20),
		cy,
		c.red,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_CENTER
	)
	surface.SetFont(gc.GetFont("disp", 24))
	local tw = surface.GetTextSize("CINEMATIC")

	if (self.timeline) then
		local label = tostring(self.timeline.uniqueID or "?"):utf8upper()..(self.unsaved and " *" or "")
		gc.DrawText(
			label,
			gc.GetFont("disp", 16),
			gc.Scale(38) + tw,
			cy,
			self.unsaved and c.redHot or c.tx,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_CENTER
		)
	end

	if (self.status and self.statusUntil and CurTime() < self.statusUntil) then
		gc.DrawText(
			self.status,
			gc.GetFont("cond", 14),
			w * 0.5,
			cy,
			c.tx,
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
end

function PANEL:Paint(w, h)
	local gc, c = GC(), GC().colors

	if (ix.cinematic.flycam:IsLooking()) then
		self:DrawComposition(w, h)

		return
	end

	if (self:IsTesting()) then
		self:DrawPlayFrame(w, h)

		return
	end

	if (self:IsPreviewing() and self.timeline) then
		local D = ix.cinematic.overlaydraw
		D.Fade(self.timeline, self.play.playhead, 0, 0, w, h)
		D.Subtitles(self.timeline, self.play.playhead, 0, 0, w, h)
	end

	local m = self:Metrics()
	gc.DrawBrackets(
		gc.Scale(10),
		m.toolbar + gc.Scale(10),
		w - gc.Scale(20),
		h - m.toolbar - m.dock - gc.Scale(20),
		gc.Scale(30),
		gc.Scale(3),
		c.red,
		"all",
		0
	)
end

function PANEL:BarHeight(w, h)
	return ix.cinematic.overlay.BarHeight(w, h)
end

function PANEL:DrawPlayFrame(w, h)
	local gc, c = GC(), GC().colors
	local barH = self:BarHeight(w, h)
	local fy, fh = barH, h - barH * 2

	surface.SetDrawColor(0, 0, 0, 255)
	surface.DrawRect(0, 0, w, barH)
	surface.DrawRect(0, h - barH, w, barH)

	surface.SetDrawColor(255, 255, 255, 26)
	for i = 1, 2 do
		surface.DrawRect(math.Round(w * (i / 3)), fy, 1, fh)
		surface.DrawRect(0, math.Round(fy + fh * (i / 3)), w, 1)
	end

	local session = ix.cinematic.view.session
	local t = session and ix.cinematic.view.Time(session) or 0
	if (t < 3.5) then
		local a = math.Clamp((3.5 - t) / 0.8, 0, 1) * 255
		gc.DrawText(
			string.format(
				"\xE2\x97\x8F PLAY TEST   %.1fs / %.1fs   \xC2\xB7   ESC TO STOP",
				t,
				(session and session.duration) or 0
			),
			gc.GetFont("cond", 13),
			w * 0.5,
			barH * 0.5,
			Color(c.redHot.r, c.redHot.g, c.redHot.b, a),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end
end

function PANEL:DrawComposition(w, h)
	local gc, c = GC(), GC().colors
	local FC = ix.cinematic.flycam
	local barH = h * 0.1
	local fy, fh = barH, h - barH * 2

	surface.SetDrawColor(8, 8, 8, 115)
	surface.DrawRect(0, 0, w, barH)
	surface.DrawRect(0, h - barH, w, barH)

	surface.SetDrawColor(255, 255, 255, 55)
	for i = 1, 2 do
		surface.DrawRect(math.Round(w * (i / 3)), fy, 1, fh)
		surface.DrawRect(0, math.Round(fy + fh * (i / 3)), w, 1)
	end

	local cx, cy = w * 0.5, fy + fh * 0.5
	surface.SetDrawColor(255, 255, 255, 100)
	surface.DrawRect(cx - gc.Scale(10), cy, gc.Scale(20), 1)
	surface.DrawRect(cx, cy - gc.Scale(10), 1, gc.Scale(20))

	gc.DrawBrackets(
		gc.Scale(24),
		fy + gc.Scale(6),
		w - gc.Scale(48),
		fh - gc.Scale(12),
		gc.Scale(34),
		gc.Scale(3),
		c.red,
		"all",
		0
	)

	gc.DrawText(
		"LOOK: MOUSE   WASD/QE MOVE   SHIFT FAST \xC2\xB7 CTRL SLOW   [ ] FOV "..
			math.Round(FC.fov).."   J KEY CAMERA   RELEASE / TAP ALT TO CAPTURE",
		gc.GetFont("cond", 13),
		cx,
		gc.Scale(14),
		c.tx,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
end

function PANEL:PaintOver(w, h)
	if (self:IsTesting() or ix.cinematic.flycam:IsLooking()) then return end

	if (self.showHelp) then
		self:PaintHelp(w, h)
	end
end

function PANEL:PaintHelp(w, h)
	local gc, c = GC(), GC().colors
	local rows = ix.cinematic.keymap.Describe()

	local rowH = gc.Scale(22)
	local pad = gc.Scale(24)
	local bw, bh = gc.Scale(430), rowH * (#rows + 2) + pad
	local x, y = (w - bw) * 0.5, (h - bh) * 0.5

	surface.SetDrawColor(c.ink.r, c.ink.g, c.ink.b, 245)
	surface.DrawRect(x, y, bw, bh)
	surface.SetDrawColor(c.red)
	surface.DrawOutlinedRect(x, y, bw, bh, math.max(1, gc.Scale(2)))

	gc.DrawText(
		"SHORTCUTS",
		gc.GetFont("disp", 18),
		x + pad,
		y + gc.Scale(14),
		c.red,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
	gc.DrawText(
		"F1 to close",
		gc.GetFont("cond", 12),
		x + bw - pad,
		y + gc.Scale(18),
		c.txFaint,
		TEXT_ALIGN_RIGHT,
		TEXT_ALIGN_TOP
	)

	local ty = y + pad + rowH
	for _, row in ipairs(rows) do
		local keys = table.concat(row.keys, "  /  ")
		if (row.context) then
			keys = keys.."   ("..row.context..")"
		end

		gc.DrawText(
			keys,
			gc.GetFont("label", 13),
			x + pad,
			ty,
			c.redHot,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
		gc.DrawText(
			row.labelKey and L(row.labelKey) or row.label or row.id,
			gc.GetFont("cond", 13),
			x + bw - pad,
			ty,
			c.tx,
			TEXT_ALIGN_RIGHT,
			TEXT_ALIGN_TOP
		)

		ty = ty + rowH
	end
end

function PANEL:PerformLayout()
	local m = self:Metrics()

	if (IsValid(self.toolbar)) then
		self.toolbar:SetTall(m.toolbar)
	end

	if (IsValid(self.bottom)) then
		self.bottom:SetTall(m.dock)
	end

	if (IsValid(self.transport)) then
		self.transport:SetTall(m.transport)
	end

	if (IsValid(self.tree)) then
		self.tree:SetWide(m.tree)
	end

	if (IsValid(self.inspector)) then
		self.inspector:SetWide(m.inspector)
	end
end

vgui.Register("ixCineEditor", PANEL, "EditablePanel")

hook.Add("OnPauseMenuShow", "ixCineEditorEscape", function()
	local ed = ix.cinematic.editor
	if (!IsValid(ed) or !ed:IsVisible()) then return end

	if (ed:IsTesting()) then
		if (ed.OnStopTest) then
			ed:OnStopTest()
		end

		return false
	end

	ed:RequestClose(true)
	return false
end)
