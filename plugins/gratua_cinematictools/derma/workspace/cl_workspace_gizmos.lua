local WS = ix.gratua.workspace
local C = WS.colors
local TL = ix.cinematic.timeline
local R = ix.cinematic.runtime
local U = ix.cinematic.util
local VC = ix.cinematic.vcam

local NEAR_DEPTH, MIN_VIEWPORT = 4, 16
local PICK_RADIUS, BOX_THRESHOLD = 10, 5
local HANDLE_SIZE, HANDLE_RADIUS = 56, 7
local RING_STEPS, MIN_PLANE_DOT, MIN_AXIS_DENOM = 48, 0.12, 0.02
local MIN_HANDLE_LENGTH, DELTA_EPSILON = 12, 0.0001
local PLANE_INSET, PLANE_OUTSET, MIN_PLANE_WIDTH = 0.28, 0.64, 4
local PLANE_FILL_ALPHA, PLANE_ACTIVE_ALPHA = 55, 108
local BOX_FILL = ColorAlpha(C.accent, 35)
local AXES = {
	{dir = Vector(1, 0, 0), ink = Color(255, 114, 117)},
	{dir = Vector(0, 1, 0), ink = Color(140, 222, 143)},
	{dir = Vector(0, 0, 1), ink = Color(121, 172, 255)}
}
local PLANES = {
	{u = AXES[1].dir, v = AXES[2].dir, normal = AXES[3]},
	{u = AXES[1].dir, v = AXES[3].dir, normal = AXES[2]},
	{u = AXES[2].dir, v = AXES[3].dir, normal = AXES[1]}
}

local function ViewportFrame(viewport, w, h)
	if (w < MIN_VIEWPORT or h < MIN_VIEWPORT) then return end

	local x, y, vw, vh, aspect = viewport:MonitorBounds(w, h)
	local fov = viewport.workFov
	local renderFov = VC.EngineRenderFov(fov, aspect)
	local tanH, tanV = VC.ViewTangents(renderFov, aspect, "renderview")
	local pos, angle = viewport.workPos, viewport.workAng
	local sx, sy = viewport:LocalToScreen(0, 0)

	return {
		x = x, y = y, right = x + vw, bottom = y + vh,
		w = w, h = h, sx = sx, sy = sy, fov = fov,
		cx = x + vw / 2, cy = y + vh / 2,
		fx = vw / (2 * tanH), fy = vh / (2 * tanV),
		origin = Vector(pos.x, pos.y, pos.z),
		forward = angle:Forward(), rightward = angle:Right(), up = angle:Up()
	}
end

local function Project(view, position)
	local offset = position - view.origin
	local depth = offset:Dot(view.forward)
	if (depth < NEAR_DEPTH) then return end

	return {
		x = view.cx + view.fx * offset:Dot(view.rightward) / depth,
		y = view.cy - view.fy * offset:Dot(view.up) / depth,
		depth = depth
	}
end

local function Ray(view, x, y)
	return (view.forward + view.rightward * ((x - view.cx) / view.fx)
		+ view.up * ((view.cy - y) / view.fy)):GetNormalized()
end

local function Inside(x, y, left, top, right, bottom)
	return x >= left and x <= right and y >= top and y <= bottom
end

local function ShiftDown()
	return input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)
end

local function Selected(editor, id)
	return editor.objectID == id or (editor.selectedObjects and editor.selectedObjects[id])
end

local function CameraPose(timeline, object, time, context)
	local track = TL.ObjectXform(timeline, object.id)
	local pos, angle = TL.EvalXform(track, time)
	if (!pos) then return end

	return R.ToParentWorld(timeline, object, time, context, pos, angle or Angle())
end

local function SceneTargets(editor, timeline, view)
	local time = editor.time
	local context = editor:ViewContext()
	local anchor = R.AnchorFor(timeline, context)
	local targets = {}

	for _, object in ipairs(timeline.objects) do
		local model, pos, angle, center
		if (object.kind == "camera") then
			pos, angle = CameraPose(timeline, object, time, context)
			pos, angle = R.ToWorld(anchor, pos, angle)
		else
			model = ix.cinematic.previews.Get(editor.previewSet, object.id)
			if (IsValid(model) and model._cineRemoved) then continue end

			local state = R.ResolveParented(timeline, object, time, context)
			pos, angle = R.ToWorld(anchor, state.pos, state.ang or Angle())
			if (IsValid(model) and pos) then center = model:WorldSpaceCenter() end
		end

		if (!pos) then continue end

		targets[#targets + 1] = {
			object = object,
			pos = pos,
			angle = angle,
			model = model,
			point = Project(view, center or pos)
		}
	end

	return targets
