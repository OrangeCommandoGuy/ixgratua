local GC = ix.gratua

local MONEY_LAYOUT = {
	height = 64,
	caption = 18,
	rowY = 24,
	rowHeight = 36,
	balance = 200,
	button = 164,
	gap = 12
}

local PANEL = {}

function PANEL:BigRange()
	return false
end

function PANEL:ReadoutW()
	surface.SetFont(GC.GetFont("val", 19))

	return math.max(GC.Scale(54), surface.GetTextSize(self:FormatValue(self:GetMax())) + GC.Scale(22))
end

vgui.Register("ixStorageMoneySlider", PANEL, "ixGratuaNumberSlider")

PANEL = {}

AccessorFunc(PANEL, "money", "Money", FORCE_NUMBER)

function PANEL:Init()
	self:SetTall(GC.Scale(MONEY_LAYOUT.height))
	self.caption = self:Add("ixGratuaLabel")
	self.caption:SetPreset("sub")
	self.caption:SetTextSize(14)
	self.row = self:Add("Panel")

	self.moneyLabel = self.row:Add("ixGratuaLabel")
	self.moneyLabel:SetPreset("val")
	self.moneyLabel:SetTextSize(22)
	self.moneyLabel:SetTextColor(GC.colors.amber)
	self.moneyLabel:SetAlignY(TEXT_ALIGN_CENTER)
	self.moneyLabel:SetText("0")

	self.amountSlider = self.row:Add("ixStorageMoneySlider")
	self.amountSlider:SetRange(0, 0, 0)
	self.amountSlider:SetFormat("money")
	self.amountSlider:SetAccent(GC.colors.amber)
	self.amountSlider:SetValue(0, true)
	self.amountSlider:SetTooltip(L("gcStorAmount"))

	self.transferButton = self.row:Add("ixGratuaButton")
	self.transferButton:SetButtonStyle("outline")
	self.transferButton:SetTextSizeRef(17)
	self.transferButton.DoClick = function()
		local owner = self.storageView

		if (!self:IsVisible() or (owner and (owner.closing or ix.gui.openedStorage != owner))) then return end

		local amount = math.Clamp(math.Round(self.amountSlider:GetValue() or 0), 0, self:GetMoney() or 0)
		self.amountSlider:SetValue(0, true)

		if (amount != 0) then
			self:OnTransfer(amount)
		end
	end

	self:SetLeft(false)
	self.bNoBackgroundBlur = true
end

function PANEL:PerformLayout(w, h)
	local balance = GC.Scale(MONEY_LAYOUT.balance)
	local button = GC.Scale(MONEY_LAYOUT.button)
	local gap = GC.Scale(MONEY_LAYOUT.gap)
	local rowHeight = math.min(GC.Scale(MONEY_LAYOUT.rowHeight), h - GC.Scale(MONEY_LAYOUT.rowY))
	local sliderWidth = math.max(1, w - balance - button - gap * 2)

	self.caption:SetSize(w, GC.Scale(MONEY_LAYOUT.caption))
	self.row:SetPos(0, GC.Scale(MONEY_LAYOUT.rowY))
	self.row:SetSize(w, rowHeight)
	self.moneyLabel:SetPos(self.isLeft and 0 or w - balance, 0)
	self.moneyLabel:SetSize(balance, rowHeight)
	self.amountSlider:SetPos((self.isLeft and balance or button) + gap, 0)
	self.amountSlider:SetSize(sliderWidth, rowHeight)
	self.transferButton:SetPos(self.isLeft and w - button or 0, 0)
	self.transferButton:SetSize(button, rowHeight)
end

function PANEL:SetCaption(text)
	self.caption:SetText(text)
end

function PANEL:SetLeft(value)
	self.isLeft = value == true
	self.transferButton:SetActiveText(L(self.isLeft and "gcStorDeposit" or "gcStorWithdraw"))
	self.moneyLabel:SetAlignX(self.isLeft and TEXT_ALIGN_LEFT or TEXT_ALIGN_RIGHT)
	self:InvalidateLayout()
end

function PANEL:SetMoney(money)
	self.money = math.max(math.Round(tonumber(money) or 0), 0)
	self.moneyLabel:SetText(tostring(self.money))
	self.amountSlider:SetRange(0, self.money, 0)
	self.amountSlider:SetValue(self.amountSlider:GetValue(), true)
