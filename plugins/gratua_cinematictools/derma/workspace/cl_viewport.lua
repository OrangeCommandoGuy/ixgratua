local WS = ix.gratua.workspace
local C = WS.colors
local PANEL = {}
local FLY_SPEED = 420
local FLY_FAST, FLY_SLOW, FLY_MAX_DELTA = 3, 0.25, 0.05
local LOOK_SENSITIVITY = 0.13
local PITCH_LIMIT = 89
local LENS_STEP = 4
ix.cinematic.workspace.lensDefault = 75
ix.cinematic.workspace.lensMin = 5
ix.cinematic.workspace.lensMax = 140
local BETA = ix.cinematic.workspace
local TL = ix.cinematic.timeline
local R = ix.cinematic.runtime
local VC = ix.cinematic.vcam
local FRAME_ASPECT = 16 / 9
local GRID_INK = Color(255, 255, 255, 54)
local PATH_SAMPLES, SEGMENT_SAMPLES = 72, 16
local PATH_NEAR, PATH_HANDLE_SIZE, PATH_HIT_RADIUS, PATH_DRAG_THRESHOLD = 4, 5, 11, 3
local PATH_KEY_RADIUS, PATH_VISIBLE_SEGMENTS, PATH_EDGE_EPSILON = 8, 96, 0.00001
local MIN_VIEWPORT = 16
local TARGET_WIDTH, TARGET_HEIGHT = 2048, 1024
local target, material

local function GetViewportTarget()
	if (target) then return target, material end

	target = GetRenderTarget("ixCineWorkspacePreview", TARGET_WIDTH, TARGET_HEIGHT, false)
	material = CreateMaterial("ixCineWorkspacePreview", "UnlitGeneric", {
		["$basetexture"] = target:GetName(),
		["$vertexcolor"] = "1",
		["$ignorez"] = "1"
	})

	return target, material
end

local function PathView(viewport, w, h)
	if (w < MIN_VIEWPORT or h < MIN_VIEWPORT) then return end

	local x, y, vw, vh, aspect = viewport:MonitorBounds(w, h)
	local fov = viewport.workFov
	local tanH, tanV = VC.ViewTangents(VC.EngineRenderFov(fov, aspect), aspect, "renderview")
	local angle = viewport.workAng
	local sx, sy = viewport:LocalToScreen(0, 0)

	return {
		x = x,
		y = y,
		w = w,
		h = h,
		vw = vw,
		vh = vh,
		sx = sx,
		sy = sy,
		fov = fov,
		cx = x + vw / 2,
		cy = y + vh / 2,
		fx = vw / (2 * tanH),
		fy = vh / (2 * tanV),
		pos = Vector(viewport.workPos),
		ang = Angle(angle),
		forward = angle:Forward(),
		right = angle:Right(),
		up = angle:Up()
	}
end

local function PathProject(view, position)
	local offset = position - view.pos
	local depth = offset:Dot(view.forward)
	if (depth < PATH_NEAR) then return end

	return {
		x = view.cx + view.fx * offset:Dot(view.right) / depth,
		y = view.cy - view.fy * offset:Dot(view.up) / depth,
		depth = depth
	}
end

local function InMonitor(view, x, y)
	return x >= view.x and x <= view.x + view.vw and y >= view.y and y <= view.y + view.vh
end

local function ActiveSegment(keys, time)
	local first, last, fraction = TL.FindSegment(keys, time)
	local index = fraction == 1 and last or first
	while (keys[index + 1] and keys[index + 1].t == keys[index].t) do index = index + 1 end
	if (keys[index + 1]) then return index end

	while (index > 1 and keys[index - 1].t == keys[index].t) do index = index - 1 end
	if (index > 1) then return index - 1 end
end

