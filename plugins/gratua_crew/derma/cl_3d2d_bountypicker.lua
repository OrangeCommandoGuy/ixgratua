local GC = ix.gratua
local CANVAS = {width = 1400, height = 1310, rows = 4, maxContracts = 64, grid = 100}
local FILTERS = {
	{id = "all", key = "bountyAll"},
	{id = "available", key = "bountyAvailable"},
	{id = "active", key = "bountyActive"}
}
local STATES = {
	offline = {title = "bountyOffline", detail = "bountyOfflineDetail"},
	loading = {title = "bountyLoading", detail = "bountyLoadingDetail"},
	error = {title = "bountyError", detail = "bountyErrorDetail"},
	ready = {title = "bountyEmpty", detail = "bountyEmptyDetail"}
}
local FONT_SIZES = {
	title = 76,
	name = 52,
	reward = 40,
	row = 42,
	body = 38,
	brief = 34,
	button = 36,
	small = 28
}
local DOSSIER = {
	pad = 24,
	width = 704,
	contentTop = 264,
	contentBottom = 620,
	navTop = 640,
	navHeight = 52,
	rewardLabel = 712,
	rewardValue = 752,
	hint = 804,
	gap = 12,
	sectionGap = 20,
	objectiveWidth = 536,
	progressWidth = 144
}
local CHROME = {
	outline = 6,
	selectedOutline = 8,
	panelOutline = 5,
	selectedFill = 18,
	hoverFill = 9,
	restOutlineAlpha = 100,
	hoverOutlineAlpha = 160,
	selectedOutlineAlpha = 220,
	disabledOutlineAlpha = 45
}
local FONT_STYLES = {
	title = "disp",
	name = "disp",
	reward = "val",
	row = "label",
	button = "label",
	small = "label"
}
local REFRESH_INTERVAL = 2.5
local REQUEST_TIMEOUT = 8
local MOTION_FIELDS = {
	"id",
	"status",
	"name",
	"code",
	"location",
	"requirement",
	"briefing",
	"rewardText",
	"reward",
	"variableReward",
	"crewQuest",
	"repeatable",
	"crewActive",
	"objectiveCount",
	"nodeTitle"
}

local function ClickFilter(button)
	button.terminal:SetFilter(button.filterID)
end

local function ClickRow(button)
	button.terminal:SelectContract(button.contract.id)
end

local function ClickPage(button)
	button.terminal:SetPage(button.terminal.page + button.direction)
end

local function ClickAccept(button)
	button.terminal:AcceptSelected()
end

local function ClickDetailPage(button)
	button.terminal:SetDetailPage((button.terminal.detailPage or 1) + button.direction)
end