end

function PANEL:OnTransfer(amount)
end

function PANEL:Paint(w, h)
	surface.SetDrawColor(GC.colors.redGhost)
	surface.DrawRect(0, h - math.max(1, GC.Scale(1)), w, math.max(1, GC.Scale(1)))
end

vgui.Register("ixStorageMoney", PANEL, "EditablePanel")

DEFINE_BASECLASS("EditablePanel")

PANEL = {}

AccessorFunc(PANEL, "fadeTime", "FadeTime", FORCE_NUMBER)
AccessorFunc(PANEL, "storageID", "StorageID", FORCE_NUMBER)

PANEL.vhsX = 0.001
PANEL.vhsY = 0.001

local LAYOUT = {
	width = 1680,
	height = 940,
	margin = 40,
	header = 64,
	gap = 18,
	help = 64,
	pad = 22,
	paneHeader = 48,
	modeHeight = 36,
	modeGap = 12,
	moneyHeight = 64,
	moneyGap = 18,
	cell = 72,
	equipWidth = 600,
	equipHeight = 420
}

local HELP = {
	{"gcStorHelpDragKey", "gcStorHelpDrag"},
	{"gcStorHelpShiftKey", "gcStorHelpShift"},
	{"gcStorHelpContextKey", "gcStorHelpContext"},
	{"gcStorHelpCloseKey", "gcStorHelpClose"}
}

local function IsActiveStorage(owner)
	return IsValid(owner) and owner:IsVisible() and !owner.closing and ix.gui.openedStorage == owner
end

local function BindStorageKeys(panel, owner)
	for _, callback in ipairs({"OnKeyCodePressed", "OnKeyCodeTyped"}) do
		local original = panel[callback]
		panel[callback] = function(control, key)
			if (key == KEY_TAB) then
				if (IsActiveStorage(owner)) then
					owner:Close()
				end

				return true
			end

			if (original) then return original(control, key) end
		end
	end

	local beginEdit = panel.BeginEdit
	if (!beginEdit) then return end

	panel.BeginEdit = function(control)
		if (IsValid(control.entry)) then return end

		beginEdit(control)
		if (!IsValid(control.entry)) then return end

		BindStorageKeys(control.entry, owner)

		if (IsValid(control.entry.input)) then
			BindStorageKeys(control.entry.input, owner)
		end
	end
end

local function MakeSideCard(parent, title)
	local card = parent:Add("Panel")
	card:SetZPos(-10)
	card:SetMouseInputEnabled(false)
	card.title = title
	card.label = card:Add("ixGratuaLabel")
	card.label:SetPreset("label")
	card.label:SetTextSize(20)
	card.label:SetAlignY(TEXT_ALIGN_CENTER)
	card.label:SetText(title)
	card.Paint = function(_, w, h)
		GC.DrawSurfacePanel(0, 0, w, h, {
			notch = GC.Notch(GC.Scale(14), "tr"),
			alpha = 210,
			border = GC.colors.redLine
		})
		GC.DrawHeaderBand(0, 0, w, GC.Scale(LAYOUT.paneHeader), "red")
	end

	return card
end

local function InventoryClass()
	return (vgui.GetControlTable and vgui.GetControlTable("ixGratuaInventory")) and "ixGratuaInventory" or "ixInventory"
end

local function EquipClass()
	if (GC.EnsureEquipSlots and !(vgui.GetControlTable and vgui.GetControlTable("ixGratuaEquipSlots"))) then
		GC.EnsureEquipSlots()
	end

	return (vgui.GetControlTable and vgui.GetControlTable("ixGratuaEquipSlots")) and "ixGratuaEquipSlots" or "ixEquipSlots"
end

