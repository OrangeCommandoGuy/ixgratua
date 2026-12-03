DEFINE_BASECLASS("ixGCCrewTerminal")

local redMain = Color(223, 62, 50)
local textColor = Color(232, 225, 210)
local dimColor = Color(158, 151, 134)
local panelColor = Color(15, 15, 15, 245)

local function SyncTheme()
	local kit = ix.gratua and ix.gratua.colors
	if (!kit or !kit.red) then return end

	redMain.r, redMain.g, redMain.b = kit.red.r, kit.red.g, kit.red.b
	dimColor.r, dimColor.g, dimColor.b = kit.txDim.r, kit.txDim.g, kit.txDim.b
end

SyncTheme()
hook.Add("GratuaThemeChanged", "ixGC3D2DDepotTheme", SyncTheme)

local gradUp = Material("vgui/gradient-u")
local gradDown = Material("vgui/gradient-d")
local gradR = Material("vgui/gradient-r")
local gradL = Material("vgui/gradient-l")

local FONT_SIZES = {Title = 96, Heading = 52, Value = 72, Text = 42}

for name, size in pairs(FONT_SIZES) do
	surface.CreateFont("GCDepot"..name.."3D2D", {
		font = "Sofia Sans",
		extended = true,
		size = size,
		weight = name == "Text" and 600 or 900,
		antialias = true
	})
end

local PANEL = {}
local CANVAS = {width = 1800, height = 1610, rows = 7, grid = 100, scanSpeed = 200}
local UPDATE_INTERVAL = 0.25
local REQUEST_INTERVAL = 0.3
local RESULT_DURATION = 5
local PARAGRAPH_LINE_SPACING = 58
local CARRIAGE_RETURN = string.char(13)
local RESOURCES = {
	{key = "credits", label = "depotCredits"},
	{key = "rawMaterials", label = "depotScrap"},
	{key = "materials", label = "depotMaterials"},
	{key = "hqMaterials", label = "depotParts"}
}

local function SortEntries(a, b)
	if (a.name != b.name) then return a.name < b.name end

	return a.key < b.key
end

local function ClickButton(button)
	button.terminal:HandleAction(button.action, button.value)
end

local function PaintButton(button, w, h)
	local terminal = button.terminal
	local enabled = button:IsEnabled()
	local entry = button.action == "select" and terminal.entries[(terminal.page - 1) * CANVAS.rows + button.value]
	local selected = entry and entry.key == terminal.selectedKey or terminal.mode == button.action
	local hover, press, selection = button:GetTerminalFeedback(selected)
	surface.SetDrawColor(panelColor)
	surface.DrawRect(0, 0, w, h)
	surface.SetDrawColor(redMain.r, redMain.g, redMain.b, Lerp(selection, 55, 180) + press * 35)
	surface.DrawOutlinedRect(0, 0, w, h, 2)

	local fill = math.max(selection * 45, hover * 20) + press * 20
	if (fill > 0) then
		surface.SetDrawColor(redMain.r, redMain.g, redMain.b, fill)
		surface.DrawRect(0, 0, w, h)
	end

	button:DrawTerminalMotion("content", 0, 0, w, h)
	local color = enabled and textColor or dimColor
	if (entry) then
		terminal:DrawText(entry.name, "GCDepotHeading3D2D", 24, 10, 1060, color)
		terminal:DrawText(
			entry.eligible and entry.category or L("depotCustomItemShort"),
			"GCDepotText3D2D",
			24,
			68,
			500,
			dimColor
		)
		terminal:DrawText("#"..entry.key, "GCDepotText3D2D", 1080, 68, 525, color, TEXT_ALIGN_RIGHT)

		return
	end

	local caption = button.phrase and L(button.phrase) or tostring(button.value or "")
	if (button.action == "locker") then
		caption = L(terminal.isOpen and "depotCloseLocker" or "depotOpenLocker")
	end

	if (button.action == "transfer") then
		caption = L(terminal.mode == "withdraw" and "depotWithdrawItem" or "depotDepositItem")
	end

	caption = ix.gratua.editor.Ellipsize(caption:utf8upper(), "GCDepotText3D2D", w - terminal:CanvasScale(40))
	draw.SimpleText(caption, "GCDepotText3D2D", w * 0.5, h * 0.5, color, TEXT_ALIGN_CENTER, TEXT_ALIGN_CENTER)
