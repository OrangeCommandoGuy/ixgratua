local WS = ix.gratua.workspace
local C = WS.colors
local S = WS.Scale
local ANIM = ix.cinematic.anim
local PICKER, ORBIT = {}, {}
local KINDS = {
	model = {"cineWModels", "cineWSearchModels", C.actor},
	sequence = {"cineWChooseSequence", "cineWSearchSequences", C.actor},
	sound = {"cineWAssetSounds", "cineWAssetSearchSounds", C.cue}
}
local LAYOUT = {width = 880, height = 570, margin = 10, bar = 34, row = 26, button = 106, gap = 6, listShare = 0.43}
local CAMERA = {
	fov = 40,
	pitch = 12,
	yaw = 35,
	pitchMax = 85,
	sensitivity = 0.45,
	padding = 1.15,
	zoomStep = 1.18,
	zoomMin = 0.35,
	zoomMax = 4,
	minRadius = 4,
	nearPadding = 6,
	farMin = 4096
}
local SCRIM = Color(0, 0, 0, 145)
local MAX_PATH, MAX_RESULTS = 260, 160
local OVERLAY_Z = 1000
local SOUND_ROOT, SOUND_TIMEOUT, SOUND_VOLUME = "sound/", 6, 0.5
local SOUND_EXTENSIONS = {wav = true, mp3 = true, ogg = true}
local SCAN_BATCH, SCAN_REFRESH = 160, 0.25
local ERROR_MODEL = "models/error.mdl"
local soundScan, soundList = nil, {}
local soundReady = false