function PANEL:Init()
	if (IsValid(ix.gui.openedStorage)) then
		ix.gui.openedStorage:Close(false)
	end

	ix.gui.openedStorage = self
	self:SetSize(ScrW(), ScrH())
	self:SetFadeTime(0.25)
	self:MakePopup()
	self:SetMouseInputEnabled(true)
	self:SetKeyboardInputEnabled(true)

	self.workspace = self:Add("Panel")
	self.topbar = self.workspace:Add("Panel")
	self.topbar.Paint = function(_, w, h)
		GC.DrawHeaderBand(0, 0, w, h, "red")
	end

	self.workspaceLabel = self.topbar:Add("ixGratuaLabel")
	self.workspaceLabel:SetPreset("sub")
	self.workspaceLabel:SetTextSize(14)
	self.workspaceLabel:SetText(L("gcStorWorkspace"))

	self.titleText = self.topbar:Add("ixGratuaLabel")
	self.titleText:SetPreset("disp")
	self.titleText:SetTextSize(28)
	self.titleText:SetAlignY(TEXT_ALIGN_CENTER)
	self.titleText:SetText(L("gcStorStorage"))

	self.closeButton = self.topbar:Add("ixGratuaButton")
	self.closeButton:SetButtonStyle("outline")
	self.closeButton:SetActiveText(L("gcStorClose"))
	self.closeButton:SetTextSizeRef(18)
	self.closeButton.DoClick = function()
		self:Close()
	end

	self.divider = self.workspace:Add("Panel")
	self.divider.PerformLayout = function(_, w, h)
		local gap = GC.Scale(LAYOUT.gap)
		local paneWidth = (w - gap) * 0.5
		self.leftSide:SetPos(0, 0)
		self.leftSide:SetSize(paneWidth, h)
		self.rightSide:SetPos(paneWidth + gap, 0)
		self.rightSide:SetSize(paneWidth, h)
	end

	self.leftSide = self.divider:Add("Panel")
	self.leftCard = MakeSideCard(self.leftSide, L("gcStorPersonal"))
	self.leftSide.body = self.leftSide:Add("Panel")
	self.leftSide.PerformLayout = function(side)
		self:LayoutSide(
			side,
			self.showEquipment and self.localEquipSlots or self.localInventory,
			self.localMoney,
			self.leftCard
		)
	end

	self.backpackButton = self.leftSide:Add("ixGratuaButton")
	self.backpackButton:SetActiveText(L("gcBackpack"))
	self.backpackButton:SetTextSizeRef(18)
	self.backpackButton:SetButtonStyle("solid")
	self.backpackButton.DoClick = function()
		self:SetLocalMode(false)
	end

	self.equipmentButton = self.leftSide:Add("ixGratuaButton")
	self.equipmentButton:SetActiveText(L("gcStorGear"))
	self.equipmentButton:SetTextSizeRef(18)
	self.equipmentButton:SetButtonStyle("outline")
	self.equipmentButton:SetEnabled(false)
	self.equipmentButton.DoClick = function()
		self:SetLocalMode(true)
	end

	self.rightSide = self.divider:Add("Panel")
	self.rightCard = MakeSideCard(self.rightSide, L("gcStorStorage"))
	self.rightSide.body = self.rightSide:Add("Panel")
	self.rightSide.PerformLayout = function(side)
		self:LayoutSide(side, self.storageInventory, self.storageMoney, self.rightCard)
	end

	self.storageMode = self.rightSide:Add("ixGratuaLabel")
	self.storageMode:SetPreset("sub")
	self.storageMode:SetTextSize(18)
	self.storageMode:SetAlignY(TEXT_ALIGN_CENTER)
	self.storageMode:SetText(L("gcStorContents"))

	self.storageSwitch = self.rightSide:Add("ixGratuaButton")
	self.storageSwitch:SetButtonStyle("outline")
	self.storageSwitch:SetTextSizeRef(18)
	self.storageSwitch:SetVisible(false)
	self.storageSwitch.DoClick = function()
		if (self.closing or ix.gui.openedStorage != self or IsValid(ix.gui.menu)) then return end

		self:Close(false)
		net.Start("ixSwitchPlayerInv")
		net.SendToServer()
	end

	self.helpBand = self.workspace:Add("Panel")
	self.helpHints = {}
	self.helpBand.Paint = function(_, w)
		surface.SetDrawColor(GC.colors.redLine)
		surface.DrawRect(0, 0, w, math.max(1, GC.Scale(1)))
	end
	self.helpBand.PerformLayout = function(_, w)
		local pad = GC.Scale(LAYOUT.pad)
		local column = (w - pad * 2) / #HELP

		for index, hint in ipairs(self.helpHints) do
			local x = pad + (index - 1) * column
			hint.key:SetPos(x, GC.Scale(10))
			hint.key:SetSize(column - pad, GC.Scale(18))
			hint.description:SetPos(x, GC.Scale(32))
			hint.description:SetSize(column - pad, GC.Scale(24))
		end
	end

	for index, phrases in ipairs(HELP) do
		local key = self.helpBand:Add("ixGratuaLabel")
		key:SetPreset("sub")
		key:SetTextSize(14)
		key:SetText(L(phrases[1]))
		local description = self.helpBand:Add("ixGratuaLabel")
		description:SetPreset("body")
		description:SetTextSize(18)
		description:SetEllipsize(false)
		description:SetText(L(phrases[2]))
		self.helpHints[index] = {key = key, description = description}
	end