end

function PANEL:CanvasScale(value)
	return ix.gratua.Scale(value) / ix.gratua.Scale(1) * (self.canvasUnit or 1)
end

function PANEL:Init()
	self:SetSize(self:CanvasScale(CANVAS.width), self:CanvasScale(CANVAS.height))
	self:SetPaintedManually(true)
	self:SetMouseInputEnabled(false)
	self:SetKeyboardInputEnabled(false)
	self.mode, self.page = "withdraw", 1
	self.entries, self.buttons, self.rowButtons = {}, {}, {}
	self:AddButton("locker")
	self:AddButton("withdraw", "depotStock")
	self:AddButton("deposit", "depotInventory")

	self:AddButton("transfer")
	self:AddButton("previous", "depotPrevious")
	self:AddButton("next", "depotNext")

	for index = 1, CANVAS.rows do
		self.rowButtons[index] = self:AddButton("select", nil, index)
	end

	self:PerformLayout(CANVAS.width, CANVAS.height)
	self:RefreshData()
end

function PANEL:AddButton(action, phrase, value)
	local button = self:Add("ixGCCrewTerminalButton")
	button:SetText("")
	button:SetCursor("hand")
	button:SetMouseInputEnabled(true)
	button.terminal, button.action, button.phrase, button.value = self, action, phrase, value
	button.Paint, button.OnTerminalClick = PaintButton, ClickButton
	if (action != "select") then
		self.buttons[action] = button
	end

	return button
end

function PANEL:OnAnchored()
	self.selectedKey = nil
	self:RefreshData()
end

function PANEL:PerformLayout(w, h)
	self.canvasUnit = math.min(w / CANVAS.width, h / CANVAS.height)
	local placements = {
		locker = {1230, 90, 525, 108},
		withdraw = {45, 482, 530, 90},
		deposit = {600, 482, 555, 90},
		transfer = {1230, 1140, 525, 108},
		previous = {45, 1480, 200, 90},
		next = {955, 1480, 200, 90}
	}

	for action, rect in pairs(placements) do
		local button = self.buttons[action]
		button:SetPos(self:CanvasScale(rect[1]), self:CanvasScale(rect[2]))
		button:SetSize(self:CanvasScale(rect[3]), self:CanvasScale(rect[4]))
	end

	for index, button in ipairs(self.rowButtons) do
		button:SetPos(self:CanvasScale(45), self:CanvasScale(590 + (index - 1) * 120))
		button:SetSize(self:CanvasScale(1110), self:CanvasScale(112))
	end
end

function PANEL:RefreshData()
	local entity = self:GetAnchorEntity()
	self.crew, self.depot, self.reason = nil, nil, "depotUnavailable"
	self.entries, self.isOpen = {}, false

	if (IsValid(entity)) then
		self.crew, self.depot, self.reason = entity:GetDepotData()
		self.isOpen = entity:GetOpen()
	end

	if (self.depot) then
		if (self.mode == "withdraw") then
			for _, stored in pairs(self.depot.items or {}) do
				local item = ix.crew:GetDepotItem(stored)
				if (item) then
					self.entries[#self.entries + 1] = {
						key = item.id,
						name = item:GetName(),
						description = item:GetDescription(),
						category = item.category or L("depotInventoryItem"),

						eligible = ix.crew:CanStoreDepotItemData(item.data, item.isBag)
					}
				end
			end
		else
			local character = LocalPlayer():GetCharacter()
			local inventory = character and character:GetInventory()

			for _, item in pairs(inventory and inventory:GetItems(true) or {}) do
				self.entries[#self.entries + 1] = {
					key = item.id,
					name = item:GetName(),
					description = item:GetDescription(),
					category = item.category or L("depotInventoryItem"),

					eligible = ix.crew:CanStoreDepotItemData(item.data, item.isBag)
				}
			end
		end
	end

	table.sort(self.entries, SortEntries)
	self.page = math.Clamp(self.page, 1, self:GetPageCount())

	self:UpdateButtons()