local function PaintButton(button, w, h)
	local terminal = button.terminal
	local enabled = button:IsEnabled()
	local selected = enabled and button.filterID and terminal.filter == button.filterID
	local accent = GC.colors.red
	local hover, press, selection, ready = button:GetTerminalFeedback(selected)
	local highlighted = selected or hover > 0
	local color = highlighted and accent or GC.colors.redMid

	surface.SetDrawColor(GC.colors.well)
	surface.DrawRect(0, 0, w, h)

	local fill = math.max(selection * CHROME.selectedFill, hover * CHROME.hoverFill) + press * CHROME.hoverFill
	if (fill > 0) then
		surface.SetDrawColor(accent.r, accent.g, accent.b, fill)
		surface.DrawRect(0, 0, w, h)
	end

	local activeOutline = CHROME.restOutlineAlpha
		+ (CHROME.hoverOutlineAlpha - CHROME.restOutlineAlpha) * hover
		+ (CHROME.selectedOutlineAlpha - CHROME.restOutlineAlpha) * selection
	local outlineAlpha = Lerp(ready, CHROME.disabledOutlineAlpha, math.min(CHROME.selectedOutlineAlpha, activeOutline))
	surface.SetDrawColor(accent.r, accent.g, accent.b, outlineAlpha)
	surface.DrawOutlinedRect(
		0,
		0,
		w,
		h,
		terminal:CanvasScale(Lerp(selection, CHROME.outline, CHROME.selectedOutline))
	)
	button:DrawTerminalMotion("content", 0, 0, w, h)

	terminal:DrawText(
		L(button.phrase),
		"button",
		w * 0.5,
		h * 0.5,
		w - terminal:CanvasScale(32),
		color,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
end

local function PaintRow(button, w, h)
	local terminal = button.terminal
	local contract = button.contract
	if (!contract) then return end

	local selected = terminal.selectedID == contract.id
	local hover, press, selection, ready = button:GetTerminalFeedback(selected)
	local accent = GC.colors.red
	local pad = terminal:CanvasScale(24)
	local width = w - pad * 2

	surface.SetDrawColor(GC.colors.well)
	surface.DrawRect(0, 0, w, h)

	local fill = math.max(selection * CHROME.selectedFill, hover * CHROME.hoverFill) + press * CHROME.hoverFill
	if (fill > 0) then
		surface.SetDrawColor(accent.r, accent.g, accent.b, fill)
		surface.DrawRect(0, 0, w, h)
	end

	surface.SetDrawColor(
		accent.r,
		accent.g,
		accent.b,
		Lerp(ready, CHROME.disabledOutlineAlpha, Lerp(selection, CHROME.restOutlineAlpha, CHROME.selectedOutlineAlpha))
	)
	surface.DrawOutlinedRect(
		0,
		0,
		w,
		h,
		terminal:CanvasScale(Lerp(selection, CHROME.outline, CHROME.selectedOutline))
	)
	button:DrawTerminalMotion("content", 0, 0, w, h)

	terminal:DrawText(
		terminal:GetStatusText(contract),
		"small",
		pad,
		terminal:CanvasScale(18),
		width,
		GC.colors.redMid
	)
	terminal:DrawLines(contract.name or L("bountyUnknownTarget"), "row", 24, 56, 472, 2)
	terminal:DrawText(terminal:GetRewardText(contract), "small", pad, terminal:CanvasScale(156), width)
end

local function PaintDossier(panel, w, h)
	panel.terminal:PaintDossier(w, h)
end

local PANEL = {}

function PANEL:CanvasScale(value)
	return GC.Scale(value) / GC.Scale(1) * (self.canvasUnit or 1)
end

function PANEL:Init()
	self:SetSize(self:CanvasScale(CANVAS.width), self:CanvasScale(CANVAS.height))
	self:SetPaintedManually(true)
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)

	self.contracts, self.filtered, self.rows, self.tabs = {}, {}, {}, {}
	self.state, self.filter, self.page = "offline", "all", 1
	self.fonts = {}

	for _, definition in ipairs(FILTERS) do
		local button = self:CreateButton(definition.key, ClickFilter)
		button.filterID = definition.id
		self.tabs[#self.tabs + 1] = button
	end

	for index = 1, CANVAS.rows do
		local row = self:CreateButton("bountyAvailable", ClickRow)
		row.Paint = PaintRow
		self.rows[index] = row
	end

	self.dossier = self:Add("Panel")
	self.dossier.terminal = self
	self.dossier.Paint = PaintDossier
	self.dossier:SetMouseInputEnabled(false)
	self.previous = self:CreateButton("bountyPrevious", ClickPage)
	self.previous.direction = -1
	self.next = self:CreateButton("bountyNext", ClickPage)
	self.next.direction = 1
	self.accept = self:CreateButton("bountyServiceUnavailable", ClickAccept)
	self.detailPrevious = self:CreateButton("bountyPrevious", ClickDetailPage)
	self.detailPrevious.direction = -1
	self.detailNext = self:CreateButton("bountyNext", ClickDetailPage)
	self.detailNext.direction = 1
	self:PerformLayout(self:GetSize())
	self:RebuildList()
end

function PANEL:OnAnchored()
	self.nextRequest = 0
	local entity = self:GetAnchorEntity()

	if (entity.ixBountySnapshot) then
		self:ApplySnapshot(entity.ixBountySnapshot)
	end
end

function PANEL:ApplySnapshot(snapshot)
	local entity = self:GetAnchorEntity()
	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()

	if (!IsValid(entity) or !character or !istable(snapshot) or !istable(snapshot.contracts)
		or snapshot.owner != entity:GetOwnerCrew() or snapshot.owner != character:GetCrew()
		or snapshot.characterID != character:GetID() or !isnumber(snapshot.revision)
		or snapshot.revision != snapshot.revision or snapshot.revision <= 0
		or snapshot.revision == math.huge or snapshot.revision != math.floor(snapshot.revision)
		or self.revision and snapshot.revision <= self.revision) then
		return false
	end

	self.revision = snapshot.revision
	self.snapshotOwner, self.snapshotCharacterID = snapshot.owner, snapshot.characterID
	self.waitingSince = nil
	self.nextRequest = RealTime() + REFRESH_INTERVAL
	self:SetContracts(snapshot.contracts)

	return true
end

function PANEL:CreateButton(phrase, callback)
	local button = self:Add("ixGCCrewTerminalButton")
	button:SetText("")
	button:SetCursor("hand")
	button:SetKeyboardInputEnabled(false)
	button.terminal, button.phrase = self, phrase
	button.Paint, button.OnTerminalClick = PaintButton, callback

	return button
end

function PANEL:PerformLayout(w, h)
	self.canvasUnit = math.min(w / CANVAS.width, h / CANVAS.height)

	for role, size in pairs(FONT_SIZES) do
		self.fonts[role] = GC.GetFont(
			FONT_STYLES[role] or "cond",
			self:CanvasScale(size) / GC.Scale(1)
		)
	end

	self.detailIdentity = nil

	for index, button in ipairs(self.tabs) do
		button:SetPos(self:CanvasScale(48 + (index - 1) * 440), self:CanvasScale(220))
		button:SetSize(self:CanvasScale(424), self:CanvasScale(72))
	end

	for index, row in ipairs(self.rows) do
		row:SetPos(self:CanvasScale(48), self:CanvasScale(392 + (index - 1) * 208))
		row:SetSize(self:CanvasScale(520), self:CanvasScale(192))
	end

	self.dossier:SetPos(self:CanvasScale(600), self:CanvasScale(330))
	self.dossier:SetSize(self:CanvasScale(752), self:CanvasScale(840))
	self.accept:SetPos(self:CanvasScale(600), self:CanvasScale(1194))
	self.accept:SetSize(self:CanvasScale(752), self:CanvasScale(88))
	self.detailPrevious:SetPos(self:CanvasScale(624), self:CanvasScale(330 + DOSSIER.navTop))
	self.detailPrevious:SetSize(self:CanvasScale(152), self:CanvasScale(DOSSIER.navHeight))
	self.detailNext:SetPos(self:CanvasScale(1176), self:CanvasScale(330 + DOSSIER.navTop))
	self.detailNext:SetSize(self:CanvasScale(152), self:CanvasScale(DOSSIER.navHeight))
	self.previous:SetPos(self:CanvasScale(48), self:CanvasScale(1230))
	self.previous:SetSize(self:CanvasScale(152), self:CanvasScale(52))
	self.next:SetPos(self:CanvasScale(416), self:CanvasScale(1230))
	self.next:SetSize(self:CanvasScale(152), self:CanvasScale(52))
end

function PANEL:SetContracts(contracts)
	self.contracts = {}
	local seen = {}

	for _, definition in ipairs(istable(contracts) and contracts or {}) do
		if (#self.contracts >= CANVAS.maxContracts) then break end

		if (istable(definition) and isstring(definition.id) and definition.id != "" and !seen[definition.id]
			and (definition.status == nil or definition.status == "active" or definition.status == "available")) then
			local contract = table.Copy(definition)
			contract.status = contract.status or "available"

			for _, field in ipairs({"name", "code", "location", "requirement", "briefing", "rewardText"}) do
				contract[field] = isstring(contract[field]) and contract[field] != "" and contract[field] or nil
			end

			self.contracts[#self.contracts + 1] = contract
			seen[contract.id] = true
		end
	end

	self.state, self.requestPending = "ready", false
	self:RebuildList()
end

function PANEL:SetConnectionState(state)
	if (!STATES[state]) then return end

	self.state = state
	self.requestPending = false
	self:RebuildList()
end

function PANEL:SetFilter(filter)
	if (self.requestPending) then return end

	if (filter != "all" and filter != "available" and filter != "active") then return end

	self.filter, self.page = filter, 1
	self:RebuildList()
end

function PANEL:RebuildList()
	self.filtered = {}
	local selectedIndex

	if (self.state == "ready") then
		for _, contract in ipairs(self.contracts) do
			if (self.filter == "all" or self.filter == contract.status) then
				self.filtered[#self.filtered + 1] = contract

				if (contract.id == self.selectedID) then
					selectedIndex = #self.filtered
				end
			end
		end
	end

	self.selected = self.filtered[selectedIndex or 1]
	self.selectedID = self.selected and self.selected.id or nil
	self:SetPage(selectedIndex and math.ceil(selectedIndex / CANVAS.rows) or self.page)
end

function PANEL:SetPage(page)
	if (self.requestPending) then return end

	self.pageCount = math.max(1, math.ceil(#self.filtered / CANVAS.rows))
	self.page = math.Clamp(math.floor(tonumber(page) or 1), 1, self.pageCount)
	local first = (self.page - 1) * CANVAS.rows + 1
	local visibleSelection = false

	for index = first, first + CANVAS.rows - 1 do
		local contract = self.filtered[index]
		if (contract and contract.id == self.selectedID) then
			visibleSelection = true
		end
	end

	if (!visibleSelection) then
		self.selected = self.filtered[first]
		self.selectedID = self.selected and self.selected.id or nil
	end

	for index, row in ipairs(self.rows) do
		row.contract = self.filtered[(self.page - 1) * CANVAS.rows + index]
		row:TrackTerminalState("content", self:ContractMotionIdentity(row.contract))
		row:SetVisible(row.contract != nil)
	end

	self:UpdateControls()
end

function PANEL:SelectContract(id)
	if (self.state != "ready" or self.requestPending) then return end

	for index, contract in ipairs(self.filtered) do
		if (contract.id == id) then
			self.selected, self.selectedID = contract, id
			self:SetPage(math.ceil(index / CANVAS.rows))

			return
		end
	end
end

function PANEL:GetRewardText(contract)
	if (contract.rewardText) then return contract.rewardText end
	if (contract.variableReward) then return L("bountyRewardVaries") end

	local reward = contract.reward
	if (!isnumber(reward) or reward != reward or reward < 0 or reward == math.huge) then
		return L("bountyUndisclosed")
	end

	return L("bountyRewardValue", math.floor(reward))
end

function PANEL:GetStatusText(contract)
	return L(contract.status == "active" and "bountyQuestActive"
		or contract.crewActive and "bountyCrewAssigned" or "bountyReadyToAccept")
end

function PANEL:CanAccept()
	if (self.state != "ready" or self.requestPending or !self.selected
		or self.selected.status != "available" or !isnumber(self.revision)
		or !isfunction(self.OnAcceptContract)) then return false end

	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()

	return self:CanViewContracts() and character:GetID() == self.snapshotCharacterID
		and character:GetCrew() == self.snapshotOwner
end

function PANEL:CanViewContracts()
	local entity = self:GetAnchorEntity()
	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()

	return !self.bClosing and IsValid(entity) and character and client:Alive()
		and entity:GetOwnerCrew() != "" and entity:GetOwnerCrew() == character:GetCrew()
		and entity:IsConstructed() and entity:GetDemolitionProgress() == 0
		and entity:GetUser() == client and client:Get3D2DInteraction() == entity
end

function PANEL:OnAcceptContract(questID)
	self.waitingSince = RealTime()
	netstream.Start("ixCrewBountyAccept", self:GetAnchorEntity(), questID, self.revision)
end

function PANEL:AcceptSelected()
	if (!self:CanAccept()) then return end

	self.requestPending = true
	self:UpdateControls()
	self:OnAcceptContract(self.selectedID)
end

function PANEL:SetRequestPending(pending)
	self.requestPending = pending == true
	self:UpdateControls()
end

function PANEL:UpdateControls()
	if (self.detailSelectedID != self.selectedID) then
		self.detailSelectedID = self.selectedID
		self.detailPage, self.detailPageCount = 1, 1
		self.detailIdentity = nil
	end

	self.previous:SetEnabled(!self.requestPending and self.page > 1)
	self.next:SetEnabled(!self.requestPending and self.page < self.pageCount)
	self.accept:SetVisible(self.selected != nil)
	self.accept:SetEnabled(self:CanAccept())
	self.accept.phrase = self.requestPending and "bountyAccepting"
		or (self.selected and self.selected.status == "active" and "bountyQuestActive")
		or ((!isfunction(self.OnAcceptContract) or !isnumber(self.revision)) and "bountyServiceUnavailable")
		or (self.selected and self.selected.crewActive and "bountyJoinCrewQuest")
		or "bountyAccept"

	for _, button in ipairs(self.tabs) do
		button:SetEnabled(self.state == "ready" and !self.requestPending)
	end

	for _, row in ipairs(self.rows) do
		row:SetEnabled(!self.requestPending)
	end

	self:TrackTerminalState("board", table.concat({
		self.state,
		self.filter,
		self.page,
		self.pageCount,
		#self.filtered
	}, "\31"))
	self:TrackTerminalState("dossier", self:ContractMotionIdentity(self.selected))
	self.accept:TrackTerminalState("content", self.accept.phrase..tostring(self:CanAccept()))
	self:UpdateDetailControls()
end

function PANEL:UpdateDetailControls()
	local visible = self.selected != nil and (self.detailPageCount or 1) > 1
	self.detailPrevious:SetVisible(visible)
	self.detailNext:SetVisible(visible)
	self.detailPrevious:SetEnabled(!self.requestPending and (self.detailPage or 1) > 1)
	self.detailNext:SetEnabled(!self.requestPending and (self.detailPage or 1) < (self.detailPageCount or 1))
end

function PANEL:SetDetailPage(page)
	if (self.state != "ready" or self.requestPending or !self.selected or self.bClosing) then return end

	self.detailPage = math.Clamp(math.floor(tonumber(page) or 1), 1, self.detailPageCount or 1)
	self:TrackTerminalState("dossierPage", self.selectedID.."\31"..self.detailPage)
	self:UpdateDetailControls()
end

function PANEL:ContractMotionIdentity(contract)
	if (!contract) then return "" end

	local values = {}

	for index, field in ipairs(MOTION_FIELDS) do
		values[index] = tostring(contract[field] or "")
	end

	for _, objective in ipairs(istable(contract.objectives) and contract.objectives or {}) do
		for _, field in ipairs({"description", "progress", "max", "optional", "failed"}) do
			values[#values + 1] = tostring(objective[field] or "")
		end
	end

	return table.concat(values, "\31")
end

function PANEL:Think()
	if (self.bClosing) then return end

	self:UpdateTerminalMouseInput()

	local character = IsValid(LocalPlayer()) and LocalPlayer():GetCharacter()

	if (!self:CanViewContracts()
		or self.snapshotCharacterID and self.snapshotCharacterID != character:GetID()
		or self.snapshotOwner and self.snapshotOwner != character:GetCrew()) then
		self.revision, self.snapshotCharacterID, self.snapshotOwner, self.waitingSince = nil, nil, nil, nil
		self.contracts = {}
		self.nextRequest = 0

		if (self.state != "offline") then
			self:SetConnectionState("offline")
		end

		return
	end

	local now = RealTime()

	if (self.waitingSince) then
		if (now - self.waitingSince >= REQUEST_TIMEOUT) then
			self.waitingSince = nil
			self.nextRequest = now + REFRESH_INTERVAL
			self:SetConnectionState("error")
		end
	elseif (now >= (self.nextRequest or 0)) then
		self.waitingSince = now
		self.nextRequest = now + REFRESH_INTERVAL

		if (self.state != "ready") then
			self:SetConnectionState("loading")
		end

		netstream.Start("ixCrewBountyRefresh", self:GetAnchorEntity())
	end

	self.accept:SetEnabled(self:CanAccept())
end

function PANEL:DrawText(text, role, x, y, width, color, alignX, alignY)
	local font = self.fonts[role]
	text = GC.editor.Ellipsize(tostring(text):utf8upper(), font, width)
	draw.SimpleText(
		text,
		font,
		x,
		y,
		color or GC.colors.red,
		alignX or TEXT_ALIGN_LEFT,
		alignY or TEXT_ALIGN_TOP
	)
end

function PANEL:DrawLines(text, role, x, y, width, count, color)
	local font = self.fonts[role]
	local lines = GC.editor.WrapLines(tostring(text):utf8upper(), font, self:CanvasScale(width))
	surface.SetFont(font)
	local _, lineHeight = surface.GetTextSize("W")

	for index, line in ipairs(lines) do
		if (index > count) then break end

		self:DrawText(
			line,
			role,
			self:CanvasScale(x),
			self:CanvasScale(y) + (index - 1) * lineHeight,
			self:CanvasScale(width),
			color
		)
	end
end

function PANEL:PaintContractIdentity(contract)
	self:DrawLines(contract.name or L("bountyUnknownTarget"), "name", 24, 24, 704, 2)
	self:DrawLines(self:GetStatusText(contract), "small", 24, 156, 704, 1, GC.colors.redMid)
	self:DrawLines(
		L(contract.crewQuest and "bountyCrewQuest" or "bountyPersonalQuest"),
		"small",
		24,
		200,
		448,
		1,
		GC.colors.redMid
	)
	self:DrawText(
		L(contract.repeatable and "bountyRepeatable" or "bountyOneTime"),
		"small",
		self:CanvasScale(728),
		self:CanvasScale(200),
		self:CanvasScale(232),
		GC.colors.redMid,
		TEXT_ALIGN_RIGHT
	)

	surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 75)
	surface.DrawRect(
		self:CanvasScale(24),
		self:CanvasScale(240),
		self:CanvasScale(704),
		self:CanvasScale(CHROME.panelOutline)
	)
end

function PANEL:BuildDossierPages(contract)
	local identity = self:ContractMotionIdentity(contract)..self.fonts.name..L("bountyBriefing")
	if (self.detailIdentity == identity) then return end

	self.detailIdentity = identity
	local pages, page, y = {}, {}, self:CanvasScale(DOSSIER.contentTop)
	local bottom = self:CanvasScale(DOSSIER.contentBottom)
	local top = self:CanvasScale(DOSSIER.contentTop)
	local blocks = {}

	local function Block(text, role, width, color, progress)
		local lines = GC.editor.WrapLines(tostring(text):utf8upper(), self.fonts[role], self:CanvasScale(width))
		surface.SetFont(self.fonts[role])
		local _, height = surface.GetTextSize("W")
		blocks[#blocks + 1] = {
			lines = lines,
			role = role,
			width = width,
			color = color,
			height = height,
			progress = progress
		}
	end

	local name = contract.name or L("bountyUnknownTarget")
	if (#GC.editor.WrapLines(name:utf8upper(), self.fonts.name, self:CanvasScale(DOSSIER.width)) > 2) then
		Block(name, "body", DOSSIER.width)
	end

	if (contract.nodeTitle) then
		Block(contract.nodeTitle, "body", DOSSIER.width)
	end

	Block(L("bountyLocation"), "small", DOSSIER.width, GC.colors.redMid)
	Block(contract.location or L("bountyUnknownLocation"), "brief", DOSSIER.width, GC.colors.txDim)

	local objectives = istable(contract.objectives) and contract.objectives or {}
	local count = math.max(#objectives, tonumber(contract.objectiveCount) or #objectives)
	Block(L("bountyObjectives", count), "small", DOSSIER.width, GC.colors.redMid)

	for _, objective in ipairs(objectives) do
		local progress = L("bountyObjectiveProgress", objective.progress or 0, objective.max or 1)
		surface.SetFont(self.fonts.small)

		if (surface.GetTextSize(progress) > self:CanvasScale(DOSSIER.progressWidth)) then
			Block(objective.description or L("bountyUnspecified"), "body", DOSSIER.width)
			Block(progress, "small", DOSSIER.width)
		else
			Block(
				objective.description or L("bountyUnspecified"),
				"body",
				DOSSIER.objectiveWidth,
				nil,
				progress
			)
		end

		if (objective.failed) then
			Block(L("bountyObjectiveFailed"), "small", DOSSIER.width, GC.colors.redMid)
		elseif (objective.optional) then
			Block(L("bountyObjectiveOptional"), "small", DOSSIER.width, GC.colors.redMid)
		end
	end

	if (count > #objectives) then
		Block(L("bountyMoreObjectives", count - #objectives), "brief", DOSSIER.width, GC.colors.txDim)
	elseif (#objectives == 0) then
		Block(
			contract.objectives == nil and (contract.requirement or L("bountyUnspecified")) or L("bountyNoObjectives"),
			"body",
			DOSSIER.width
		)
	end

	Block(L("bountyBriefing"), "small", DOSSIER.width, GC.colors.redMid)
	Block(contract.briefing or L("bountyNoBriefing"), "brief", DOSSIER.width, GC.colors.txDim)
	local reward = self:GetRewardText(contract)
	surface.SetFont(self.fonts.reward)

	if (surface.GetTextSize(reward:utf8upper()) > self:CanvasScale(DOSSIER.width)) then
		Block(L("bountyReward"), "small", DOSSIER.width, GC.colors.redMid)
		Block(reward, "body", DOSSIER.width)
	end

	Block(contract.code or contract.id, "small", DOSSIER.width, GC.colors.redMid)

	for index, entry in ipairs(blocks) do
		local nextEntry = blocks[index + 1]
		local keepHeight = entry.height
		if (entry.role == "small" and nextEntry) then
			keepHeight = keepHeight + self:CanvasScale(DOSSIER.gap) + nextEntry.height
		elseif (entry.progress) then
			keepHeight = math.min(#entry.lines * entry.height, bottom - top)
		end

		if (y + keepHeight > bottom and #page > 0) then
			pages[#pages + 1], page, y = page, {}, top
		end

		for lineIndex, line in ipairs(entry.lines) do
			if (y + entry.height > bottom and #page > 0) then
				pages[#pages + 1], page, y = page, {}, top
			end

			page[#page + 1] = {
				text = line,
				role = entry.role,
				x = self:CanvasScale(DOSSIER.pad),
				y = y,
				width = self:CanvasScale(entry.width),
				color = entry.color
			}
			if (entry.progress and lineIndex == 1) then
				page[#page + 1] = {
					text = entry.progress,
					role = "small",
					x = self:CanvasScale(728),
					y = y,
					width = self:CanvasScale(DOSSIER.progressWidth),
					align = TEXT_ALIGN_RIGHT
				}
			end

			y = y + entry.height
		end

		y = y + self:CanvasScale(entry.role == "small" and DOSSIER.gap or DOSSIER.sectionGap)
	end

	if (#page > 0) then
		pages[#pages + 1] = page
	end

	self.detailPages, self.detailPageCount = pages, math.max(1, #pages)
	self.detailPage = math.Clamp(self.detailPage or 1, 1, self.detailPageCount)
	self:UpdateDetailControls()
end

function PANEL:PaintDossier(w, h)
	surface.SetDrawColor(GC.colors.bg1)
	surface.DrawRect(0, 0, w, h)
	surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 75)
	surface.DrawOutlinedRect(0, 0, w, h, self:CanvasScale(CHROME.panelOutline))
	self:DrawTerminalMotion("dossier", 0, 0, w, h)
	self:DrawTerminalMotion(
		"dossierPage",
		self:CanvasScale(24),
		self:CanvasScale(DOSSIER.contentTop),
		self:CanvasScale(DOSSIER.width),
		self:CanvasScale(DOSSIER.contentBottom - DOSSIER.contentTop)
	)

	local contract = self.selected
	if (!contract) then
		self:DrawLines(L("bountyDossier"), "name", 40, 330, 672, 2)
		self:DrawLines(L("bountySelectHint"), "brief", 40, 476, 672, 3, GC.colors.txDim)

		return
	end

	self:PaintContractIdentity(contract)
	self:BuildDossierPages(contract)

	for _, line in ipairs(self.detailPages[self.detailPage] or {}) do
		self:DrawText(line.text, line.role, line.x, line.y, line.width, line.color, line.align)
	end

	self:DrawText(
		L("bountyDetailsPage", self.detailPage, self.detailPageCount),
		"small",
		w * 0.5,
		self:CanvasScale(DOSSIER.navTop + DOSSIER.navHeight * 0.5),
		self:CanvasScale(352),
		GC.colors.redMid,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)
	self:DrawLines(L("bountyReward"), "small", 24, DOSSIER.rewardLabel, 704, 1, GC.colors.redMid)
	self:DrawText(
		self:GetRewardText(contract),
		"reward",
		self:CanvasScale(24),
		self:CanvasScale(DOSSIER.rewardValue),
		self:CanvasScale(704)
	)
	self:DrawLines(
		L(contract.status == "active" and "bountyJournalHint" or "bountyExplicitStartHint"),
		"small",
		24,
		DOSSIER.hint,
		704,
		1,
		GC.colors.redMid
	)
end

local gradUp = Material("vgui/gradient-u")
local gradDown = Material("vgui/gradient-d")
local gradR = Material("vgui/gradient-r")
local gradL = Material("vgui/gradient-l")

function PANEL:Paint(w, h)
	surface.SetDrawColor(GC.colors.ink)
	surface.DrawRect(0, 0, w, h)
	surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 255)

	local grid = self:CanvasScale(CANVAS.grid)
	if (grid <= 0) then return end

	for x = 0, w, grid do
		surface.DrawRect(x, 0, self:CanvasScale(5), h)
	end

	for y = 0, h, grid do
		surface.DrawRect(0, y, w, self:CanvasScale(5))
	end

	surface.SetMaterial(gradUp)
	surface.SetDrawColor(8, 8, 8, 255)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradDown)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradR)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetMaterial(gradL)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetDrawColor(GC.colors.red.r, GC.colors.red.g, GC.colors.red.b, 160)
	surface.DrawOutlinedRect(0, 0, w, h, self:CanvasScale(CHROME.outline))

	surface.DrawRect(
		self:CanvasScale(48),
		self:CanvasScale(194),
		self:CanvasScale(1304),
		self:CanvasScale(CHROME.panelOutline)
	)
	self:DrawText(
		L("bountyTitle"),
		"title",
		self:CanvasScale(48),
		self:CanvasScale(42),
		self:CanvasScale(1000)
	)
	self:DrawText(
		L("bountySubtitle"),
		"brief",
		self:CanvasScale(48),
		self:CanvasScale(136),
		self:CanvasScale(1304),
		GC.colors.txDim
	)
	self:DrawText(
		L(self.state == "ready" and "bountyBoard" or STATES[self.state].title),
		"small",
		self:CanvasScale(1352),
		self:CanvasScale(68),
		self:CanvasScale(272),
		GC.colors.red,
		TEXT_ALIGN_RIGHT
	)
	self:DrawText(
		L("bountyContracts", #self.filtered),
		"button",
		self:CanvasScale(48),
		self:CanvasScale(330),
		self:CanvasScale(520),
		GC.colors.redMid
	)
	self:DrawTerminalMotion(
		"board",
		self:CanvasScale(48),
		self:CanvasScale(392),
		self:CanvasScale(520),
		self:CanvasScale(816)
	)
	self:DrawText(
		L("bountyPage", self.page, self.pageCount),
		"small",
		self:CanvasScale(308),
		self:CanvasScale(1256),
		self:CanvasScale(192),
		GC.colors.redMid,
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_CENTER
	)

	if (#self.filtered == 0) then
		local state = STATES[self.state]
		self:DrawLines(L(state.title), "name", 72, 586, 472, 3)
		self:DrawLines(L(state.detail), "brief", 72, 802, 472, 5, GC.colors.txDim)
	end
end

vgui.Register("ixGCBountyTerminal", PANEL, "ixGCCrewTerminal")