end

function PANEL:Paint(w, h)
	Derma_DrawBackgroundBlur(self)
	GC.DrawMenuBackground(w, h)
end

function PANEL:PaintOver(w, h)
	GC.DrawMenuCRT(w, h)
	GC.DrawMenuEffects(w, h, self:GetAlpha() / 255, self.vhsX, self.vhsY)
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_TAB and IsActiveStorage(self)) then
		self:Close()

		return true
	end
end

function PANEL:PerformLayout(w, h)
	local margin = GC.Scale(LAYOUT.margin)
	local width = math.min(w - margin * 2, GC.Scale(LAYOUT.width))
	local height = math.min(h - margin * 2, GC.Scale(LAYOUT.height))
	local header = GC.Scale(LAYOUT.header)
	local gap = GC.Scale(LAYOUT.gap)
	local help = GC.Scale(LAYOUT.help)
	local pad = GC.Scale(LAYOUT.pad)
	local closeWidth = GC.Scale(148)

	self.workspace:SetPos((w - width) * 0.5, (h - height) * 0.5)
	self.workspace:SetSize(width, height)
	self.topbar:SetSize(width, header)
	self.workspaceLabel:SetPos(pad, GC.Scale(8))
	self.workspaceLabel:SetSize(width - closeWidth - pad * 3, GC.Scale(18))
	self.titleText:SetPos(pad, GC.Scale(26))
	self.titleText:SetSize(width - closeWidth - pad * 3, GC.Scale(32))
	self.closeButton:SetPos(width - closeWidth - pad, (header - GC.Scale(36)) * 0.5)
	self.closeButton:SetSize(closeWidth, GC.Scale(36))
	self.divider:SetPos(0, header + gap)
	self.divider:SetSize(width, height - header - help - gap * 2)
	self.helpBand:SetPos(0, height - help)
	self.helpBand:SetSize(width, help)
end

function PANEL:LayoutGrid(grid, body, equipment)
	if (!IsValid(grid) or !grid:IsVisible() or !grid.gridW or !grid.gridH) then return end

	local width, height = body:GetSize()

	if (equipment) then
		grid:SetSize(math.min(width, GC.Scale(LAYOUT.equipWidth)), math.min(height, GC.Scale(LAYOUT.equipHeight)))
		grid:PaintParts()
	else
		local padding = grid:GetPadding(2) + grid:GetPadding(4)
		local cell = math.max(1, math.floor(math.min(
			GC.Scale(LAYOUT.cell),
			width / grid.gridW,
			(height - padding) / grid.gridH
		)))
		local changed = grid.iconSize != cell
		grid:SetIconSize(cell)
		grid:SetSize(grid.gridW * cell, grid.gridH * cell + padding)

		if (changed and grid.RebuildItems) then
			grid:RebuildItems()

			if (grid.bGratuaInventory) then
				local inset = math.max(1, GC.Scale(3))

				for _, icon in ipairs(grid:GetChildren()) do
					if (IsValid(icon) and icon:GetParent() == grid and icon.gridW and icon.gridH) then
						local slot = grid.slots[icon.gridX] and grid.slots[icon.gridX][icon.gridY]

						if (IsValid(slot)) then
							local x, y = slot:GetPos()
							icon:SetPos(x + inset, y + inset)
							icon:SetSize(icon.gridW * cell - inset * 2, icon.gridH * cell - inset * 2)
						end
					end
				end
			end
		end
	end

	grid:SetPos((width - grid:GetWide()) * 0.5, (height - grid:GetTall()) * 0.5)
