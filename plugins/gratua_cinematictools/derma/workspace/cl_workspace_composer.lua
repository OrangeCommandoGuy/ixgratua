local WS = ix.gratua.workspace
local TL = ix.cinematic.timeline
local VC = ix.cinematic.vcam
local S = WS.Scale
local OFFSET_LIMIT = 1000000
local DEFAULT_FOLLOW_DAMP = 0.3
local MIN_VIEW_SIZE, NEAR_DEPTH, PICK_DISTANCE = 16, 4, 32768
local MARKER_ARM, MARKER_HIT, DRAG_THRESHOLD = 8, 13, 3
local SCREEN = {
	{"screenX", "cineWScreenX", -1, 1, 2, 0},
	{"screenY", "cineWScreenY", -1, 1, 2, 0}
}
local INFLUENCE = {"lookBlend", "cineWAimWeight", 0, 100, 0, 100}
local BLEND = {"blend", "cineWFocusBlend", 0, 5, 2, 0.6}
local AIM = {
	{"deadZoneW", "cineWDeadWidth", 0, 0.9, 2, 0},
	{"deadZoneH", "cineWDeadHeight", 0, 0.9, 2, 0},
	{"softZoneW", "cineWSoftWidth", 0, 1, 2, 0},
	{"softZoneH", "cineWSoftHeight", 0, 1, 2, 0},
	{"aimDamp", "cineWAimDamping", 0, 3, 2, 0},
	{"lookahead", "cineWLookahead", 0, 1, 2, 0},
	{"lookaheadSmooth", "cineWLookaheadSmooth", 0, 2, 2, 0},
	{"fovFit", "cineWFovFit", 0, 1, 2, 0}
}
local DISTANCE = {"followMinDist", "cineWFollowMinDist", 0, 512, 0, 64}
local DAMP = {
	{"x", "cineWFollowDampX", 0, 3, 2},
	{"y", "cineWFollowDampY", 0, 3, 2},
	{"z", "cineWFollowDampZ", 0, 3, 2}
}
local AXES = {"x", "y", "z"}
local SPACES = {
	{"local", "cineWBindingLocal"},
	{"worldup", "cineWBindingWorldUp"},
	{"world", "cineWBindingWorld"},
	{"simple", "cineWBindingSimple"}
}

local function Button(canvas, caption, action)
	local button = WS.Button(canvas, caption, action)
	button:Dock(TOP)
	button:DockMargin(S(8), S(4), S(8), S(3))
	button:SetTall(S(27))
	button:SetTooltip(caption)

	return button
end

local function Toggle(canvas, caption, on, action)
	local button = Button(canvas, L(caption)..": "..L(on and "cineWOn" or "cineWOff"), action)
	button.selected = on

	return button
end

local function ViewAvailable(editor, viewport)
	return editor.viewport == viewport and IsValid(viewport) and viewport:IsVisible()
		and !editor.playing and viewport.hasView and viewport.viewTexture
end

