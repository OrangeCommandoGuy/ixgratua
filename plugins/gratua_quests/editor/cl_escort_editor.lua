ix.quest = ix.quest or {}

local CLASS = "ix_quest_escort"
local WS = ix.gratua.workspace
local C, S = WS.colors, WS.Scale
local CHROME = {
	top = 48,
	transport = 42,
	footer = 28,
	outliner = 232,
	inspector = 312,
	heading = 30,
	row = 27,
	inset = 10,
	gap = 4
}
local PERCENT = 100
local TRACE_DISTANCE = 32768
local MAX_ATTACHMENTS = 8
local MAX_HISTORY = 32
local OPEN_TIMEOUT = 5
local ACTION_TIMEOUT = 8
local PICK_RADIUS = 14
local EMITTER_PICK_RADIUS = 24
local EMITTER_PICK_RANGE = 768
local DRAG_THRESHOLD = 3
local DRAG_PLANE_MIN_RAY_Z = 0.02
local LOOK_SENSITIVITY = 0.12
local LOOK_PITCH_LIMIT = 89
local GUIDE_STEP = 32
local MAX_GUIDES = 160
local CLEARANCE_STEPS_PER_FRAME = 64
local MAX_CLEARANCE_CHECKPOINTS = 8192
local WORLD_UP = Vector(0, 0, 1)

local GUIDE_LIFT = Vector(0, 0, 2)
local FLOOR_CLEARANCE = Vector(0, 0, 1)
local ARROW_LENGTH = 24
local PREVIEW_VOLUME = 0.4
local ATTACHMENTS = {
	prop = "questEscortEditorProp",
	merge = "questEscortEditorMerge",
	sound = "questEscortEditorSound",
	particle = "questEscortEditorParticle"
}
local MATERIAL_AXES = {"p", "y", "r"}
local ATTACHMENT_ORDER = {"prop", "merge", "sound", "particle"}
local CAPTURE_PROPS = {prop_physics = true, prop_physics_multiplayer = true}

local function Copy(value)
	if (isvector(value)) then return Vector(value.x, value.y, value.z) end
	if (isangle(value)) then return Angle(value.p, value.y, value.r) end
	if (!istable(value)) then return value end

	local out = {}
	for key, entry in pairs(value) do
		out[key] = Copy(entry)
	end

	return out
end

local function CanOpen(client)
	return IsValid(client) and client:IsAdmin()
end

local function NextRequest()
	ix.quest.escortEditorRequest = (ix.quest.escortEditorRequest or 0) + 1
	return ix.quest.escortEditorRequest
end

local function OwnsFocus(panel, focus)
	return !IsValid(focus) or focus == panel or panel:IsOurChild(focus)
end

local function ActiveEditor()
	local editor = ix.quest.escortEditor
	if (IsValid(editor) and !editor.closed and !editor:IsMarkedForDeletion()) then return editor end
end

local function EscortSettings()
	local stored = scripted_ents.GetStored(CLASS)
	return stored and stored.t or {}
end

local function SkipTraceEntity()
	return false
end

local function DefaultDraft()
	local settings = EscortSettings()

	return {
		tag = "",
		model = settings.DefaultModel or "models/loader/ships/loader.mdl",
		speed = settings.DefaultSpeed or 100,
		yawOffset = 0,
		pos = Copy(vector_origin),
		ang = Copy(angle_zero),
		track = {},
		decorations = {}
	}
end

local function NewGhost(path)
	if (path == "" or !util.IsValidModel(path)) then return end

	local model = ClientsideModel(path, RENDERGROUP_OTHER)
	if (IsValid(model)) then
		model:SetNoDraw(true)
		return model
	end
end

local function SoundEntry(data)
	local cfg = data.cfg or {}
	for _, kind in ipairs({"beds", "queue", "playlist", "scatter"}) do
		local entries = cfg[kind]
		if (entries and entries[1]) then return entries, entries[1] end
	end
end

local function Asset(data)
	if (data.mode == "sound") then
		local _, entry = SoundEntry(data)
		if (isstring(entry)) then return entry end
		return entry and entry.path or ""
	end

	if (data.mode == "particle" and data.cfg) then return data.cfg.effect or "" end

	return data.asset or ""
end

local WORLD = {}

function WORLD:OnMousePressed(key)
	if (!self.editor:CanInteract() or !self.editor:CursorInWorld() or input.IsKeyDown(KEY_LALT)) then return end

	if (key == MOUSE_RIGHT and self.editor.pickMode) then
		self.editor.pickMode = nil
		return
	end

	if (key != MOUSE_LEFT) then return end

	self:RequestFocus()
	self.editor:PressWorld()
end

function WORLD:OnMouseReleased(key)
	if (key == MOUSE_LEFT) then self.editor:ReleaseWorld() end
end

function WORLD:OnKeyCodePressed(key)
	return self.editor:OnKeyCodePressed(key)
end

function WORLD:Paint(w, h)
	self.editor:PaintHandles(w, h)
end

vgui.Register("ixEscortEditorWorld", WORLD, "EditablePanel")

local PANEL = {}
local requestOpen
local pendingOpen

local function IsCinematicActive()
	local view = ix.cinematic and ix.cinematic.view
	return view and view.session != nil
end

local function FinishOpen(receipt, reason)
	if (pendingOpen == receipt) then pendingOpen = nil end
	local editor = receipt.editor
	if (IsValid(editor) and editor.switching == receipt) then
		editor.switching = nil
		editor.status = reason
		editor:LockEditing(false)
	elseif (reason and !editor) then
		LocalPlayer():NotifyLocalized(reason)
	end
end

local function Box(panel, x, y, w, h)
	WS.ApplyBox(panel, {x = x, y = y, w = w, h = h})
end

local function Rail(parent, phrase)
	local rail = WS.Fill(parent:Add("EditablePanel"), C.rail)
	local heading = rail:Add("Panel")
	WS.Heading(heading, L(phrase))
	heading:Dock(TOP)
	heading:SetTall(S(CHROME.heading))
	local scroll = rail:Add("DScrollPanel")
	scroll:Dock(FILL)
	return rail, scroll
end

function PANEL:Command(parent, phrase, action)
	local caption = L(phrase)
	local button = WS.Button(parent, caption, function(control)
		if (IsValid(control) and !control:IsMarkedForDeletion() and control:IsEnabled() and self:CanInteract()) then
			action(control)
		end
	end)
	button:SetTooltip(caption)
	return button
end

function PANEL:BuildTop()
	self.top = self:Add("EditablePanel")
	self.top.Paint = function(bar, w, h)
		WS.CommandBand(w, h)
		local inset = S(CHROME.inset)
		WS.Text(L("questEscortEditorWorkspace"), "title", inset, h * 0.32, bar.titleWidth - inset)
		local name = self.draft and self.draft.tag or ""
		if (name == "") then name = L("questEscortEditorNew") end
		if (self.dirty) then name = name.." *" end
		WS.Text(name, "body", inset, h * 0.72, bar.titleWidth - inset, self.dirty and C.warning or C.muted)
	end
	local outliner = self:Command(self.top, "questEscortEditorOutliner", function() self:ToggleRail("outliner") end)
	local inspector = self:Command(self.top, "questEscortEditorInspector", function() self:ToggleRail("inspector") end)
	local focus = self:Command(self.top, "questEscortEditorFocus", function() self:ShowRail(nil) end)
	local undo = self:Command(self.top, "questEscortEditorUndoShort", function() self:StepHistory(-1) end)
	local redo = self:Command(self.top, "questEscortEditorRedoShort", function() self:StepHistory(1) end)
	local save = self:Command(self.top, "questEscortEditorSave", function() self:SaveDraft() end)
	local new = self:Command(self.top, "questEscortEditorNew", function() requestOpen() end)
	local close = WS.Button(self.top, L("questEscortEditorClose"), function()
		if (!IsValid(self.modal) and !self.closed) then self:RequestClose() end
	end)
	save.primary = true
	self.railButtons = {outliner = outliner, inspector = inspector}
	self.focusButton, self.undoButton, self.redoButton = focus, undo, redo
	self.saveButton, self.newButton = save, new
	local view = {outliner, inspector, focus}
	local edit = {undo, redo, save, new, close}
	local viewWidths = {86, 88, 68}
	local editWidths = {72, 76, 100, 110, 64}
	self.top.PerformLayout = function(bar, w, h)
		local gap, inset = S(CHROME.gap), S(CHROME.inset)
		local right = w - inset
		for index = #edit, 1, -1 do
			local width = S(editWidths[index])
			right = right - width
			Box(edit[index], right, inset, width, h - inset * 2)
			right = right - gap
		end

		local viewWidth = 0
		for _, width in ipairs(viewWidths) do viewWidth = viewWidth + S(width) + gap end
		bar.titleWidth = math.max(0, math.min(S(226), right - viewWidth))
		WS.Flow(view, right, h, viewWidths, bar.titleWidth, inset)
	end
	self.top.titleWidth = 0
end

