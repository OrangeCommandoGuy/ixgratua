local WS = ix.gratua.workspace
local TL = ix.cinematic.timeline
local IK = ix.cinematic.workspace.ik
local C, S = WS.colors, WS.Scale
local SELECTION_LIMIT = 16
local ROTATION_LIMIT = 180
local KEY_EPSILON = 0.000001
local ROTATION_FIELDS = {{"p", "cineWPosePitch"}, {"y", "cineWPoseYaw"}, {"r", "cineWPoseRoll"}}
local TARGET_FIELDS = {{"x", "cineWIKOffsetX"}, {"y", "cineWIKOffsetY"}, {"z", "cineWIKOffsetZ"}}

local function Dock(panel, height)
	panel:Dock(TOP)
	panel:DockMargin(S(8), S(2), S(8), 0)
	panel:SetTall(S(height))
	return panel
end

local function Note(canvas, text)
	local row = Dock(WS.Label(canvas, text, "body", C.muted), 24)
	row:SetTooltip(text)
	return row
end

local function Action(canvas, key, callback)
	return Dock(WS.Button(canvas, L(key), callback), 27)
end

local function ModelFor(editor, object)
	local previews = ix.cinematic.previews
	local model = previews.Get(editor.previewSet, object.id)
	if (!IsValid(model)) then return end

	local path = model:GetModel()
	if (path == previews.PLACEHOLDER or path == "models/error.mdl" or path != previews.WantedModel(object)) then return end

	return model
end

local function IsCurrent(editor, pane)
	return editor.posePane == pane and IsValid(pane.guard) and editor.timeline == pane.document
		and editor.objectID == pane.object.id and TL.GetObject(editor.timeline, editor.objectID) == pane.object
		and ModelFor(editor, pane.object) == pane.model
end

local function CanEdit(editor, pane)
	return IsCurrent(editor, pane) and IsValid(pane.model) and !pane.model._cineRemoved
		and !editor.playing and !editor.viewport.capture and editor.properties:IsVisible() and editor:OwnsInput()
end

local function ClearPreview(editor, pane)
	local active = editor.previewOwner == pane
	pane.solution = nil
	if (active) then editor:SetPreviewTimeline(nil) end

	return active
end

function ix.cinematic.workspace.methods:CancelPosePreview()
	local pane = self.posePane
	if (!pane) then return false end

	local active = ClearPreview(self, pane)
	for _, slider in ipairs(pane.sliders) do
		if (IsValid(slider)) then slider:CancelDrag() end
	end

	return active
end

local function TracksEditable(document, id, names)
	local tracks = {}
	for _, track in ipairs(document.tracks) do
		if (track.object != id or track.channel != "bone" or !isstring(track.name)) then continue end
		if (tracks[track.name]) then
			tracks[track.name] = false
		elseif (tracks[track.name] == nil) then
			tracks[track.name] = !track.muted and TL.IsKeyKind(track.kind)
		end
	end

	for _, name in ipairs(names) do
		if (tracks[name] == false) then return false end
	end

	return true
end