local function TracePoint(document, previews, viewport, x, y)
	local w, h = viewport:GetSize()
	if (w < MIN_VIEW_SIZE or h < MIN_VIEW_SIZE) then return end

	local left, top, width, height, aspect = viewport:MonitorBounds(w, h)
	if (x < left or x > left + width or y < top or y > top + height) then return end

	local tanH, tanV = VC.ViewTangents(VC.EngineRenderFov(viewport.workFov, aspect), aspect, "renderview")
	local angle = viewport.workAng
	local forward = angle:Forward()
	local direction = (forward + angle:Right() * ((2 * (x - left) / width - 1) * tanH)
		+ angle:Up() * ((1 - 2 * (y - top) / height) * tanV)):GetNormalized()
	local start = viewport.workPos + direction * (NEAR_DEPTH / direction:Dot(forward))
	local client = LocalPlayer()
	local trace = util.TraceLine({
		start = start,
		endpos = start + direction * PICK_DISTANCE,
		hitclientonly = true,
		filter = function(entity) return entity != client and !entity._cineRemoved end
	})
	if (!trace or trace.StartSolid) then return end

	local surfaceHit = trace.Hit and trace.HitPos
	local depth = surfaceHit and (surfaceHit - start):Dot(direction) or PICK_DISTANCE
	local point = !trace.HitSky and surfaceHit or nil
	local target, targetModel
	for _, object in ipairs(document.objects) do
		if (object.kind == "camera") then continue end

		local model = ix.cinematic.previews.Get(previews, object.id)
		if (!IsValid(model) or model._cineRemoved) then continue end
		if (surfaceHit and !trace.HitSky and model == trace.Entity) then
			if (!targetModel) then target, targetModel = object.id, model end
			continue
		end

		local mins, maxs = model:OBBMins(), model:OBBMaxs()
		local center = (mins + maxs) * 0.5
		local hit = util.IntersectRayWithOBB(start, direction * depth, model:LocalToWorld(center), model:GetAngles(),
			mins - center, maxs - center)
		if (!hit) then continue end

		local distance = (hit - start):Dot(direction)
		if (distance < 0 or distance >= depth) then continue end
		point, depth, target, targetModel = hit, distance, object.id, model
	end

	if (!point) then return end
	if (targetModel) then
		point = WorldToLocal(point, viewport.neutralAngle or Angle(), targetModel:GetPos(), targetModel:GetAngles())
	end

	local coordinates = ix.cinematic.util.FromVector(point)
	if (VC.ValidFocusPoint(coordinates)) then return coordinates, target end
end

function ix.cinematic.workspace.methods:HasComposerTool()
	local pick = self.composerPick
	return pick != nil and pick.scope.current() and self.snapshot == pick.snapshot and !self.viewport.program
end

function ix.cinematic.workspace.methods:CancelComposerTool()
	local pick = self.composerPick
	local drag = self.composerDrag
	self.composerPick, self.composerDrag = nil, nil
	if (drag and IsValid(drag.viewport)) then
		drag.viewport:MouseCapture(false)
		drag.viewport:SetCursor("arrow")
	end

	if (drag and self.previewOwner == drag) then self:SetPreviewTimeline(nil) end
	if (pick) then
		if (IsValid(self.viewport) and !self.viewport.capture) then self.viewport:SetCursor("arrow") end
		if (self.status == "cineWPickAimHint" or self.status == "cineWPickAimMiss") then self:SetStatus("cineWReady") end
	end

	return pick != nil or drag != nil
end

function ix.cinematic.workspace.methods:PickComposerPoint(viewport, x, y)
	if (!self:HasComposerTool()) then return false end
	if (!ViewAvailable(self, viewport) or viewport.capture or !self:OwnsInput() or self.previewTimeline) then return true end

	local point, target = TracePoint(self.timeline, self.previewSet, viewport, x, y)
	if (!point) then
		self:SetStatus("cineWPickAimMiss")
		return true
	end

	local record = self.composerPick.scope.Resolve(self.timeline)
	self:CancelComposerTool()
	record.target, record.bone, record.offset = target, nil, nil
	record.targetPoint = target and point or nil
	record.worldPoint = !target and point or nil
	self:Change()
	return true
end

local function PointPicker(scope)
	local editor = scope.owner
	local button = Button(scope.canvas, L("cineWPickAimPoint"), function()
		if (!scope.current()) then return end
		if (editor:CancelComposerTool()) then return end

		editor:ShowWork()
		editor.composerPick = {scope = scope, snapshot = editor.snapshot}
		editor.viewport:SetCursor("crosshair")
		editor:SetStatus("cineWPickAimHint")
	end)
	button.Think = function(control)
		local pick = editor.composerPick
		control.selected = pick and pick.scope == scope and editor:HasComposerTool() or false
	end
end