end

function PANEL:LayoutSide(side, inventoryPanel, moneyPanel, card)
	local width, height = side:GetSize()
	local pad = GC.Scale(LAYOUT.pad)
	local header = GC.Scale(LAYOUT.paneHeader)
	local modeHeight = GC.Scale(LAYOUT.modeHeight)
	local modeGap = GC.Scale(LAYOUT.modeGap)
	local bodyY = header + modeHeight + modeGap * 2
	local moneyHeight = GC.Scale(LAYOUT.moneyHeight)
	local moneyY = height - moneyHeight - pad
	local bodyWidth = math.max(1, width - pad * 2)

	card:SetPos(0, 0)
	card:SetSize(width, height)
	card.label:SetPos(pad, 0)
	card.label:SetSize(bodyWidth, header)
	side.body:SetPos(pad, bodyY)
	side.body:SetSize(bodyWidth, math.max(1, moneyY - GC.Scale(LAYOUT.moneyGap) - bodyY))

	if (side == self.leftSide) then
		local buttonWidth = (bodyWidth - modeGap) * 0.5
		self.backpackButton:SetPos(pad, header + modeGap)
		self.backpackButton:SetSize(buttonWidth, modeHeight)
		self.equipmentButton:SetPos(pad + buttonWidth + modeGap, header + modeGap)
		self.equipmentButton:SetSize(buttonWidth, modeHeight)
	else
		self.storageSwitch:SetPos(pad, header + modeGap)
		self.storageSwitch:SetSize(bodyWidth, modeHeight)
		self.storageMode:SetPos(pad, header + modeGap)
		self.storageMode:SetSize(bodyWidth, modeHeight)
	end

	if (IsValid(moneyPanel)) then
		moneyPanel:SetPos(pad, moneyY)
		moneyPanel:SetSize(bodyWidth, moneyHeight)
	end

	self:LayoutGrid(inventoryPanel, side.body, inventoryPanel == self.localEquipSlots
		or (side == self.rightSide and self.storageIsEquipment))
end

function PANEL:SetLocalMode(equipment)
	if (self.closing or ix.gui.openedStorage != self or !IsValid(self.localInventory)
		or !IsValid(self.localEquipSlots) or (equipment and !self.localEquipSlots.invID)) then return end

	self.showEquipment = equipment == true
	self.localInventory:SetVisible(!self.showEquipment)
	self.localEquipSlots:SetVisible(self.showEquipment)
	self.backpackButton:SetButtonStyle(self.showEquipment and "outline" or "solid")
	self.equipmentButton:SetButtonStyle(self.showEquipment and "solid" or "outline")

	if (IsValid(self.localMoney)) then
		self.localMoney:SetVisible(!self.showEquipment and self.bLocalMoneyKnown == true)
	end

	self.leftSide:InvalidateLayout()
end

