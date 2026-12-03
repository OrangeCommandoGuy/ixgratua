local WS = ix.gratua.workspace
local C = WS.colors
local TL = ix.cinematic.timeline
local BETA = ix.cinematic.workspace
local WIRE = BETA.wire
local PANEL = BETA.methods
local S = WS.Scale
local REQUEST_TIMEOUT = WIRE.TIMEOUT + 1
local SEARCH_LOWER = string.utf8lower or string.lower

local function NewToken()
	ix.cinematic.workspace.sequence = (BETA.sequence or 0) + 1
	return os.time().."_"..BETA.sequence
end

function PANEL:AfterDiscard(action)
	if (self.saveRequest) then
		self:SetStatus("cineWSaving")
		return
	end

	if (!self.dirty) then
		action()
		return
	end

	if (IsValid(self.modal)) then return end

	self.viewport:ReleaseLook()
	self.lanes:CancelDrag()
	self.modal = Derma_Query(L("cineWDiscardMessage"), L("cineWUnsaved"), L("cineWDiscard"), function()
		if (IsValid(self)) then action() end
	end, L("cineWCancel"), function() if (IsValid(self)) then self:RequestFocus() end end)
end

function PANEL:RequestClose()
	self:AfterDiscard(function()
		self:CancelRead()
		self:Remove()
	end)
end

function PANEL:NewDocument()
	self:AfterDiscard(function()
		self:CancelRead()
		self:SetDocument(BETA.NewDraft(), false)
	end)
end

function PANEL:CancelRead()
	local request = self.openRequest
	self.openRequest = nil
	if (request) then netstream.Start("ixCineWorkspaceCancel", request.token) end
end

function PANEL:ToggleLibrary()
	self.library = !self.library
	self.focusView = false
	self.activeRail = "tree"
	self.search:SetText("")
	if (self.library) then
		self:ReadDocument(false)
	elseif (self.openRequest and self.openRequest.id == false) then
		self:CancelRead()
	end

	self:BuildHierarchy()
	self:InvalidateLayout(true)
end

function PANEL:BuildLibrary()
	local query = SEARCH_LOWER(self.search:GetText())
	local canvas = self.treeScroll:GetCanvas()
	local shown = 0

	for _, meta in ipairs(self.index or {}) do
		local name = meta.name or meta.uniqueID
		local searchable = SEARCH_LOWER(name.." "..meta.uniqueID)
		if (!searchable:find(query, 1, true)) then continue end

		local sameMap = meta.map == game.GetMap()
		local row = WS.Row(canvas, name, nil, sameMap and C.shot or C.warning, function()
			self:OpenDocument(meta.uniqueID)
		end)
		row:SetTooltip(meta.uniqueID.." · "..tostring(meta.map))
		row:Dock(TOP)
		row:SetTall(S(26))
		shown = shown + 1
	end

	if (shown == 0) then
		local fetching = self.openRequest and self.openRequest.id == false
		local empty = WS.Label(canvas, L(fetching and "cineWFetching" or "cineWNoSaved"), "body", C.muted)
		empty:Dock(TOP)
		empty:DockMargin(S(8), 0, S(8), 0)
		empty:SetTall(S(28))
	end
end

function PANEL:OpenDocument(id)
	self:AfterDiscard(function()
		self:ReadDocument(id)
	end)
end

function PANEL:ReadDocument(id)
	if (self.saveRequest) then return end

	self:CancelRead()
	local token = NewToken()
	self.openRequest = {id = id, token = token, snapshot = self.snapshot, expires = RealTime() + REQUEST_TIMEOUT}
	self:SetStatus(id and "cineWOpening" or "cineWFetching")
	netstream.Start("ixCineWorkspaceRead", token, id)
end

