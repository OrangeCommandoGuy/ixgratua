local WS = ix.gratua.workspace
local C = WS.colors
local TL = ix.cinematic.timeline
local BETA = ix.cinematic.workspace
local S = WS.Scale
local MAX_TIME = 36000
local TRANSFORM_LIMIT = 1000000
local NAME_LIMIT = 128
local MAX_COLOR = 255
local RUNTIME = ix.cinematic.runtime
local SCALE_MIN, SCALE_MAX = RUNTIME.MIN_ACTOR_SCALE, RUNTIME.MAX_ACTOR_SCALE
local CUE_AUDITION = 2
local COLOR_FIELDS = {r = "cineWRed", g = "cineWGreen", b = "cineWBlue", a = "cineWOpacity"}
local COLOR_ORDER = {"r", "g", "b", "a"}
local ACTIONS = {
	char_sequence = {"cineWSequenceCue", "sequence"},
	char_freeze_pose = {"cineWHoldPose", "sequence"},
	char_gesture = {"cineWGesture", "gesture"},
	char_scale = {"cineWScaleCue"},
	char_skin = {"cineWSkinCue"},
	char_bodygroup = {"cineWBodygroupCue"},
	char_color = {"cineWTintCue"},
	char_setpose = {"cineWSetPose"},
	char_poseparam = {"cineWTweenPose"},
	char_flex = {"cineWFlex"},
	char_face = {"cineWFace"},
	char_remove = {"cineWRemoveActor"}
}
local MOTION_CUES = {"char_sequence", "char_freeze_pose", "char_gesture"}
local STATE_CUES = {
	"char_scale",
	"char_skin",
	"char_bodygroup",
	"char_color",
	"char_setpose",
	"char_poseparam",
	"char_flex",
	"char_face",
	"char_remove"
}
local PARAM_CAPTION = {
	sequence = "cineWSequence",
	gesture = "cineWSequence",
	animation = "cineWSequence",
	target = "cineWActor",
	scale = "cineWScale",
	skin = "cineWSkin",
	group = "cineWBodygroup",
	weight = "cineWWeight",
	speed = "cineWSpeed",
	time = "cineWTransition",
	hold = "cineWHold",
	cycle = "cineWCycle",
	r = "cineWRed",
	g = "cineWGreen",
	b = "cineWBlue",
	a = "cineWOpacity",
	lookAt = "cineWLookAt",
	param = "cineWParameter",
	value = "cineWValue",
	flex = "cineWFlex",
	ease = "cineWEasing",
	autostop = "cineWAutoStop"
}
local PARAM_SLIDER = {
	scale = {SCALE_MIN, SCALE_MAX, 2},
	cycle = {0, 1, 2},
	weight = {0, 1, 2},
	r = {0, MAX_COLOR, 0},
	g = {0, MAX_COLOR, 0},
	b = {0, MAX_COLOR, 0},
	a = {0, MAX_COLOR, 0}
}

local function Identity(parent, title, detail)
	local heading = WS.Label(parent, title, "title")
	heading:Dock(TOP)
	heading:DockMargin(S(10), S(5), S(10), 0)
	heading:SetTall(S(26))
	heading:SetTooltip(title)
	if (!detail) then return end

	local context = WS.Label(parent, detail, "body", C.muted)
	context:Dock(TOP)
	context:DockMargin(S(10), 0, S(10), S(7))
	context:SetTall(S(19))
	context:SetTooltip(detail)
end

local function Note(parent, key, tooltip)
	local hint = WS.Label(parent, L(key), "body", C.muted)
	hint:Dock(TOP)
	hint:SetTall(S(30))
	hint:DockMargin(S(8), 0, S(8), 0)
	hint:SetTooltip(L(tooltip or key))
end

local function Action(parent, key, handler)
	local button = WS.Button(parent, key and L(key) or "", handler)
	button:Dock(TOP)
	button:DockMargin(S(8), S(4), S(8), S(3))
	button:SetTall(S(27))
	return button
end

local function FieldRow(parent, caption)
	local row = WS.Fill(vgui.Create("EditablePanel", parent), C.panel)
	row:Dock(TOP)
	row:DockMargin(S(8), S(2), S(8), 0)
	row:SetTall(S(27))
	local label = WS.Label(row, caption, "body", C.muted)
	return row, label
end