function PANEL:CreateContents(data, entity)
	local isEquipSlots = data and data.vars and data.vars.equipSlots or false

	self.storageIsEquipment = isEquipSlots
	self.storageInventory = self.rightSide.body:Add(isEquipSlots and EquipClass() or InventoryClass())
	self.storageInventory.storageView = self
	self.storageInventory.bNoBackgroundBlur = true
	self.storageInventory.childPanels = {}
	self.storageInventory:SetPaintedManually(false)
	self.storageInventory.Close = function()
		self:Close()
	end
	BindStorageKeys(self.storageInventory, self)

	if (entity and IsValid(entity)) then
		if (entity:IsPlayer() and entity.IsVortigaunt and entity:IsVortigaunt()) then
			self.storageInventory.isVortigauntOwner = true
		elseif (ix.plugin.list["inventoryslots"] and entity.GetCharacter) then
			local character = entity:GetCharacter()
			if (character and ix.plugin.list["inventoryslots"].noEquipFactions[character:GetFaction()]) then
				self.storageInventory.isNoEquipFaction = true
			end
		end
	end

	if (!isEquipSlots) then
		self.storageMoney = self.rightSide:Add("ixStorageMoney")
		self.storageMoney.storageView = self
		self.storageMoney:SetVisible(false)
		self.storageMoney:SetCaption(L("gcInStock"))
		BindStorageKeys(self.storageMoney.amountSlider, self)
		self.storageMoney.OnTransfer = function(_, amount)
			if (self.closing or ix.gui.openedStorage != self) then return end

			net.Start("ixStorageMoneyTake")
			net.WriteUInt(self.storageID, 32)
			net.WriteUInt(amount, 32)
			net.SendToServer()
		end
	end

	self.localInventory = self.leftSide.body:Add(InventoryClass())
	ix.gui.inv1 = self.localInventory
	ix.gui.inv1.storageView = self
	self.localInventory.bNoBackgroundBlur = true
	self.localInventory.childPanels = {}
	self.localInventory:SetPaintedManually(false)
	self.localInventory.Close = function()
		self:Close()
	end
	BindStorageKeys(self.localInventory, self)

	self.localEquipSlots = self.leftSide.body:Add(EquipClass())
	ix.gui.equipSlots = self.localEquipSlots
	ix.gui.equipSlots.storageView = self
	self.localEquipSlots:SetPaintedManually(false)
	self.localEquipSlots:SetVisible(false)
	self.localEquipSlots.Close = function()
		self:Close()
	end
	BindStorageKeys(self.localEquipSlots, self)

	self.localMoney = self.leftSide:Add("ixStorageMoney")
	self.localMoney.storageView = self
	self.localMoney:SetVisible(false)
	self.localMoney:SetLeft(true)
	self.localMoney:SetCaption(L("gcStorCarried"))
	BindStorageKeys(self.localMoney.amountSlider, self)
	self.localMoney.OnTransfer = function(_, amount)
		if (self.closing or ix.gui.openedStorage != self) then return end

		net.Start("ixStorageMoneyGive")
		net.WriteUInt(self.storageID, 32)
		net.WriteUInt(amount, 32)
		net.SendToServer()
	end

	self:SetAlpha(0)
	self:AlphaTo(255, self:GetFadeTime())
end

function PANEL:Think()
	if (self.closing or ix.gui.openedStorage != self) then return end

	if (self:GetWide() != ScrW() or self:GetTall() != ScrH()) then
		self:SetSize(ScrW(), ScrH())
		self:InvalidateLayout()
	end

	if (self.bagFrame and IsValid(self.bagFrame)) then
		self.bagFrame:MoveToFront()
	end
end

function PANEL:SetLocalInventory(inventory)
	if (self.closing or ix.gui.openedStorage != self or !IsValid(self.localInventory) or IsValid(ix.gui.menu)) then
		return
	end

	self.localInventory:SetInventory(inventory)

	if (self.localInventory.UpdateNoSlots) then
		self.localInventory:UpdateNoSlots()
	end

	self.leftSide:InvalidateLayout()
end

function PANEL:SetEquipInv(inventory)
	if (self.closing or ix.gui.openedStorage != self or !IsValid(self.localEquipSlots) or IsValid(ix.gui.menu)) then
		return
	end

	self.localEquipSlots:SetInventory(inventory)
	self.localEquipSlots:SetPaintedManually(false)
	self.localEquipSlots:PaintParts()
	self.equipmentButton:SetEnabled(true)
	ix.gui["inv"..inventory.id] = self.localEquipSlots

	if (self.localEquipSlots.ReceiveDrop and self.localEquipSlots.Receiver) then
		self.localEquipSlots:Receiver("ixInventoryItem", self.localEquipSlots.ReceiveDrop)
	end

	self.localEquipSlots:SetVisible(self.showEquipment == true)
	self.leftSide:InvalidateLayout()
end

function PANEL:SetLocalMoney(money)
	if (!IsValid(self.localMoney)) then return end

	self.bLocalMoneyKnown = true
	self.localMoney:SetVisible(!IsValid(self.localInventory) or self.localInventory:IsVisible())
	self.localMoney:SetMoney(money)
	self.leftSide:InvalidateLayout()
end