local function CameraPath(editor, timeline)
	local camera = TL.GetObject(timeline, editor.objectID)
	local track = camera and camera.kind == "camera" and TL.ObjectXform(timeline, camera.id)
	if (!track or track.muted) then return end

	local keys = TL.KeysWith(track.keys, "pos")
	if (#keys < 2 or keys[1].t == keys[#keys].t) then return end

	local selected = editor.track and editor.track.id == track.id and editor.item
	local time = selected and selected.pos and selected.t or editor.time
	local active = ActiveSegment(keys, time)
	local context = editor:ViewContext()

	return {
		timeline = timeline,
		camera = camera,
		track = track,
		keys = keys,
		active = active,
		context = context,
		anchor = R.AnchorFor(timeline, context)
	}
end

local function HandleAt(path, view, key, control, field)
	local parent = R.ParentSpaceOf(path.timeline, path.camera, key.t, path.context)
	local origin = Vector(key.pos.x or 0, key.pos.y or 0, key.pos.z or 0)
	local base, point = origin, control
	if (parent) then
		base = LocalToWorld(base, view.ang, parent.pos, parent.ang)
		point = LocalToWorld(point, view.ang, parent.pos, parent.ang)
	end

	local world = R.ToWorld(path.anchor, point)
	local projected = PathProject(view, world)
	if (!projected or !InMonitor(view, projected.x, projected.y)) then return end

	projected.base = PathProject(view, R.ToWorld(path.anchor, base))
	projected.anchor, projected.parent, projected.world = path.anchor, parent, world
	projected.key, projected.origin, projected.field = key, origin, field

	return projected
end

local function PathControls(path, view)
	local index = path.active
	if (!index) then return end

	local outgoing, incoming = TL.PathHandles(path.keys, index)
	if (!outgoing or TL.PositionSegmentSteps(path.keys, index)) then return end
	return HandleAt(path, view, path.keys[index], outgoing, "pathOut"),
		HandleAt(path, view, path.keys[index + 1], incoming, "pathIn")
end

local function PathKey(path, view, index)
	local key = path.keys[index]
	local position = Vector(key.pos.x or 0, key.pos.y or 0, key.pos.z or 0)
	return HandleAt(path, view, key, position, "pos")
end

local function PathRange(path)
	local first = math.max(1, (path.active or 1) - math.floor(PATH_VISIBLE_SEGMENTS / 2))
	return first, math.min(#path.keys, first + PATH_VISIBLE_SEGMENTS)
end

local function DrawPathSegment(path, view, index, count)
	local first, finish = path.keys[index].t, path.keys[index + 1].t
	if (finish <= first) then return end
	if (TL.PositionSegmentSteps(path.keys, index)) then
		finish = finish - math.min((finish - first) * 0.001, PATH_EDGE_EPSILON)
	end

	local previous
	for i = 0, count do
		local time = Lerp(i / count, first, finish)
		local pos = TL.EvalXform(path.track, time)
		pos = R.ToParentWorld(path.timeline, path.camera, time, path.context, pos)
		local point = PathProject(view, R.ToWorld(path.anchor, pos))
		if (previous and point) then surface.DrawLine(previous.x, previous.y, point.x, point.y) end
		previous = point
	end
end

local function DrawPathHandle(handle, ink)
	if (!handle) then return end

	local base = handle.base
	local r = WS.Scale(PATH_HANDLE_SIZE)
	surface.SetDrawColor(ink)
	if (base and handle.field != "pos") then surface.DrawLine(base.x, base.y, handle.x, handle.y) end
	WS.Rect(C.well, handle.x - r, handle.y - r, r * 2, r * 2)
	surface.SetDrawColor(ink)
	surface.DrawOutlinedRect(handle.x - r, handle.y - r, r * 2, r * 2)
end

local function PathEditing(viewport)
	local ed = viewport.editor
	return IsValid(ed) and ed.viewport == viewport and ed.timeline and viewport:IsVisible()
		and viewport.hasView and viewport.viewTexture and !viewport.program and !viewport.capture
		and !ed.playing and ed:OwnsInput() and !(ed.lanes and ed.lanes.drag)
end

local function CancelComposer(editor)
	if (editor.composerPick or editor.composerDrag) then editor:CancelComposerTool() end
end

local function PathContinues(viewport, drag)
	if (!PathEditing(viewport)) then return false end

	local ed = viewport.editor
	if (ed.timeline != drag.timeline or ed.snapshot != drag.snapshot or ed.time != drag.time
		or ed.objectID != drag.cameraID or ed.track != drag.selectedTrack or ed.item != drag.selectedKey
		or (ed.previewTimeline and ed.previewOwner != drag)) then return false end

	local view = drag.view
	local w, h = viewport:GetSize()
	local x, y = viewport:LocalToScreen(0, 0)
	local pos, ang = viewport.workPos, viewport.workAng
	return w == view.w and h == view.h and x == view.sx and y == view.sy and viewport.workFov == view.fov
		and pos.x == view.pos.x and pos.y == view.pos.y and pos.z == view.pos.z
		and ang.p == view.ang.p and ang.y == view.ang.y and ang.r == view.ang.r
end

local function UpdatePathDrag(editor, drag, x, y)
	if (x == drag.lastX and y == drag.lastY) then return end

	drag.lastX, drag.lastY = x, y
	local dx, dy = x - drag.x, y - drag.y
	if (dx ^ 2 + dy ^ 2 < WS.Scale(PATH_DRAG_THRESHOLD) ^ 2) then
		drag.draft = nil
		if (editor.previewOwner == drag) then editor:SetPreviewTimeline(nil) end
		return
	end

	local view, handle = drag.view, drag.control
	local pos = handle.world + view.right * (dx * handle.depth / view.fx) - view.up * (dy * handle.depth / view.fy)
	pos = R.ToLocal(handle.anchor, pos)
	if (handle.parent) then pos = WorldToLocal(pos, view.ang, handle.parent.pos, handle.parent.ang) end

	local delta = handle.field == "pos" and pos or pos - handle.origin
	local limit = TL.CURVE_OFFSET_LIMIT
	local draft = drag.draft or table.Copy(drag.timeline)
	local key = TL.GetTrack(draft, drag.trackID).keys[drag.keyIndex]
	key[drag.pathField] = {
		x = math.Clamp(delta.x, -limit, limit),
		y = math.Clamp(delta.y, -limit, limit),
		z = math.Clamp(delta.z, -limit, limit)
	}
	drag.draft = draft
	editor:SetPreviewTimeline(draft)
	editor.previewOwner = drag
end

function PANEL:DrawCameraPath(w, h)
	local ed = self.editor
	if (self.capture or ed.playing) then return end

	local path = CameraPath(ed, ed.previewTimeline or ed.timeline)
	if (!path) then return end

	local view = PathView(self, w, h)
	if (!view) then return end

	local first, last = PathRange(path)
	local count = math.max(1, math.floor(PATH_SAMPLES / math.max(1, last - first)))
	for index = first, last - 1 do
		local active = index == path.active
		surface.SetDrawColor(active and C.accent or C.camera)
		DrawPathSegment(path, view, index, active and SEGMENT_SAMPLES or math.min(SEGMENT_SAMPLES, count))
	end

	local drag = ed.gizmoDrag
	for index = first, last do
		local point = PathKey(path, view, index)
		local selected = ed.item == path.keys[index] or (drag and drag.pathField == "pos" and point
			and point.key.t == drag.control.key.t)
		DrawPathHandle(point, selected and C.warning or C.text)
	end

	local outgoing, incoming = PathControls(path, view)
	DrawPathHandle(outgoing, drag and drag.pathField == "pathOut" and C.text or C.accent)
	DrawPathHandle(incoming, drag and drag.pathField == "pathIn" and C.text or C.accent)
end

local function HitPathKey(path, view, x, y)
	local closest, distance
	local limit = WS.Scale(PATH_KEY_RADIUS) ^ 2
	local first, last = PathRange(path)
	for index = first, last do
		local point = PathKey(path, view, index)
		if (!point) then continue end

		local squared = (x - point.x) ^ 2 + (y - point.y) ^ 2
		if (squared <= limit and (!distance or squared < distance
			or (squared == distance and point.depth < closest.depth))) then
			closest, distance = point, squared
		end
	end

	return closest
end

function PANEL:BeginPathDrag()
	local ed = self.editor
	if (!PathEditing(self) or ed.gizmoDrag or ed.previewTimeline
		or input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)) then return false end

	local path = CameraPath(ed, ed.timeline)
	local view = path and PathView(self, self:GetSize())
	if (!view) then return false end

	local x, y = self:LocalCursorPos()
	if (!InMonitor(view, x, y)) then return false end

	local control = HitPathKey(path, view, x, y)
	local outgoing, incoming = PathControls(path, view)
	local limit = WS.Scale(PATH_HIT_RADIUS) ^ 2
	local a = outgoing and ((x - outgoing.x) ^ 2 + (y - outgoing.y) ^ 2) or math.huge
	local b = incoming and ((x - incoming.x) ^ 2 + (y - incoming.y) ^ 2) or math.huge
	if (!control and math.min(a, b) <= limit) then control = a <= b and outgoing or incoming end
	if (!control) then return false end

	for index, key in ipairs(path.track.keys) do
		if (key != control.key) then continue end

		ed.gizmoDrag = {
			viewport = self,
			timeline = ed.timeline,
			snapshot = ed.snapshot,
			time = ed.time,
			cameraID = ed.objectID,
			selectedTrack = ed.track,
			selectedKey = ed.item,
			trackID = path.track.id,
			keyIndex = index,
			pathField = control.field,
			control = control,
			view = view,
			x = x,
			y = y,
			lastX = x,
			lastY = y
		}
		self:MouseCapture(true)
		self:SetCursor("sizeall")
		return true
	end

	return false
end

function PANEL:Init()
	self:SetMouseInputEnabled(true)
	self.workPos = Vector(EyePos())
	self.workAng = Angle(EyeAngles())
	self.workFov = BETA.lensDefault
	self.neutralAngle = Angle()
	self.movement = Vector()
	self.solve = {}
	hook.Add("PreDrawHUD", self, self.RenderFrame)
end

function PANEL:SetMode(program)
	self:ReleaseLook()
	if (self.editor) then
		self.editor:CancelGizmo()
		CancelComposer(self.editor)
	end

	self.program = program
	self.solve = {}
end

function PANEL:OnMousePressed(code)
	if (code != MOUSE_LEFT and code != MOUSE_RIGHT) then return end

	local ed = self.editor
	ed:RequestFocus()
	if (code == MOUSE_LEFT) then
		if (self.program and ed.composerScope and ed:ComposerPress(self, code)) then return end
		if (!self.program and ed.composerPick and ed:HasComposerTool()
			and ed:PickComposerPoint(self, self:LocalCursorPos())) then return end
		if (self:BeginPathDrag()) then return end
	end

	if (ed:GizmoPress(self, code)) then return end
	if (code != MOUSE_RIGHT or self.program or self.capture) then return end

	ed:CancelGizmo()
	CancelComposer(ed)
	ed.playing = false
	local x, y = input.GetCursorPos()
	local centerX, centerY = math.floor(ScrW() / 2), math.floor(ScrH() / 2)
	self.capture = {x = x, y = y, centerX = centerX, centerY = centerY}
	self:MouseCapture(true)
	self:SetCursor("blank")
	input.SetCursorPos(centerX, centerY)
end

function PANEL:ReleaseLook()
	local capture = self.capture
	if (!capture) then return end

	self.capture = nil
	self:MouseCapture(false)
	self:SetCursor("arrow")
	if (system.HasFocus() and !gui.IsGameUIVisible() and !gui.IsConsoleVisible()) then
		input.SetCursorPos(capture.x, capture.y)
	end
end

function PANEL:OnMouseReleased(code)
	local ed = self.editor
	if (ed.composerDrag and ed:ComposerRelease(self, code)) then return end

	local drag = ed.gizmoDrag

	if (code == MOUSE_LEFT and drag and drag.pathField and drag.viewport == self) then
		local valid = PathContinues(self, drag)
		if (valid) then UpdatePathDrag(ed, drag, self:LocalCursorPos()) end

		ed:CancelGizmo()
		if (valid and drag.draft and PathContinues(self, drag)) then
			local key = TL.GetTrack(drag.draft, drag.trackID).keys[drag.keyIndex]
			drag.control.key[drag.pathField] = key[drag.pathField]
			ed:Change()
		end

		if (valid and drag.pathField == "pos") then
			ed:SelectTrack(TL.GetTrack(ed.timeline, drag.trackID), drag.control.key)
			ed:Seek(drag.control.key.t)
			if (IsValid(ed.lanes) and ed.lanes.RevealTime) then ed.lanes:RevealTime(drag.control.key.t) end
		end

		return
	end

	if (self.editor:GizmoRelease(self, code)) then return end
	if (code == MOUSE_RIGHT) then self:ReleaseLook() end
end

function PANEL:OnRemove()
	local ed = self.editor
	if (IsValid(ed) and ed.viewport == self) then
		ed:CancelGizmo()
		CancelComposer(ed)
	end

	self:ReleaseLook()
	hook.Remove("PreDrawHUD", self)
end

function PANEL:Think()
	local ed = self.editor
	if (ed and (ed.composerPick or ed.composerDrag)) then ed:ComposerThink(self) end

	local drag = ed and ed.gizmoDrag

	if (drag and drag.pathField and drag.viewport == self) then
		if (PathContinues(self, drag) and input.IsMouseDown(MOUSE_LEFT)) then
			UpdatePathDrag(ed, drag, self:LocalCursorPos())
		else
			ed:CancelGizmo()
		end
	elseif (ed) then
		ed:GizmoThink(self)
	end

	local capture = self.capture
	if (!capture) then return end

	if (!self:IsVisible() or !self.editor:OwnsInput() or !input.IsMouseDown(MOUSE_RIGHT)) then
		self:ReleaseLook()
		return
	end

	local x, y = input.GetCursorPos()
	local dx, dy = x - capture.centerX, y - capture.centerY
	local ang = self.workAng
	if (dx != 0 or dy != 0) then
		ang.p = math.Clamp(ang.p + dy * LOOK_SENSITIVITY, -PITCH_LIMIT, PITCH_LIMIT)
		ang.y = math.NormalizeAngle(ang.y - dx * LOOK_SENSITIVITY)
		ang.r = 0
		input.SetCursorPos(capture.centerX, capture.centerY)
	end

	local delta = self.movement
	delta.x, delta.y, delta.z = 0, 0, 0
	if (input.IsKeyDown(KEY_W)) then delta:Add(ang:Forward()) end
	if (input.IsKeyDown(KEY_S)) then delta:Sub(ang:Forward()) end
	if (input.IsKeyDown(KEY_D)) then delta:Add(ang:Right()) end
	if (input.IsKeyDown(KEY_A)) then delta:Sub(ang:Right()) end
	if (input.IsKeyDown(KEY_E)) then delta.z = delta.z + 1 end
	if (input.IsKeyDown(KEY_Q)) then delta.z = delta.z - 1 end
	if (delta:IsZero()) then return end

	local speed = FLY_SPEED
	if (input.IsKeyDown(KEY_LSHIFT)) then speed = speed * FLY_FAST end
	if (input.IsKeyDown(KEY_LCONTROL)) then speed = speed * FLY_SLOW end
	delta:Normalize()
	delta:Mul(speed * math.min(FrameTime(), FLY_MAX_DELTA))
	self.workPos:Add(delta)
end

function PANEL:OnMouseWheeled(delta)
	if (self.program) then return end

	self.workFov = math.Clamp(self.workFov - delta * LENS_STEP, BETA.lensMin, BETA.lensMax)
	return true
end

function PANEL:DrawGuides(x, y, w, h)
	for i = 1, 2 do
		WS.Rect(GRID_INK, x + math.floor(w * i / 3), y, 1, h)
		WS.Rect(GRID_INK, x, y + math.floor(h * i / 3), w, 1)
	end
end

function PANEL:RenderScene(pos, ang, fov, aspect, w, h)
	local rt, texture = GetViewportTarget()
	local scale = math.min(1, rt:Width() / w, rt:Height() / h)
	local rw, rh = math.max(1, math.floor(w * scale)), math.max(1, math.floor(h * scale))
	local previews = ix.cinematic.previews
	local set = self.editor.previewSet
	local wasHidden = set.hidden
	self.rendering = true
	render.PushRenderTarget(rt, 0, 0, rw, rh)
	cam.Start2D()
	previews.SetVisible(set, true)
	local ok = pcall(render.RenderView, {
		origin = pos,
		angles = ang or self.neutralAngle,
		fov = ix.cinematic.vcam.EngineRenderFov(fov or BETA.lensDefault, aspect),
		x = 0,
		y = 0,
		w = rw,
		h = rh,
		aspect = aspect,
		drawhud = false,
		drawviewmodel = false,
		drawviewer = false,
		dopostprocess = false
	})
	previews.SetVisible(set, !wasHidden)
	cam.End2D()
	render.PopRenderTarget()
	self.rendering = false
	return ok and texture, rw / rt:Width(), rh / rt:Height()
end

function PANEL:MonitorBounds(w, h)
	if (!self.program) then return 0, 0, w, h, w / h end

	local width = math.floor(math.min(w, h * FRAME_ASPECT))
	local height = math.floor(width / FRAME_ASPECT)
	return math.floor((w - width) / 2), math.floor((h - height) / 2), width, height, FRAME_ASPECT
end

function PANEL:RenderFrame()
	local ed = self.editor
	if (self.rendering or !IsValid(ed) or !ed:IsVisible() or !self:IsVisible() or !ed.timeline) then return end

	local w, h = self:GetSize()
	if (w < MIN_VIEWPORT or h < MIN_VIEWPORT) then return end

	local _, _, vw, vh, aspect = self:MonitorBounds(w, h)
	local pos, ang, fov = self.workPos, self.workAng, self.workFov
	if (self.program) then
		local ctx = ed:ViewContext(aspect)
		pos, ang, fov = ix.cinematic.runtime.EvalView(ed.previewTimeline or ed.timeline, ed.time, ctx, self.solve)
	end

	self.hasView, self.viewFov = pos != nil, fov
	if (pos) then
		self.viewTexture, self.viewU, self.viewV = self:RenderScene(pos, ang, fov, aspect, vw, vh)
	end
end

function PANEL:DrawProgramOverlays(x, y, w, h)
	local draw = ix.cinematic.overlaydraw
	if (!draw) then return end

	local editor = self.editor
	local timeline = editor.previewTimeline or editor.timeline
	local inset = 0
	if (timeline.bars) then
		local alpha = ix.cinematic.overlay.BarAlpha(editor.time, editor.duration)
		inset = draw.Bars(w, h, alpha, x, y) * alpha
	end

	draw.Fade(timeline, editor.time, x, y, w, h)
	draw.Subtitles(timeline, editor.time, x, y, w, h, inset)
end

function PANEL:Paint(w, h)
	local ed = self.editor
	WS.Rect(C.well, 0, 0, w, h)
	if (!ed or !ed.timeline or w < MIN_VIEWPORT or h < MIN_VIEWPORT) then return end

	if (!self.hasView) then
		WS.Text(L("cineWNoCamera"), "heading", w / 2, h / 2, w - WS.Scale(24), C.muted, TEXT_ALIGN_CENTER)
		return
	end

	if (!self.viewTexture) then
		WS.Text(L("cineWRenderError"), "heading", w / 2, h / 2, w - WS.Scale(24), C.warning, TEXT_ALIGN_CENTER)
		return
	end

	local x, y, vw, vh = self:MonitorBounds(w, h)
	surface.SetDrawColor(color_white)
	surface.SetMaterial(self.viewTexture)
	surface.DrawTexturedRectUV(x, y, vw, vh, 0, 0, self.viewU, self.viewV)

	if (self.guides) then self:DrawGuides(x, y, vw, vh) end
	if (self.program) then
		self:DrawProgramOverlays(x, y, vw, vh)
		if (ed.composerScope) then ed:PaintComposerTool(self, w, h) end
	else
		ed:PaintGizmos(self, w, h)
		self:DrawCameraPath(w, h)
	end

	local inset = WS.Scale(9)
	local badge = WS.Scale(106)
	WS.Rect(C.well, x + inset, y + inset, badge, WS.Scale(24))
	local label = L("cineWLensBadge", math.floor(self.viewFov or BETA.lensDefault))
	WS.Text(label, "data", x + inset * 2, y + inset + WS.Scale(12), badge - inset * 2, C.text)
end

vgui.Register("ixCineWorkspaceViewport", PANEL, "EditablePanel")
