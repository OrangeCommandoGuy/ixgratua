local WS = ix.gratua.workspace
local C = WS.colors
local S = WS.Scale
local TL = ix.cinematic.timeline
local EVENT = ix.cinematic.event
local PICKER = {}
local SCRIM = Color(0, 0, 0, 145)
local OVERLAY_Z = 1000
local LAYOUT = {width = 528, height = 422, gap = 8, header = 32, footer = 38, row = 27, button = 144}
local MAX_CHANNEL = 255
local CHANNELS = {{"r", "cineWRed"}, {"g", "cineWGreen"}, {"b", "cineWBlue"}}

local function ActionPhrase(id, prefix, key, fallback)
	if (key) then return L(key) end
	if (!id:match("^[a-z][a-z0-9_]*$")) then return fallback end

	local phrase = prefix..id
	local text = L(phrase)
	return text != phrase and text or fallback
end

function ix.cinematic.workspace.ActionName(id)
	local action = EVENT.Action(id)
	if (!action) then return id end

	return ActionPhrase(id, "cineActionName_", action.nameKey, action.name or id)
end

local function Catalog()
	local options = {}
	for _, id in ipairs(EVENT.List()) do
		if (!EVENT.IsKnown(id)) then continue end

		local action = EVENT.Action(id)
		local label = ix.cinematic.workspace.ActionName(id)
		local description = ActionPhrase(id, "cineActionDescription_", action.descriptionKey, action.description)
		options[#options + 1] = {
			id = id,
			sort = label:utf8lower(),
			caption = label == id and id or label.."  ·  "..id,
			description = description or ""
		}
	end

	table.sort(options, function(a, b)
		if (a.sort == b.sort) then return a.id < b.id end

		return a.sort < b.sort
	end)

	return options
end

local function FooterButton(parent, phrase, action, tab)
	local button = WS.Button(parent, L(phrase), action)
	button:Dock(RIGHT)
	button:DockMargin(S(LAYOUT.gap), S(LAYOUT.gap), 0, S(LAYOUT.gap))
	button:SetWide(S(LAYOUT.button))
	button:SetTabPosition(tab)

	return button
end

function PICKER:Init()
	self:SetMouseInputEnabled(true)
	self:SetKeyboardInputEnabled(true)
	self:SetFocusTopLevel(true)
	self:SetZPos(OVERLAY_Z)
	self.escapeDown = input.IsKeyDown(KEY_ESCAPE)
end

function PICKER:Build(replacing)
	local gap = S(LAYOUT.gap)
	local window = WS.Fill(vgui.Create("EditablePanel", self), C.panel)
	window:DockPadding(gap, 0, gap, 0)
	self.window = window

	local header = vgui.Create("EditablePanel", window)
	header:Dock(TOP)
	header:SetTall(S(LAYOUT.header))
	WS.Heading(header, L("cineActionBrowser"))

	self.search = WS.Entry(window, "", L("cineWSearchActions"))
	self.search:Dock(TOP)
	self.search:DockMargin(0, 0, 0, gap)
	self.search:SetTall(S(LAYOUT.row))
	self.search:SetUpdateOnType(true)
	self.search:SetTabPosition(1)
	self.search.OnValueChange = function() self:Populate() end
	self.search.OnEnter = function()
		self:Confirm(self.selected or self.onlyMatch)
		if (IsValid(self)) then self.search:RequestFocus() end
	end

	local footer = vgui.Create("EditablePanel", window)
	footer:Dock(BOTTOM)
	footer:SetTall(S(LAYOUT.footer))
	self.accept = FooterButton(footer, replacing and "cineWChangeAction" or "cineWAddEvent", function()
		self:Confirm(self.selected or self.onlyMatch)
	end, 3)
	self.accept.primary = true
	FooterButton(footer, "cineWCancelAction", function() self:Cancel() end, 2)

	self.list = vgui.Create("DScrollPanel", window)
	self.list:Dock(FILL)
end

function PICKER:PerformLayout(w, h)
	if (!IsValid(self.window)) then return end

	local margin = S(LAYOUT.gap) * 2
	local width = math.max(0, math.min(S(LAYOUT.width), w - margin))
	local height = math.max(0, math.min(S(LAYOUT.height), h - margin))
	self.window:SetSize(width, height)
	self.window:Center()
end

function PICKER:Paint(w, h)
	WS.Rect(SCRIM, 0, 0, w, h)
end

function PICKER:CanInteract()
	local editor = self.editor
	return !self.disposed and IsValid(editor) and editor.assetBrowser == self
		and self:IsVisible() and self:IsEnabled() and editor:IsVisible() and editor:IsEnabled()
		and system.HasFocus() and !gui.IsGameUIVisible() and !gui.IsConsoleVisible()
end

function PICKER:Select(id)
	if (!self:CanInteract() or !self.results[id]) then return end

	self.selected = id
	self.accept:SetEnabled(true)
	local focus = vgui.GetKeyboardFocus()
	if (focus != self and (!IsValid(focus) or !focus:HasParent(self))) then
		self.search:RequestFocus()
	end
end