local function PutKeys(document, id, time, names, rotations)
	for index, name in ipairs(names) do
		local track = TL.EnsureChannel(document, id, "bone", name)
		local key = TL.KeyAt(track, time, KEY_EPSILON)
		if (!key) then
			key = {t = time, tm = "auto"}
			track.keys[#track.keys + 1] = key
			table.sort(track.keys, function(a, b) return a.t < b.t end)
		end

		local ang = rotations[index]
		key.ang = {p = ang.p, y = ang.y, r = ang.r}
	end
end

local function Scope(editor)
	return {snapshot = editor.snapshot, time = editor.time}
end

local function SameScope(editor, scope)
	return scope and scope.snapshot == editor.snapshot and scope.time == editor.time
end

local function Commit(editor, pane, scope, names, rotations, status)
	ClearPreview(editor, pane)
	PutKeys(editor.timeline, pane.object.id, scope.time, names, rotations)
	editor:Change(status, true)
	editor.duration = editor:SceneDuration()
	editor:BuildTracks()
end

local function OffsetRotations(base, field, delta)
	local rotations = {}
	for index, ang in ipairs(base) do
		local nextAngle = Angle(ang.p, ang.y, ang.r)
		nextAngle[field] = math.AngleDifference(nextAngle[field] + delta, 0)
		rotations[index] = nextAngle
	end

	return rotations
end

local function Selected(pane)
	local names = {}
	for _, entry in ipairs(pane.entries) do
		if (pane.selected[entry.name]) then names[#names + 1] = entry.name end
	end

	return names
end

local function StartOffset(editor, pane)
	if (!CanEdit(editor, pane)) then return end

	local names = Selected(pane)
	if (#names == 0) then return end
	if (!TracksEditable(editor.timeline, pane.object.id, names)) then
		editor:SetStatus("cineWPoseBlockedTracks")
		return
	end

	local scope = Scope(editor)
	local sample = ix.cinematic.runtime.EvalActor(editor.timeline, pane.object.id, scope.time)
	local base = {}
	for index, name in ipairs(names) do
		base[index] = sample.bonerot[name] or angle_zero
	end

	return scope, names, base
end

local function RotationSlider(editor, canvas, pane, field, label)
	local scope, names, base, draft, slider
	local function Preview(delta)
		if (delta == nil) then
			scope, names, base, draft = nil, nil, nil, nil
			if (!pane.solution) then ClearPreview(editor, pane) end
			return
		end

		if (!scope) then
			scope, names, base = StartOffset(editor, pane)
			if (!scope) then return end

			ClearPreview(editor, pane)
			draft = table.Copy(editor.timeline)
		end

		PutKeys(draft, pane.object.id, scope.time, names, OffsetRotations(base, field, delta))
		editor:SetPreviewTimeline(draft)
		editor.previewOwner = pane
	end

	slider = editor:SliderField(canvas, L(label), 0, -ROTATION_LIMIT, ROTATION_LIMIT, 1, function(delta)
		slider:SetValue(0)
		if (delta == 0) then return end

		local current, selection, rotations = StartOffset(editor, pane)
		if (!current) then return end

		Commit(editor, pane, current, selection, OffsetRotations(rotations, field, delta), "cineWPoseKeyed")
	end, Preview)
	slider.canEdit = function()
		return CanEdit(editor, pane) and pane.count > 0 and (!slider.dragging or SameScope(editor, scope))
	end
	pane.sliders[#pane.sliders + 1] = slider
	return slider
end

local function BuildBoneList(editor, canvas, pane)
	local search = Dock(WS.Entry(canvas, "", L("cineWPoseSearch")), 27)
	search:SetUpdateOnType(true)
	local list = Dock(vgui.Create("DScrollPanel", canvas), 132)
	local results = list:GetCanvas()
	local count = Note(canvas, "")
	local function UpdateSelection()
		pane.count = #Selected(pane)
		count.caption = L("cineWPoseSelected", pane.count)
		count:SetTooltip(L("cineWPoseSelectHint", SELECTION_LIMIT))
		for name, row in pairs(pane.rows) do
			row.selected = pane.selected[name] == true
		end
	end

	local function Populate()
		list:Clear()
		pane.rows = {}
		local query = string.Trim(search:GetText()):lower()
		for _, entry in ipairs(pane.entries) do
			local name, label = entry.name, entry.label
			if (!name:lower():find(query, 1, true) and !label:lower():find(query, 1, true)) then continue end

			local row = WS.Row(results, label, nil, C.actor, function()
				if (!CanEdit(editor, pane)) then return end

				local additive = input.IsKeyDown(KEY_LCONTROL) or input.IsKeyDown(KEY_RCONTROL)
					or input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)
				if (!additive) then
					pane.selected = {[name] = true}
				elseif (pane.selected[name]) then
					pane.selected[name] = nil
				elseif (pane.count < SELECTION_LIMIT) then
					pane.selected[name] = true
				else
					editor:SetStatus("cineWPoseSelectionLimit")
					return
				end

				editor:CancelPosePreview()
				UpdateSelection()
			end)
			row:Dock(TOP)
			row:SetTall(S(24))
			row:SetTooltip(name)
			pane.rows[name] = row
		end

		if (!next(pane.rows)) then Note(results, L("cineWPoseNoResults")) end
		list:GetVBar():SetScroll(0)
		UpdateSelection()
	end

	search.OnValueChange = Populate
	Populate()

	for _, spec in ipairs(ROTATION_FIELDS) do
		RotationSlider(editor, canvas, pane, spec[1], spec[2])
	end
end

local function BuildIK(editor, canvas, pane)
	WS.Section(canvas, L("cineWIKHeading"))
	local chains = IK.Chains(pane.model)
	if (#chains == 0) then
		Note(canvas, L("cineWIKUnsupported"))
		return
	end

	local chain, offset = nil, Vector()
	local selectChain = Action(canvas, "cineWIKChooseLimb", function(button)
		if (!CanEdit(editor, pane)) then return end

		local menu = WS.Menu()
		for _, candidate in ipairs(chains) do
			menu:AddOption(L(candidate.label), function()
				if (!IsCurrent(editor, pane)) then return end

				chain = candidate
				button.caption = L(chain.label)
				ClearPreview(editor, pane)
				editor:RequestFocus()
			end)
		end

		local x, y = button:LocalToScreen(0, button:GetTall())
		menu:Open(x, y)
	end)
	selectChain:SetTooltip(L("cineWIKChooseLimb"))
	Note(canvas, L("cineWIKOffsetHint", IK.OFFSET_LIMIT))

	for _, field in ipairs(TARGET_FIELDS) do
		local axis, label = field[1], field[2]
		local slider = editor:SliderField(canvas, L(label), 0, -IK.OFFSET_LIMIT, IK.OFFSET_LIMIT, 2, function(value)
			if (!CanEdit(editor, pane) or !chain) then return end

			offset[axis] = value
			ClearPreview(editor, pane)
		end)
		slider.canEdit = function() return chain != nil and CanEdit(editor, pane) end
		pane.sliders[#pane.sliders + 1] = slider
	end

	local preview = Action(canvas, "cineWIKPreview", function()
		if (!chain or !CanEdit(editor, pane)) then return end

		editor:CancelPosePreview()
		local names = {chain.names[1], chain.names[2]}
		if (!TracksEditable(editor.timeline, pane.object.id, names)) then
			editor:SetStatus("cineWPoseBlockedTracks")
			return
		end

		if (offset.x == 0 and offset.y == 0 and offset.z == 0) then
			editor:SetStatus("cineWIKZeroOffset")
			return
		end

		local scope = Scope(editor)
		local previews = ix.cinematic.previews
		previews.Sync(editor.previewSet, editor.timeline, scope.time, editor:ViewContext())
		if (!CanEdit(editor, pane)) then return end

		local rotations, clamped = IK.Solve(pane.model, chain.names, offset)
		if (!rotations) then
			editor:SetStatus("cineWIKFailed")
			return
		end

		local draft = table.Copy(editor.timeline)
		PutKeys(draft, pane.object.id, scope.time, names, rotations)
		editor:SetPreviewTimeline(draft)
		editor.previewOwner = pane
		pane.previewScope = scope
		pane.solution = {names = names, rotations = rotations}
		editor:SetStatus(clamped and "cineWIKClamped" or "cineWIKPreviewed")
	end)
	preview.Think = function(button) button:SetEnabled(chain != nil and !editor.playing) end
	preview:SetEnabled(false)

	local bake = Action(canvas, "cineWIKBake", function()
		if (!pane.solution or editor.previewOwner != pane or !CanEdit(editor, pane)
			or !SameScope(editor, pane.previewScope)) then return end

		local solution = pane.solution
		if (!TracksEditable(editor.timeline, pane.object.id, solution.names)) then return end

		Commit(editor, pane, pane.previewScope, solution.names, solution.rotations, "cineWPoseKeyed")
	end)
	bake.primary = true
	bake.Think = function(button) button:SetEnabled(pane.solution != nil and editor.previewOwner == pane) end
	bake:SetEnabled(false)

	local cancel = Action(canvas, "cineWCancel", function()
		if (IsCurrent(editor, pane) and ClearPreview(editor, pane)) then editor:SetStatus("cineWReady") end
	end)
	cancel.Think = bake.Think
	cancel:SetEnabled(false)
end

function ix.cinematic.workspace.methods:InspectPose(canvas)
	local object = TL.GetObject(self.timeline, self.objectID)
	if (!object or object.kind != "actor") then return end

	local guard = vgui.Create("EditablePanel", canvas)
	guard:SetSize(0, 0)
	local model = ModelFor(self, object)
	local pane = {document = self.timeline, object = object, model = model, guard = guard, selected = {},
		entries = {}, sliders = {}}
	local previous = self.posePane
	if (previous and previous.object == object and previous.model == model) then
		pane.selected = previous.selected
	end

	self:CancelPosePreview()
	self.posePane = pane
	guard.OnRemove = function()
		if (IsValid(self) and self.posePane == pane) then self:CancelPosePreview() end
	end
	guard.Think = function()
		if (self.posePane != pane or self.timeline != pane.document or self.objectID != object.id) then return end

		if (ModelFor(self, object) != model) then
			self:BuildInspector()
			return
		end

		if (pane.solution and (self.previewOwner != pane or !CanEdit(self, pane)
			or !SameScope(self, pane.previewScope))) then
			ClearPreview(self, pane)
		end
	end

	WS.Section(canvas, L("cineWPoseHeading"))
	if (!IsValid(model)) then
		Note(canvas, L("cineWNeedsModel"))
		return
	end

	local seen = {}
	for _, entry in ipairs(ix.cinematic.pick.Entries(model)) do
		local name = entry.name
		if (seen[name] or model:LookupBone(name) != entry.index) then continue end

		seen[name] = true
		pane.entries[#pane.entries + 1] = {name = name, label = ix.cinematic.bones.ShortName(name)}
	end

	if (#pane.entries == 0) then
		Note(canvas, L("cineWPoseNoBones"))
		return
	end

	BuildBoneList(self, canvas, pane)
	BuildIK(self, canvas, pane)
end