local function ComposerInProgram(editor, scope)
	if (!scope or !scope.current()) then return false end

	local time = editor.time
	local track, item = scope.track, scope.item
	if (track) then
		local start = item.t or 0
		return !track.muted and time >= start and time < start + (item.dur or 0)
	end

	local shots = TL.ActiveShots(TL.ShotsTrack(editor.timeline), time)
	if (#shots == 0) then
		local first = TL.GetTracks(editor.timeline, "xform")[1]
		return first and first.object == scope.camera.id
	end

	for _, shot in ipairs(shots) do
		if (shot.clip.camera == scope.camera.id and shot.weight > 0) then return true end
	end

	return false
end

local function MarkerFrame(viewport, w, h)
	if (w < MIN_VIEW_SIZE or h < MIN_VIEW_SIZE) then return end

	local x, y, width, height = viewport:MonitorBounds(w, h)
	return x + width * 0.5, y + height * 0.5, width * 0.5, height * VC.VFRAME * 0.5
end

local function MarkerValues(record)
	return math.Clamp(tonumber(record.screenX) or 0, -1, 1), math.Clamp(tonumber(record.screenY) or 0, -1, 1)
end

local function DragValues(drag, x, y)
	local dx, dy = x - drag.x, y - drag.y
	if (dx ^ 2 + dy ^ 2 < S(DRAG_THRESHOLD) ^ 2) then return end

	return math.Clamp(drag.screenX + dx / drag.halfWidth, -1, 1),
		math.Clamp(drag.screenY - dy / drag.halfHeight, -1, 1)
end

local function ApplyFraming(drag, document, x, y)
	local record = drag.scope.Resolve(document)
	record.screenX = x != drag.screenX and x or drag.originalX
	record.screenY = y != drag.screenY and y or drag.originalY
end

local function ContinueDrag(editor, viewport, drag)
	if (!viewport.program or !ViewAvailable(editor, viewport) or !editor:OwnsInput()
		or editor.composerScope != drag.scope or !ComposerInProgram(editor, drag.scope)
		or editor.snapshot != drag.snapshot or editor.time != drag.time
		or (editor.previewTimeline and editor.previewOwner != drag)) then return false end

	local w, h = viewport:GetSize()
	local x, y = viewport:LocalToScreen(0, 0)
	return w == drag.w and h == drag.h and x == drag.originX and y == drag.originY
end

function ix.cinematic.workspace.methods:ComposerPress(viewport, code)
	if (code != MOUSE_LEFT or self.composerDrag or self.previewTimeline or !viewport.program
		or !ViewAvailable(self, viewport) or !self:OwnsInput()) then return false end

	local scope = self.composerScope
	if (!ComposerInProgram(self, scope)) then return false end

	local w, h = viewport:GetSize()
	local cx, cy, halfWidth, halfHeight = MarkerFrame(viewport, w, h)
	if (!cx) then return false end

	local x, y = viewport:LocalCursorPos()
	local record = scope.Resolve(self.timeline)
	local screenX, screenY = MarkerValues(record)
	local dx, dy = x - cx - screenX * halfWidth, y - cy + screenY * halfHeight
	if (math.abs(dx) > S(MARKER_HIT) or math.abs(dy) > S(MARKER_HIT)
		or x < cx - halfWidth or x > cx + halfWidth) then return false end

	local originX, originY = viewport:LocalToScreen(0, 0)
	self.composerDrag = {
		viewport = viewport,
		scope = scope,
		snapshot = self.snapshot,
		time = self.time,
		x = x,
		y = y,
		screenX = screenX,
		screenY = screenY,
		originalX = record.screenX,
		originalY = record.screenY,
		halfWidth = halfWidth,
		halfHeight = halfHeight,
		w = w,
		h = h,
		originX = originX,
		originY = originY
	}
	viewport:MouseCapture(true)
	viewport:SetCursor("sizeall")
	return true
end

function ix.cinematic.workspace.methods:ComposerThink(viewport)
	if (self.composerPick and (!self:HasComposerTool() or !self:OwnsInput() or !viewport:IsVisible())) then
		self:CancelComposerTool()
	end

	local drag = self.composerDrag
	if (!drag or drag.viewport != viewport) then return end
	if (!ContinueDrag(self, viewport, drag) or !input.IsMouseDown(MOUSE_LEFT)) then
		self:CancelComposerTool()
		return
	end

	local x, y = DragValues(drag, viewport:LocalCursorPos())
	if (x == drag.lastX and y == drag.lastY) then return end

	drag.lastX, drag.lastY = x, y
	if (!x or (x == drag.screenX and y == drag.screenY)) then
		if (self.previewOwner == drag) then self:SetPreviewTimeline(nil) end
		return
	end

	local draft = self.previewOwner == drag and self.previewTimeline or table.Copy(self.timeline)
	ApplyFraming(drag, draft, x, y)
	self:SetPreviewTimeline(draft)
	self.previewOwner = drag
end

function ix.cinematic.workspace.methods:ComposerRelease(viewport, code)
	local drag = self.composerDrag
	if (code != MOUSE_LEFT or !drag or drag.viewport != viewport) then return false end

	local allowed = ContinueDrag(self, viewport, drag)
	self:CancelComposerTool()
	if (!allowed) then return true end

	local x, y = DragValues(drag, viewport:LocalCursorPos())
	if (x and (x != drag.screenX or y != drag.screenY)) then
		ApplyFraming(drag, self.timeline, x, y)
		self:Change()
	end

	return true
end

function ix.cinematic.workspace.methods:PaintComposerTool(viewport, w, h)
	if (!viewport.program or !ViewAvailable(self, viewport)) then return end

	local scope = self.composerScope
	if (!ComposerInProgram(self, scope)) then return end

	local cx, cy, halfWidth, halfHeight = MarkerFrame(viewport, w, h)
	if (!cx) then return end

	local drag = self.composerDrag
	local active = drag and ContinueDrag(self, viewport, drag)
	local record = scope.Resolve(active and self.previewTimeline or self.timeline)
	local screenX, screenY = MarkerValues(record)
	local x, y = math.Round(cx + screenX * halfWidth), math.Round(cy - screenY * halfHeight)
	local left, right = math.ceil(cx - halfWidth), math.floor(cx + halfWidth) - 1
	local arm = S(MARKER_ARM)
	x = math.Clamp(x, left, right)

	local head, tail = math.max(left, x - arm), math.min(right, x + arm)
	local shadowLeft, shadowRight = math.max(left, x - 1), math.min(right, x + 1)
	local top = math.max(math.ceil(cy - halfHeight / VC.VFRAME), y - arm)
	local bottom = math.min(math.floor(cy + halfHeight / VC.VFRAME) - 1, y + arm)
	local colors = WS.colors
	local ink = active and colors.text or colors.accent
	WS.Rect(colors.well, head, y - 1, tail - head + 1, 3)
	WS.Rect(colors.well, shadowLeft, top, shadowRight - shadowLeft + 1, bottom - top + 1)
	WS.Rect(ink, head, y, tail - head + 1, 1)
	WS.Rect(ink, x, top, 1, bottom - top + 1)
end

local function ActorOptions(scope, add, allowNone)
	if (allowNone) then add(L("cineWNone"), false) end

	for _, candidate in ipairs(scope.document.objects) do
		if (candidate.kind == "camera") then continue end

		add(candidate.label or candidate.id, candidate)
	end
end

local function TargetLabel(scope, id)
	local target = TL.GetObject(scope.document, id)
	if (target) then return target.label or target.id end
	if (id and id != "") then return L("cineWMissingTarget").." ("..id..")" end

	return L("cineWNone")
end

local function Target(scope, caption, record, field)
	local function Populate(add)
		ActorOptions(scope, add, true)
	end

	local function Commit(actor)
		if (actor and TL.GetObject(scope.document, actor.id) != actor) then return end

		local id = actor and actor.id or nil
		local primary = field == "target"
		local hasPoint = primary and (record.targetPoint or record.worldPoint)
		if (!hasPoint and (record[field] == id or (record[field] == "" and id == nil))) then return end

		record[field] = id
		if (primary) then record.targetPoint, record.worldPoint = nil, nil end
		scope.owner:Change()
	end

	local world = field == "target" and VC.ValidFocusPoint(record.worldPoint)
	local label = L(caption)..": "..(world and L("cineWAimWorldPoint") or TargetLabel(scope, record[field]))
	scope.owner:InspectorChoice(scope.canvas, label, Populate, Commit, scope.current)
end

local function Bone(scope, record, id)
	local owner = scope.owner
	if (!id or id == "") then return end

	local label = record.bone and record.bone != "" and record.bone or L("cineWBoneCenter")
	local function Commit(name)
		if (!scope.current() or (!record.targetPoint and (record.bone or "") == name)) then return end

		record.bone = name != "" and name or nil
		record.targetPoint = nil
		owner:Change()
	end

	local function Populate(add)
		add(L("cineWBoneCenter"), "")
		local model = ix.cinematic.previews.Get(owner.previewSet, id)
		local names, seen = {}, {}
		for _, entry in ipairs(ix.cinematic.pick.Entries(model)) do
			if (seen[entry.name]) then continue end

			seen[entry.name] = true
			names[#names + 1] = entry.name
		end

		table.sort(names)
		for _, name in ipairs(names) do add(name, name) end
	end

	scope.owner:InspectorChoice(scope.canvas, L("cineWAimBone")..": "..label, Populate, Commit, scope.current)
end

local function Slider(scope, resolve, record, spec, fallback, apply)
	local field, label = spec[1], L(spec[2])
	local default = fallback or spec[6]
	local value = record[field] or default
	local setter = apply or function(target, number)
		if ((target[field] or default) == number) then return end

		target[field] = number
	end
	local control = scope.owner:PropertySlider(scope.canvas, label, value, spec[3], spec[4], spec[5], resolve, setter)
	control:SetTooltip(label)
end

local function Space(scope, record, field, caption, allowSimple)
	local value = record[field] or "local"
	local label = value
	for _, entry in ipairs(SPACES) do
		if (entry[1] == value) then label = L(entry[2]) end
	end

	local function Populate(add)
		for _, entry in ipairs(SPACES) do
			if (entry[1] != "simple" or allowSimple) then add(L(entry[2]), entry[1]) end
		end
	end

	local function Commit(mode)
		if (mode == value) then return end

		record[field] = mode
		scope.owner:Change()
	end

	scope.owner:InspectorChoice(scope.canvas, L(caption)..": "..label, Populate, Commit, scope.current)
end

local function Offset(scope, record, field, caption)
	local offset = record[field] or {}
	for _, axis in ipairs(AXES) do
		local key = caption..axis:upper()
		scope.owner:NumberField(scope.canvas, key, offset[axis] or 0, -OFFSET_LIMIT, OFFSET_LIMIT, function(value)
			if (!scope.current() or (offset[axis] or 0) == value) then return end

			record[field] = record[field] or {}
			record[field][axis] = value
			scope.owner:Change()
		end)
	end
end

local function Follow(scope, record)
	Toggle(scope.canvas, "cineWFollowTarget", record.follow == true, function()
		if (!scope.current()) then return end

		record.follow = !record.follow
		scope.owner:Change()
	end)
	if (!record.follow) then return end

	Space(scope, record, "followMode", "cineWFollowBinding", true)
	Offset(scope, record, "followOffset", "cineWFollowOffset")
	Slider(scope, scope.Resolve, record, DISTANCE)

	local legacy = record.followDamping or DEFAULT_FOLLOW_DAMP
	local damping = record.followDamp or {}
	local fallback = record.followDamp and 0 or legacy
	for _, spec in ipairs(DAMP) do
		Slider(scope, scope.Resolve, damping, spec, fallback, function(target, value)
			local axis = spec[1]
			local current = target.followDamp and (target.followDamp[axis] or 0) or legacy
			if (current == value) then return end

			target.followDamp = target.followDamp or {x = legacy, y = legacy, z = legacy}
			target.followDamp[axis] = value
		end)
	end
end

local function Group(scope, record)
	WS.Section(scope.canvas, L("cineWFrameGroup"))
	for index, extra in ipairs(record.targets or {}) do
		Target(scope, "cineWAdditionalTarget", extra, "object")
		Bone(scope, extra, extra.object)
		local function Resolve(document)
			if (!record.targets or record.targets[index] != extra) then return end

			local target = scope.Resolve(document)
			return target and target.targets and target.targets[index]
		end

		for _, spec in ipairs(SCREEN) do Slider(scope, Resolve, extra, spec) end

		Button(scope.canvas, L("cineWRemoveTarget"), function()
			if (!scope.current() or record.targets[index] != extra) then return end

			table.remove(record.targets, index)
			scope.owner:Change()
		end)
	end

	local function Populate(add)
		ActorOptions(scope, add, false)
	end

	local function Commit(actor)
		if (TL.GetObject(scope.document, actor.id) != actor) then return end

		record.targets = record.targets or {}
		record.targets[#record.targets + 1] = {object = actor.id}
		scope.owner:Change()
	end

	local button = scope.owner:InspectorChoice(scope.canvas, L("cineWAddTarget"), Populate, Commit, scope.current)
	for _, candidate in ipairs(scope.document.objects) do
		if (candidate.kind != "camera") then return end
	end

	button:SetEnabled(false)
end

local function Rig(scope, record, advancedField)
	local owner, canvas = scope.owner, scope.canvas
	PointPicker(scope)
	Target(scope, "cineWAimTarget", record, "target")
	Bone(scope, record, record.target)
	for _, spec in ipairs(SCREEN) do Slider(scope, scope.Resolve, record, spec) end
	Slider(scope, scope.Resolve, record, INFLUENCE)

	local advanced = owner[advancedField]
	local button = Button(canvas, L(advanced and "cineWHideAimOptions" or "cineWShowAimOptions"), function()
		if (!scope.current()) then return end

		owner[advancedField] = !advanced
		owner:BuildInspector()
	end)
	button.selected = advanced
	if (!advanced) then return end

	WS.Section(canvas, L("cineWAimFraming"))
	for _, spec in ipairs(AIM) do
		local field = spec[1]
		local legacy = (field == "deadZoneW" or field == "deadZoneH") and record.deadZone or nil
		Slider(scope, scope.Resolve, record, spec, legacy)
	end

	Space(scope, record, "offsetMode", "cineWAimBinding", false)
	Offset(scope, record, "offset", "cineWAimOffset")
	WS.Section(canvas, L("cineWFollow"))
	Follow(scope, record)
	Group(scope, record)
end

function ix.cinematic.workspace.methods:InspectComposer(canvas, camera)
	local document = self.timeline
	local heading = WS.Section(canvas, L("cineWComposer"))
	local authored = camera.composer
	local record = istable(authored) and authored or nil
	local enabled = record and record.enabled != false or false
	local function Current()
		return IsValid(self) and IsValid(heading) and self.timeline == document and self.objectID == camera.id
			and self.properties:IsVisible() and !self.item and TL.GetObject(document, camera.id) == camera
			and camera.composer == authored
	end

	Toggle(canvas, "cineWComposerEnabled", enabled, function()
		if (!Current()) then return end

		camera.composer = record or {}
		camera.composer.enabled = !enabled
		self:Change()
	end)
	if (!enabled) then return end

	local scope = {owner = self, canvas = canvas, document = document, current = Current, camera = camera}
	function scope.Resolve(target)
		if (!Current()) then return end

		local resolved = TL.GetObject(target, camera.id)
		return resolved and resolved.composer
	end

	self.composerScope = scope
	Rig(scope, record, "composerAdvanced")
end

function ix.cinematic.workspace.methods:InspectFocusClip(canvas, track, item)
	local document = self.timeline
	local heading = WS.Section(canvas, L("cineWLookAt"))
	local index
	for position, clip in ipairs(track.clips) do
		if (clip == item) then
			index = position
			break
		end
	end

	local function Current()
		return index and IsValid(self) and IsValid(heading) and self.timeline == document and self.track == track
			and self.properties:IsVisible() and self.item == item and TL.GetTrack(document, track.id) == track
			and track.clips[index] == item
	end

	local scope = {owner = self, canvas = canvas, document = document, current = Current, track = track, item = item}
	function scope.Resolve(target)
		if (!Current()) then return end

		local liveTrack = TL.GetTrack(target, track.id)
		return liveTrack and liveTrack.clips[index]
	end

	self.composerScope = scope
	Slider(scope, scope.Resolve, item, BLEND)
	self:BlendCurveChoice(canvas, item, Current)
	Rig(scope, item, "focusAdvanced")
end