function PANEL:BuildTransport()
	local transport = self:Add("EditablePanel")
	self.transport = transport
	transport.Paint = function(_, w, h) WS.Band(w, h, C.ruler) end

	local label = WS.Label(transport, L("questEscortEditorPreview"), "heading")
	local play = self:Command(transport, "questEscortEditorPlayShort", function()
		self:TogglePreview(false)
	end)
	local check = self:Command(transport, "questEscortEditorCheckClearance", function()
		self:TogglePreview(true)
	end)
	local time = WS.Label(transport, "", "data", C.accent)
	local scrub = WS.Slider(
		transport,
		0,
		0,
		PERCENT,
		1,
		function(percent)
			self:Pause()
			self.checkingClearance = false
			self.previewTime = self:Duration() * percent / PERCENT
		end,
		function(percent)
			if (percent) then self:Pause() end

			self.scrubPreview = percent and self:Duration() * percent / PERCENT or nil
		end,
		function()
			return self:CanInteract() and self:Duration() > 0
		end
	)

	scrub:SetTooltip(L("questEscortEditorScrubPercent"))
	scrub.entry:SetTooltip(L("questEscortEditorScrubPercent"))
	self.clearanceButton = check
	self.scrub, self.playButton, self.timeLabel = scrub, play, time

	transport.PerformLayout = function(_, w, h)
		local inset, gap = S(CHROME.inset), S(CHROME.gap)
		local nameWidth, playWidth, checkWidth, timeWidth = S(172), S(114), S(148), S(168)
		local y, height = S(7), h - S(14)
		Box(label, inset, 0, nameWidth, h)
		Box(play, inset + nameWidth + gap, y, playWidth, height)
		Box(check, inset + nameWidth + playWidth + gap * 2, y, checkWidth, height)
		local x = inset + nameWidth + playWidth + checkWidth + gap * 3
		Box(scrub, x, y, math.max(0, w - x - timeWidth - inset), height)
		Box(time, w - timeWidth, 0, timeWidth - inset, h)
	end
end

function PANEL:StatusLine()
	local state = self.status or self.routeError
	if (state == "questEscortEditorDone" and self.hasWarnings) then
		state = nil
	end

	if (state) then return L(state), self.pending and !self.expired and C.muted or C.warning end

	if (self.hasWarnings) then
		local scan = self.clearance
		return L("questEscortEditorWarning", scan.elapsed / scan.duration * PERCENT, scan.elapsed), C.warning
	end

	if (self:Duration() > 0) then return L("questEscortEditorGuide"), C.muted end
	return L("questEscortEditorNoTrack"), C.muted
end

function PANEL:Init()
	self.world = self:Add("ixEscortEditorWorld")
	self.world.editor = self
	self.world:SetMouseInputEnabled(true)
	self.world:SetKeyboardInputEnabled(true)

	self.outliner, self.outlineScroll = Rail(self, "questEscortEditorOutliner")
	self.inspector, self.propertyScroll = Rail(self, "questEscortEditorInspector")
	self.activeRail = "outliner"
	self.railHidden = {}
	self:BuildTop()
	self:BuildTransport()
	self.footer = self:Add("Panel")
	self.footer.Paint = function(_, w, h)
		WS.Band(w, h, C.rail)
		if (!self.draft) then return end

		local inset = S(CHROME.inset)
		local status, ink = self:StatusLine()
		local division = math.floor(w * 0.56)
		WS.Text(status, "body", inset, h / 2, division - inset * 2, ink)
		WS.Text(L("questEscortEditorWorldHint"), "body", w - inset, h / 2, w - division - inset,
			C.muted, TEXT_ALIGN_RIGHT)
	end
	self.revision = 0
	self.looking = false
	self.previewTime = 0
	self.assetPreviews = {}
	self.traceFilter = function(entity)
		if (entity:IsPlayer()) then return false end

		return entity:GetClass() != CLASS or !self.selectedTag or entity:GetNetVar("ixEscortTag") != self.selectedTag
	end
	self:SetSize(ScrW(), ScrH())
	self:MakePopup()
end

function PANEL:PerformLayout(w, h)
	local top = math.min(h, S(CHROME.top))
	local footer = math.min(h - top, S(CHROME.footer))
	local transport = math.min(h - top - footer, S(CHROME.transport))
	local body = h - top - transport - footer
	local compact = WS.IsCompact(w)
	local left, right = 0, 0
	if (!self.focusView) then
		local showOutliner = compact and self.activeRail == "outliner" or !compact and !self.railHidden.outliner
		local showInspector = compact and self.activeRail == "inspector" or !compact and !self.railHidden.inspector
		if (showOutliner) then left = math.min(S(CHROME.outliner), math.floor(w * 0.34)) end
		if (showInspector) then right = math.min(S(CHROME.inspector), math.floor(w * 0.36)) end
	end

	Box(self.top, 0, 0, w, top)
	Box(self.outliner, 0, top, left, body)
	Box(self.world, left, top, w - left - right, body)
	Box(self.inspector, w - right, top, right, body)
	Box(self.transport, 0, top + body, w, transport)
	Box(self.footer, 0, h - footer, w, footer)
	self.railButtons.outliner.selected = self.outliner:IsVisible()
	self.railButtons.inspector.selected = self.inspector:IsVisible()
	self.focusButton.selected = self.focusView
end

function PANEL:ShowRail(rail)
	self:CancelDrag()
	self.scrub:CancelDrag()
	if (rail) then self.activeRail = rail end
	self.focusView = !rail and !self.focusView
	self:InvalidateLayout(true)
end

function PANEL:ToggleRail(rail)
	if (!self.focusView and !WS.IsCompact(self:GetWide())) then
		self.railHidden[rail] = !self.railHidden[rail]
	else
		self.railHidden[rail] = nil
	end
	self:ShowRail(rail)
end

function PANEL:SetDraft(definition)
	self:CancelDrag()
	self.scrub:CancelDrag()
	self:StopEffects()
	self.playing = false
	self.checkingClearance = false
	self.previewTime = 0
	self.pickMode = nil
	self.projectedHandles = nil
	self.draft = definition and Copy(definition) or DefaultDraft()
	self.draft.tag = self.selectedTag or self.draft.tag or ""
	local settings = EscortSettings()
	self.draft.model = self.draft.model or settings.DefaultModel
	self.draft.speed = self.draft.speed or settings.DefaultSpeed
	self.hasPlacement = definition != nil
	self.draft.track = self.draft.track or {}
	self.draft.decorations = self.draft.decorations or {}
	self.draft.yawOffset = self.draft.yawOffset or 0
	self.selectedPoint = #self.draft.track > 0 and 1 or nil
	self.selectedAttachment = nil
	self.dirty = false
	self.revision = self.revision + 1
	self:RebuildRoute()
	self.history = {}
	self.historyIndex = 0
	self:RecordEdit()
	self.savedEntry = self.history[1]
	self:SyncModels()
	self:RefreshWorkspace()
end