function PANEL:Save()
	if (self.saveRequest or self.openRequest) then return end
	if (self.timeline.map != game.GetMap() and self.timeline.map != "nomap") then
		self:SetStatus("cineWWrongMap")
		return
	end

	if (!self.snapshot or !WIRE.ValidSize(#self.snapshot)) then
		self:SetStatus("cineWTooLarge")
		return
	end

	local token = NewToken()
	self.saveRequest = {token = token, snapshot = self.snapshot, expires = RealTime() + REQUEST_TIMEOUT}
	self:SetStatus("cineWSaving")
	netstream.Start("ixCineWorkspaceUpload", token, #self.snapshot, self.saved == nil)
end

function PANEL:ExpireRequests()
	local now = RealTime()
	if (self.openRequest and now >= self.openRequest.expires) then
		self:CancelRead()
		self:SetStatus("cineWOpenFailed")
		if (self.library) then self:BuildHierarchy() end
	end
	if (self.saveRequest and now >= self.saveRequest.expires) then
		netstream.Start("ixCineWorkspaceCancel", self.saveRequest.token)
		self.saveRequest = nil
		self:SetStatus("cineWSaveFailed")
	end
	local request = self.saveRequest
	if (request and request.pump and now >= request.sendAt) then
		request.sendAt = now + WIRE.INTERVAL
		if (request.pump()) then request.pump = nil end
	end
end

function ix.cinematic.workspace.NewDraft()
	local client = LocalPlayer()
	local author = IsValid(client) and client:SteamID64() or "local"
	local document = TL.NewEmpty("scene_"..author.."_"..NewToken(), game.GetMap())
	document.name = L("cineWUntitled")
	document.objects[1].label = L("cineWCameraNumber", 1)
	return document
end

function ix.cinematic.workspace.Open()
	if (IsValid(BETA.active)) then
		BETA.active:MakePopup()
		BETA.active:RequestFocus()
		return BETA.active
	end

	if (IsValid(ix.cinematic.editor)) then
		chat.AddText(C.warning, L("cineWCloseLegacy"))
		return
	end

	local editor = vgui.Create("ixCineWorkspace")
	editor:SetDocument(BETA.NewDraft(), false)
	ix.cinematic.workspace.active = editor
	editor:MakePopup()
	editor:RequestFocus()
	return editor
end

vgui.Register("ixCineWorkspace", PANEL, "EditablePanel")
netstream.Hook("ixCineWorkspace", function() BETA.Open() end)
netstream.Hook("ixCineWorkspaceUploadReady", function(token)
	local editor = BETA.active
	local request = IsValid(editor) and editor.saveRequest
	if (!request or request.token != token or request.sendAt) then return end

	request.sendAt = RealTime()
	request.pump = WIRE.Sender(request.snapshot, function(index, chunk)
		netstream.Start("ixCineWorkspaceUploadData", token, index, chunk)
	end)
end)

netstream.Hook("ixCineWorkspaceSaved", function(token, id)
	local editor = BETA.active
	local request = IsValid(editor) and editor.saveRequest
	if (!request or request.token != token) then return end

	editor.saveRequest = nil
	if (id != editor.timeline.uniqueID) then
		editor:SetStatus("cineWSaveFailed")
		return
	end

	editor.saved = request.snapshot
	editor.dirty = editor.snapshot != editor.saved
	editor:SetStatus(editor.dirty and "cineWNewerEdits" or "cineWSaved")
end)
local function CompleteRead(editor, request, json)
	editor.openRequest = nil
	if (request.id == false) then
		editor.index = isstring(json) and util.JSONToTable(json) or {}
		editor:SetStatus(json and "cineWReady" or "cineWOpenFailed")
		if (editor.library) then editor:BuildHierarchy() end
		return
	end

	if (editor.snapshot != request.snapshot) then
		editor:SetStatus("cineWOpenChanged")
		return
	end

	local timeline = isstring(json) and TL.FromJSON(json)
	if (!timeline or timeline.uniqueID != request.id) then
		editor:SetStatus("cineWOpenFailed")
		return
	end

	editor:SetDocument(timeline, true)
	editor:InvalidateLayout(true)
end

netstream.Hook("ixCineWorkspacePayload", function(token, bytes)
	local editor = BETA.active
	local request = IsValid(editor) and editor.openRequest
	if (!request or request.token != token or request.parts) then return end

	if (!WIRE.ValidSize(bytes)) then
		CompleteRead(editor, request, false)
		return
	end

	request.bytes, request.next, request.parts = bytes, 1, {}
end)

netstream.Hook("ixCineWorkspaceData", function(token, index, chunk)
	local editor = BETA.active
	local request = IsValid(editor) and editor.openRequest
	if (!request or request.token != token or !request.parts) then return end

	local body = WIRE.Receive(request, index, chunk)
	if (body != nil) then CompleteRead(editor, request, body) end
end)