function PICKER:Populate()
	self.list:Clear()
	self.results = {}
	local query = string.Trim(self.search:GetText()):utf8lower()
	local canvas = self.list:GetCanvas()
	local count, last = 0, nil
	for _, entry in ipairs(self.options) do
		local id = entry.id
		if (!entry.sort:find(query, 1, true) and !id:utf8lower():find(query, 1, true)) then continue end

		local row = WS.Row(canvas, entry.caption, nil, nil, function() self:Select(id) end)
		row:Dock(TOP)
		row:SetTall(S(LAYOUT.row))
		row:SetTooltip(entry.description != "" and id.."\n"..entry.description or id)
		row.Think = function(control) control.selected = (self.selected or self.onlyMatch) == id end
		self.results[id] = row
		count, last = count + 1, id
	end

	if (self.selected and !self.results[self.selected]) then self.selected = nil end
	if (count == 0) then
		local empty = WS.Label(canvas, L("cineWNoActions"), "body", C.muted)
		empty:Dock(TOP)
		empty:SetTall(S(LAYOUT.row))
	end

	self.onlyMatch = count == 1 and last or nil
	self.accept:SetEnabled((self.selected or self.onlyMatch) != nil)
	self.list:GetVBar():SetScroll(0)
end

function PICKER:Configure(item, apply)
	self.apply = apply
	self.options = Catalog()
	self.selected = item and item.action or nil
	self:Build(item != nil)
	self:Populate()
	self.search:RequestFocus()
end

function PICKER:Confirm(id)
	if (!self:CanInteract() or !id or !self.results[id] or !EVENT.IsKnown(id)) then return end

	local apply = self.apply
	self.editor:CloseAssetBrowser()
	apply(id)
end

function PICKER:Cancel()
	if (self:CanInteract()) then self.editor:CloseAssetBrowser() end
end

function PICKER:Think()
	local down = input.IsKeyDown(KEY_ESCAPE)
	local cancel = down and !self.escapeDown
	self.escapeDown = down
	if (!cancel) then return end

	local focus = vgui.GetKeyboardFocus()
	if (focus == self or (IsValid(focus) and focus:HasParent(self))) then self:Cancel() end
end

function PICKER:Dispose()
	self.disposed = true
	self.apply = nil
	if (IsValid(self.editor) and self.editor.assetBrowser == self) then self.editor.assetBrowser = nil end
end

function PICKER:OnRemove()
	self:Dispose()
end

vgui.Register("ixCineWorkspaceActionPicker", PICKER, "EditablePanel")

local function HasClip(track, item)
	for _, clip in ipairs(track.clips or {}) do
		if (clip == item) then return true end
	end

	return false
end

local function Defaults(id, track)
	local params = EVENT.Defaults(id)
	if (!track.object) then return params end

	for _, spec in ipairs(EVENT.Action(id).params or {}) do
		if (spec.key == "target" and spec.type == "entity") then
			params.target = EVENT.Coerce(spec, track.object)
			break
		end
	end

	return params
end

function ix.cinematic.workspace.methods:OpenActionPicker(track, item)
	local document = self.timeline
	if (!document or IsValid(self.modal)) then return end
	if (track and (track.kind != "event" or TL.GetTrack(document, track.id) != track)) then return end
	if (item and (!track or !HasClip(track, item))) then return end

	local revision, time = self.snapshot, self:Snap(self.time)
	local function Apply(id)
		if (!IsValid(self) or self.timeline != document or self.snapshot != revision or !EVENT.IsKnown(id)) then return end
		if (track and TL.GetTrack(document, track.id) != track) then return end

		if (item) then
			if (self.track != track or self.item != item or !HasClip(track, item) or item.action == id) then return end

			item.action, item.params = id, Defaults(id, track)
			self:Change()
			return
		end

		local lane = track or TL.EnsureGlobalTrack(document, "event")
		local duration = TL.RoomAfter(lane, time, TL.DEFAULT_CLIP_DUR)
		local clip = TL.AddClip(lane, time, duration, {action = id, params = Defaults(id, lane)})
		self:ShowProperties()
		self:SelectTrack(lane, clip)
		self:Seek(time)
		self:Change("cineWClipAdded")
		self.lanes:RevealTime(time)
	end

	self:CloseAssetBrowser()
	self.viewport:ReleaseLook()
	self.lanes:CancelDrag()
	self:CancelGizmo()
	self:CancelPosePreview()
	if (IsValid(self.curves)) then self.curves:CancelDrag() end

	local picker = vgui.Create("ixCineWorkspaceActionPicker", self)
	self.assetBrowser, picker.editor = picker, self
	picker:Dock(FILL)
	picker:Configure(item, Apply)

	return picker
end

function ix.cinematic.workspace.methods:InspectActionParameter(canvas, spec, value, commit)
	if (spec.type != "color") then return false end

	local caption = spec.labelKey and L(spec.labelKey) or spec.label or spec.key
	local color = EVENT.Coerce(spec, value)
	local current = color or {r = MAX_CHANNEL, g = MAX_CHANNEL, b = MAX_CHANNEL}
	for _, channel in ipairs(CHANNELS) do
		local key = channel[1]
		self:NumberField(canvas, caption.." · "..L(channel[2]), current[key], 0, MAX_CHANNEL, function(amount)
			local updated = table.Copy(current)
			updated[key] = amount
			commit(EVENT.Coerce(spec, updated))
		end)
	end

	if (color) then
		local clear = WS.Button(canvas, L("cineWClearActionColor"), function() commit(nil) end)
		clear:Dock(TOP)
		clear:DockMargin(S(LAYOUT.gap), S(LAYOUT.gap), S(LAYOUT.gap), 0)
		clear:SetTall(S(LAYOUT.row))
	end

	return true
end
