local GC = ix.gratua
local PANEL = {}
local SAVE_TIMEOUT = 15

function PANEL:Init()
	self:SetSize(math.min(GC.Scale(900), ScrW() - GC.Scale(40)), ScrH() - GC.Scale(80))
	self:Center()
	self:SetTitle(L("doorlockEditorTitle"))
	self:SetFX(false)
	self.dirty = false
	self.config = {}
	self.links = {}
	self.targets = {}
	self.unresolved = {}

	self.status = self:Add("EditablePanel")
	self.status:Dock(TOP)
	self.status:SetTall(GC.Scale(64))
	GC.DockMargin(self.status, 0, 0, 0, 10)
	self.status.PerformLayout = function(panel, width)
		panel.lines = GC.editor.WrapLines(self.statusText or "", GC.GetFont("cond", 17), width)
		surface.SetFont(GC.GetFont("cond", 17))
		local _, lineHeight = surface.GetTextSize("Wg")
		panel.lineHeight = lineHeight
		panel:SetTall(#panel.lines * lineHeight + GC.Scale(8))
	end
	self.status.Paint = function(panel)
		for index, line in ipairs(panel.lines or {}) do
			GC.DrawText(line, GC.GetFont("cond", 17), 0, (index - 1) * panel.lineHeight, GC.colors.tx)
		end
	end

	self.saveButton = self:Add("ixGratuaButton")
	self.saveButton:Dock(BOTTOM)
	self.saveButton:SetTall(GC.Scale(40))
	self.saveButton:SetButtonStyle("solid")
	self.saveButton.DoClick = function() self:Save() end

	self.form = self:Add("ixGratuaForm")
	self.form:Dock(FILL)
	self:SyncState()
end

function PANEL:SyncState()
	self.saveButton:SetActiveText(L(self.pending and "doorlockSaving" or "doorlockSave"))
	local enabled = !self.pending and ix.doorlock.IsKeypad(self.entity) and !self.sessionClosed
	self.saveButton:SetEnabled(self.dirty and enabled)
	self:SetEditingEnabled(enabled)
	self.statusText = L(self.locked and "doorlockStateLocked" or "doorlockStateUnlocked")
		.."\n"..(self.saveText or L("doorlockReady"))
	self.status:InvalidateLayout(true)
	self:InvalidateLayout(true)
end

function PANEL:SetEditingEnabled(enabled)
	if (self.editingEnabled == enabled) then return end

	self.editingEnabled = enabled

	local function Apply(panel)
		panel:SetEnabled(enabled)
		for _, child in ipairs(panel:GetChildren()) do Apply(child) end
	end

	Apply(self.form)
end

function PANEL:SetData(entity, payload)
	if (!ix.doorlock.IsKeypad(entity) or !istable(payload) or !isstring(payload.id)
		or !ix.doorlock.IsFinite(payload.revision) or payload.revision < 0
		or payload.revision != math.floor(payload.revision) or !istable(payload.targets)
		or !istable(payload.unresolved) or !isbool(payload.locked)
		or !ix.doorlock.ValidateConfig(payload.config) or !ix.doorlock.ValidateLinks(payload.links)) then
		return false
	end

	for _, candidate in ipairs(payload.targets) do
		if (!ix.doorlock.ValidateLinks({candidate})) then return false end
	end

	self.snapshotGeneration = (self.snapshotGeneration or 0) + 1
	self.entity = entity
	self.id = payload.id
	self.revision = payload.revision
	self.config = table.Copy(payload.config)
	self.links = table.Copy(payload.links)
	self.targets = table.Copy(payload.targets)
	self.unresolved = table.Copy(payload.unresolved)
	self.locked = payload.locked
	self.pending = nil
	self.sessionClosed = false
	self.dirty = false
	self.saveText = L("doorlockReady")
	self:BuildForm()
	self:SyncState()

	return true
end

function PANEL:BuildForm()
	local form = self.form
	form:Clear()
	self.fields = {}
	form:AddSection(L("doorlockConfiguration"), nil, true)
	self.fields.name = form:AddField(L("doorlockName"), self.config.name, {
		onSet = function(value) self:SetConfigValue("name", value) end
	})
	form:AddNote(function() return L("doorlockNameHint", ix.doorlock.MAX_NAME_LENGTH) end)
	self.fields.code = form:AddField(L("doorlockCode"), self.config.code, {
		onSet = function(value) self:SetConfigValue("code", value) end
	})
	form:AddNote(function() return L("doorlockCodeHint") end)

	form:AddSection(L("doorlockSecurityDefaults"), nil, true)
	self.fields.securityLevel = form:AddNumber(L("doorlockSecurityLevel"), self.config.securityLevel, {
		min = 1,
		max = #ix.sinecode.complexity,
		decimals = 0,
		allowEmpty = false,
		onSet = function(value) self:SetConfigValue("securityLevel", value) end
	})
	self.fields.allowHacking = form:AddToggle(L("doorlockAllowHacking"), self.config.allowHacking,
		function(value) self:SetConfigValue("allowHacking", value) end)
	self.fields.startLocked = form:AddToggle(L("doorlockStartLocked"), self.config.startLocked,
		function(value) self:SetConfigValue("startLocked", value) end)
	form:AddNote(function() return L("doorlockStartLockedHint") end)
	self.fields.relockDelay = form:AddNumber(L("doorlockRelockDelay"), self.config.relockDelay, {
		min = 0,
		max = ix.doorlock.MAX_RELOCK_DELAY,
		decimals = 2,
		step = 0.1,
		allowEmpty = false,
		onSet = function(value) self:SetConfigValue("relockDelay", value) end
	})
	form:AddNote(function() return L("doorlockRelockHint") end)
	self.fields.exclusive = form:AddToggle(L("doorlockExclusive"), self.config.exclusive,
		function(value) self:SetConfigValue("exclusive", value) end)
	form:AddNote(function() return L("doorlockExclusiveHint") end)

	form:AddSection(L("doorlockLinkedDoors"), nil, true)
	form:AddNote(function() return self:GetReadinessText() end)
	form:AddNote(function() return L("doorlockPairedLeavesHint") end)
	self.linkedList = form.scroll:Add("EditablePanel")
	self.linkedList:Dock(TOP)
	self.linkedList.PerformLayout = self.LayoutDoorList
	form:AddSection(L("doorlockCandidates"), nil, true)
	self.search = form:AddField(L("doorlockSearch"), self.searchText or "", {
		onSet = function(value) self:SetSearch(value) end
	})
	form:AddNote(function()
		return #(self.candidateRows or {}) == 0 and L("doorlockNoCandidates") or L("doorlockCandidatesHint")
	end)
	self.candidateList = form.scroll:Add("EditablePanel")
	self.candidateList:Dock(TOP)
	self.candidateList.PerformLayout = self.LayoutDoorList
	self:RefreshDoorLists()
	form:ApplySectionCollapse()
end

function PANEL.LayoutDoorList(panel)
	local tall = 0
	for _, row in ipairs(panel:GetChildren()) do
		local _, top, _, bottom = row:GetDockMargin()
		tall = tall + row:GetTall() + top + bottom
	end

	panel:SetTall(tall)
end

function PANEL:IsLinked(mapID)
	for _, locator in ipairs(self.links) do
		if (locator.mapID == mapID) then return true end
	end

	return false
end

function PANEL:IsUnresolved(mapID)
	return self:IsLinked(mapID) and table.HasValue(self.unresolved, mapID)
end

function PANEL:GetReadinessText()
	if (#self.links == 0) then return L("doorlockNoLinks") end

	local unresolved = {}
	for _, locator in ipairs(self.links) do
		if (self:IsUnresolved(locator.mapID)) then
			unresolved[#unresolved + 1] = tostring(locator.mapID)
		end
	end

	if (#unresolved > 0) then
		return L("doorlockUnresolved").." "..table.concat(unresolved, ", ")
	end

	return L("doorlockLinksReady", #self.links)
end

function PANEL:AddDoorRow(container, locator, linked)
	local row = container:Add("EditablePanel")
	row:Dock(TOP)
	GC.DockMargin(row, 22, 2, 12, 10)
	row:SetTall(GC.Scale(90))
	row.identity = L("doorlockTargetIdentity", locator.mapID,
		locator.name != "" and locator.name or L("doorlockUnnamedTarget"), locator.class)
	row.unresolved = self:IsUnresolved(locator.mapID)
	row.caption = row.identity
	if (row.unresolved) then
		row.caption = row.caption.."\n"..L("doorlockUnresolved")
	end

	if (!linked and isstring(locator.label)) then
		row.caption = row.caption.."\n"..locator.label.." "..L("doorlockDistance", math.Round(locator.distance or 0))
	end

	row.action = row:Add("ixGratuaButton")
	row.action:SetActiveText(L(linked and "doorlockRemoveLink" or "doorlockAddLink"))
	row.action:SetEnabled(!self.pending)
	row.action.DoClick = function()
		if (linked) then
			self:RemoveLink(locator.mapID)
		else
			self:AddLink(locator.mapID)
		end
	end
	row.PerformLayout = function(panel, width)
		panel.lines = GC.editor.WrapLines(panel.caption, GC.GetFont("cond", 17), width)
		surface.SetFont(GC.GetFont("cond", 17))
		local _, lineHeight = surface.GetTextSize("Wg")
		panel.lineHeight = lineHeight
		local textTall = #panel.lines * lineHeight + GC.Scale(8)
		panel.action:SetPos(0, textTall)
		panel.action:SetSize(width, GC.Scale(32))
		panel:SetTall(textTall + panel.action:GetTall())
	end
	row.Paint = function(panel)
		for index, line in ipairs(panel.lines or {}) do
			GC.DrawText(line, GC.GetFont("cond", 17), 0, (index - 1) * panel.lineHeight,
				panel.unresolved and GC.colors.amber or GC.colors.txDim)
		end
	end

	return row
end

function PANEL:RefreshDoorLists()
	self.linkedList:Clear()
	self.candidateList:Clear()
	self.linkedRows = {}
	self.candidateRows = {}
	for _, locator in ipairs(self.links) do
		self.linkedRows[#self.linkedRows + 1] = self:AddDoorRow(self.linkedList, locator, true)
	end

	local search = string.Trim(self.searchText or ""):lower()
	for _, candidate in ipairs(self.targets) do
		local identity = tostring(candidate.mapID).." "..candidate.name.." "..candidate.class.." "..(candidate.label or "")
		if (!self:IsLinked(candidate.mapID) and identity:lower():find(search, 1, true)) then
			self.candidateRows[#self.candidateRows + 1] = self:AddDoorRow(self.candidateList, candidate, false)
		end
	end

	self.form.scroll:InvalidateLayout(true)
end

function PANEL:SetSearch(value)
	if (self.pending) then return end

	self.searchText = value
	self:RefreshDoorLists()
end

function PANEL:AddLink(mapID)
	if (self.pending or self:IsLinked(mapID)) then return end
	if (#self.links >= ix.doorlock.MAX_LINKS) then
		self.saveText = L("kpTooManyLinks")
		self:SyncState()

		return
	end

	for _, candidate in ipairs(self.targets) do
		if (candidate.mapID == mapID) then
			self.links[#self.links + 1] = {mapID = mapID, class = candidate.class, name = candidate.name}
			for index = #self.unresolved, 1, -1 do
				if (self.unresolved[index] == mapID) then
					table.remove(self.unresolved, index)
				end
			end

			self:MarkDirty()
			self:RefreshDoorLists()

			return
		end
	end
end

function PANEL:RemoveLink(mapID)
	if (self.pending) then return end

	for index, locator in ipairs(self.links) do
		if (locator.mapID == mapID) then
			table.remove(self.links, index)
			self:MarkDirty()
			self:RefreshDoorLists()

			return
		end
	end
end

function PANEL:SetConfigValue(key, value)
	if (self.pending) then return end

	self.config[key] = value
	self:MarkDirty()
end

function PANEL:MarkDirty()
	self.dirty = true
	self.saveText = L("doorlockUnsaved")
	self:SyncState()
end

function PANEL:Save()
	if (self.pending or !self.dirty or self.sessionClosed or self.closing) then return end
	if (!ix.doorlock.IsKeypad(self.entity)) then
		self.saveText = L("doorlockEntityGone")
		self:SyncState()

		return
	end

	local config, errorKey = ix.doorlock.ValidateConfig(self.config)
	if (!config) then
		self.saveText = L(errorKey)
		self:SyncState()

		return
	end

	ix.doorlock.editorSequence = (ix.doorlock.editorSequence or 0) + 1
	local links
	links, errorKey = ix.doorlock.ValidateLinks(self.links)
	if (!links) then
		self.saveText = L(errorKey)
		self:SyncState()

		return
	end

	local requestID = "doorlock-"..ix.doorlock.editorSequence
	self.pending = {requestID = requestID, deadline = RealTime() + SAVE_TIMEOUT}
	self.saveText = L("doorlockSaving")
	self:SyncState()

	netstream.Start(
		"ixDoorlockEditorSave",
		self.entity,
		self.id,
		self.revision,
		config,
		links,
		requestID
	)
end

function PANEL:ConfirmSave(entity, id, requestID, payload, errorKey)
	if (self.sessionClosed or self.closing or !self.pending or self.pending.requestID != requestID
		or self.entity != entity or self.id != id) then return end
	if (RealTime() >= self.pending.deadline) then
		self:Think()

		return
	end

	if (payload == false) then
		self.pending = nil
		self.dirty = true
		self.saveText = L(isstring(errorKey) and errorKey or "doorlockSaveRejected")
		self:SyncState()

		return
	end

	if (!istable(payload) or payload.id != id or !ix.doorlock.IsFinite(payload.revision)
		or payload.revision <= self.revision or !self:SetData(entity, payload)) then return end

	self.saveText = L("doorlockApplied")
	self:SyncState()
end

function PANEL:Think()
	if (self.id and !ix.doorlock.IsKeypad(self.entity) and !self.sessionClosed) then
		self.pending = nil
		self.saveText = L("doorlockEntityGone")
		self:SyncState()

		return
	end

	if (self.pending and RealTime() >= self.pending.deadline) then
		self.pending = nil
		self.saveText = L("doorlockSaveTimeout")
		self:SyncState()
	end
end

function PANEL:OnClose()
	self.pending = nil
	self.sessionClosed = true
end

function PANEL:Close()
	if (self.closing or IsValid(self.closeConfirm)) then return end
	local generation = self.snapshotGeneration

	local function Close()
		if (IsValid(self) and self.snapshotGeneration == generation) then
			vgui.GetControlTable("ixGratuaFrame").Close(self)
		end
	end

	if (self.dirty) then
		self.closeConfirm = GC.editor.Confirm(L(self.pending and "doorlockPendingClose" or "doorlockUnsavedClose"), Close)
	else
		Close()
	end
end

function PANEL:OnRemove()
	self.pending = nil
	self.sessionClosed = true
	if (ix.gui.doorlockEditor == self) then
		ix.gui.doorlockEditor = nil
	end
end

vgui.Register("ixDoorlockEditor", PANEL, "ixGratuaFrame")