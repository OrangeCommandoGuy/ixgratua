DEFINE_BASECLASS("ixGCCrewTerminal")

local redMain = Color(223, 62, 50, 255)

local function SyncTheme()
	local kit = ix.gratua and ix.gratua.colors
	if (!kit or !kit.red) then return end

	redMain.r, redMain.g, redMain.b = kit.red.r, kit.red.g, kit.red.b
end

SyncTheme()
hook.Add("GratuaThemeChanged", "ixGC3D2DMOBTheme", SyncTheme)

local gradUp = Material("vgui/gradient-u")
local gradDown = Material("vgui/gradient-d")
local gradR = Material("vgui/gradient-r")
local gradL = Material("vgui/gradient-l")

surface.CreateFont("GCMOBHeading3D2D", {
	font = "Sofia Sans",
	extended = true,
	size = 72,
	weight = 900,
	antialias = true
})

surface.CreateFont("GCMOBTitle3D2D", {
	font = "Sofia Sans",
	extended = true,
	size = 96,
	weight = 900,
	antialias = true
})

surface.CreateFont("GCMOBOwner3D2D", {
	font = "Sofia Sans",
	extended = true,
	size = 56,
	weight = 900,
	antialias = true
})

surface.CreateFont("GCMOBText3D2D", {
	font = "Sofia Sans",
	extended = true,
	size = 48,
	weight = 800,
	antialias = true
})

surface.CreateFont("GCMOBDetail3D2D", {
	font = "Sofia Sans",
	extended = true,
	size = 32,
	weight = 800,
	antialias = true
})

local PANEL = {}
local CANVAS = {
	width = 1200,
	height = 760,
	grid = 100,
	scanSpeed = 200,
	buttonBorder = 4,
	rowsPerPage = 3,
	rowHeight = 64,
	rowPitch = 72
}
local REFRESH_INTERVAL = 0.25
local cardColor = Color(8, 8, 8, 240)
local STRUCTURE_METRICS = {
	{"ready", "mobStructuresReady"},
	{"building", "mobStructuresBuilding"},
	{"demolishing", "mobStructuresDemolishing"}
}
local STRUCTURE_STATES = {
	ready = "mobStructureReady",
	building = "mobStructureBuilding",
	demolishing = "mobStructureDemolishing"
}

local function ClickBoundary(button)
	button.terminal:ToggleBoundary()
end

local function ClickInventory(button)
	button.terminal:OpenInventory()
end

local function ClickPage(button)
	button.terminal:ChangeStructurePage(button.step)
end

local function SortStructures(first, second)
	if (first.id != second.id) then
		return first.id < second.id
	end

	return first.uid < second.uid
end