local function LocalPath(kind, value, relative)
	if (!isstring(value) or #value > MAX_PATH or value:find("[%c:<>|?*\"]")) then return end

	local path = string.Trim(value):gsub("\\", "/")
	if (path:sub(1, 1) == "/" or path:find("//", 1, true) or path:find("..", 1, true)
		or path:find("[. ]/") or path:find("/ ", 1, true)) then return end

	local lower = path:lower()
	if (kind == "model") then
		if (lower:match("^models/.+%.mdl$") and lower != ERROR_MODEL) then return path end
		return
	end

	if (!relative and lower:sub(1, #SOUND_ROOT) == SOUND_ROOT) then path = path:sub(#SOUND_ROOT + 1) end
	local ext = path:lower():match("[^/]+%.(%w+)$")
	if (ext and SOUND_EXTENSIONS[ext] and !path:find("^%p")) then return path end
end

local function BuildSoundList()
	local pending, seen = {SOUND_ROOT}, {}
	local budget = SCAN_BATCH
	local function Spend()
		budget = budget - 1
		if (budget == 0) then
			budget = SCAN_BATCH
			coroutine.yield()
		end
	end

	while (#pending > 0) do
		local directory = table.remove(pending)
		local files, folders = file.Find(directory.."*", "GAME")
		Spend()
		for _, name in ipairs(files or {}) do
			local path = LocalPath("sound", directory..name)
			local key = path and path:lower()
			if (key and !seen[key]) then
				soundList[#soundList + 1] = path
				seen[key] = true
			end
			Spend()
		end

		for _, name in ipairs(folders or {}) do
			if (name != "." and name != ".." and !name:find("[/\\:%c*?]") and #directory + #name < MAX_PATH) then
				pending[#pending + 1] = directory..name.."/"
			end
			Spend()
		end
	end

	table.sort(soundList)
end

local function AdvanceSoundScan()
	if (soundReady) then return end

	soundScan = soundScan or coroutine.create(BuildSoundList)
	local ok = coroutine.resume(soundScan)
	soundReady = !ok or coroutine.status(soundScan) == "dead"
	if (soundReady) then soundScan = nil end
end

local function IsWithin(panel, ancestor)
	while (IsValid(panel)) do
		if (panel == ancestor) then return true end
		panel = panel:GetParent()
	end

	return false
end

local function FooterButton(parent, key, action, tab)
	local button = WS.Button(parent, L(key), action)
	button:Dock(RIGHT)
	button:DockMargin(S(LAYOUT.gap), S(LAYOUT.gap), 0, S(LAYOUT.gap))
	button:SetWide(S(LAYOUT.button))
	button:SetTabPosition(tab)
	return button
end

function ORBIT:Init()
	self:SetMouseInputEnabled(true)
	self:SetKeyboardInputEnabled(true)
	self:SetCursor("sizeall")

	local model = vgui.Create("DModelPanel", self)
	model:SetMouseInputEnabled(false)
	model:SetKeyboardInputEnabled(false)
	model:SetFOV(CAMERA.fov)
	model.LayoutEntity = function(_, entity) self:Sample(entity) end
	self.model = model
end

function ORBIT:ClearModel()
	self:ReleaseOrbit()
	self.center, self.radius, self.sequence = nil, nil, nil
	if (!IsValid(self.model)) then return end

	local entity = self.model:GetEntity()
	if (IsValid(entity)) then entity:Remove() end
	self.model:SetEntity(nil)
end

function ORBIT:SetModel(path)
	self:ClearModel()
	self.model:SetModel(path)
	local entity = self.model:GetEntity()
	if (!IsValid(entity)) then return end

	local wanted = path:lower()
	local loaded = (entity:GetModel() or ""):lower()
	if (loaded != wanted and loaded != "" and loaded != ERROR_MODEL) then
		entity:SetModel(path)
		entity:SetModelName(path)
		loaded = (entity:GetModel() or ""):lower()
	end

	if (loaded != wanted) then
		self:ClearModel()
		return
	end

	local minimum, maximum = entity:GetModelBounds()
	local idle = entity:LookupSequence("idle")
	self.center = (minimum + maximum) * 0.5
	self.radius = math.max((maximum - minimum):Length() * 0.5, CAMERA.minRadius)
	if (entity:GetSequenceCount() > 0) then
		self:SetSequence(idle and idle >= 0 and idle or 0, false, 0, true)
	end
	self:Frame()

	return entity
end

function ORBIT:SetSequence(index, loops, phase, static)
	local entity = self.model:GetEntity()
	if (!IsValid(entity)) then return end

	self.sequence = index
	self.started, self.phase = RealTime(), phase or 0
	self.lastCycle = nil
	if (index == nil) then return end

	local duration, _, driven = ANIM.Timing(entity, index)
	self.duration, self.loops, self.driven = duration, loops, driven or static
	entity:ResetSequence(index)
	entity:SetPlaybackRate(0)
	self:Sample(entity)
end

function ORBIT:Sample(entity)
	if (self.sequence == nil) then return end

	local elapsed = self.driven and 0 or RealTime() - self.started
	local cycle = ANIM.CycleAt(self.duration, elapsed, 1, self.loops, self.phase)
	if (cycle == self.lastCycle) then return end

	self.lastCycle = cycle
	entity:SetCycle(cycle)
	entity:InvalidateBoneCache()
end

function ORBIT:Frame()
	if (!self.center) then return end

	self.pitch, self.yaw, self.zoom = CAMERA.pitch, CAMERA.yaw, 1
	self:UpdateCamera()
end

function ORBIT:UpdateCamera()
	if (!self.center) then return end

	local w, h = math.max(self.viewWidth or self:GetWide(), 1), math.max(self.viewHeight or self:GetTall(), 1)
	local aperture = math.tan(math.rad(CAMERA.fov * 0.5)) * math.min(1, h / w, w / h)
	local fit = self.radius * CAMERA.padding / math.sin(math.atan(aperture))
	local distance = math.max(fit * self.zoom, self.radius + CAMERA.nearPadding)
	local direction = Angle(-self.pitch, self.yaw, 0):Forward()
	self.model:SetLookAt(self.center)
	self.model:SetCamPos(self.center + direction * distance)
	self.model.FarZ = math.max(CAMERA.farMin, distance + self.radius * 2)
end

function ORBIT:PerformLayout(w, h)
	self.model:SetSize(w, h)
	self.viewWidth, self.viewHeight = w, h
	self:UpdateCamera()
end

function ORBIT:Paint(w, h)
	WS.Rect(C.well, 0, 0, w, h)
end

function ORBIT:OnMousePressed(code)
	if (code != MOUSE_LEFT or !self.center or !self.browser:CanInteract()) then return end

	self:RequestFocus()
	self.dragX, self.dragY = self:CursorPos()
	self:MouseCapture(true)
end

function ORBIT:ReleaseOrbit()
	if (self.dragX == nil) then return end

	self.dragX, self.dragY = nil, nil
	self:MouseCapture(false)
end

function ORBIT:OnMouseReleased(code)
	if (code == MOUSE_LEFT) then self:ReleaseOrbit() end
end

function ORBIT:OnFocusChanged(gained)
	if (!gained) then self:ReleaseOrbit() end
end

function ORBIT:OnMouseWheeled(delta)
	if (!self.center or !self.browser:CanInteract()) then return end

	self.zoom = math.Clamp(self.zoom / CAMERA.zoomStep ^ delta, CAMERA.zoomMin, CAMERA.zoomMax)
	self:UpdateCamera()
	return true
end

function ORBIT:Think()
	if (self.dragX == nil) then return end
	if (!self.browser:CanInteract() or !input.IsMouseDown(MOUSE_LEFT)) then
		self:ReleaseOrbit()
		return
	end

	local x, y = self:CursorPos()
	if (x == self.dragX and y == self.dragY) then return end

	self.yaw = (self.yaw - (x - self.dragX) * CAMERA.sensitivity) % 360
	self.pitch = math.Clamp(self.pitch + (y - self.dragY) * CAMERA.sensitivity, -CAMERA.pitchMax, CAMERA.pitchMax)
	self.dragX, self.dragY = x, y
	self:UpdateCamera()
end

function PICKER:Init()
	self:SetMouseInputEnabled(true)
	self:SetKeyboardInputEnabled(true)
	self:SetFocusTopLevel(true)
	self:SetZPos(OVERLAY_Z)
	self.escapeDown = input.IsKeyDown(KEY_ESCAPE)
	self.frameDown = input.IsKeyDown(KEY_F)
end

function PICKER:OnMousePressed()
	self:RequestFocus()
end

function PICKER:Build()
	local spec = KINDS[self.kind]
	self.window = WS.Fill(vgui.Create("EditablePanel", self), C.panel)
	self.window:DockPadding(S(LAYOUT.margin), 0, S(LAYOUT.margin), 0)

	local header = vgui.Create("EditablePanel", self.window)
	header:Dock(TOP)
	header:SetTall(S(LAYOUT.bar))
	WS.Heading(header, L(self.options.titleKey or spec[1]))

	local footer = vgui.Create("EditablePanel", self.window)
	footer:Dock(BOTTOM)
	footer:SetTall(S(LAYOUT.bar))
	self.accept = FooterButton(footer, "cineWAssetUse", function() self:Confirm() end, 5)
	self.accept.primary = true
	FooterButton(footer, "cineWCancel", function() self.editor:CloseAssetBrowser() end, 4)

	self.body = vgui.Create("EditablePanel", self.window)
	self.body:Dock(FILL)
	self.left = vgui.Create("EditablePanel", self.body)
	self.right = WS.Fill(vgui.Create("EditablePanel", self.body), C.well)
	self.body.PerformLayout = function(_, w, h)
		local listWidth = math.floor(w * LAYOUT.listShare)
		local rightX = listWidth + S(LAYOUT.gap)
		self.left:SetSize(listWidth, h)
		self.right:SetPos(rightX, 0)
		self.right:SetSize(math.max(0, w - rightX), h)
	end

	self.search = WS.Entry(self.left, "", L(spec[2]))
	self.search:Dock(TOP)
	self.search:DockMargin(0, S(LAYOUT.gap), 0, S(LAYOUT.gap))
	self.search:SetTall(S(LAYOUT.row))
	self.search:SetUpdateOnType(true)
	self.search:SetTabPosition(1)
	self.search:SetTooltip(L("cineWAssetSearchHint"))
	self.search.OnValueChange = function() self:Populate(true) end
	self.search.OnEnter = function(entry) self:Select(entry:GetText()) end
	self.results = WS.Label(self.left, "", "body", C.muted)
	self.results:Dock(BOTTOM)
	self.results:SetTall(S(LAYOUT.row))
	self.list = vgui.Create("DScrollPanel", self.left)
	self.list:Dock(FILL)

	self:BuildPreview()
end

function PICKER:BuildPreview()
	local info = WS.Fill(vgui.Create("EditablePanel", self.right), C.bar)
	info:Dock(TOP)
	info:SetTall(S(LAYOUT.bar))
	self.detail = WS.Label(info, "", "body")
	self.detail:Dock(FILL)
	self.detail:DockMargin(S(LAYOUT.margin), 0, S(LAYOUT.margin), 0)

	local controls = WS.Fill(vgui.Create("EditablePanel", self.right), C.bar)
	controls:Dock(BOTTOM)
	controls:DockPadding(S(LAYOUT.margin), 0, S(LAYOUT.gap), 0)
	controls:SetTall(S(LAYOUT.bar))
	if (self.kind == "sound") then
		self.stop = FooterButton(controls, "cineWAssetStop", function() self:StopSound() end, 3)
		self.play = FooterButton(controls, "cineWAssetPlay", function() self:PlaySound() end, 2)
		self.notice = WS.Label(self.right, "", "body", C.muted)
		self.notice:Dock(TOP)
		self.notice:DockMargin(S(LAYOUT.margin), S(LAYOUT.gap), S(LAYOUT.margin), 0)
		self.notice:SetTall(S(LAYOUT.row))
		return
	end

	self.frame = FooterButton(controls, "cineWAssetFrame", function()
		if (self:CanInteract()) then self.orbit:Frame() end
	end, 2)
	self.frame:SetTooltip(L("cineWAssetOrbitHint"))
	self.notice = WS.Label(self.right, "", "body", C.muted)
	self.notice:Dock(BOTTOM)
	self.notice:DockMargin(S(LAYOUT.margin), 0, S(LAYOUT.margin), 0)
	self.notice:SetTall(S(LAYOUT.row))
	self.orbit = vgui.Create("ixCineAssetOrbit", self.right)
	self.orbit.browser = self
	self.orbit:SetTooltip(L("cineWAssetOrbitHint"))
	self.orbit:Dock(FILL)
end

function PICKER:PerformLayout(w, h)
	if (!IsValid(self.window)) then return end

	local margin = S(LAYOUT.margin) * 2
	local width, height = math.min(S(LAYOUT.width), w - margin), math.min(S(LAYOUT.height), h - margin)
	self.window:SetSize(math.max(0, width), math.max(0, height))
	self.window:Center()
end

function PICKER:Paint(w, h)
	WS.Rect(SCRIM, 0, 0, w, h)
end

function PICKER:CanInteract()
	if (self.disposed or !IsValid(self.editor) or self.editor.assetBrowser != self
		or !system.HasFocus() or gui.IsGameUIVisible() or gui.IsConsoleVisible()) then return false end

	local panel = self
	while (IsValid(panel)) do
		if (!panel:IsVisible() or !panel:IsEnabled()) then return false end
		panel = panel:GetParent()
	end

	return true
end

function PICKER:SequenceCatalogue()
	local path = self:MountedPath("model", self.options.model)
	local entity = path and self.orbit:SetModel(path) or nil
	self.optionsList = {}
	self.sequences = {}
	if (!IsValid(entity)) then return end

	for index = 0, entity:GetSequenceCount() - 1 do
		local name = entity:GetSequenceName(index)
		if (name and name != "" and !self.sequences[name]) then
			self.optionsList[#self.optionsList + 1] = name
			self.sequences[name] = index
		end
	end

	table.sort(self.optionsList)
end

function PICKER:MountedPath(kind, value, relative)
	local path = LocalPath(kind, value, relative)
	if (!path) then return end
	if (kind == "sound" and self.options.filterPath and !self.options.filterPath(path)) then return end

	local full = kind == "sound" and SOUND_ROOT..path or path
	if (!file.Exists(full, "GAME") or file.IsDir(full, "GAME")) then return end

	return path
end

function PICKER:Configure(kind, options)
	self.kind, self.options = kind, options
	self:Build()
	if (kind == "sequence") then self:SequenceCatalogue() end

	local initial = options.current
	if (kind == "sequence" and initial == nil and options.automatic) then initial = "" end
	self:UpdatePreview()
	if (initial != nil and (initial != "" or kind == "sequence")) then
		local relative = kind == "sound" and self:MountedPath(kind, initial, true) != nil
		self:Select(initial, relative)
	end

	if (kind == "sound") then AdvanceSoundScan() end
	self:RefreshCatalogue()
	hook.Add("Think", self, function() self:PollPreview() end)
	self.search:RequestFocus()
end

function PICKER:SelectSequence(name)
	local entity = self.orbit.model:GetEntity()
	if (!IsValid(entity)) then return end

	if (name == "" and self.options.automatic and #self.optionsList > 0) then
		local defaults = ANIM.DefaultSequence(entity, self.options.sceneID, {
			id = self.options.objectID,
			kind = "actor"
		})
		self.orbit:SetSequence(defaults.index, defaults.loops, defaults.phase, defaults.driven)
		return name
	end

	local index = self.sequences[name]
	if (index == nil) then return end

	self.orbit:SetSequence(index, true)
	return name
end

function PICKER:Select(value, relative)
	if (!isstring(value) or !self:CanInteract()) then return end

	if (!IsWithin(vgui.GetKeyboardFocus(), self)) then self.search:RequestFocus() end
	if (self.kind == "sound") then self:StopSound() end

	local nextValue
	if (self.kind == "sequence") then
		nextValue = self:SelectSequence(value)
		if (nextValue == nil and self.orbit.sequence != nil) then self.orbit:SetSequence(0, false, 0, true) end
	else
		nextValue = self:MountedPath(self.kind, value, relative)
		if (self.kind == "model") then
			if (nextValue) then
				local entity = self.orbit.model:GetEntity()
				if ((nextValue != self.selected or !IsValid(entity)) and !IsValid(self.orbit:SetModel(nextValue))) then
					nextValue = nil
				end
			else
				self.orbit:ClearModel()
			end
		end
	end

	self.selected = nextValue
	self:UpdatePreview(nextValue == nil and "cineWAssetUnavailable" or nil)
	return nextValue
end

function PICKER:UpdatePreview(status)
	local value = self.selected
	local model = self.orbit and IsValid(self.orbit.model:GetEntity())
	local detail = value == "" and L("cineWAutomatic") or value
	self.detail.caption = detail or L("cineWAssetNothingSelected")
	self.right:SetTooltip(detail or "")
	self.accept:SetEnabled(value != nil)

	if (self.kind == "sound") then
		local active = self.pending != nil or IsValid(self.channel)
		self.play:SetEnabled(value != nil and !active)
		self.stop:SetEnabled(active)
	else
		self.frame:SetEnabled(model)
	end

	status = status or (self.kind == "sound" and "cineWAssetSoundHint")
		or (self.kind == "sequence" and !model and "cineWNeedsModel")
		or (self.kind != "sound" and "cineWAssetOrbitHint")
	self.notice.caption = status and L(status) or ""
	self.notice:SetVisible(status != nil)
	self.notice:SetTooltip(self.notice.caption)
end

function PICKER:RefreshCatalogue()
	local values, ready
	if (self.kind == "model") then
		values, ready = ix.cinematic.ScanModels()
	elseif (self.kind == "sound") then
		values, ready = soundList, soundReady
	else
		values, ready = self.optionsList, true
	end

	if (values != self.optionsList or #values != self.listSize or ready != self.listReady) then
		self.optionsList, self.listSize, self.listReady = values, #values, ready
		self:Populate(false)
	end

	self.refreshAt = !ready and RealTime() + SCAN_REFRESH or nil
end

function PICKER:AddResult(canvas, value, caption)
	local row = WS.Row(canvas, caption, nil, KINDS[self.kind][3], function() self:Select(value, true) end)
	row:Dock(TOP)
	row:SetTall(S(LAYOUT.row))
	row:SetTooltip(value != "" and value or caption)
	row.Think = function(control) control.selected = self.selected == value end
end

function PICKER:Populate(resetScroll)
	if (!self.optionsList) then return end

	local scrollbar = self.list:GetVBar()
	local scroll = resetScroll and 0 or scrollbar:GetScroll()
	self.list:Clear()
	local canvas = self.list:GetCanvas()
	local query = string.Trim(self.search:GetText()):lower()
	local count, overflow = 0, false
	if (self.kind == "sequence" and self.options.automatic and query == "" and #self.optionsList > 0) then
		self:AddResult(canvas, "", L("cineWAutomatic"))
		count = 1
	end

	for _, value in ipairs(self.optionsList) do
		if (!value:lower():find(query, 1, true)) then continue end
		if (self.kind == "sound" and self.options.filterPath and !self.options.filterPath(value)) then continue end
		if (count >= MAX_RESULTS) then
			overflow = true
			break
		end

		local caption = self.kind == "sequence" and value or (value:match("[^/]+$") or value)
		self:AddResult(canvas, value, caption)
		count = count + 1
	end

	local status = !self.listReady and "cineWAssetScanning" or (count == 0 and "cineWNoMatches")
		or (overflow and "cineWAssetResultLimit") or "cineWAssetResults"
	self.results.caption = L(status, count)
	self.list:InvalidateLayout(true)
	scrollbar:SetScroll(scroll)
end

local function FinishSound(request, channel)
	local owner = request.owner
	request.owner = nil
	if (!IsValid(owner) or owner.pending != request) then
		if (IsValid(channel)) then channel:Stop() end
		return
	end

	owner.pending = nil
	if (!owner:CanInteract() or !IsWithin(vgui.GetKeyboardFocus(), owner)) then
		if (IsValid(channel)) then channel:Stop() end
		owner:UpdatePreview()
		return
	end

	if (!IsValid(channel) or RealTime() >= request.expires) then
		if (IsValid(channel)) then channel:Stop() end
		owner:UpdatePreview("cineWAssetSoundFailed")
		return
	end

	owner.channel = channel
	channel:SetVolume(SOUND_VOLUME)
	channel:Play()
	owner:UpdatePreview("cineWAssetSoundPlaying")
end

function PICKER:PlaySound()
	if (!self:CanInteract() or !self.selected or self.pending or IsValid(self.channel)) then return end

	local value = self:MountedPath("sound", self.selected, true)
	if (!value) then
		self.selected = nil
		self:UpdatePreview("cineWAssetUnavailable")
		return
	end

	if (!IsWithin(vgui.GetKeyboardFocus(), self)) then self.search:RequestFocus() end

	local request = {owner = self, expires = RealTime() + SOUND_TIMEOUT}
	self.pending = request
	self:UpdatePreview("cineWAssetLoadingSound")
	sound.PlayFile(SOUND_ROOT..value, "noplay", function(channel) FinishSound(request, channel) end)
end

function PICKER:StopSound(status)
	local channel = self.channel
	if (self.pending) then self.pending.owner = nil end

	self.pending, self.channel = nil, nil
	if (IsValid(channel)) then channel:Stop() end
	if (!self.disposed) then self:UpdatePreview(status) end
end

function PICKER:PollSound()
	if (!self.pending and !self.channel) then return end
	if (!self:CanInteract() or !IsWithin(vgui.GetKeyboardFocus(), self)) then
		self:StopSound()
	elseif (self.pending and RealTime() >= self.pending.expires) then
		self:StopSound("cineWAssetSoundFailed")
	elseif (self.channel and (!IsValid(self.channel) or self.channel:GetState() == GMOD_CHANNEL_STOPPED)) then
		self:StopSound()
	end
end

function PICKER:PollPreview()
	if (self.kind == "sound") then
		self:PollSound()
	elseif (IsValid(self.orbit) and self.orbit.dragX != nil
		and (!self:CanInteract() or !IsWithin(vgui.GetKeyboardFocus(), self))) then
		self.orbit:ReleaseOrbit()
	end
end

function PICKER:Confirm()
	if (!self:CanInteract() or self.selected == nil) then return end

	local value, callback = self.selected, self.options.onConfirm
	if (self.kind == "sequence") then
		if (!IsValid(self.orbit.model:GetEntity())) then return end
	elseif (!self:MountedPath(self.kind, value, true)) then
		self:Select(value, true)
		return
	elseif (self.kind == "model" and !IsValid(self.orbit.model:GetEntity())) then
		self:Select(value, true)
		return
	end

	self.editor:CloseAssetBrowser()
	if (callback) then callback(value) end
end

function PICKER:Think()
	local escape, frame = input.IsKeyDown(KEY_ESCAPE), input.IsKeyDown(KEY_F)
	local cancel, reframe = escape and !self.escapeDown, frame and !self.frameDown
	self.escapeDown, self.frameDown = escape, frame

	local focus = vgui.GetKeyboardFocus()
	local active = self:CanInteract() and IsWithin(focus, self)
	if (!active) then
		if (IsValid(self.orbit)) then self.orbit:ReleaseOrbit() end
		return
	end

	if (cancel) then
		self.editor:CloseAssetBrowser()
		return
	end

	if (reframe and IsValid(self.orbit) and !focus.ixWorkspaceText) then self.orbit:Frame() end
	if (self.kind == "sound") then AdvanceSoundScan() end
	if (self.refreshAt and RealTime() >= self.refreshAt) then self:RefreshCatalogue() end
end

function PICKER:Dispose()
	if (self.disposed) then return end

	self.disposed = true
	hook.Remove("Think", self)
	if (self.kind == "sound") then self:StopSound() end

	if (IsValid(self.orbit)) then self.orbit:ClearModel() end
	if (IsValid(self.editor) and self.editor.assetBrowser == self) then self.editor.assetBrowser = nil end
end

function PICKER:OnRemove()
	self:Dispose()
end

vgui.Register("ixCineAssetOrbit", ORBIT, "EditablePanel")
vgui.Register("ixCineWorkspaceAssets", PICKER, "EditablePanel")

function ix.cinematic.workspace.methods:CloseAssetBrowser()
	local picker = self.assetBrowser
	self.assetBrowser = nil
	if (!IsValid(picker)) then return end

	picker:Dispose()
	picker:Remove()
	if (self.keys) then
		self.keys[KEY_ESCAPE] = input.IsKeyDown(KEY_ESCAPE)
		self.keys[KEY_F] = input.IsKeyDown(KEY_F)
	end
	self:RequestFocus()
end

function ix.cinematic.workspace.methods:OpenAssetBrowser(kind, options)
	if (!KINDS[kind] or IsValid(self.modal)) then return end

	self:CloseAssetBrowser()
	self.viewport:ReleaseLook()
	self.lanes:CancelDrag()
	if (self.CancelGizmo) then self:CancelGizmo() end
	if (self.CancelPosePreview) then self:CancelPosePreview() end
	if (IsValid(self.curves)) then self.curves:CancelDrag() end
	local picker = vgui.Create("ixCineWorkspaceAssets", self)
	self.assetBrowser, picker.editor = picker, self
	picker:Dock(FILL)
	picker:Configure(kind, options or {})

	return picker
end