function PANEL:RecordEdit()
	local history = self.history
	for index = #history, self.historyIndex + 1, -1 do
		history[index] = nil
	end

	if (#history >= MAX_HISTORY) then table.remove(history, 1) end
	history[#history + 1] = {
		draft = Copy(self.draft),
		hasPlacement = self.hasPlacement,
		point = self.selectedPoint,
		attachment = self.selectedAttachment
	}
	self.historyIndex = #history
end

function PANEL:StepHistory(direction)
	if (self.closed or self.switching or IsValid(self.modal)) then return end
	local index = self.historyIndex + direction
	local entry = self.history[index]
	if (!entry) then return end

	self:CancelDrag()
	self:Pause()
	self.pickMode = nil
	self.historyIndex = index
	self.draft = Copy(entry.draft)
	self.draft.tag = self.selectedTag or self.draft.tag
	self.hasPlacement = entry.hasPlacement
	self.selectedPoint, self.selectedAttachment = entry.point, entry.attachment
	self:Change(true, true, true)
	self.dirty = entry != self.savedEntry
	self:RefreshWorkspace()
end

function PANEL:Change(bRoute, bResources, bHistory)
	self.dirty = true
	self.revision = self.revision + 1
	self.projectedHandles = nil
	if (!self.pending and !self.expired) then self.status = nil end

	if (bRoute) then
		self:RebuildRoute()
	end

	if (bResources) then
		self:StopEffects()
		self:SyncModels()
		if (self.playing) then self:StartEffects() end
	end

	if (!bHistory) then self:RecordEdit() end
end

function PANEL:Duration()
	return self.route and self.route:Duration(self.draft.speed) or 0
end

function PANEL:RebuildRoute()
	local first = self.draft.track[1]
	if (first) then self.draft.pos = Copy(first.pos) end

	self.route, self.routeError = ix.meta.escortTrack:New(self.draft.track)
	if (#self.draft.track < 2) then self.routeError = nil end
	if (self.routeError) then self:Pause() end
	self.previewTime = math.min(self.previewTime, self:Duration())
	self.guidesDirty = true
end

function PANEL:Pose()
	if (self.dragPose) then return self.dragPose.pos, self.dragPose.ang end

	local pos, tangent
	if (self.route and self.route.length > 0) then
		pos, tangent = self:PreviewTrackPose()
	end

	if (tangent) then
		local yaw = math.deg(math.atan2(tangent.y, tangent.x)) + self.draft.yawOffset
		return pos, Angle(0, math.NormalizeAngle(yaw), 0)
	end

	local angle = self.draft.ang

	return self.draft.pos, angle
end

function PANEL:AttachmentPose(data)
	local pos, ang = self:Pose()
	return LocalToWorld(data.offset or vector_origin, data.ang or angle_zero, pos, ang)
end

function PANEL:SyncModels()
	local model = self.draft.model or ""
	if (model != self.modelPath) then
		if (IsValid(self.ghost)) then self.ghost:Remove() end
		self.ghost = NewGhost(model)
		self.modelPath = model
		self.hull = nil
		if (IsValid(self.ghost)) then
			local settings = EscortSettings()
			local mins, maxs = self.ghost:GetModelBounds()
			local _, _, top, radius = settings:GetEscortHullDimensions(mins, maxs)
			self.hull = {
				mins = Vector(-radius, -radius, mins.z),
				maxs = Vector(radius, radius, top)
			}
		end

		self.guidesDirty = true
	end

	for _, ghost in pairs(self.assetPreviews) do
		if (IsValid(ghost)) then ghost:Remove() end
	end

	self.assetPreviews = {}
	if (!IsValid(self.ghost)) then return end

	for idx, data in ipairs(self.draft.decorations) do
		if (data.mode != "prop" and data.mode != "merge") then continue end

		local ghost = NewGhost(Asset(data))
		if (!IsValid(ghost)) then continue end

		ghost:SetSkin(data.skin or 0)
		ghost:SetModelScale(data.scale or 1, 0)
		ghost:SetMaterial(data.material or "")
		for _, group in ipairs(data.bodygroups or {}) do
			ghost:SetBodygroup(group.id, group.value)
		end

		if (data.color) then
			local color = data.color
			ghost:SetColor(Color(color.r, color.g, color.b, color.a))
			ghost:SetRenderMode(RENDERMODE_TRANSCOLOR)
		end
		if (data.mode == "merge") then
			ghost:SetParent(self.ghost)
			ghost:AddEffects(EF_BONEMERGE)
		end

		self.assetPreviews[idx] = ghost
	end
end

function PANEL:StopEffects()
	local effects = self.effects
	self.effects = nil
	if (!effects) then return end

	for _, item in ipairs(effects) do
		if (IsValid(item.channel)) then item.channel:Stop() end
		if (IsValid(item.particle)) then item.particle:StopEmissionAndDestroyImmediately() end
	end
end

function PANEL:StartSound(effects, item)
	local _, entry = SoundEntry(item.data)
	local path = Asset(item.data)
	if (path == "") then return end

	if (path:sub(1, 6) != "sound/") then path = "sound/"..path end
	if (path:find("..", 1, true) or !file.Exists(path, "GAME")) then return end

	local cfg = item.data.cfg or {}
	local gain = istable(entry) and entry.volume or 1
	local pitch = istable(entry) and entry.pitch or 100
	if (istable(gain)) then gain = gain[1] end
	if (istable(pitch)) then pitch = pitch[1] end
	item.spatial = cfg.spatial != "2d"
	sound.PlayFile(path, item.spatial and "3d mono noplay noblock" or "noplay noblock", function(channel)
		if (!IsValid(channel)) then return end

		if (ActiveEditor() != self or self.effects != effects or !self.playing or IsCinematicActive()) then
			channel:Stop()
			return
		end

		item.channel = channel
		channel:SetVolume(math.Clamp((cfg.volume or 1) * gain, 0, 1) * PREVIEW_VOLUME)
		channel:SetPlaybackRate(pitch / 100)
		local loop = cfg.loop != false and !(item.spatial and path:sub(-4):lower() == ".wav")
		channel:EnableLooping(loop)

		if (item.spatial) then
			local pos = self:AttachmentPose(item.data)
			channel:SetPos(pos)
		end

		channel:Play()
	end)
end

function PANEL:StartEffects()
	self:StopEffects()
	local effects = {}
	self.effects = effects

	for _, data in ipairs(self.draft.decorations) do
		if (data.cfg and data.cfg.enabled == false) then continue end

		local item = {data = data}
		if (data.mode == "sound") then
			effects[#effects + 1] = item
			self:StartSound(effects, item)
		elseif (data.mode == "particle" and IsValid(self.ghost)) then
			local asset = Asset(data)
			if (asset == "" or !asset:match("^[%w_.%-]+$")) then continue end

			PrecacheParticleSystem(asset)
			local particle = CreateParticleSystem(self.ghost, asset, PATTACH_CUSTOMORIGIN)
			if (!IsValid(particle)) then continue end

			particle:SetShouldDraw(false)
			particle:StartEmission()
			item.particle = particle
			local cfg = data.cfg or {}
			if (cfg.scaleCP and cfg.scaleCP > 0) then
				local scale = cfg.scale or 1
				item.scalePoint = Vector(scale, scale, scale)
			end

			effects[#effects + 1] = item
		end
	end

	self:MoveEffects()
end

function PANEL:MoveEffects()
	if (!self.effects) then return end

	for _, item in ipairs(self.effects) do
		local pos, ang = self:AttachmentPose(item.data)
		if (item.spatial and IsValid(item.channel)) then item.channel:SetPos(pos) end
		if (!IsValid(item.particle)) then continue end

		local cfg = item.data.cfg or {}
		local _, oriented = LocalToWorld(vector_origin, cfg.angles or angle_zero, pos, ang)
		local particle = item.particle
		particle:SetControlPoint(0, pos)
		particle:SetControlPointOrientation(0, oriented:Forward(), oriented:Right(), oriented:Up())
		particle:SetSortOrigin(pos)

		for id, point in pairs(cfg.controlPoints or {}) do
			if (point.mode == "offset") then
				local world = LocalToWorld(point.pos, angle_zero, pos, oriented)
				particle:SetControlPoint(id, world)
			elseif (point.mode == "pos") then
				particle:SetControlPoint(id, point.pos)
			end
		end

		if (item.scalePoint) then
			particle:SetControlPoint(cfg.scaleCP, item.scalePoint)
		end
	end
end

function PANEL:Pause()
	self.playing = false
	self:StopEffects()
end

function PANEL:TogglePreview(checkClearance)
	if (self.playing and self.checkingClearance == checkClearance) then
		self:Pause()
		return
	end

	local duration = self:Duration()
	if (duration <= 0 or !IsValid(self.ghost) or IsCinematicActive()) then return end

	if (self.previewTime >= duration or (checkClearance and !self.checkingClearance)) then
		self.previewTime = 0
	end

	self.checkingClearance = checkClearance
	self:BeginClearance()
	if (checkClearance and (!self.clearance or !self.clearance.pos)) then
		self:Pause()
		return
	end

	self.playing = true
	self:StartEffects()
end

function PANEL:AdvancePreview()
	local finish = self:Duration()
	local limit = finish
	if (self.checkingClearance) then
		local state = self.clearance
		if (!state) then return self:Pause() end
		if (!state.blocked and self.previewTime > state.elapsed) then return end

		limit = state.elapsed
		if (state.blocked) then
			finish = limit
		end
	end

	self.previewTime = math.min(limit, self.previewTime + RealFrameTime())
	if (self.previewTime >= finish) then self:Pause() end
end

function PANEL:DrawGhosts()
	if (!IsValid(self.ghost)) then return end
	if (!self.hasPlacement and #self.draft.track == 0) then return end

	if (self.checkingClearance and self.route and !self.scrubPreview) then
		local state = !self.guidesDirty and self.clearance
		if (!state or !state.pos) then return end
	end

	local pos, ang = self:Pose()
	self.ghost:SetPos(pos)
	self.ghost:SetAngles(ang)
	self.ghost:SetupBones()
	self.ghost:DrawModel()

	for idx, ghost in pairs(self.assetPreviews) do
		local data = self.draft.decorations[idx]
		if (!data or !IsValid(ghost)) then continue end

		if (data.mode != "merge") then
			local attachPos, attachAng = self:AttachmentPose(data)
			if (self.drag and self.drag.handle.key == "attachment" and self.drag.handle.index == idx) then
				attachPos = self:DragPosition(self.drag) or attachPos
			end

			ghost:SetPos(attachPos)
			ghost:SetAngles(attachAng)
		end

		ghost:SetupBones()
		ghost:DrawModel()
	end

	for _, item in ipairs(self.effects or {}) do
		if (IsValid(item.particle)) then item.particle:Render() end
	end
end

function PANEL:UpdateGuides()
	self.guides = {}
	self.guidesDirty = false
	local route = self.route
	if (route and route.length > 0) then
		local count = math.Clamp(math.ceil(route.length / GUIDE_STEP), 1, MAX_GUIDES)
		local previous = route:Sample(0)
		for index = 1, count do
			local distance = route.length * index / count
			local current = route:Sample(distance)
			self.guides[index] = {from = previous, to = current, distance = distance}
			previous = current
		end
	end

	self:BeginClearance()
	self:AdvanceClearance()
end

function PANEL:BeginClearance()
	self.clearance = nil
	self.hoverPreview = nil
	self.hasWarnings = false

	local route = self.route
	local duration, speed = self:Duration(), self.draft.speed
	if (!route or !self.hull or duration <= 0) then return end

	local interval = route:StepInterval(speed)
	local start, tangent = route:Sample(0)
	local resolved = EscortSettings().GetEscortPlacementPose(self, start)

	self.clearance = {
		pos = resolved,
		tangent = tangent,
		elapsed = 0,
		step = 0,
		interval = interval,
		stride = math.max(1, math.ceil(duration / interval / MAX_CLEARANCE_CHECKPOINTS)),
		poses = resolved and {resolved} or {},
		distance = 0,
		duration = duration,
		speed = speed,
		blocked = !resolved
	}
end

function PANEL:TraceEscortHull(startPos, endPos, filter, footprint)
	local trace = {
		start = startPos,
		endpos = endPos,
		mask = MASK_SOLID,
		filter = filter or self.traceFilter
	}
	if (!self.hull) then return util.TraceLine(trace) end

	trace.mins, trace.maxs = self.hull.mins, self.hull.maxs

	if (footprint) then
		trace.maxs = Vector(trace.maxs.x, trace.maxs.y, trace.mins.z)
	end

	return util.TraceHull(trace)
end

function PANEL:AdvanceClearance()
	local state = self.clearance
	if (!state or state.blocked or state.elapsed >= state.duration) then
		self.hasWarnings = state and state.blocked or false

		return
	end

	local route = self.route
	local move = EscortSettings().GetEscortMovePose

	for _ = 1, CLEARANCE_STEPS_PER_FRAME do
		local pos, tangent, elapsed = route:AdvanceHover(
			state.pos,
			state.elapsed,
			state.interval,
			state.speed,
			state.duration,
			move,
			self
		)
		if (!pos) then
			state.blocked = true
			break
		end

		state.pos, state.tangent, state.elapsed = pos, tangent, elapsed
		state.step = state.step + 1

		if (state.step % state.stride == 0) then
			state.poses[#state.poses + 1] = pos
		end

		if (state.elapsed >= state.duration) then break end
	end

	state.distance = route:DistanceAtTime(state.elapsed, state.speed)
	self.hasWarnings = state.blocked
end

function PANEL:VisualHoverPose(elapsed)
	local route, speed = self.route, self.draft.speed
	local cached = self.hoverPreview
	if (cached and cached.route == route and cached.hull == self.hull and cached.time == elapsed
		and cached.speed == speed and cached.frame == FrameNumber()) then
		return cached.pos, cached.tangent
	end

	local pos, tangent = route:Sample(route:DistanceAtTime(elapsed, speed))
	if (self.hull) then
		pos = EscortSettings().GetEscortPlacementPose(self, pos, SkipTraceEntity) or pos
	end

	self.hoverPreview = {
		route = route,
		hull = self.hull,
		time = elapsed,
		speed = speed,
		frame = FrameNumber(),
		pos = pos,
		tangent = tangent
	}

	return pos, tangent
end

function PANEL:PreviewTrackPose()
	local route = self.route
	local elapsed = self.scrubPreview or self.previewTime
	if (!self.checkingClearance or self.scrubPreview) then return self:VisualHoverPose(elapsed) end

	local state = !self.guidesDirty and self.clearance
	if (!state or !state.pos) then return route:Sample(0) end

	if (elapsed >= state.elapsed) then return state.pos, state.tangent end

	local spacing = state.interval * state.stride
	local index = math.min(math.floor(elapsed / spacing) + 1, #state.poses)
	local before = (index - 1) * spacing
	local after = math.min(before + spacing, state.elapsed)

	local blend = after > before and math.Clamp((elapsed - before) / (after - before), 0, 1) or 0
	local from, to = state.poses[index], state.poses[index + 1] or state.pos
	local _, tangent = route:Sample(route:DistanceAtTime(elapsed, state.speed))
	if (blend <= 0 or from == to) then return from, tangent end

	if (state.blendFrom != from or state.blendTo != to) then
		local trace = self:TraceEscortHull(from, to)
		state.blendClear = !trace.Hit and !trace.StartSolid and !trace.AllSolid
		state.blendFrom, state.blendTo = from, to
	end

	return state.blendClear and from + (to - from) * blend or from, tangent
end

local function DrawArrow(pos, tangent, tone)
	if (!tangent or tangent:LengthSqr() <= 0) then return end

	local flat = Vector(tangent.x, tangent.y, 0):GetNormalized()
	local tip = pos + GUIDE_LIFT
	local tail = tip - flat * ARROW_LENGTH
	local side = Vector(-flat.y, flat.x, 0) * (ARROW_LENGTH * 0.4)
	render.DrawLine(tip, tail + side, tone, true)
	render.DrawLine(tip, tail - side, tone, true)
end

function PANEL:DrawGuides()
	local colors = ix.gratua.colors
	if (!self.route) then
		for index = 2, #self.draft.track do
			local first = self.draft.track[index - 1].pos
			local last = self.draft.track[index].pos
			render.DrawLine(first + GUIDE_LIFT, last + GUIDE_LIFT, colors.amber, true)
		end

		return
	end

	local state = self.clearance
	for _, span in ipairs(self.guides or {}) do
		local tone = C.muted
		if (state and span.distance <= state.distance) then
			tone = colors.cyan
		elseif (state and state.blocked) then
			tone = colors.amber
		end

		render.DrawLine(span.from + GUIDE_LIFT, span.to + GUIDE_LIFT, tone, true)
	end

	local pos, tangent = self.route:Sample(0)
	DrawArrow(pos, tangent, colors.green)
	pos, tangent = self.route:Sample(self.route.length)
	DrawArrow(pos, tangent, colors.red)
end

function PANEL:ProjectHandles()
	local handles = self:HandlePoints()
	local drag = self.drag
	local preview = drag and self:DragPosition(drag)
	for _, handle in ipairs(handles) do
		local moving = preview and drag.handle.key == handle.key and drag.handle.index == handle.index
		local point = moving and preview or handle.pos
		handle.screen = point:ToScreen()
		handle.anchorScreen = handle.anchor and handle.anchor:ToScreen()
	end

	self.projectedHandles = handles
end

function PANEL:CanEdit()
	if (!self.draft or self.closed or self.switching or self.looking or !CanOpen(LocalPlayer())) then return false end
	if (IsCinematicActive()) then return false end
	if (self.pending and self.pending.op == "delete" and !self.expired) then return false end

	return self:IsVisible()
end

function PANEL:CanInteract()
	if (!self:CanEdit() or IsValid(self.modal) or (IsValid(self.menu) and self.menu:IsVisible())) then return false end
	if (!system.HasFocus() or gui.IsGameUIVisible() or gui.IsConsoleVisible()) then return false end

	return OwnsFocus(self, vgui.GetKeyboardFocus())
end

function PANEL:OwnsView()
	return self.draft and !self.closed and !self.switching and self:IsVisible() and CanOpen(LocalPlayer())
		and !IsCinematicActive() and !IsValid(self.modal) and !(IsValid(self.menu) and self.menu:IsVisible())
		and system.HasFocus() and !gui.IsGameUIVisible() and !gui.IsConsoleVisible()
		and OwnsFocus(self, vgui.GetKeyboardFocus())
end

function PANEL:BeginLook()
	self:CancelDrag()
	self.scrub:CancelDrag()
	local x, y = input.GetCursorPos()
	local centerX, centerY = self.world:LocalToScreen(
		math.floor(self.world:GetWide() * 0.5),
		math.floor(self.world:GetTall() * 0.5)
	)
	local angles = self.workAngles or (self.mapView and self.mapView.angles) or EyeAngles()
	self.workAngles = Angle(angles.p, angles.y, 0)
	self.looking = {x = x, y = y, centerX = centerX, centerY = centerY}
	self.world:MouseCapture(true)
	self.world:SetCursor("blank")
	input.SetCursorPos(centerX, centerY)
end

function PANEL:EndLook(restoreCursor)
	local look = self.looking
	if (!look) then return end

	self.looking = nil
	if (IsValid(self.world)) then
		self.world:MouseCapture(false)
		self.world:SetCursor("arrow")
	end

	if (restoreCursor) then input.SetCursorPos(look.x, look.y) end
end

function PANEL:UpdateLook()
	local down = input.IsKeyDown(KEY_LALT)
	local pressed = down and !self.altDown
	self.altDown = down
	if (!self:OwnsView()) then
		self:EndLook(false)
		return
	end

	if (!down) then
		self:EndLook(true)
		return
	end

	local capture = self.looking
	if (!capture) then
		local focus = vgui.GetKeyboardFocus()
		local typing = IsValid(focus) and (focus:GetClassName() == "TextEntry" or focus.ixEntryOwner != nil)
		if (pressed and !typing) then self:BeginLook() end
		return
	end

	local x, y = input.GetCursorPos()
	local dx, dy = x - capture.centerX, y - capture.centerY
	if (dx == 0 and dy == 0) then return end

	local angles = self.workAngles
	angles.p = math.Clamp(angles.p + dy * LOOK_SENSITIVITY, -LOOK_PITCH_LIMIT, LOOK_PITCH_LIMIT)
	angles.y = math.NormalizeAngle(angles.y - dx * LOOK_SENSITIVITY)
	input.SetCursorPos(capture.centerX, capture.centerY)
end

function PANEL:CursorInWorld()
	local x, y = self.world:ScreenToLocal(input.GetCursorPos())
	return self.world:IsVisible() and x >= 0 and x < self.world:GetWide() and y >= 0 and y < self.world:GetTall()
end

local function AddControlHandle(handles, index, key, control, anchor)
	handles[#handles + 1] = {
		key = key,
		index = index,
		pos = Vector(control.x, control.y, control.z),
		anchor = anchor,
		selected = true
	}
end

function PANEL:HandlePoints()
	local handles = {}
	local points = self.draft.track
	local selectedPoint = self.selectedPoint
	local selected = selectedPoint and points[selectedPoint]

	if (selected) then
		local incoming, outgoing = ix.meta.escortTrack:ResolveControls(points, selectedPoint)
		if (points[selectedPoint - 1]) then
			AddControlHandle(handles, selectedPoint, "inOffset", incoming, selected.pos)
		end

		if (points[selectedPoint + 1]) then
			AddControlHandle(handles, selectedPoint, "outOffset", outgoing, selected.pos)
		end
	end

	for index, knot in ipairs(points) do
		handles[#handles + 1] = {
			key = "point",
			index = index,
			pos = knot.pos,
			selected = selectedPoint == index
		}
	end

	for index, data in ipairs(self.draft.decorations) do
		if (!self.hasPlacement and #points == 0) then break end
		if (data.mode == "merge") then continue end

		local pos = self:AttachmentPose(data)
		handles[#handles + 1] = {
			key = "attachment",
			index = index,
			pos = pos,
			selected = self.selectedAttachment == index
		}
	end

	return handles
end

function PANEL:PaintHandles(w, h)
	if (!self.draft or self.closed or self.looking or IsCinematicActive()) then return end

	local size = S(6)
	local x0, y0 = self.world:LocalToScreen(0, 0)
	for _, handle in ipairs(self.projectedHandles or {}) do
		local pt = handle.screen
		local x, y = pt.x - x0, pt.y - y0
		if (!pt.visible or x < 0 or x >= w or y < 0 or y >= h) then continue end

		local tone = C.accent
		if (handle.anchor) then tone = C.warning end
		if (handle.key == "attachment") then tone = C.actor end
		if (handle.selected and handle.key == "point") then tone = C.text end

		local anchor = handle.anchorScreen
		if (anchor and anchor.visible) then
			surface.SetDrawColor(tone)
			surface.DrawLine(anchor.x - x0, anchor.y - y0, x, y)
		end

		surface.SetDrawColor(tone)
		local halfSize = handle.selected and size or size * 0.7
		surface.DrawOutlinedRect(x - halfSize, y - halfSize, halfSize * 2, halfSize * 2)
		local label = handle.key == "point" and tostring(handle.index)
			or handle.key == "attachment" and L(ATTACHMENTS[self.draft.decorations[handle.index].mode])
			or L(handle.key == "inOffset" and "questEscortEditorIn" or "questEscortEditorOut")
		local labelX = x + size * 1.5
		WS.Text(label, "heading", labelX, y, w - labelX, tone)
	end

	if (self.pickMode) then
		local phrase = self.pickMode == "capture" and "questEscortEditorPickProp" or "questEscortEditorPickWorld"
		local inset, height = S(CHROME.inset), S(CHROME.heading)
		WS.Rect(C.well, inset, inset, w - inset * 2, height)
		WS.Text(L(phrase), "heading", w * 0.5, inset + height * 0.5, w - inset * 4, C.accent, TEXT_ALIGN_CENTER)
	end
end

function PANEL:HitHandle(x, y)
	local best, distance
	local radius = S(PICK_RADIUS)
	local left, top = self.world:LocalToScreen(0, 0)
	local right, bottom = left + self.world:GetWide(), top + self.world:GetTall()
	for _, handle in ipairs(self.projectedHandles or {}) do
		local pt = handle.screen
		if (!pt.visible or pt.x < left or pt.x >= right or pt.y < top or pt.y >= bottom) then continue end

		local sqr = (pt.x - x) ^ 2 + (pt.y - y) ^ 2
		local nearer = !distance or sqr < distance or (sqr == distance and handle.selected and !best.selected)
		if (sqr <= radius * radius and nearer) then
			best = handle
			distance = sqr
		end
	end

	return best
end

local function TracePickLine(origin, target)
	return util.TraceLine({
		start = origin,
		endpos = target,
		mask = MASK_SOLID,
		filter = LocalPlayer()
	})
end

function PANEL:TraceMouse(x, y)
	local view = self.mapView
	local ray = self:WorldRay(x, y, view)
	local origin = view and view.origin or EyePos()

	return TracePickLine(origin, origin + ray * TRACE_DISTANCE), origin, ray
end

function PANEL:WorldRay(x, y, view)
	if (!view) then return gui.ScreenToVector(x, y) end

	return util.AimVector(view.angles, view.fov_unscaled or view.fov, x - view.x, y - view.y, view.width, view.height)
end

local function PickEmitter(ambient, trace, origin, ray)
	if (!ambient or !ambient.IsEmitter or !ambient.states) then return end

	local direction = ray:GetNormalized()
	local limit = EMITTER_PICK_RANGE
	if (trace.Hit) then limit = math.min(limit, (trace.HitPos - origin):Dot(direction)) end

	local best, bestAlong
	for _, state in pairs(ambient.states) do
		local entity = state.entity
		if (!ambient.IsEmitter(entity)) then continue end

		local center = entity:WorldSpaceCenter()
		local delta = center - origin
		local along = delta:Dot(direction)
		if (along <= 0 or along > limit or (bestAlong and along >= bestAlong)) then continue end
		if ((delta - direction * along):LengthSqr() > EMITTER_PICK_RADIUS ^ 2) then continue end

		local sight = TracePickLine(origin, center)
		if (sight.StartSolid or (sight.Hit and sight.Entity != entity)) then continue end
		best, bestAlong = entity, along
	end

	return best
end

local function PickCaptureEntity(trace, origin, ray)
	local ambient = ix.ambient
	local entity = trace.Entity
	if (trace.Hit and !trace.HitWorld and IsValid(entity)) then
		if (CAPTURE_PROPS[entity:GetClass()]) then return entity end
		if (ambient and ambient.IsEmitter and ambient.IsEmitter(entity)) then return entity end
	end

	return PickEmitter(ambient, trace, origin, ray)
end

function PANEL:AcceptPick(trace, origin, ray)
	if (trace.StartSolid) then return end

	if (self.pickMode == "capture") then
		local entity = PickCaptureEntity(trace, origin, ray)
		if (!IsValid(entity)) then return end

		local pos, ang = self:Pose()
		if (!self:Send("capture", {entity = entity:EntIndex(), pos = pos, ang = ang})) then return end
	elseif (self.pickMode == "point" or self.pickMode == "spawn") then
		local points = self.draft.track
		if (!trace.Hit or !trace.HitWorld or trace.HitSky) then return end
		if (self.pickMode == "spawn") then
			self.draft.pos = Copy(trace.HitPos)
			self.draft.ang = Angle(0, EyeAngles().y, 0)
			self.hasPlacement = true
			self:Change(false, true)
			self.pickMode = nil
			self:RefreshWorkspace()
			return
		end

		if (#points >= ix.meta.escortTrack.MAX_KNOTS) then return end

		local pos = trace.HitPos + FLOOR_CLEARANCE
		if (IsValid(self.ghost)) then
			local mins = self.ghost:GetModelBounds()
			pos = pos - Vector(0, 0, mins.z)
		end

		local index = (self.selectedPoint or #points) + 1
		table.insert(points, index, {pos = pos})
		self.selectedPoint = index
		self.selectedAttachment = nil
		self:Change(true, true)
	end

	self.pickMode = nil
	self:RefreshWorkspace()
end

function PANEL:PressWorld()
	if (self.drag) then return end

	local x, y = input.GetCursorPos()
	if (self.pickMode) then
		self:AcceptPick(self:TraceMouse(x, y))
		return
	end

	local handle = self:HitHandle(x, y)
	if (!handle) then return end

	self:Pause()
	if (handle.key == "attachment") then
		self.selectedAttachment = handle.index
		self.selectedPoint = nil
	else
		self.selectedPoint = handle.index
		self.selectedAttachment = nil
	end

	local view = self.mapView
	local origin = view and view.origin or EyePos()
	local ray = self:WorldRay(x, y, view)
	local normal = WORLD_UP
	local verticalDrag = input.IsKeyDown(KEY_LSHIFT) or input.IsKeyDown(KEY_RSHIFT)
	if (verticalDrag or math.abs(ray.z) < DRAG_PLANE_MIN_RAY_Z) then
		normal = (view and view.angles or EyeAngles()):Forward()
	end

	local hit = util.IntersectRayWithPlane(origin, ray, handle.pos, normal)
	if (hit and (hit - origin):Dot(ray) >= 0) then
		self.drag = {
			handle = handle,
			x = x,
			y = y,
			view = view,
			origin = origin,
			normal = normal,
			start = hit
		}
		if (handle.key == "attachment") then
			local pos, ang = self:Pose()
			self.dragPose = {pos = pos, ang = ang}
		end

		self.world:MouseCapture(true)
	end

	self:RefreshWorkspace()
end

function PANEL:DragPosition(drag)
	local x, y = input.GetCursorPos()
	local radius = ix.gratua.Scale(DRAG_THRESHOLD)
	if ((x - drag.x) ^ 2 + (y - drag.y) ^ 2 < radius * radius) then return end

	local ray = self:WorldRay(x, y, drag.view)
	local hit = util.IntersectRayWithPlane(drag.origin, ray, drag.handle.pos, drag.normal)
	if (hit and (hit - drag.origin):Dot(ray) >= 0) then return drag.handle.pos + (hit - drag.start) end
end

function PANEL:CancelDrag()
	if (!self.drag) then return end

	self.drag = nil
	self.dragPose = nil
	if (IsValid(self.world)) then self.world:MouseCapture(false) end
end

function PANEL:ReleaseWorld()
	local drag = self.drag
	if (!drag) then return end

	local canDrop = self:CanInteract() and self:CursorInWorld() and !input.IsKeyDown(KEY_LALT)
	local pos = canDrop and self:DragPosition(drag)
	local pose = self.dragPose
	self:CancelDrag()
	if (!pos) then return end

	local handle = drag.handle
	if (handle.key == "attachment") then
		local attachment = self.draft.decorations[handle.index]
		attachment.offset = WorldToLocal(pos, angle_zero, pose.pos, pose.ang)
		self:Change(false, false)
	else
		local knot = self.draft.track[handle.index]
		if (handle.key == "point") then
			knot.pos = pos
		else
			knot[handle.key] = pos - knot.pos
		end

		self:Change(true, false)
	end

	self:RefreshWorkspace()
end

function PANEL:MovePoint(step)
	local points = self.draft.track
	local current = self.selectedPoint
	local nextIndex = current and current + step
	if (!nextIndex or !points[nextIndex]) then return end

	points[current], points[nextIndex] = points[nextIndex], points[current]
	self.selectedPoint = nextIndex
	self:Change(true, false)
	self:RefreshWorkspace()
end

function PANEL:BeginPick(mode)
	self:CancelDrag()
	self.scrub:CancelDrag()
	self:Pause()
	self.pickMode = mode
end

function PANEL:Confirm(phrase, action)
	if (IsValid(self.modal)) then return end

	self:CancelDrag()
	self.scrub:CancelDrag()
	self:Pause()
	self.modal = ix.gratua.editor.Confirm(L(phrase), function()
		if (IsValid(self) and !self.closed) then
			self.modal = nil
			action()
		end
	end)
end

function PANEL:GuardDirty(action)
	if (self.dirty) then
		self:Confirm("questEscortEditorDiscard", action)
	else
		action()
	end
end

function PANEL:LockEditing(locked)
	if (locked) then
		self:CancelDrag()
		self.scrub:CancelDrag()
		self:Pause()
		self.pickMode = nil
	end

	for _, rail in ipairs({self.outliner, self.inspector}) do
		rail:SetMouseInputEnabled(!locked)
		rail:SetKeyboardInputEnabled(!locked)
	end
end

function PANEL:RequestClose()
	self:GuardDirty(function()
		self:Retire()
		self:Remove()
	end)
end

function PANEL:OnKeyCodePressed(key)
	if (key != KEY_ESCAPE or IsValid(self.modal) or IsCinematicActive()) then return end

	if (IsValid(self.menu) and self.menu:IsVisible()) then
		self.menu:Remove()
		self.menu = nil
	elseif (self.scrub.dragging) then
		self.scrub:CancelDrag()
	elseif (self.drag) then
		self:CancelDrag()
	elseif (self.pickMode) then
		self.pickMode = nil
	else
		self:RequestClose()
	end

	return true
end

function PANEL:Retire()
	if (self.closed) then return end
	self:EndLook(system.HasFocus() and !gui.IsGameUIVisible() and !gui.IsConsoleVisible())

	self.closed = true
	self:CancelDrag()
	if (IsValid(self.scrub)) then self.scrub:CancelDrag() end
	self:Pause()
	if (IsValid(self.modal)) then self.modal:Remove() end
	if (IsValid(self.menu)) then self.menu:Remove() end

	for _, ghost in pairs(self.assetPreviews) do
		if (IsValid(ghost)) then ghost:Remove() end
	end

	if (IsValid(self.ghost)) then self.ghost:Remove() end
	if (ix.quest.escortEditor == self) then ix.quest.escortEditor = nil end
end

function PANEL:OnRemove()
	self:Retire()
end

function PANEL:Send(op, payload)
	if (self.pending or self.closed or self.switching or self.expired) then return false end

	local id = NextRequest()
	self.pending = {
		id = id,
		op = op,
		revision = self.revision,
		tag = payload.tag,
		deadline = RealTime() + ACTION_TIMEOUT
	}

	if (op == "save") then
		self.pending.historyEntry = self.history[self.historyIndex]
		local removed = {}
		for _, attachment in ipairs(payload.decorations or {}) do
			if (attachment.removeSource and attachment.captureTicket) then
				removed[attachment.captureTicket] = true
			end
		end

		self.pending.removed = removed
	end
	self.status = "questEscortEditorPending"
	if (op == "delete") then self:LockEditing(true) end
	netstream.Start("ixEscortEditorAction", self.token, id, op, payload)

	return true
end

local function ForgetSources(draft, removed)
	for _, attachment in ipairs(draft.decorations) do
		if (!removed[attachment.captureTicket]) then continue end

		attachment.captureTicket = nil
		attachment.removeSource = nil
	end
end

local function AddTag(entries, tag)
	for _, entry in ipairs(entries) do
		if (entry == tag) then return end
	end

	entries[#entries + 1] = tag
	table.sort(entries)
end

function PANEL:ReceiveSave(receipt, result)
	self.selectedTag = receipt.tag or self.selectedTag
	if (self.selectedTag) then AddTag(self.entries, self.selectedTag) end

	if (self.revision == receipt.revision) then
		self:SetDraft(result)
		return
	end

	if (receipt.historyEntry) then self.savedEntry = receipt.historyEntry end

	if (receipt.removed) then
		ForgetSources(self.draft, receipt.removed)
		for _, entry in ipairs(self.history) do
			ForgetSources(entry.draft, receipt.removed)
		end
	end

	self.draft.tag = self.selectedTag or self.draft.tag
	self:RefreshWorkspace()
end

function PANEL:Receive(id, op, ok, result)
	local receipt = self.pending
	if (!receipt or id != receipt.id or op != receipt.op) then return end

	self.pending = nil
	self.expired = !ok and result == "questEscortEditorStale"
	if (op == "delete" and !self.switching) then self:LockEditing(false) end
	if (!ok) then
		self.status = isstring(result) and result or "questEscortEditorFailed"
		return
	end

	if (op == "capture" and istable(result) and #self.draft.decorations < MAX_ATTACHMENTS) then
		local attachments = self.draft.decorations
		attachments[#attachments + 1] = Copy(result)
		self.selectedAttachment = #attachments
		self.selectedPoint = nil
		self:Change(false, true)
		self:RefreshWorkspace()
	elseif ((op == "save" or op == "reset") and istable(result)) then
		self:ReceiveSave(receipt, result)
	elseif (op == "delete") then
		self.selectedTag = nil
		self.entries = Copy(result or {})
		if (self.revision == receipt.revision) then
			self:SetDraft()
		else
			self:RefreshWorkspace()
		end
	end

	self.status = "questEscortEditorDone"
end

requestOpen = function(target)
	if (!CanOpen(LocalPlayer())) then return end

	local editor = ActiveEditor()
	if (pendingOpen and pendingOpen.editor == editor) then
		if (RealTime() < pendingOpen.deadline) then return end

		FinishOpen(pendingOpen, "questEscortEditorFailed")
	end

	local function SendOpen()
		if (!CanOpen(LocalPlayer()) or editor != ActiveEditor()) then return end

		local receipt = {id = NextRequest(), deadline = RealTime() + OPEN_TIMEOUT, editor = editor}
		pendingOpen = receipt
		if (editor) then
			editor.switching = receipt
			editor.status = "questEscortEditorPending"
			editor:LockEditing(true)
		end

		for _, panel in ipairs({g_SpawnMenu or false, g_ContextMenu or false}) do
			if (IsValid(panel) and panel:IsVisible()) then panel:Close() end
		end

		netstream.Start("ixEscortEditorOpen", target or "", receipt.id)
	end

	if (editor) then
		if ((editor.pending and !editor.expired) or editor.switching or IsValid(editor.modal)) then return end

		editor:GuardDirty(SendOpen)
	else
		SendOpen()
	end
end

function PANEL:Browse(path, browser, setter)
	if (!browser or IsValid(self.modal)) then return end

	self:Pause()
	self:CancelDrag()
	self.scrub:CancelDrag()
	local draft = self.draft
	self.modal = browser(path, function(value)
		if (!IsValid(self) or self.closed or self.draft != draft) then return end

		self.modal = nil
		setter(value)
		self:RefreshWorkspace()
	end)
end

local function Stack(control, height, inset, gap)
	control:Dock(TOP)
	control:SetTall(S(height))
	control:DockMargin(inset and S(inset) or 0, 0, inset and S(inset) or 0, gap and S(gap) or 0)
	return control
end

function PANEL:StackCommand(parent, phrase, action, enabled)
	local button = self:Command(parent, phrase, action)
	if (enabled != nil) then button:SetEnabled(enabled) end
	return Stack(button, CHROME.row, CHROME.inset, CHROME.gap)
end

function PANEL:SelectRecord(point, attachment)
	self.selectedPoint, self.selectedAttachment = point, attachment
	self.projectedHandles = nil
	self:RefreshWorkspace()
end

function PANEL:UseRecord(point, attachment)
	self:CancelDrag()
	self.pickMode = nil
	if (WS.IsCompact(self:GetWide())) then self:ShowRail("inspector") end
	self:SelectRecord(point, attachment)
end

function PANEL:BuildOutliner()
	local parent = self.outlineScroll:GetCanvas()
	local draft = self.draft
	local function Row(caption, ink, selected, action)
		local row = WS.Row(parent, caption, nil, ink, function(control)
			if (IsValid(control) and !control:IsMarkedForDeletion() and self:CanInteract()) then action() end
		end)
		row.selected = selected
		row:SetTooltip(caption)
		return Stack(row, CHROME.row)
	end

	Row(L("questEscortEditorLoader"), C.actor, !self.selectedPoint and !self.selectedAttachment, function()
		self:UseRecord(nil, nil)
	end)
	WS.Section(parent, L("questEscortEditorRoute"))
	for index in ipairs(draft.track) do
		local endpoint = index == 1 and L("questEscortEditorStart")
			or index == #draft.track and L("questEscortEditorFinish") or nil
		local caption = L("questEscortEditorPoint", index)
		if (endpoint) then caption = caption.." · "..endpoint end
		Row(caption, C.accent, self.selectedPoint == index, function()
			self:UseRecord(index, nil)
		end)
	end

	if (#draft.track < ix.meta.escortTrack.MAX_KNOTS) then
		self:StackCommand(parent, "questEscortEditorAddPoint", function() self:BeginPick("point") end)
	end

	WS.Section(parent, L("questEscortEditorAttachments"))
	for index, data in ipairs(draft.decorations) do
		Row(L("questEscortEditorAttachment", index, L(ATTACHMENTS[data.mode])), C.cue,
			self.selectedAttachment == index, function() self:UseRecord(nil, index) end)
	end

	if (#draft.decorations < MAX_ATTACHMENTS) then
		self:StackCommand(parent, "questEscortEditorAddAttachment", function(button) self:AttachmentMenu(button) end)
		if (self.hasPlacement or #draft.track > 0) then
			self:StackCommand(parent, "questEscortEditorCapture", function() self:BeginPick("capture") end)
		end
	end

	if (#self.entries == 0) then return end

	WS.Section(parent, L("questEscortEditorSaved"))
	for _, tag in ipairs(self.entries) do
		Row(tag, nil, self.selectedTag == tag, function()
			if (tag != self.selectedTag or self.expired) then requestOpen(tag) end
		end)
	end
end

function PANEL:AttachmentMenu(button)
	self:CancelDrag()
	self.scrub:CancelDrag()
	self:Pause()
	self.pickMode = nil
	local draft = self.draft
	local menu = WS.Menu(false, self)
	self.menu = menu
	for _, mode in ipairs(ATTACHMENT_ORDER) do
		menu:AddOption(L(ATTACHMENTS[mode]), function()
			if (self.menu != menu or !self:CanEdit() or self.draft != draft) then return end
			local attachments = draft.decorations
			if (#attachments >= MAX_ATTACHMENTS) then return end

			self.menu = nil
			local data = {mode = mode, asset = "", offset = Copy(vector_origin), ang = Copy(angle_zero)}
			if (mode == "particle") then data.cfg = {effect = "", attach = "world", loop = true} end
			attachments[#attachments + 1] = data
			self.selectedAttachment, self.selectedPoint = #attachments, nil
			self:Change(false, true)
			self:UseRecord(nil, #attachments)
		end)
	end

	local x, y = button:LocalToScreen(0, button:GetTall())
	menu:Open(x, y)
end

function PANEL:InspectPoint(parent, index, point)
	local points = self.draft.track
	WS.Section(parent, L("questEscortEditorPoint", index))
	self:StackCommand(parent, "questEscortEditorEarlier", function() self:MovePoint(-1) end, index > 1)
	self:StackCommand(parent, "questEscortEditorLater", function() self:MovePoint(1) end, index < #points)
	self:StackCommand(parent, "questEscortEditorAutoHandles", function()
		point.inOffset, point.outOffset = nil, nil
		self:Change(true, false)
		self:RefreshWorkspace()
	end, point.inOffset != nil or point.outOffset != nil)
	self:StackCommand(parent, "questEscortEditorRemovePoint", function()
		table.remove(points, index)
		self.selectedPoint = #points > 0 and math.min(index, #points) or nil
		self:Change(true, true)
		self:RefreshWorkspace()
	end).ink = C.warning
end

local function FieldLabel(parent, phrase)
	Stack(WS.Label(parent, L(phrase), "body", C.muted), 21, CHROME.inset)
end

function PANEL:TextField(parent, phrase, value, setter)
	FieldLabel(parent, phrase)
	if (!setter) then
		Stack(WS.Label(parent, value), CHROME.row, CHROME.inset, CHROME.gap)
		return
	end

	local entry = WS.Entry(parent, value, L(phrase))
	entry:SetTooltip(L(phrase))
	local draft, generation = self.draft, self.propertyGeneration
	local function Commit(control)
		if (!self:CanEdit() or draft != self.draft or generation != self.propertyGeneration) then return end
		local text = string.Trim(control:GetText())
		if (text != value) then
			value = text
			setter(text)
		end
	end

	local loseFocus = entry.OnLoseFocus
	entry.OnEnter = Commit
	entry.OnLoseFocus = function(control)
		Commit(control)
		if (loseFocus) then loseFocus(control) end
	end
	Stack(entry, CHROME.row, CHROME.inset, CHROME.gap)
end

function PANEL:NumberField(parent, phrase, value, minimum, maximum, decimals, setter)
	FieldLabel(parent, phrase)
	local generation = self.propertyGeneration
	local slider = WS.Slider(parent, value, minimum, maximum, decimals, function(number)
		if (number == value) then return end
		value = number
		setter(number)
	end, nil, function()
		return generation == self.propertyGeneration and self:CanInteract()
	end)
	slider.entry:SetTooltip(L(phrase))
	Stack(slider, CHROME.row, CHROME.inset, CHROME.gap)
end

function PANEL:InspectAttachment(parent, index, data)
	local function SetAsset(path)
		path = string.Trim(path)
		if (path == Asset(data)) then return end
		if (data.mode == "sound") then
			data.cfg = data.cfg or {spatial = "3d", loop = true}
			local entries, existing = SoundEntry(data)
			if (isstring(existing)) then
				entries[1] = path
			elseif (existing) then
				existing.path = path
			else
				data.cfg.beds = {{path = path, volume = 1}}
			end
		elseif (data.mode == "particle" and data.cfg) then
			data.cfg.effect = path
		else
			data.asset = path
		end
		self:Change(false, true)
	end

	WS.Section(parent, L("questEscortEditorAttachment", index, L(ATTACHMENTS[data.mode])))
	self:TextField(parent, "questEscortEditorAsset", Asset(data), SetAsset)

	local cinematic = ix.cinematic or {}
	local ambient = ix.ambient or {}
	local browser = cinematic.ModelBrowser
	if (data.mode == "particle") then
		browser = (!IsValid(ambient.effectBrowser) and ambient.OpenParticleBrowser) or cinematic.ParticleBrowser
	elseif (data.mode == "sound") then
		browser = cinematic.SoundBrowser
	end

	if (browser) then
		self:StackCommand(parent, "questEscortEditorBrowse", function() self:Browse(Asset(data), browser, SetAsset) end)
	end

	if (data.mode != "merge") then
		for _, axis in ipairs(MATERIAL_AXES) do
			local phrase = "questEscortEditorAngle"..string.upper(axis)
			self:NumberField(parent, phrase, (data.ang or angle_zero)[axis], -180, 180, 1, function(value)
				data.ang = data.ang or Copy(angle_zero)
				data.ang[axis] = value
				self:Change(false, false)
			end)
		end
	end

	if (data.captureTicket) then
		local replace = self:StackCommand(parent, "questEscortEditorReplaceSource", function(control)
			data.removeSource = !data.removeSource
			control.selected = data.removeSource
			self:Change(false, false)
		end)
		replace.selected = data.removeSource == true
	end

	self:StackCommand(parent, "questEscortEditorRemoveAttachment", function()
		local attachments = self.draft.decorations
		table.remove(attachments, index)
		self.selectedAttachment = #attachments > 0 and math.min(index, #attachments) or nil
		self:Change(false, true)
		self:RefreshWorkspace()
	end).ink = C.warning
end

function PANEL:InspectLoader(parent)
	local draft = self.draft
	local settings = EscortSettings()
	WS.Section(parent, L("questEscortEditorLoader"))
	local function SetTag(value)
		draft.tag = value
		self:Change(false, false)
	end
	self:TextField(parent, "questEscortEditorTag", draft.tag, !self.selectedTag and SetTag or nil)

	local function SetModel(path)
		path = string.Trim(path)
		if (draft.model == path) then return end
		draft.model = path
		self:Change(false, true)
	end
	self:TextField(parent, "questEscortEditorModel", draft.model, SetModel)
	if (ix.cinematic and ix.cinematic.ModelBrowser) then
		self:StackCommand(parent, "questEscortEditorBrowse", function()
			self:Browse(draft.model, ix.cinematic.ModelBrowser, SetModel)
		end)
	end

	self:NumberField(parent, "questEscortEditorSpeed", draft.speed, settings.EscortMinSpeed,
		settings.EscortMaxSpeed, 1, function(speed)
			self:ChangeSpeed(speed)
		end)
	self:NumberField(parent, "questEscortEditorYaw", draft.yawOffset, -360, 360, 1, function(yaw)
		draft.yawOffset = yaw
		self:Change(false, false)
	end)

	if (#draft.track == 0) then
		self:StackCommand(parent, "questEscortEditorSpawn", function() self:BeginPick("spawn") end)
	end

	if (!self.selectedTag) then return end

	self:StackCommand(parent, "questEscortEditorReset", function()
		if (self.pending or self.expired) then return end
		self:GuardDirty(function() self:Send("reset", {}) end)
	end)
	self:StackCommand(parent, "questEscortEditorDelete", function()
		if (self.pending or self.expired) then return end
		self:Confirm("questEscortEditorConfirmDelete", function() self:Send("delete", {}) end)
	end).ink = C.warning
end

function PANEL:ChangeSpeed(speed)
	self.scrub:CancelDrag()
	self.draft.speed = speed
	self:Change(true, false)
end

function PANEL:SaveDraft()
	local draft = self.draft
	if (#draft.track == 1 or self.routeError) then
		self.status = self.routeError or "questEscortEditorNeedPoints"
		return
	end

	if (#draft.track == 0 and !self.hasPlacement) then
		self.status = "questEscortEditorNeedPlacement"
		return
	end

	local payload = Copy(draft)
	if (#draft.track == 0) then payload.track = nil end
	self:Send("save", payload)
end

local function RebuildScroll(scroll, build)
	local bar = scroll:GetVBar()
	local offset = bar:GetScroll()
	scroll:Clear()
	build()
	if (offset > 0) then
		scroll:InvalidateLayout(true)
		bar:SetScroll(offset)
	end
end

function PANEL:RefreshWorkspace()
	RebuildScroll(self.outlineScroll, function() self:BuildOutliner() end)
	self.propertyGeneration = (self.propertyGeneration or 0) + 1
	RebuildScroll(self.propertyScroll, function()
		local parent = self.propertyScroll:GetCanvas()
		local index = self.selectedPoint
		local point = self.draft.track[index]
		if (point) then
			self:InspectPoint(parent, index, point)
			return
		end

		index = self.selectedAttachment
		local attachment = self.draft.decorations[index]
		if (attachment) then
			self:InspectAttachment(parent, index, attachment)
		else
			self:InspectLoader(parent)
		end
	end)
	self:UpdateChrome()
end

function PANEL:UpdateChrome()
	local duration = self:Duration()
	local editable = self:CanEdit()
	local ready = duration > 0 and IsValid(self.ghost)

	self.saveButton:SetEnabled(editable and !self.pending and !self.expired)
	self.newButton:SetEnabled(editable and (!self.pending or self.expired))
	self.undoButton:SetEnabled(editable and self.historyIndex > 1)
	self.redoButton:SetEnabled(editable and self.historyIndex < #self.history)
	self.playButton:SetEnabled(editable and ready)
	self.clearanceButton:SetEnabled(editable and ready)

	local playing = self.playing and !self.checkingClearance
	local checking = self.playing and self.checkingClearance
	local playPhrase = playing and "questEscortEditorPauseShort" or "questEscortEditorPlayShort"
	local checkPhrase = checking and "questEscortEditorPauseShort" or "questEscortEditorCheckClearance"
	self:UpdateTransportButton(self.playButton, playPhrase)
	self:UpdateTransportButton(self.clearanceButton, checkPhrase)

	self.scrub:SetEnabled(editable and ready)
	self.scrub.entry:SetEnabled(editable and ready)
	if (!self.scrub.dragging and !self.scrub.entry:HasFocus()) then
		local percent = duration > 0 and self.previewTime / duration * PERCENT or 0
		if (self.scrub:GetValue() != math.Round(percent, 1)) then self.scrub:SetValue(percent) end
	end

	local caption = L("questEscortEditorPreviewTime", self.scrubPreview or self.previewTime, duration)
	self.timeLabel.caption = caption
	local status = self:StatusLine()
	if (status != self.footer.status) then
		self.footer.status = status
		self.footer:SetTooltip(status)
	end
end

function PANEL:UpdateTransportButton(button, phrase)
	local caption = L(phrase)
	if (button.caption == caption) then return end

	button.caption = caption
	button:SetTooltip(caption)
end

function PANEL:Think()
	if (!self.draft or self.closed) then return end
	if (!CanOpen(LocalPlayer())) then
		self:Retire()
		self:Remove()
		return
	end

	if (self:GetWide() != ScrW() or self:GetTall() != ScrH()) then self:SetSize(ScrW(), ScrH()) end

	local now = RealTime()
	if (self.switching and now >= self.switching.deadline) then
		FinishOpen(self.switching, "questEscortEditorFailed")
	end

	if (self.pending and !self.expired and now >= self.pending.deadline) then
		self.expired = true
		self.status = "questEscortEditorNoReply"
		if (self.pending.op == "delete" and !self.switching) then self:LockEditing(false) end
	end

	local hasFocus = system.HasFocus() and !gui.IsGameUIVisible() and !gui.IsConsoleVisible()
	self:UpdateLook()

	if (self.drag and !self:CanInteract()) then
		self:CancelDrag()
	end

	if (!hasFocus or IsCinematicActive()) then
		self:Pause()
	end

	if (self.scrub.dragging and !self:CanInteract()) then
		self.scrub:CancelDrag()
	end

	if (!self.drag and self.guidesDirty) then
		self:UpdateGuides()
	elseif (!self.drag) then
		self:AdvanceClearance()
	end

	if (self.playing) then
		self:AdvancePreview()
	end

	self:UpdateChrome()
	self:MoveEffects()
end

vgui.Register("ixEscortEditor", PANEL, "EditablePanel")

netstream.Hook("ixEscortEditorIntent", function()
	requestOpen()
end)

netstream.Hook("ixEscortEditorOpen", function(token, selectedTag, entries, definition, request)
	local receipt = pendingOpen
	if (!receipt or request != receipt.id or !CanOpen(LocalPlayer())) then return end

	local editor = ActiveEditor()
	if (editor != receipt.editor) then
		pendingOpen = nil
		return
	end

	if (RealTime() >= receipt.deadline or (editor and IsValid(editor.modal))) then
		FinishOpen(receipt, "questEscortEditorFailed")
		return
	end

	if (token == false) then
		FinishOpen(receipt, selectedTag)
		return
	end

	local panel = vgui.Create("ixEscortEditor")
	if (!IsValid(panel)) then
		FinishOpen(receipt, "questEscortEditorFailed")
		return
	end

	panel.token = token
	panel.selectedTag = selectedTag != "" and selectedTag or nil
	panel.entries = Copy(entries or {})
	panel:SetDraft(definition or nil)
	FinishOpen(receipt)
	if (editor) then
		editor:Retire()
		editor:Remove()
	end

	ix.quest.escortEditor = panel
	netstream.Start("ixEscortEditorAction", token, receipt.id, "accept")
end)

netstream.Hook("ixEscortEditorResult", function(token, id, op, ok, result)
	local editor = ActiveEditor()
	if (editor and editor.token == token) then editor:Receive(id, op, ok, result) end
end)

hook.Add("CalcView", "ixEscortEditor", function(client, origin, _, fov, znear, zfar)
	local editor = ActiveEditor()
	if (client != LocalPlayer() or !editor or !editor.workAngles or !editor:OwnsView()) then return end

	return {origin = origin, angles = editor.workAngles, fov = fov, znear = znear, zfar = zfar}
end)

local function IsPrimaryView(view)
	if (!view or view.ortho or view.offcenter) then return false end
	local id = view.viewid or view.id
	if (id != nil) then return id == (VIEW_MAIN or 0) end

	local playerView = render.GetViewSetup()
	return playerView and view.origin == playerView.origin and view.angles == playerView.angles
		and view.fov == playerView.fov and view.aspect == playerView.aspect
		and view.x == playerView.x and view.y == playerView.y
		and view.width == playerView.width and view.height == playerView.height
end

hook.Add("PostDrawTranslucentRenderables", "ixEscortEditor", function(depth, _, skybox3D)
	if (depth or skybox3D or render.GetRenderTarget() or IsCinematicActive()) then return end

	local editor = ActiveEditor()
	if (!editor or !editor.draft or !editor:IsVisible()) then return end
	local view = render.GetViewSetup(true)
	if (!IsPrimaryView(view)) then return end

	editor.mapView = view
	editor:ProjectHandles()
	editor:DrawGhosts()
	editor:DrawGuides()
end)

hook.Add("PopulateToolMenu", "ixEscortEditor", function()
	spawnmenu.AddToolMenuOption("Utilities", "Admin", "ixEscortEditor", L("questEscortEditor"), "", "", function(panel)
		if (!CanOpen(LocalPlayer())) then return end

		local button = vgui.Create("ixGratuaButton", panel)
		button:SetActiveText(L("questEscortEditor"))
		button:SetTall(ix.gratua.Scale(36))
		panel:AddItem(button)
		button.DoClick = function() requestOpen() end
	end)
end)

properties.Add("ixEscortEditor", {
	MenuLabel = "",
	MenuIcon = "icon16/lorry.png",
	Order = 911,
	Filter = function(self, entity, client)
		self.MenuLabel = L("questEscortEditor")
		return CanOpen(client) and IsValid(entity) and entity:GetClass() == CLASS
	end,
	Action = function(self, entity)
		if (self:Filter(entity, LocalPlayer())) then requestOpen(entity:EntIndex()) end
	end
})