end

function PANEL:GetPageCount()
	return math.max(1, math.ceil(#self.entries / CANVAS.rows))
end

function PANEL:GetSelection()
	for _, entry in ipairs(self.entries) do
		if (entry.key == self.selectedKey) then return entry end
	end
end

function PANEL:CanOperate()
	local entity = self:GetAnchorEntity()
	local client = LocalPlayer()

	return !self.bClosing and self.depot != nil and IsValid(entity) and IsValid(client) and client:Alive()
		and entity:IsConstructed() and entity:GetDemolitionProgress() == 0
		and entity:GetUser() == client and client:Get3D2DInteraction() == entity
end

function PANEL:GetTransferReason()
	if (!self:CanOperate()) then return self.reason or "depotUnavailable" end
	if (self.depot.ready == false) then return "depotSyncing" end
	if (!self.isOpen) then return "depotMustOpen" end

	local entry = self:GetSelection()
	if (!entry) then return "depotSelectItem" end

	if (self.mode == "withdraw"
		and !ix.crew:DataMemberHasPermission(self.crew, LocalPlayer():GetCharacter():GetID(), "manageItems")) then
		return "crewNoPermission"
	end

	if (!entry.eligible) then return "depotCustomItem" end
	if (self.mode == "deposit" and ix.crew:GetDepotItemCount(self.depot) >= ix.config.Get("crewItemCapacity", 100)) then
		return "recipeDepotFull"
	end
end

function PANEL:UpdateButtons()
	local operate = self:CanOperate()
	local ready = operate and RealTime() >= (self.nextRequest or 0)
	local transferReason = self:GetTransferReason()
	self.buttons.locker:SetEnabled(ready)
	self.buttons.withdraw:SetEnabled(operate)
	self.buttons.deposit:SetEnabled(operate)
	self.buttons.previous:SetEnabled(operate and self.page > 1)
	self.buttons.next:SetEnabled(operate and self.page < self:GetPageCount())
	self.buttons.transfer:SetEnabled(ready and !transferReason)

	for index, button in ipairs(self.rowButtons) do
		local entry = self.entries[(self.page - 1) * CANVAS.rows + index]
		button:TrackTerminalState("content", entry and table.concat({
			self.mode,
			entry.key,
			entry.name,
			entry.description or "",
			entry.category,
			tostring(entry.eligible)
		}, "\31"))
		button:SetVisible(entry != nil)
		button:SetEnabled(operate)
	end

	local selected = self:GetSelection()
	self:TrackTerminalState("dossier", selected and table.concat({
		self.mode,
		selected.key,
		selected.name,
		selected.description or "",
		tostring(selected.eligible)
	}, "\31"))
	self:TrackTerminalState("readiness", table.concat({
		tostring(ready),
		tostring(self.isOpen),
		transferReason or ""
	}, "\31"))

	local resources = {}

	for index, resource in ipairs(RESOURCES) do
		resources[index] = self.depot and (self.depot[resource.key] or 0) or ""
	end

	self:TrackTerminalState("resources", table.concat(resources, "\31"))
	local result = self:GetDisplayedDepotResult()
	self:TrackTerminalState("result", result and table.concat({result.at, result.message, result.amount or ""}, "\31"))
end

function PANEL:GetDisplayedDepotResult()
	local entity = self:GetAnchorEntity()
	local result = IsValid(entity) and entity.ixDepotResult
	local character = LocalPlayer():GetCharacter()

	if (result and character and result.characterID == character:GetID() and RealTime() - result.at < RESULT_DURATION) then
		return result
	end
end

function PANEL:RequestAction(action, itemID, amount)
	self:RefreshData()
	if (!self:CanOperate() or RealTime() < (self.nextRequest or 0)) then return false end

	self.nextRequest = RealTime() + REQUEST_INTERVAL
	netstream.Start("ixCrewDepotAction", self:GetAnchorEntity(), action, itemID, amount)
	self:UpdateButtons()

	return true
end

function PANEL:OpenDepot()
	return self:RequestAction("open")
end

function PANEL:CloseDepot()
	return self:RequestAction("close")
end

function PANEL:RequestTransfer()
	self:RefreshData()
	if (self:GetTransferReason()) then return false end

	return self:RequestAction(self.mode, self:GetSelection().key, 1)
end

function PANEL:HandleAction(action, value)
	if (self.bClosing) then return end

	self:RefreshData()
	if (action == "locker") then
		if (self.isOpen) then
			self:CloseDepot()
		else
			self:OpenDepot()
		end
	elseif (action == "transfer") then
		self:RequestTransfer()
	elseif (action == "withdraw" or action == "deposit") then
		self.mode, self.page, self.selectedKey = action, 1, nil
	elseif (action == "select") then
		local entry = self.entries[(self.page - 1) * CANVAS.rows + value]
		self.selectedKey = entry and entry.key or nil
	elseif (action == "previous" or action == "next") then
		self.page = math.Clamp(self.page + (action == "next" and 1 or -1), 1, self:GetPageCount())
	end

	self:RefreshData()
end

function PANEL:OnMouseWheeled(delta)
	if (delta != 0) then
		self:HandleAction(delta < 0 and "next" or "previous")
	end

	return true
end

function PANEL:Think()
	self:UpdateTerminalMouseInput()

	if (RealTime() < (self.nextUpdate or 0)) then return end

	self.nextUpdate = RealTime() + UPDATE_INTERVAL
	self:RefreshData()
end

function PANEL:DrawText(text, font, x, y, width, color, align)
	text = ix.gratua.editor.Ellipsize(tostring(text):utf8upper(), font, self:CanvasScale(width))
	draw.SimpleText(
		text,
		font,
		self:CanvasScale(x),
		self:CanvasScale(y),
		color or textColor,
		align or TEXT_ALIGN_LEFT,
		TEXT_ALIGN_TOP
	)
end

function PANEL:DrawParagraph(text, font, x, y, width, count, color, height)
	text = tostring(text or ""):utf8upper()
	text = text:gsub(CARRIAGE_RETURN.."\n", "\n"):gsub(CARRIAGE_RETURN, "\n"):gsub("[	\v\f]", " ")
	width = self:CanvasScale(width)
	surface.SetFont(font)
	local _, fontHeight = surface.GetTextSize("Hg")
	local lineSpacing = math.max(fontHeight, self:CanvasScale(PARAGRAPH_LINE_SPACING))

	if (height) then
		count = math.min(count, math.floor((self:CanvasScale(height) - fontHeight) / lineSpacing) + 1)
	end

	if (text == "" or width <= 0 or count <= 0) then return end

	local lines = {}

	for paragraph in (text.."\n"):gmatch("(.-)\n") do
		local wrapped = ix.gratua.editor.TruncLines(paragraph, font, width, count + 1 - #lines)
		if (#wrapped == 0) then
			wrapped[1] = ""
		end

		for _, line in ipairs(wrapped) do
			lines[#lines + 1] = line
		end

		if (#lines > count) then break end
	end

	if (#lines > count) then
		lines[count] = ix.gratua.editor.Ellipsize(lines[count].."…", font, width)
	end

	x, y = self:CanvasScale(x), self:CanvasScale(y)

	for index = 1, math.min(count, #lines) do
		draw.SimpleText(
			lines[index],
			font,
			x,
			y + (index - 1) * lineSpacing,
			color or textColor,
			TEXT_ALIGN_LEFT,
			TEXT_ALIGN_TOP
		)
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

	surface.SetDrawColor(141, 141, 141, 35)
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
	self:DrawText(L("depotTitle"), "GCDepotTitle3D2D", 45, 35, 1110, redMain)
	self:DrawText(
		self.crew and (self.crew.name or self.crew.id) or L(self.reason or "depotUnavailable"),
		"GCDepotHeading3D2D",
		45,
		148,
		1110
	)
	self:DrawTerminalMotion(
		"readiness",
		self:CanvasScale(1230),
		self:CanvasScale(35),
		self:CanvasScale(525),
		self:CanvasScale(50)
	)
	self:DrawText(
		L(self.isOpen and "depotOpenState" or "depotClosedState"),
		"GCDepotText3D2D",
		1230,
		35,
		525,
		self.isOpen and redMain or dimColor
	)

	for index, resource in ipairs(RESOURCES) do
		local x = 45 + (index - 1) * 435
		surface.SetDrawColor(panelColor)
		surface.DrawRect(
			self:CanvasScale(x),
			self:CanvasScale(252),
			self:CanvasScale(405),
			self:CanvasScale(190)
		)
		self:DrawTerminalMotion(
			"resources",
			self:CanvasScale(x),
			self:CanvasScale(252),
			self:CanvasScale(405),
			self:CanvasScale(190)
		)
		self:DrawText(L(resource.label), "GCDepotText3D2D", x + 20, 270, 365, dimColor)
		self:DrawText(
			self.depot and (self.depot[resource.key] or 0) or "—",
			"GCDepotValue3D2D",
			x + 20,
			320,
			365
		)

		if (self.depot and resource.key != "credits") then
			local capacity = ix.crew:GetMaterialCapacity(resource.key, self.crew.level or 1)
			self:DrawText(L("depotCapacity", capacity), "GCDepotText3D2D", x + 20, 397, 365, dimColor)
		end
	end

	if (!self.depot) then
		self:DrawParagraph(
			L(self.reason or "depotUnavailable"),
			"GCDepotHeading3D2D",
			70,
			670,
			1060,
			3,
			dimColor,
			780
		)

		return
	end

	surface.SetDrawColor(redMain.r, redMain.g, redMain.b, 80)
	surface.DrawRect(
		self:CanvasScale(1190),
		self:CanvasScale(482),
		self:CanvasScale(2),
		self:CanvasScale(1088)
	)
	self:DrawText(L("depotTransfer"), "GCDepotHeading3D2D", 1230, 498, 525, redMain)
	self:DrawTerminalMotion(
		"dossier",
		self:CanvasScale(1230),
		self:CanvasScale(622),
		self:CanvasScale(525),
		self:CanvasScale(468)
	)
	local entry = self:GetSelection()
	self:DrawParagraph(
		entry and entry.name or L("depotSelectItem"),
		"GCDepotHeading3D2D",
		1230,
		642,
		525,
		3,
		nil,
		180
	)

	if (entry) then
		self:DrawParagraph(L("depotItemID", entry.key), "GCDepotText3D2D", 1230, 842, 525, 2, dimColor, 100)
		self:DrawParagraph(entry.description or "", "GCDepotText3D2D", 1230, 962, 525, 3, dimColor, 128)
	end

	local message = self:GetTransferReason()
	local result = self:GetDisplayedDepotResult()

	if (result) then
		message = L(result.message, result.amount)
	else
		message = message and L(message) or L("depotDirectTransfer")
	end

	self:DrawTerminalMotion(
		"result",
		self:CanvasScale(1230),
		self:CanvasScale(1270),
		self:CanvasScale(525),
		self:CanvasScale(180)
	)
	self:DrawParagraph(message, "GCDepotText3D2D", 1230, 1290, 525, 3, dimColor, 160)
	self:DrawText(
		L("depotItemCount", ix.crew:GetDepotItemCount(self.depot), ix.config.Get("crewItemCapacity", 100)),
		"GCDepotText3D2D",
		1230,
		1480,
		525,
		dimColor
	)
	self:DrawText(
		L("depotPage", self.page, self:GetPageCount()),
		"GCDepotHeading3D2D",
		600,
		1490,
		550,
		dimColor,
		TEXT_ALIGN_CENTER
	)

	if (#self.entries == 0) then
		self:DrawParagraph(
			L(self.mode == "withdraw" and "depotEmptyStock" or "depotEmptyInventory"),
			"GCDepotHeading3D2D",
			70,
			690,
			1060,
			3,
			dimColor,
			760
		)
	end
end

vgui.Register("ixGCDepotTerminal", PANEL, "ixGCCrewTerminal")