end

local function PickTarget(targets, view, x, y)
	local radius = WS.Scale(PICK_RADIUS)
	local best, bestDepth
	local ray = Ray(view, x, y)
	local forward = ray:Dot(view.forward)
	local start = view.origin + ray * (NEAR_DEPTH / forward)

	for _, target in ipairs(targets) do
		local point = target.point
		local depth = point and (x - point.x) ^ 2 + (y - point.y) ^ 2 <= radius ^ 2 and point.depth or nil
		local model = target.model

		if (IsValid(model)) then
			local mins, maxs = model:OBBMins(), model:OBBMaxs()
			local center = (mins + maxs) * 0.5
			local origin = model:LocalToWorld(center)
			local length = (origin - start):Dot(ray) + model:BoundingRadius()
			if (length > 0) then
				local hit = util.IntersectRayWithOBB(start, ray * length, origin, model:GetAngles(),
					mins - center, maxs - center)
				if (hit) then depth = (hit - view.origin):Dot(view.forward) end
			end
		end

		if (depth and (!bestDepth or depth < bestDepth)) then
			best, bestDepth = target.object, depth
		end
	end

	return best
end

local function SelectionPivot(editor, targets)
	local pivot, count = Vector(), 0
	for _, target in ipairs(targets) do
		if (!Selected(editor, target.object.id)) then continue end

		pivot = pivot + target.pos
		count = count + 1
	end

	if (count > 0) then return pivot / count end
end

local function DistanceToSegment(x, y, a, b)
	local dx, dy = b.x - a.x, b.y - a.y
	local length = dx * dx + dy * dy
	if (length == 0) then return math.huge end

	local t = math.Clamp(((x - a.x) * dx + (y - a.y) * dy) / length, 0, 1)
	return (x - a.x - t * dx) ^ 2 + (y - a.y - t * dy) ^ 2
end

local function EdgeSide(a, b, x, y)
	return (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x)
end

local function PlaneGeometry(view, pivot, size, viewRay, plane)
	local normal = plane.normal.dir
	if (math.abs(normal:Dot(viewRay)) < MIN_PLANE_DOT) then return end

	local inner, outer = size * PLANE_INSET, size * PLANE_OUTSET
	local u, v = plane.u, plane.v
	local points = {
		Project(view, pivot + u * inner + v * inner),
		Project(view, pivot + u * outer + v * inner),
		Project(view, pivot + u * outer + v * outer),
		Project(view, pivot + u * inner + v * outer)
	}
	for i = 1, 4 do
		local p = points[i]
		if (!p or !Inside(p.x, p.y, view.x, view.y, view.right, view.bottom)
			or math.abs(normal:Dot(Ray(view, p.x, p.y))) < MIN_PLANE_DOT) then return end
	end

	local a, b, d = points[1], points[2], points[4]
	local area = EdgeSide(a, b, d.x, d.y)
	local edgeSqr = math.max((b.x - a.x) ^ 2 + (b.y - a.y) ^ 2, (d.x - a.x) ^ 2 + (d.y - a.y) ^ 2)
	if (area ^ 2 <= edgeSqr * WS.Scale(MIN_PLANE_WIDTH) ^ 2) then return end

	if (area < 0) then points[2], points[4] = d, b end

	return {plane = plane, axis = plane.normal, points = points}
end