local function FieldLayout(row, label, control, share)
	row.PerformLayout = function(_, w, h)
		local labelW = math.floor(w * share)
		label:SetPos(0, 0)
		label:SetSize(math.max(0, labelW - S(5)), h)
		control:SetPos(labelW, 0)
		control:SetSize(w - labelW, h)
	end
end

local function Readout(parent, key, value)
	local row, label = FieldRow(parent, L(key))
	local readout = WS.Label(row, value, "data")
	row:SetTall(S(22))
	FieldLayout(row, label, readout, 0.50)
	return readout, row
end

function ix.cinematic.workspace.methods:Field(parent, key, value, handler)
	local row, label = FieldRow(parent, L(key))
	local entry = WS.Entry(row, value)
	entry:SetTooltip(L("cineWCommitField"))
	entry.OnEnter = function(_, text)
		timer.Simple(0, function()
			if (!IsValid(self) or !IsValid(entry)) then return end
			if (handler(text) == false) then
				entry:SetText(tostring(value or ""))
				entry:RequestFocus()
				self:SetStatus("cineWInvalidValue")
				return
			end

			self:RequestFocus()
		end)
	end
	FieldLayout(row, label, entry, 0.50)

	return entry
end

function ix.cinematic.workspace.methods:NameField(parent, record, field, value)
	self.renameEntry = self:Field(parent, "cineWName", value, function(text)
		text = string.Trim(text)
		if (text == "" or #text > NAME_LIMIT) then return false end

		if (self.track and self.track.kind == "subtitle" and self.item == record and record.text == nil) then
			record.text = record.label or ""
		end
		record[field] = text
		self:Change()
		return true
	end)
	return self.renameEntry
end

function ix.cinematic.workspace.methods:RenameSelected()
	if ((self.item and self.track.keys) or self.library) then return end

	self.renameTrack = self.track and !self.item or nil
	self:ShowProperties()
	self:BuildInspector()
	local entry = self.renameEntry
	if (!IsValid(entry)) then return end

	self.propertyScroll:GetVBar():SetScroll(0)
	entry:RequestFocus()
	entry:SelectAll()
end

function ix.cinematic.workspace.methods:ShowProperties()
	self.focusView, self.library = false, false
	if (WS.IsCompact(self:GetWide()) or self.activeRail == "treeOnly" or self.activeRail == false) then
		self.activeRail = "properties"
	end

	self:InvalidateLayout(true)
end

function ix.cinematic.workspace.methods:SliderField(parent, caption, value, low, high, decimals, commit, preview)
	local row, label = FieldRow(parent, caption)
	local control = WS.Slider(row, value, low, high, decimals, commit, preview, function()
		return self:OwnsInput() and self.properties:IsVisible() and !self.viewport.capture
	end)
	FieldLayout(row, label, control, 0.35)
	return control
end

function ix.cinematic.workspace.methods:PropertySlider(parent, caption, value, low, high, decimals, resolve, apply)
	local draft, target
	local token = {}
	local function Preview(number)
		if (number == nil) then
			draft, target = nil, nil
			if (self.previewOwner == token) then self:SetPreviewTimeline(nil) end
			return
		end

		if (!draft or self.previewOwner != token) then
			draft = table.Copy(self.timeline)
			target = resolve(draft)
		end
		if (!target) then return end

		apply(target, number)
		self:SetPreviewTimeline(draft)
		self.previewOwner = token
	end

	return self:SliderField(parent, caption, value, low, high, decimals, function(number)
		local live = resolve(self.timeline)
		if (!live) then return end

		apply(live, number)
		self:Change(nil, true)
	end, Preview)
end

function ix.cinematic.workspace.methods:NumberField(parent, label, value, low, high, handler)
	return self:Field(parent, label, string.format("%.3f", value or 0), function(text)
		local number = tonumber(text)
		if (!number or number != number or number < low or number > high) then return false end

		handler(number)
	end)
end

local TRANSFORM = {
	{"pos", {"x", "y", "z"}, {"cineWPosX", "cineWPosY", "cineWPosZ"}},
	{"ang", {"p", "y", "r"}, {"cineWPitch", "cineWYaw", "cineWRoll"}}
}

function ix.cinematic.workspace.methods:TransformFields(canvas, record, only)
	for _, spec in ipairs(TRANSFORM) do
		local field, components, captions = spec[1], spec[2], spec[3]
		local existing = record[field]
		if (!existing or (only and field != only)) then continue end

		for index, component in ipairs(components) do
			self:NumberField(canvas, captions[index], existing[component], -TRANSFORM_LIMIT, TRANSFORM_LIMIT, function(value)
				existing[component] = value
				self:Change()
			end)
		end
	end
end

local function DisplayNumber(value)
	return isnumber(value) and string.format("%.3f", value) or L("cineWNoValue")
end

local function CameraTransform(editor, canvas, camera, section)
	local bindings = {}
	for _, spec in ipairs(TRANSFORM) do
		for index, component in ipairs(spec[2]) do
			bindings[#bindings + 1] = {
				field = spec[1],
				component = component,
				label = Readout(canvas, spec[3][index], "")
			}
		end
	end

	local fovLabel = Readout(canvas, "cineWFov", "")
	local lastTime, lastRevision

	local function Update()
		if (lastTime == editor.time and lastRevision == editor.snapshot) then return end

		lastTime, lastRevision = editor.time, editor.snapshot

		local track = TL.ObjectXform(editor.timeline, camera.id)
		local position, angles, fov = TL.EvalXform(track, editor.time)
		local values = {pos = position, ang = angles}
		for _, binding in ipairs(bindings) do
			local components = values[binding.field]
			binding.label.caption = DisplayNumber(components and components[binding.component])
		end

		fovLabel.caption = DisplayNumber(fov)
	end

	section.Think = Update
	Update()
	Note(canvas, "cineWCameraTransformSample", "cineWCameraTransformHint")
end

local function TransformDisclosure(editor, canvas, object)
	local camera = object.kind == "camera"
	local state = camera and "cameraTransformExpanded" or "transformExpanded"
	local expanded = editor[state] == true
	local section = WS.Disclosure(canvas, L("cineWTransform"), expanded, function()
		editor[state] = !expanded
		editor:RequestFocus()
		editor:BuildInspector()
	end)
	if (!expanded) then return end

	if (camera) then
		CameraTransform(editor, canvas, object, section)
	else
		editor:TransformFields(canvas, object)
	end
end

function ix.cinematic.workspace.methods:OpenSequencePicker(object, value, automatic, apply)
	local model = object and ix.cinematic.previews.WantedModel(object)
	if (!model or model == ix.cinematic.previews.PLACEHOLDER) then
		self:SetStatus("cineWNeedsModel")
		return
	end

	self:Seek(self.time)
	local document, snapshot = self.timeline, self.snapshot
	self:OpenAssetBrowser("sequence", {
		model = model,
		current = value,
		automatic = automatic,
		sceneID = document.uniqueID,
		objectID = object.id,
		onConfirm = function(sequence)
			if (self.timeline == document and self.snapshot == snapshot) then apply(sequence) end
		end
	})
end

function ix.cinematic.workspace.methods:SequenceButton(canvas, key, object, value, apply, automatic)
	local button = Action(canvas, key, function() self:OpenSequencePicker(object, value, automatic, apply) end)
	local label = (value and value != "") and value or L(automatic and "cineWAutomatic" or "cineWChooseSequence")
	button.caption = L(key)..": "..label
	button:SetTooltip(button.caption)
end

function ix.cinematic.workspace.methods:InspectModelVariants(canvas, object, model, baseline, resolve)
	local skins = model:SkinCount() - 1
	if (skins > 0) then
		self:PropertySlider(canvas, L("cineWSkin"), object.skin or baseline.skin or 0, 0, skins, 0, resolve,
			function(record, number) record.skin = number end)
	end

	local groups = object.bodygroups or {}
	local inherited = baseline.bodygroups or {}
	for _, group in ipairs(model:GetBodyGroups()) do
		if (group.num <= 1) then continue end
		local key = tostring(group.id)
		local value = groups[key] or groups[group.id] or inherited[group.id] or 0
		self:PropertySlider(canvas, group.name, value, 0, group.num - 1, 0, resolve, function(record, number)
			record.bodygroups = record.bodygroups or {}
			record.bodygroups[key] = number
		end)
	end
end

function ix.cinematic.workspace.methods:InspectActorDefaults(canvas, object)
	local resolve = function(document) return TL.GetObject(document, object.id) end
	local previews = ix.cinematic.previews
	local model = previews.Get(self.previewSet, object.id)
	local matches = IsValid(model) and model:GetModel() == previews.WantedModel(object)
	local baseline = matches and model.ixCineAppearanceBase or {}
	WS.Section(canvas, L("cineWAppearance"))
	self:PropertySlider(canvas, L("cineWScale"), object.scale or baseline.scale or 1, SCALE_MIN, SCALE_MAX, 2, resolve,
		function(record, number) record.scale = number end)
	if (matches) then
		self:InspectModelVariants(canvas, object, model, baseline, resolve)
	elseif (self.needsPreview) then
		self.refreshVariants = object.id
	end

	Action(canvas, "cineWTint", function()
		self.tintExpanded = !self.tintExpanded
		self:BuildInspector()
	end)
	if (self.tintExpanded) then
		local authored, inherited = object.color or {}, baseline.color or {}
		for _, channel in ipairs(COLOR_ORDER) do
			local value = authored[channel] or inherited[channel] or MAX_COLOR
			self:PropertySlider(canvas, L(COLOR_FIELDS[channel]), value, 0, MAX_COLOR, 0, resolve,
				function(record, number)
					record.color = record.color or {}
					record.color[channel] = number
				end)
		end
	end

	if (object.kind == "actor") then
		WS.Section(canvas, L("cineWAnimation"))
		self:SequenceButton(canvas, "cineWDefaultSequence", object, object.sequence, function(sequence)
			object.sequence = sequence != "" and sequence or nil
			self:Change()
		end, true)
		Action(canvas, "cineWAddAnimation", function() self:AddActorCue(object, "char_sequence") end)
	end

	Action(canvas, "cineWAddActorCue", function(button) self:ActorCueMenu(button, object) end)
end

function ix.cinematic.workspace.methods:ActorCueMenu(button, object)
	local menu = WS.Menu()
	for _, id in ipairs(MOTION_CUES) do
		menu:AddOption(L(ACTIONS[id][1]), function() self:AddActorCue(object, id) end)
	end

	local state = menu:AddSubMenu(L("cineWTimedChanges"))
	for _, id in ipairs(STATE_CUES) do
		state:AddOption(L(ACTIONS[id][1]), function() self:AddActorCue(object, id) end)
	end

	local x, y = button:LocalToScreen(0, button:GetTall())
	menu:Open(x, y)
end

function ix.cinematic.workspace.methods:AddActorCue(object, id)
	local time = self:Snap(self.time)
	local document = self.timeline
	local sequenceField = ACTIONS[id][2]
	local function AddCue(sequence)
		if (self.timeline != document or TL.GetObject(document, object.id) != object) then return end

		local track
		for _, candidate in ipairs(document.tracks) do
			if (candidate.kind == "event" and candidate.object == object.id and !candidate.muted) then
				track = candidate
				break
			end
		end

		track = track or TL.AddTrack(document, {kind = "event", object = object.id})
		local params = ix.cinematic.event.Defaults(id)
		params.target = object.id
		if (sequenceField) then params[sequenceField] = sequence end
		local item = TL.AddClip(track, time, TL.RoomAfter(track, time, CUE_AUDITION), {action = id, params = params})
		self:SelectTrack(track, item)
		self:Seek(time)
		self:Change("cineWClipAdded")
		self.lanes:RevealTime(time)
	end

	if (sequenceField) then
		self:OpenSequencePicker(object, "", false, AddCue)
	else
		self:ShowProperties()
		AddCue()
	end
end

function ix.cinematic.workspace.methods:InspectObject(canvas, object)
	local isCamera = object.kind == "camera"
	Identity(canvas, object.label or object.id, L(isCamera and "cineWCamera" or "cineWActor"))
	self:NameField(canvas, object, "label", object.label or object.id)
	Action(canvas, "cineWFrame", function() self:FrameSelected() end)
	if (isCamera) then
		Action(canvas, "cineWAddKey", function() self:CaptureCamera(object) end)
		TransformDisclosure(self, canvas, object)
		self:InspectComposer(canvas, object)
	else
		local function ChangeModel(value)
			value = string.Trim(value)
			if (string.lower(value) == string.lower(object.model or "")) then return true end
			if (!util.IsValidModel(value)) then return false end

			object.model = value
			object.skin, object.bodygroups, object.sequence = nil, nil, nil
			self:Change()
		end

		self:Field(canvas, "cineWModel", object.model, ChangeModel)
		Action(canvas, "cineWModels", function()
			local document = self.timeline
			self:OpenAssetBrowser("model", {
				current = object.model,
				onConfirm = function(path)
					if (self.timeline == document and TL.GetObject(document, object.id) == object) then ChangeModel(path) end
				end
			})
		end)
		if (object.kind == "actor") then
			Action(canvas, "cineWPoseHeading", function() self:TogglePoseMode() end)
		end
		self:InspectActorDefaults(canvas, object)
		TransformDisclosure(self, canvas, object)
	end
	self:InspectObjectLinks(canvas, object)
end

local function ItemResolver(document, track, item)
	local index
	for i, candidate in ipairs(track.clips or track.keys or {}) do
		if (candidate != item) then continue end
		index = i
		break
	end

	return function(target)
		local liveTrack = TL.GetTrack(target, track.id)
		if (!index or !liveTrack) then return end
		local record = (liveTrack.clips or liveTrack.keys)[index]
		if (target == document and record != item) then return end
		return record
	end
end

local function SetParameter(record, key, value)
	record.params = record.params or {}
	record.params[key] = value
end

function ix.cinematic.workspace.methods:EntityParameter(canvas, caption, value, commit, optional)
	local object = TL.GetObject(self.timeline, value)
	local button = Action(canvas, nil, function(control)
		local menu = WS.Menu()
		if (optional) then menu:AddOption(L("cineWNone"), function() commit("") end) end
		for _, candidate in ipairs(self.timeline.objects) do
			if (candidate.kind == "camera") then continue end
			menu:AddOption(candidate.label or candidate.id, function() commit(candidate.id) end)
		end

		local x, y = control:LocalToScreen(0, control:GetTall())
		menu:Open(x, y)
	end)
	button.caption = caption..": "..(object and (object.label or object.id) or L("cineWNone"))
	button:SetTooltip(button.caption)
end

function ix.cinematic.workspace.methods:InspectParameter(canvas, spec, value, item, object, resolve)
	local key, kind = spec.key, spec.type
	local caption = spec.labelKey or PARAM_CAPTION[key] or spec.label or key
	local function Commit(nextValue)
		SetParameter(item, key, nextValue)
		self:Change()
	end

	if (kind == "sequence" and object) then
		self:SequenceButton(canvas, key == "gesture" and "cineWAuditionGesture" or caption, object, value, Commit)
	elseif (kind == "color") then
		self:InspectActionParameter(canvas, spec, value, Commit)
	elseif (kind == "number") then
		local slider = PARAM_SLIDER[key]
		if (slider) then
			self:PropertySlider(canvas, L(caption), value, slider[1], slider[2], slider[3], resolve,
				function(record, amount) SetParameter(record, key, amount) end)
		else
			self:NumberField(canvas, caption, value, spec.min or -TRANSFORM_LIMIT, spec.max or TRANSFORM_LIMIT, Commit)
		end
	elseif (kind == "bool") then
		local button = Action(canvas, caption, function() Commit(!value) end)
		button.caption = L(caption)..": "..L(value and "cineWOn" or "cineWOff")
		button.selected = value
	elseif (kind == "entity") then
		self:EntityParameter(canvas, L(caption), value, Commit, key != "target")
	elseif (kind == "vector" or kind == "angle") then
		local components = kind == "vector" and {"x", "y", "z"} or {"p", "y", "r"}
		for _, axis in ipairs(components) do
			self:NumberField(canvas, L(caption).." "..axis:upper(), value[axis], -TRANSFORM_LIMIT, TRANSFORM_LIMIT,
				function(amount)
					local nextValue = table.Copy(value)
					nextValue[axis] = amount
					Commit(nextValue)
				end)
		end
	elseif (isstring(value)) then
		self:Field(canvas, caption, value, function(text)
			Commit(ix.cinematic.event.Coerce(spec, text))
		end)
	end
end

function ix.cinematic.workspace.methods:InspectCue(canvas, track, item)
	local event = ix.cinematic.event
	local action = event.Action(item.action)
	Action(canvas, "cineWChangeAction", function() self:OpenActionPicker(track, item) end)
	if (!action) then
		Note(canvas, "cineWUnknownCue")
		return
	end

	local params = event.CleanParams(item.action, item.params)
	local object = TL.GetObject(self.timeline, params.target)
	local sequence = item.action == "char_sequence" or item.action == "char_freeze_pose" or item.action == "char_pose_hold"
	local supported = sequence or item.action == "char_remove" or RUNTIME.IsVisualAction(item.action)
	if (item.action == "char_gesture" and object) then
		Note(canvas, "cineWGesturePreviewLimit")
	elseif (!supported or !object) then
		Note(canvas, "cineWRuntimeCue")
	elseif (track.muted) then
		Note(canvas, "cineWMutedCue")
	else
		Action(canvas, "cineWPreviewCue", function() self:AuditionCue(item) end)
	end

	if (item.action == "char_parent") then
		self:InspectAttachmentCue(canvas, track, item)
		return
	end

	local resolve = ItemResolver(self.timeline, track, item)
	for _, spec in ipairs(action.params or {}) do
		if (spec.key == "target" and object and track.object == object.id) then continue end
		self:InspectParameter(canvas, spec, params[spec.key], item, object, resolve)
	end
end

function ix.cinematic.workspace.methods:CueLabel(item)
	return BETA.ActionName(item.action)
end

local BLEND_PROFILES = {
	{"smooth", "cineWCurveSmooth"},
	{"easeIn", "cineWCurveEaseIn"},
	{"easeOut", "cineWCurveEaseOut"},
	{"linear", "cineWCurveLinear"},
	{"bezier", "cineWCurveCustom"}
}
local BLEND_CONTROLS = {
	{"x1", "cineWBlendOutTime"},
	{"y1", "cineWBlendOutProgress"},
	{"x2", "cineWBlendInTime"},
	{"y2", "cineWBlendInProgress"}
}

function ix.cinematic.workspace.methods:BlendCurveChoice(canvas, record, isCurrent)
	local current = TL.NormalizeCurve(record.blendCurve) or {mode = "smooth"}
	local caption = L("cineWCurveSmooth")
	for _, choice in ipairs(BLEND_PROFILES) do
		if (choice[1] == current.mode) then caption = L(choice[2]) end
	end

	local function Populate(add)
		for _, choice in ipairs(BLEND_PROFILES) do add(L(choice[2]), choice[1]) end
	end

	local function Apply(mode)
		if (mode == current.mode) then return end

		local nextCurve = {mode = mode}
		if (mode == "bezier") then
			nextCurve.x1, nextCurve.y1, nextCurve.x2, nextCurve.y2 = TL.CurveControlPoints(current)
		end

		record.blendCurve = nextCurve
		self:Change()
	end

	self:InspectorChoice(canvas, L("cineWBlendEasing")..": "..caption, Populate, Apply, isCurrent)
	if (current.mode != "bezier") then return end

	for _, control in ipairs(BLEND_CONTROLS) do
		local field, label = control[1], control[2]
		self:NumberField(canvas, label, current[field], 0, 1, function(value)
			if (isCurrent and !isCurrent()) then return end
			local curve = record.blendCurve
			if (!curve or curve.mode != "bezier" or curve[field] == value) then return end

			curve[field] = value
			self:Change()
		end)
	end
end

function ix.cinematic.workspace.methods:InspectShot(canvas, track, item)
	local document = self.timeline
	local original = item.camera
	local resolve = ItemResolver(document, track, item)
	local camera = TL.GetObject(document, original)
	local label = camera and (camera.label or camera.id) or original or L("cineWNone")
	local function Populate(add)
		for _, candidate in ipairs(document.objects) do
			if (candidate.kind != "camera") then continue end

			local name = candidate.label
			local caption = name and name != "" and name != candidate.id and name.." · "..candidate.id or candidate.id
			add(caption, candidate)
		end
	end

	local function Apply(candidate)
		if (candidate.id == original or TL.GetObject(document, candidate.id) != candidate) then return end

		item.camera = candidate.id
		self:SelectTrack(track, item)
		self:Change()
	end

	local function IsCurrent()
		return item.camera == original and resolve(document) == item
	end

	self:InspectorChoice(canvas, L("cineWCamera")..": "..label, Populate, Apply, IsCurrent, L("cineWChangeCamera"))
	if (item.dur and item.dur > 0) then
		self:PropertySlider(canvas, L("cineWBlend"), item.blendIn or 0, 0, item.dur, 2, resolve, function(record, value)
			record.blendIn = value
		end)
		self:BlendCurveChoice(canvas, item, IsCurrent)
	end
end

function ix.cinematic.workspace.methods:InspectItem(canvas, track, item)
	local channel = self.itemField
	local channelTitle = channel and BETA.CameraFieldLabel(channel)
	local title, specific = self:ItemLabel(track, item)
	local context
	if (channelTitle) then
		title, context = L(channelTitle), self:TrackLabel(track)
	elseif (track.kind == "shots") then
		context = L("cineWShot")
	elseif (specific) then
		context = self:TrackLabel(track)
	end

	Identity(canvas, title, context)

	if (track.clips) then self:NameField(canvas, item, "label", item.label or "") end

	if (channel) then
		Readout(canvas, "cineWTime", L("cineWSeconds", item.t))
	else
		self:NumberField(canvas, "cineWTime", item.t, 0, MAX_TIME, function(time)
			self:Retime(track, item, time)
		end)
	end

	if (item.dur and track.kind != "marker") then
		self:NumberField(canvas, "cineWDuration", item.dur, 0, MAX_TIME, function(value)
			item.dur = value
			self:Change()
		end)
	end

	if (track.kind == "event") then
		self:InspectCue(canvas, track, item)
	elseif (track.kind == "shots") then
		self:InspectShot(canvas, track, item)
	elseif (track.kind == "focus") then
		self:InspectFocusClip(canvas, track, item)
	elseif (track.kind == "light") then
		self:InspectLightClip(canvas, track, item)
	elseif (track.keys) then
		self:TransformFields(canvas, item, channel)

		if (item.fov != nil and (!channel or channel == "fov")) then
			self:PropertySlider(
				canvas,
				L("cineWFov"),
				item.fov,
				BETA.lensMin,
				BETA.lensMax,
				1,
				ItemResolver(self.timeline, track, item),
				function(record, value) record.fov = value end
			)
		end

		if (!channel and isnumber(item.v)) then
			self:NumberField(canvas, "cineWValue", item.v, -TRANSFORM_LIMIT, TRANSFORM_LIMIT, function(value)
				item.v = value
				self:Change()
			end)
		end
	else
		self:InspectClipDetails(canvas, track, item)
	end

	if (channel) then
		Note(canvas, "cineWCameraChannelHelp", "cineWCameraChannelHint")
		return
	end

	local remove = Action(canvas, track.keys and "cineWDeleteKey" or "cineWDeleteClip", function()
		ix.cinematic.workspace.methods.DeleteItem(self, track, item)
	end)
	remove:DockMargin(S(8), S(14), S(8), S(6))
	remove.ink = C.warning
end

function ix.cinematic.workspace.methods:BuildInspector()
	self.renameEntry = nil
	self.refreshVariants = nil
	self.propertyScroll:Clear()
	local canvas = self.propertyScroll:GetCanvas()
	local object = TL.GetObject(self.timeline, self.objectID)
	if (self.poseMode and object and object.kind == "actor") then
		Action(canvas, "cineWBack", function() self:TogglePoseMode() end)
		self:InspectPose(canvas)
		return
	end

	if (self.track and self.item) then
		self:InspectItem(canvas, self.track, self.item)
	elseif (self.track and (self.renameTrack or !object)) then
		Identity(canvas, self:TrackLabel(self.track), L("cineWTracks"))
		self:NameField(canvas, self.track, "label", self.track.label or self.track.name or self:TrackLabel(self.track))
		Note(canvas, "cineWPickItem")
	elseif (object) then
		self:InspectObject(canvas, object)
	else
		Identity(canvas, self.timeline.name or self.timeline.uniqueID, L("cineWScene"))
		self:NameField(canvas, self.timeline, "name", self.timeline.name)
		WS.Section(canvas, L("cineWTiming"))
		Readout(canvas, "cineWSceneLengthStatus", L("cineWSeconds", self:SceneDuration()))
		local cutEnd = self:CutEnd()
		if (cutEnd > 0) then Readout(canvas, "cineWCutEndStatus", L("cineWSeconds", cutEnd)) end

		self:NumberField(canvas, "cineWFps", self:FPS(), 1, 120, function(value)
			self.timeline.fps = math.floor(value)
			self:Change()
		end)
		self:InspectSceneDetails(canvas)
	end
end

function ix.cinematic.workspace.methods:TogglePoseMode()
	self:CancelPosePreview()
	self.poseMode = !self.poseMode or nil
	self:ShowProperties()
	self:BuildInspector()
	self.propertyScroll:GetVBar():SetScroll(0)
end