local function PaintButton(button, w, h)
	local terminal = button.terminal
	local selected = button.kind == "boundary" and IsValid(ix.crew.mobBoundary)
		and ix.crew.mobBoundary == terminal:GetAnchorEntity()
	local enabled = button:IsEnabled()
	local hover, press, selection, ready = button:GetTerminalFeedback(selected)
	local border = math.max(1, math.Round(terminal:CanvasScale(CANVAS.buttonBorder)))

	surface.SetDrawColor(cardColor)
	surface.DrawRect(0, 0, w, h)
	surface.SetDrawColor(redMain.r, redMain.g, redMain.b, Lerp(ready, 55, 220))
	surface.DrawOutlinedRect(0, 0, w, h, border)

	local fill = math.max(selection * 70, hover * 30) + press * 30
	if (fill > 0) then
		surface.SetDrawColor(redMain.r, redMain.g, redMain.b, fill)
		surface.DrawRect(0, 0, w, h)
	end

	local boundaryKey = selected and "mobHideBoundary" or "mobShowBoundary"
	local key = button.kind == "boundary" and boundaryKey or button.phrase
	local text = L(key):utf8upper()
	text = ix.gratua.editor.Ellipsize(text, "GCMOBText3D2D", w - terminal:CanvasScale(40))
	draw.SimpleText(text, "GCMOBText3D2D", w * 0.5, h * 0.5, redMain, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

function PANEL:CanvasScale(value)
	return ix.gratua.Scale(value) / ix.gratua.Scale(1) * (self.canvasUnit or 1)
end

function PANEL:AddTerminalButton(kind, phrase, callback)
	local button = self:Add("ixGCCrewTerminalButton")
	button:SetText("")
	button:SetCursor("hand")
	button:SetMouseInputEnabled(true)
	button.terminal = self
	button.kind, button.phrase = kind, phrase
	button.Paint, button.OnTerminalClick = PaintButton, callback
	self.buttons[kind] = button

	return button
end

function PANEL:Init()
	self:SetSize(self:CanvasScale(CANVAS.width), self:CanvasScale(CANVAS.height))
	self:SetPaintedManually(true)
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
	self.buttons = {}
	self.structurePage = 1
	self:AddTerminalButton("boundary", "mobShowBoundary", ClickBoundary)
	self:AddTerminalButton("inventory", "mobOpenInventory", ClickInventory)
	self:AddTerminalButton("previous", "mobPreviousPage", ClickPage).step = -1
	self:AddTerminalButton("next", "mobNextPage", ClickPage).step = 1
	self:PerformLayout(CANVAS.width, CANVAS.height)
	self:RefreshData()
end

function PANEL:OnAnchored()
	self:RefreshData()
end

function PANEL:PerformLayout(w, h)
	self.canvasUnit = math.min(w / CANVAS.width, h / CANVAS.height)
	local button = self.buttons.boundary
	button:SetPos(self:CanvasScale(60), self:CanvasScale(648))
	button:SetSize(self:CanvasScale(516), self:CanvasScale(92))
	button = self.buttons.inventory
	button:SetPos(self:CanvasScale(624), self:CanvasScale(648))
	button:SetSize(self:CanvasScale(516), self:CanvasScale(92))
	button = self.buttons.previous
	button:SetPos(self:CanvasScale(846), self:CanvasScale(376))
	button:SetSize(self:CanvasScale(72), self:CanvasScale(48))
	button = self.buttons.next
	button:SetPos(self:CanvasScale(1068), self:CanvasScale(376))
	button:SetSize(self:CanvasScale(72), self:CanvasScale(48))
end

function PANEL:RefreshStructureOverview()
	self.structureRows = {}
	self.structureTotals = {ready = 0, building = 0, demolishing = 0}

	for uid, placed in pairs(self.crew and self.crew.structures or {}) do
		if (!istable(placed) or !isstring(placed.id)) then continue end

		local def = ix.crew:GetStructure(placed.id)
		if (!def) then continue end

		local construction = ix.crew.SanitizeStructureProgress(
			placed.constructionProgress,
			placed.blueprint and 0 or 1
		)
		local demolition = ix.crew.SanitizeStructureProgress(placed.demolitionProgress, 0)
		local state, progress = "ready", nil

		if (demolition > 0) then
			state, progress = "demolishing", demolition
		elseif (placed.blueprint or construction < 1) then
			state, progress = "building", construction
		end

		self.structureTotals[state] = self.structureTotals[state] + 1
		self.structureRows[#self.structureRows + 1] = {
			uid = tostring(uid),
			id = placed.id,
			nameKey = def.name or "structureUnknown",
			state = state,
			progress = progress and math.Round(progress * 100) or nil
		}
	end

	table.sort(self.structureRows, SortStructures)
	self.structurePages = math.max(1, math.ceil(#self.structureRows / CANVAS.rowsPerPage))
	self.structurePage = math.Clamp(self.structurePage or 1, 1, self.structurePages)

	for index = 1, CANVAS.rowsPerPage do
		local row = self.structureRows[(self.structurePage - 1) * CANVAS.rowsPerPage + index]
		local identity = row and table.concat({row.uid, row.id, row.nameKey, row.state, row.progress or ""}, "\31")
		self:TrackTerminalState("structure"..index, identity)
	end
end

function PANEL:RefreshData()
	local entity = self:GetAnchorEntity()
	self.crew, self.owner, self.radius = nil, nil, nil
	self.active = false
	self.reason = "mobUnavailable"

	if (IsValid(entity)) then
		self.crew, self.reason = entity:GetTerminalCrew()
		local owner = entity:GetOwnerCrew()

		if (owner != "") then
			self.owner = self.crew and (self.crew.name or self.crew.id) or owner
			self.active = entity:IsConstructed() and entity:GetDemolitionProgress() == 0
			self.radius = entity:GetBuildRadius()
		end
	end

	self:RefreshStructureOverview()

	local visible = self.owner != nil and self.active
	local enabled = self:CanOperate()
	self.buttons.boundary:SetVisible(visible)
	self.buttons.boundary:SetEnabled(enabled)
	self.buttons.inventory:SetVisible(visible)
	self.buttons.inventory:SetEnabled(enabled)
	self.buttons.previous:SetVisible(self.crew != nil and self.structurePages > 1)
	self.buttons.previous:SetEnabled(enabled and self.structurePage > 1)
	self.buttons.next:SetVisible(self.crew != nil and self.structurePages > 1)
	self.buttons.next:SetEnabled(enabled and self.structurePage < self.structurePages)
	self:TrackTerminalState("claim", table.concat({
		self.owner or "",
		tostring(self.active),
		self.radius or "",
		self.reason or ""
	}, "\31"))
end

function PANEL:CanOperate()
	local entity = self:GetAnchorEntity()
	local client = LocalPlayer()

	return !self.bClosing and self.crew != nil and self.active and IsValid(entity) and IsValid(client) and client:Alive()
		and entity:GetUser() == client and client:Get3D2DInteraction() == entity
end

function PANEL:ToggleBoundary()
	self:RefreshData()
	if (!self:CanOperate()) then return end

	local entity = self:GetAnchorEntity()
	ix.crew.mobBoundary = ix.crew.mobBoundary != entity and entity or nil
	ix.crew.mobBoundaryCharacter = ix.crew.mobBoundary and LocalPlayer():GetCharacter():GetID() or nil
end

function PANEL:ChangeStructurePage(step)
	self:RefreshData()
	if (!self:CanOperate()) then return end

	self.structurePage = math.Clamp(self.structurePage + step, 1, self.structurePages)
	self:RefreshData()
end

function PANEL:OpenInventory()
	self:RefreshData()
	if (!self:CanOperate()) then return end

	netstream.Start("ixCrewMOBInventory", self:GetAnchorEntity())
end

function PANEL:Think()
	self:UpdateTerminalMouseInput()

	if (RealTime() < (self.nextRefresh or 0)) then return end

	self.nextRefresh = RealTime() + REFRESH_INTERVAL
	self:RefreshData()
end

function PANEL:DrawText(text, font, x, y, width, color)
	text = ix.gratua.editor.Ellipsize(tostring(text):utf8upper(), font, self:CanvasScale(width))
	draw.SimpleText(
		text,
		font,
		self:CanvasScale(x),
		self:CanvasScale(y),
		color or redMain,
		TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
end

function PANEL:DrawStructureOverview()
	if (!self.crew) then
		self:DrawText(L(self.reason or "mobAccessDenied"), "GCMOBText3D2D", 60, 432, 1080)

		return
	end

	for index, metric in ipairs(STRUCTURE_METRICS) do
		local x = 60 + (index - 1) * 372
		self:DrawText(self.structureTotals[ metric[1] ], "GCMOBText3D2D", x, 290, 336)
		self:DrawText(L(metric[2]), "GCMOBDetail3D2D", x, 344, 336)
	end

	self:DrawText(L("mobStructureOverview"), "GCMOBText3D2D", 60, 376, 744)

	if (self.structurePages > 1) then
		self:DrawText(
			L("mobStructurePage", self.structurePage, self.structurePages),
			"GCMOBDetail3D2D",
			930,
			384,
			126
		)
	end

	if (#self.structureRows == 0) then
		self:DrawText(L("mobNoStructures"), "GCMOBText3D2D", 60, 462, 1080)

		return
	end

	local first = (self.structurePage - 1) * CANVAS.rowsPerPage + 1
	local last = math.min(first + CANVAS.rowsPerPage - 1, #self.structureRows)

	for index = first, last do
		local row = self.structureRows[index]
		local y = 432 + (index - first) * CANVAS.rowPitch
		local phrase = STRUCTURE_STATES[row.state]
		local status = row.progress and L(phrase, row.progress) or L(phrase)
		self:DrawTerminalMotion(
			"structure"..(index - first + 1),
			self:CanvasScale(60),
			self:CanvasScale(y),
			self:CanvasScale(1080),
			self:CanvasScale(CANVAS.rowHeight)
		)
		surface.SetDrawColor(redMain.r, redMain.g, redMain.b, 18)
		surface.DrawRect(
			self:CanvasScale(60),
			self:CanvasScale(y),
			self:CanvasScale(1080),
			self:CanvasScale(CANVAS.rowHeight)
		)
		surface.SetDrawColor(redMain.r, redMain.g, redMain.b, 150)
		surface.DrawRect(
			self:CanvasScale(60),
			self:CanvasScale(y),
			self:CanvasScale(CANVAS.buttonBorder),
			self:CanvasScale(CANVAS.rowHeight)
		)
		self:DrawText(L(row.nameKey), "GCMOBText3D2D", 84, y + 8, 688)
		self:DrawText(status, "GCMOBDetail3D2D", 810, y + 16, 306)
	end
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(8, 8, 8, 255)
	surface.DrawRect(0, 0, w, h)

	surface.SetDrawColor(redMain.r, redMain.g, redMain.b, 255)
	local gridSize = self:CanvasScale(CANVAS.grid)
	local offsetX = (w % gridSize) / 2
	local offsetY = (h % gridSize) / 2

	for x = offsetX, w, gridSize do
		surface.DrawRect(x, 0, 5, h)
	end

	for y = offsetY, h, gridSize do
		surface.DrawRect(0, y, w, 5)
	end

	local scanY = (CurTime() * CANVAS.scanSpeed) % h
	surface.SetDrawColor(redMain.r, redMain.g, redMain.b, 35)
	surface.DrawRect(0, scanY, w, 3)

	surface.SetMaterial(gradUp)
	surface.SetDrawColor(8, 8, 8, 255)
	surface.DrawTexturedRect(0, 0, w, h)
	surface.SetMaterial(gradDown)
	surface.DrawTexturedRect(0, 0, w, h)
	surface.SetMaterial(gradR)
	surface.DrawTexturedRect(0, 0, w, h)
	surface.SetMaterial(gradL)
	surface.DrawTexturedRect(0, 0, w, h)

	surface.SetDrawColor(redMain.r, redMain.g, redMain.b, 150)
	surface.DrawOutlinedRect(0, 0, w, h, 3)
	self:DrawText(L("mobTitle"), "GCMOBTitle3D2D", 60, 26, 240, redMain)
	local subtitle = ix.gratua.editor.TruncLines(
		L("mobSubtitle"):utf8upper(),
		"GCMOBText3D2D",
		self:CanvasScale(780),
		2
	)

	for index, line in ipairs(subtitle) do
		self:DrawText(line, "GCMOBText3D2D", 360, 34 + (index - 1) * 52, 780)
	end

	if (!self.owner) then
		self:DrawText(L(self.reason or "mobUnavailable"), "GCMOBHeading3D2D", 60, 277, 1080, redMain)

		if (self.reason == "mobUnassigned") then
			self:DrawText(L("mobUnassignedDetail"), "GCMOBText3D2D", 60, 364, 1080)
		end

		return
	end

	self:DrawTerminalMotion(
		"claim",
		self:CanvasScale(60),
		self:CanvasScale(132),
		self:CanvasScale(1080),
		self:CanvasScale(142)
	)
	self:DrawText(
		L(self.active and "mobClaimed" or "mobClaimInactive"),
		"GCMOBDetail3D2D",
		60,
		132,
		552
	)
	local lines = ix.gratua.editor.TruncLines(
		self.owner:utf8upper(),
		"GCMOBOwner3D2D",
		self:CanvasScale(1080),
		2
	)

	for index, line in ipairs(lines) do
		self:DrawText(line, "GCMOBOwner3D2D", 60, 164 + (index - 1) * 60, 1080)
	end

	if (self.active) then
		self:DrawText(L("mobRadius", self.radius), "GCMOBDetail3D2D", 650, 132, 490)
	end

	surface.SetDrawColor(redMain.r, redMain.g, redMain.b, 150)
	surface.DrawRect(self:CanvasScale(60), self:CanvasScale(282), self:CanvasScale(1080), self:CanvasScale(3))
	self:DrawStructureOverview()
end

vgui.Register("ixGCMOBTerminal", PANEL, "ixGCCrewTerminal")