local function HandleGeometry(view, pivot, mode)
	local handles = {}
	local center = pivot and Project(view, pivot)
	if (!center or !Inside(center.x, center.y, view.x, view.y, view.right, view.bottom)) then return handles end

	local size = WS.Scale(HANDLE_SIZE) * center.depth / view.fx
	local viewRay = (pivot - view.origin):GetNormalized()
	if (mode == "move") then
		for _, plane in ipairs(PLANES) do
			local handle = PlaneGeometry(view, pivot, size, viewRay, plane)
			if (handle) then handles[#handles + 1] = handle end
		end
	end

	for index, axis in ipairs(AXES) do
		local dot = axis.dir:Dot(viewRay)
		local handle = {axis = axis, points = {}}
		if (mode == "rotate") then
			if (math.abs(dot) < MIN_PLANE_DOT) then continue end

			local u = AXES[index % #AXES + 1].dir
			handle.u, handle.v = u, axis.dir:Cross(u)
			for i = 0, RING_STEPS do
				local theta = i * math.pi * 2 / RING_STEPS
				local pos = pivot + (handle.u * math.cos(theta) + handle.v * math.sin(theta)) * size
				handle.points[i + 1] = Project(view, pos) or false
			end
		else
			if (1 - dot * dot < MIN_AXIS_DENOM) then continue end

			local tip = Project(view, pivot + axis.dir * size)
			local min = WS.Scale(MIN_HANDLE_LENGTH)
			if (!tip or (tip.x - center.x) ^ 2 + (tip.y - center.y) ^ 2 < min ^ 2) then continue end

			handle.points = {center, tip}
			handle.tip = tip
		end

		handles[#handles + 1] = handle
	end

	return handles
end

local function InsidePlane(points, x, y)
	local previous = points[#points]
	for _, point in ipairs(points) do
		if (EdgeSide(previous, point, x, y) < 0) then return false end

		previous = point
	end

	return true
end

local function HitHandle(handles, x, y)
	local best, plane, threshold = nil, nil, WS.Scale(HANDLE_RADIUS) ^ 2
	for _, handle in ipairs(handles) do
		if (handle.plane) then
			if (InsidePlane(handle.points, x, y)) then plane = handle end
			continue
		end

		for i = 2, #handle.points do
			local a, b = handle.points[i - 1], handle.points[i]
			if (!a or !b) then continue end

			local distance = DistanceToSegment(x, y, a, b)
			if (distance < threshold) then best, threshold = handle, distance end
		end
	end

	return best or plane
end

local function HandleParameter(drag, x, y)
	local view, handle = drag.view, drag.handle
	local axis, ray = handle.axis.dir, Ray(view, x, y)
	local offset = drag.pivot - view.origin
	local dot = axis:Dot(ray)
	if (drag.mode == "rotate" or handle.plane) then
		if (math.abs(dot) < MIN_PLANE_DOT) then return end

		local distance = offset:Dot(axis) / dot
		if (distance <= 0) then return end

		local point = ray * distance - offset
		if (handle.plane) then
			local u, v = handle.plane.u, handle.plane.v
			return u * point:Dot(u) + v * point:Dot(v)
		end

		if (point:LengthSqr() < DELTA_EPSILON) then return end

		return math.deg(math.atan2(point:Dot(handle.v), point:Dot(handle.u)))
	end

	local denom = 1 - dot * dot
	if (denom < MIN_AXIS_DENOM) then return end

	return axis * ((dot * ray:Dot(offset) - axis:Dot(offset)) / denom)
end

local function MotionTrack(timeline, id, name)
	local active
	for _, track in ipairs(timeline.tracks) do
		if (track.object == id and track.channel == "motion" and track.name == name and !track.muted) then
			active = track
		end
	end

	return active
end

local function InheritsSelection(timeline, object, candidates)
	local seen = {[object.id] = true}
	local parent, inherited = object.parent, false

	for _ = 1, R.MAX_PARENT_DEPTH do
		if (!parent or seen[parent]) then return inherited and !parent end

		local target = TL.GetObject(timeline, parent)
		if (!target) then return inherited end

		seen[parent] = true
		inherited = inherited or candidates[parent] == true
		parent = target.parent
	end

	return inherited
end

local function TransformTargets(editor, targets, drag)
	local timeline, time = drag.timeline, drag.time
	local context = editor:ViewContext()
	local anchor = R.AnchorFor(timeline, context)
	local selected, members = {}, {}

	for _, target in ipairs(targets) do
		if (Selected(editor, target.object.id)) then selected[target.object.id] = true end
	end

	for _, target in ipairs(targets) do
		local object = target.object
		if (!selected[object.id] or InheritsSelection(timeline, object, selected)) then continue end

		local move = object.kind != "camera" and MotionTrack(timeline, object.id, "move")
		members[#members + 1] = {
			id = object.id,
			pos = target.pos,
			angle = target.angle,
			anchor = anchor,
			parent = R.ParentSpaceOf(timeline, object, time, context),
			motion = move and TL.EvalChannel(move, time, "pos") != nil
		}
	end

	drag.members = members
end

local function RotateOffset(offset, axis, degrees)
	local theta = math.rad(degrees)
	local cos = math.cos(theta)
	return offset * cos + axis:Cross(offset) * math.sin(theta) + axis * (axis:Dot(offset) * (1 - cos))
end

local function WriteTransform(timeline, member, drag, pos, angle, positionChanged)
	local time = drag.keyTime
	local object = TL.GetObject(timeline, member.id)
	pos, angle = R.ToLocal(member.anchor, pos, angle)
	if (member.parent) then pos, angle = WorldToLocal(pos, angle, member.parent.pos, member.parent.ang) end

	local root = TL.ObjectXform(timeline, object.id)
	local keyed = object.kind == "camera" or (root and !root.muted and #root.keys > 0)
	if (positionChanged) then
		local move = member.motion and MotionTrack(timeline, object.id, "move") or root
		if (keyed or member.motion) then
			TL.SetKeyAt(timeline, move, time, pos, "pos")
		else
			object.pos = U.FromVector(pos)
		end
	end

	if (drag.mode != "rotate") then return end

	if (member.motion) then
		local facing = MotionTrack(timeline, object.id, "moveang")
			or TL.AddTrack(timeline, {kind = "xform", object = object.id, channel = "motion", name = "moveang"})
		TL.SetKeyAt(timeline, facing, time, angle, "ang")
	elseif (keyed) then
		TL.SetKeyAt(timeline, root, time, angle, "ang")
	else
		object.ang = U.FromAngle(angle)
	end
end

local function ApplyDelta(drag, delta)
	local timeline = drag.draft or table.Copy(drag.timeline)
	local axis = drag.handle.axis.dir

	for _, member in ipairs(drag.members) do
		local pos, angle = member.pos, member.angle
		local positionChanged = true
		if (drag.mode == "rotate") then
			local offset = pos - drag.pivot
			positionChanged = axis:Cross(offset):LengthSqr() > DELTA_EPSILON ^ 2
			if (positionChanged) then pos = drag.pivot + RotateOffset(offset, axis, delta) end

			angle = Angle(angle.p, angle.y, angle.r)
			angle:RotateAroundAxis(axis, delta)
		else
			pos = pos + delta
		end

		WriteTransform(timeline, member, drag, pos, angle, positionChanged)
	end

	return timeline
end

local function WorkAvailable(editor, viewport)
	return IsValid(viewport) and viewport:IsVisible() and editor.timeline and viewport.hasView and viewport.viewTexture
		and !viewport.program and !viewport.capture and !editor.playing
end

local function CanEdit(editor, viewport)
	return editor.viewport == viewport and WorkAvailable(editor, viewport) and editor:OwnsInput()
		and !(editor.lanes and editor.lanes.drag)
end

local function CanContinue(editor, viewport, drag)
	if (drag.viewport != viewport or !CanEdit(editor, viewport) or editor.timeline != drag.timeline
		or editor.snapshot != drag.snapshot or editor.time != drag.time
		or (editor.previewTimeline and editor.previewOwner != drag)) then return false end

	local w, h = viewport:GetSize()
	local x, y = viewport:LocalToScreen(0, 0)
	local view = drag.view
	return w == view.w and h == view.h and x == view.sx and y == view.sy and viewport.workFov == view.fov
end

local function Marquee(drag, x, y)
	local view = drag.view
	x, y = math.Clamp(x, view.x, view.right), math.Clamp(y, view.y, view.bottom)
	local left, top = math.min(x, drag.x), math.min(y, drag.y)
	local right, bottom = math.max(x, drag.x), math.max(y, drag.y)
	return left, top, right, bottom
end

local function FinishSelection(editor, drag, x, y)
	local targets = SceneTargets(editor, editor.timeline, drag.view)
	local selected = drag.add and table.Copy(editor.selectedObjects or {}) or {}
	if (drag.add and editor.objectID) then selected[editor.objectID] = true end

	local primary
	if (drag.box) then
		local left, top, right, bottom = Marquee(drag, x, y)
		for _, target in ipairs(targets) do
			local p = target.point
			if (p and Inside(p.x, p.y, left, top, right, bottom)) then selected[target.object.id] = true end
		end
	elseif (Inside(x, y, drag.view.x, drag.view.y, drag.view.right, drag.view.bottom)) then
		primary = PickTarget(targets, drag.view, x, y)
		if (primary) then
			local id = primary.id
			selected[id] = !selected[id] or nil
			if (!selected[id]) then primary = nil end
		end
	else
		return
	end

	if (!primary and editor.objectID and selected[editor.objectID]) then
		primary = TL.GetObject(editor.timeline, editor.objectID)
	end

	if (!primary) then
		for _, object in ipairs(editor.timeline.objects) do
			if (!selected[object.id]) then continue end

			primary = object
			break
		end
	end

	editor:SelectObject(primary)
	editor.selectedObjects = selected
end

local function DeltaLengthSqr(drag, delta)
	if (drag.mode == "rotate") then return delta * delta end

	return delta:LengthSqr()
end

local function UpdateDrag(editor, drag, x, y)
	drag.cursorX, drag.cursorY = x, y
	local distance = (x - drag.x) ^ 2 + (y - drag.y) ^ 2
	if (!drag.handle) then
		drag.box = drag.box or distance >= WS.Scale(BOX_THRESHOLD) ^ 2
		return true
	end

	local value = HandleParameter(drag, x, y)
	if (!value) then return false end

	local delta = value - drag.start
	if (drag.mode == "rotate") then delta = math.NormalizeAngle(delta) end
	if (drag.delta and DeltaLengthSqr(drag, delta - drag.delta) <= DELTA_EPSILON ^ 2) then return true end

	drag.delta = delta
	if (DeltaLengthSqr(drag, delta) <= DELTA_EPSILON ^ 2) then
		drag.draft = nil
		if (editor.previewOwner == drag) then editor:SetPreviewTimeline(nil) end
		return true
	end

	drag.draft = ApplyDelta(drag, delta)
	editor:SetPreviewTimeline(drag.draft)
	editor.previewOwner = drag
	return true
end

function ix.cinematic.workspace.methods:SetGizmoMode(mode)
	if (mode != "move" and mode != "rotate") then return end

	self:CancelGizmo()
	self.gizmoMode = mode
end

function ix.cinematic.workspace.methods:CancelGizmo()
	local drag = self.gizmoDrag
	if (!drag) then return false end

	self.gizmoDrag = nil
	if (IsValid(drag.viewport)) then
		drag.viewport:MouseCapture(false)
		drag.viewport:SetCursor("arrow")
	end

	if (self.previewOwner == drag) then self:SetPreviewTimeline(nil) end
	return true
end

function ix.cinematic.workspace.methods:GizmoPress(viewport, code)
	if (code != MOUSE_LEFT or self.gizmoDrag or self.previewTimeline or !CanEdit(self, viewport)) then return false end

	local view = ViewportFrame(viewport, viewport:GetSize())
	if (!view) then return false end

	local x, y = viewport:LocalCursorPos()
	if (!Inside(x, y, view.x, view.y, view.right, view.bottom)) then return false end

	local mode = self.gizmoMode or "move"
	local targets = SceneTargets(self, self.timeline, view)
	local pivot = SelectionPivot(self, targets)
	local handle = HitHandle(HandleGeometry(view, pivot, mode), x, y)
	local drag = {
		viewport = viewport, timeline = self.timeline, snapshot = self.snapshot,
		x = x, y = y, cursorX = x, cursorY = y, view = view, mode = mode,
		time = self.time, keyTime = self:Snap(self.time), add = ShiftDown(),
		pivot = pivot, handle = handle
	}

	if (handle and !drag.add) then
		drag.start = HandleParameter(drag, x, y)
		if (drag.start) then TransformTargets(self, targets, drag) end
	end

	if (!drag.members or #drag.members == 0) then drag.handle = nil end

	self.gizmoDrag = drag
	viewport:MouseCapture(true)
	viewport:SetCursor(drag.handle and "sizeall" or "crosshair")
	return true
end

function ix.cinematic.workspace.methods:GizmoThink(viewport)
	local drag = self.gizmoDrag
	if (!drag or drag.viewport != viewport) then return end

	if (!CanContinue(self, viewport, drag) or !input.IsMouseDown(MOUSE_LEFT)) then
		self:CancelGizmo()
		return
	end

	UpdateDrag(self, drag, viewport:LocalCursorPos())
end

function ix.cinematic.workspace.methods:GizmoRelease(viewport, code)
	local drag = self.gizmoDrag
	if (code != MOUSE_LEFT or !drag or drag.viewport != viewport) then return false end

	local x, y = viewport:LocalCursorPos()
	local valid = CanContinue(self, viewport, drag) and UpdateDrag(self, drag, x, y)
	self:CancelGizmo()
	if (!valid or !CanContinue(self, viewport, drag)) then return true end

	if (!drag.handle) then
		FinishSelection(self, drag, x, y)
	elseif (drag.draft) then
		self.timeline = drag.draft
		self.track, self.item = nil, nil
		self.renameTrack = nil
		self:Change()
	end

	return true
end

local function DrawMarker(target, selected, view)
	local p = target.point
	if (!p or !Inside(p.x, p.y, view.x, view.y, view.right, view.bottom)) then return end

	local camera = target.object.kind == "camera"
	local ink = selected and C.accent or (camera and C.camera or C.actor)
	local radius = WS.Scale(camera and 6 or 3)
	surface.SetDrawColor(ink)
	surface.DrawOutlinedRect(p.x - radius, p.y - radius, radius * 2, radius * 2)
	if (!camera) then return end

	local size = WS.Scale(25) * p.depth / view.fx
	local tip = Project(view, target.pos + target.angle:Forward() * size)
	if (tip) then surface.DrawLine(p.x, p.y, tip.x, tip.y) end

	local tab = WS.Scale(3)
	surface.DrawOutlinedRect(p.x - tab, p.y - radius - tab, tab * 2, tab)
end

local function HandleID(handle)
	return handle and (handle.plane or handle.axis)
end

local function DrawHandles(handles, active)
	for _, handle in ipairs(handles) do
		local highlighted = active == HandleID(handle)
		local ink = highlighted and C.text or handle.axis.ink
		if (handle.plane) then
			draw.NoTexture()
			surface.SetDrawColor(ColorAlpha(ink, highlighted and PLANE_ACTIVE_ALPHA or PLANE_FILL_ALPHA))
			surface.DrawPoly(handle.points)
		end

		surface.SetDrawColor(ink)
		if (handle.plane) then
			local a, b = handle.points[4], handle.points[1]
			surface.DrawLine(a.x, a.y, b.x, b.y)
		end

		for i = 2, #handle.points do
			local a, b = handle.points[i - 1], handle.points[i]
			if (a and b) then surface.DrawLine(a.x, a.y, b.x, b.y) end
		end

		if (handle.tip) then
			local r = WS.Scale(3)
			local p = handle.tip
			WS.Rect(ink, p.x - r, p.y - r, r * 2, r * 2)
		end
	end
end

function ix.cinematic.workspace.methods:PaintGizmos(viewport, w, h)
	if (!WorkAvailable(self, viewport)) then return end

	local view = ViewportFrame(viewport, w, h)
	if (!view) then return end

	local targets = SceneTargets(self, self.previewTimeline or self.timeline, view)
	for _, target in ipairs(targets) do DrawMarker(target, Selected(self, target.object.id), view) end

	local drag = self.gizmoDrag
	local pivot = SelectionPivot(self, targets)
	local handles = HandleGeometry(view, pivot, self.gizmoMode or "move")
	local active = drag and HandleID(drag.handle)
	if (!drag and viewport:IsHovered()) then
		local hovered = HitHandle(handles, viewport:LocalCursorPos())
		active = HandleID(hovered)
	end

	DrawHandles(handles, active)
	if (!drag or !drag.box) then return end

	local left, top, right, bottom = Marquee(drag, drag.cursorX, drag.cursorY)
	WS.Rect(BOX_FILL, left, top, right - left, bottom - top)
	surface.SetDrawColor(C.accent)
	surface.DrawOutlinedRect(left, top, right - left, bottom - top)
end