function PANEL:SetStorageTitle(title)
	if (!isstring(title) or title == "") then return end

	if (title:sub(1, 1) == "@" and #title > 1) then
		title = L(title:sub(2))
	end

	self.titleText:SetText(title)

	if (IsValid(self.rightCard)) then
		self.rightCard.title = title
		self.rightCard.label:SetText(title)
	end
end

function PANEL:SetStorageInventory(inventory)
	if (self.closing or ix.gui.openedStorage != self or !IsValid(self.storageInventory)) then return end

	local isEquipSlots = inventory and inventory.vars and inventory.vars.equipSlots or false
	local isStash = inventory and inventory.vars and inventory.vars.isStash or false
	local grid = self.storageInventory
	self.storageBinding = inventory

	self.storageInventory:SetInventory(inventory)
	self.storageInventory:SetPaintedManually(false)

	if (isEquipSlots) then
		self.storageInventory:PaintParts()
	elseif (self.storageInventory.UpdateNoSlots) then
		self.storageInventory:UpdateNoSlots()
	end

	ix.gui["inv"..inventory:GetID()] = self.storageInventory

	timer.Simple(0.2, function()
		if (!IsValid(self) or self.closing or ix.gui.openedStorage != self
			or self.storageBinding != inventory or self.storageInventory != grid
			or !IsValid(grid) or isEquipSlots) then return end

		local w, h = inventory:GetSize()
		if ((w or 0) > 0 and #self.storageInventory:GetChildren() == 0) then
			self.storageInventory:SetInventory(inventory)

			if (self.storageInventory.UpdateNoSlots) then
				self.storageInventory:UpdateNoSlots()
			end

			self.storageInventory:SetPaintedManually(false)
			self.rightSide:InvalidateLayout()
		end
	end)

	local ownerSwitch = inventory.owner and !isStash
	self.storageSwitch:SetVisible(ownerSwitch and true or false)
	self.storageSwitch:SetActiveText(isEquipSlots and L("gcStorViewDefault") or L("gcStorViewEquip"))
	self.storageMode:SetVisible(!ownerSwitch)
	self.storageMode:SetText(isEquipSlots and L("gcStorGear") or L("gcStorContents"))

	self.rightSide:InvalidateLayout()
end

function PANEL:SetStorageMoney(money)
	if (!IsValid(self.storageMoney)) then return end

	self.storageMoney:SetVisible(true)
	self.storageMoney:SetMoney(money)
	self.rightSide:InvalidateLayout()
end

local function DisableInput(panel)
	panel:SetMouseInputEnabled(false)
	panel:SetKeyboardInputEnabled(false)

	for _, child in ipairs(panel:GetChildren()) do
		if (IsValid(child)) then
			DisableInput(child)
		end
	end
end

function PANEL:NotifyClose()
	if (self.closeNotified or self.shouldntRunStorage or ix.gui.openedStorage != self) then return end

	self.closeNotified = true
	net.Start("ixStorageClose")
	net.SendToServer()
end

function PANEL:Close(notify)
	if (self.closing) then return end

	self.closing = true
	self.shouldntRunStorage = notify == false
	DisableInput(self)
	self:NotifyClose()

	self:AlphaTo(0, self:GetFadeTime(), 0, function()
		BaseClass.Remove(self)
	end)
end

function PANEL:Remove()
	self:Close()
end

function PANEL:OnRemove()
	local active = ix.gui.openedStorage == self
	self:NotifyClose()

	if (active) then
		ix.gui.openedStorage = nil
	end

	if (ix.gui.inv1 == self.localInventory) then
		ix.gui.inv1 = nil
	end

	if (ix.gui.equipSlots == self.localEquipSlots) then
		ix.gui.equipSlots = nil
	end

	for _, panel in ipairs({self.storageInventory, self.localInventory, self.localEquipSlots}) do
		if (IsValid(panel) and panel.invID and ix.gui["inv"..panel.invID] == panel) then
			ix.gui["inv"..panel.invID] = nil
		end
	end
end

vgui.Register("ixStorageView", PANEL, "EditablePanel")

hook.Add("OnPauseMenuShow", "ixGratuaStorageEscape", function()
	local owner = ix.gui.openedStorage
	if (!IsActiveStorage(owner)) then return end

	owner:Close()

	return false
end)
