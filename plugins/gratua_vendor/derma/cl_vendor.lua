local function Ss(px) return ix.gratua.Scale(px) end

local PANEL = {}

function PANEL:Init()
	local GC = ix.gratua

	self:SetSize(ScrW(), ScrH())
	self:MakePopup()
	self:SetAlpha(0)
	self:AlphaTo(255, 0.2, 0)

	self.items = {}
	self.category = ""
	self.bSellMode = false
	self.selectedID = nil
	self.cards = {}
	self.detailFlash = 0
	self.creditsPulse = 0

	self.Paint = function(_, w, h)
		surface.SetDrawColor(15, 13, 12, 235)
		surface.DrawRect(0, 0, w, h)
		GC.DrawScanlines(0, 0, w, h, 34)
	end

	self:BuildChrome()
end

function PANEL:OnKeyCodePressed(key)
	if (key == KEY_ESCAPE) then
		self:Remove()
		return true
	end
end

function PANEL:OnRemove()
	if (self.entIndex) then
		netstream.Start("ixVendorClose", self.entIndex)
	end

	if (ix.gui.vendorTrade == self) then
		ix.gui.vendorTrade = nil
	end
end

function PANEL:Lbl(parent, preset, sizeRef, text, x, y, ax, glow, color)
	local label = parent:Add("ixGratuaLabel")
	label:SetPreset(preset)
	label:SetTextSize(sizeRef)
	label:SetText(text)
	if (glow) then
		label:SetGlowColor(glow)
	end
	label:SizeToContents()
	if (color) then
		label:SetTextColor(color)
	end

	ax = ax or TEXT_ALIGN_LEFT
	if (ax == TEXT_ALIGN_CENTER) then
		x = x - label:GetWide() * 0.5
	elseif (ax == TEXT_ALIGN_RIGHT) then
		x = x - label:GetWide()
	end

	label:SetPos(x, y)
	return label
end

function PANEL:BuildChrome()
	local GC = ix.gratua

	GC.DockPadding(self, 56, 40, 56, 56)

	local header = self:Add("EditablePanel")
	header:Dock(TOP)
	header:SetTall(Ss(150))

	local headerRight = header:Add("EditablePanel")
	headerRight:Dock(RIGHT)
	headerRight:SetWide(Ss(324))

	local credits = headerRight:Add("ixGratuaPanel")
	credits:SetVariant("amber")
	credits:Dock(TOP)
	credits:SetTall(Ss(96))
	credits:SetNotchSize(26)
	credits:SetNotchCorners("tr")
	credits:SetBrackets("bl")
	credits.PaintOver = function(_, w, h)
		self.creditsPulse = GC.Approach(self.creditsPulse, 0, 3)

		if (self.creditsPulse > 0.01) then
			GC.DrawNotchedBorder(0, 0, w, h, GC.WithAlpha(GC.colors.amber, 220 * self.creditsPulse), Ss(3), GC.Notch(Ss(26), "tr"))
		end
	end

	self:Lbl(credits, "sub", 14, L("vendorUiCredits"):utf8upper().." · CREDITS", Ss(30), Ss(12), nil, nil, GC.colors.amber)
	local moneyLabel = self:Lbl(credits, "disp", 44, "0", Ss(30), Ss(36), nil, nil, GC.colors.amber)

	moneyLabel.Think = function(label)
		local character = LocalPlayer():GetCharacter()
		local money = character and character:GetMoney() or 0

		if (label.lastMoney != money) then
			if (label.lastMoney != nil) then
				self.creditsPulse = 1
			end

			label.lastMoney = money
			label:SetText(string.Comma(money))
			label:SizeToContents()
		end
	end

	local closeRow = headerRight:Add("EditablePanel")
	closeRow:Dock(TOP)
	closeRow:SetTall(Ss(40))
	GC.DockMargin(closeRow, 0, 10, 0, 0)

	local close = closeRow:Add("ixGratuaButton")
	close:Dock(RIGHT)
	close:SetButtonStyle("outline")
	close:SetAccent(GC.colors.red)
	close:SetActiveText(L("vendorUiClose"))
	close:SetTextSizeRef(16)
	close:SizeToContents()
	close.DoClick = function() self:Remove() end

	local titles = header:Add("EditablePanel")
	titles:Dock(FILL)
	GC.DockMargin(titles, 0, 0, 24, 0)

	self.nameLabel = titles:Add("ixGratuaLabel")
	self.nameLabel:SetPreset("dispGlow")
	self.nameLabel:SetTextSize(56)
	self.nameLabel:SetGlowColor(GC.colors.redGlow)
	self.nameLabel:Dock(TOP)
	self.nameLabel:SetTall(Ss(64))

	self.descLabel = titles:Add("ixGratuaLabel")
	self.descLabel:SetPreset("sub")
	self.descLabel:SetTextSize(16)
	self.descLabel:Dock(TOP)
	self.descLabel:SetTall(Ss(24))
	GC.DockMargin(self.descLabel, 0, 6, 0, 0)

	local tabs = self:Add("ixGratuaSubTabs")
	tabs:Dock(TOP)
	tabs:SetTall(Ss(44))
	GC.DockMargin(tabs, 0, 6, 0, 22)
	tabs:AddTab(L("vendorUiBuy"))
	tabs:AddTab(L("vendorUiSell"))
	tabs.OnChanged = function(_, index)
		self.bSellMode = index == 2
		self:RefreshGrid(true)
	end
	self.tabs = tabs

	local body = self:Add("EditablePanel")
	body:Dock(FILL)

	self.nav = body:Add("Panel")
	self.nav:Dock(LEFT)

	local detail = body:Add("ixGratuaPanel")
	detail:SetVariant("panel")
	detail:Dock(RIGHT)
	detail:SetBrackets("tlbr")
	GC.DockPadding(detail, 32, 30, 32, 26)
	detail.PaintOver = function(_, w, h)
		self.detailFlash = GC.Approach(self.detailFlash, 0, 4)

		if (self.detailFlash > 0.01) then
			local x = w * (1 - self.detailFlash)
			surface.SetDrawColor(GC.WithAlpha(GC.colors.amber, 160 * self.detailFlash))
			surface.DrawRect(x, 0, Ss(3), h)
		end
	end
	self.detail = detail

	body.PerformLayout = function(_, w, h)
		self.nav:SetWide(math.Clamp(w * 0.16, Ss(220), Ss(320)))
		detail:SetWide(math.Clamp(w * 0.28, Ss(420), Ss(560)))
	end

	local preview = detail:Add("ixGratuaPanel")
	preview:SetVariant("dashed")
	preview:SetShadow(false)
	preview:Dock(TOP)
	preview:SetTall(Ss(210))

	local model = preview:Add("DModelPanel")
	model:Dock(FILL)
	model:SetMouseInputEnabled(false)
	model.LayoutEntity = function(_, entity)
		entity:SetAngles(Angle(0, RealTime() * 20 % 360, 0))
	end
	self.modelPanel = model

	self.detailName = detail:Add("ixGratuaLabel")
	self.detailName:SetPreset("dispGlow")
	self.detailName:SetTextSize(42)
	self.detailName:SetGlowColor(GC.colors.redGlow)
	self.detailName:SetText("—")
	self.detailName:Dock(TOP)
	self.detailName:SetTall(Ss(50))
	GC.DockMargin(self.detailName, 0, 22, 0, 0)

	self.detailSub = detail:Add("ixGratuaLabel")
	self.detailSub:SetPreset("aur")
	self.detailSub:SetTextSize(14)
	self.detailSub:Dock(TOP)
	self.detailSub:SetTall(Ss(22))
	GC.DockMargin(self.detailSub, 0, 4, 0, 0)

	local action = detail:Add("ixGratuaButton")
	action:SetButtonStyle("solid")
	action:SetAccent(GC.colors.amber)
	action:SetAccentHot(GC.colors.amber)
	action:SetActiveText("—")
	action:Dock(BOTTOM)
	action:SetTall(Ss(52))
	action.DoClick = function()
		if (self.selectedID) then
			netstream.Start("ixVendorTrade", self.entIndex, self.selectedID, self.bSellMode)
		end
	end
	self.actionButton = action

	local statColumn = detail:Add("Panel")
	statColumn:Dock(FILL)
	GC.DockMargin(statColumn, 0, 24, 0, 18)
	self.statColumn = statColumn

	local scroll = body:Add("ixGratuaScroll")
	scroll:Dock(FILL)
	GC.DockMargin(scroll, 28, 0, 28, 0)
	self.scroll = scroll
end

function PANEL:SetSnapshot(entIndex, snapshot)
	local bFirst = self.snapshot == nil

	self.entIndex = entIndex
	self.snapshot = snapshot
	self.items = snapshot.items or {}

	local name = snapshot.name != "" and snapshot.name or L("vendorDefaultName")
	self.nameLabel:SetText(name:utf8upper())
	self.descLabel:SetText(snapshot.description or "")

	self:RefreshNav()

	if (bFirst) then
		self.tabs:Select(1)
	else
		self:RefreshGrid(false)
	end
end

function PANEL:ApplyDelta(delta)
	if (delta.uniqueID and self.items[delta.uniqueID] and delta.stock != nil) then
		self.items[delta.uniqueID].stock = delta.stock
	end

	if (delta.money != nil) then
		self.snapshot.money = delta.money != -1 and delta.money or nil
	end

	self:PatchCards()
	self:RefreshDetail()
end

function PANEL:BuildCardData(uniqueID)
	local itemTable = ix.item.list[uniqueID]
	local entry = self.items[uniqueID]
	if (!itemTable or !entry) then return end

	local typeText = tostring(itemTable.category or "misc")

	if (self.bSellMode) then
		typeText = typeText.." · "..L("vendorUiYouHave", self:GetOwnedCount(uniqueID))
	elseif (entry.maxStock) then
		typeText = typeText.." · "..L("vendorUiStock"):utf8upper().." "..(entry.stock or 0).."/"..entry.maxStock
	end

	return {
		name = itemTable:GetName(),
		type = typeText,
		price = string.Comma(self.bSellMode and entry.sell or entry.price),
		model = itemTable.model
	}
end

function PANEL:PatchCards()
	for _, card in ipairs(self.cards or {}) do
		if (IsValid(card)) then
			local data = self:BuildCardData(card.uniqueID)

			if (data) then
				card:SetItem(data)
			end
		end
	end
end

function PANEL:GetOwnedCount(uniqueID)
	local character = LocalPlayer():GetCharacter()
	local inventory = character and character:GetInventory()
	if (!inventory) then return 0 end

	local count = 0

	for _, item in pairs(inventory:GetItems()) do
		if (item.uniqueID == uniqueID and !item:GetData("equip", false)) then
			count = count + 1
		end
	end

	return count
end

function PANEL:GetVisibleItems()
	local out = {}

	for uniqueID, entry in pairs(self.items) do
		local itemTable = ix.item.list[uniqueID]

		if (itemTable) then
			local bListed

			if (self.bSellMode) then
				bListed = entry.mode == ix.vendor.MODE_BOTH or entry.mode == ix.vendor.MODE_BUY
			else
				bListed = entry.mode == ix.vendor.MODE_BOTH or entry.mode == ix.vendor.MODE_SELL
			end

			if (bListed and (self.category == "" or (itemTable.category or "misc") == self.category)) then
				out[#out + 1] = uniqueID
			end
		end
	end

	table.sort(out, function(a, b)
		return ix.item.list[a]:GetName() < ix.item.list[b]:GetName()
	end)

	return out
end

function PANEL:RefreshNav()
	self.nav:Clear()

	local categories = {}
	local seen = {}

	for uniqueID in pairs(self.items) do
		local itemTable = ix.item.list[uniqueID]
		local category = itemTable and (itemTable.category or "misc")

		if (category and !seen[category]) then
			seen[category] = true
			categories[#categories + 1] = category
		end
	end

	table.sort(categories)

	if (self.category != "" and !seen[self.category]) then
		self.category = ""
	end

	local function AddNav(label, category)
		local navItem = self.nav:Add("ixGratuaNavItem")
		navItem:SetActiveText(label)
		navItem:SetTextSizeRef(30)
		navItem:SetActive(self.category == category)
		navItem:SizeToContents()
		navItem:Dock(TOP)
		ix.gratua.DockMargin(navItem, 0, 0, 0, 10)
		navItem.DoClick = function()
			self.category = category
			self:RefreshNav()
			self:RefreshGrid(true)
		end
	end

	AddNav(L("vendorUiAll"):utf8upper(), "")

	for _, category in ipairs(categories) do
		AddNav(tostring(category):utf8upper(), category)
	end
end

function PANEL:RefreshGrid(bAnimate)
	if (!IsValid(self.scroll)) then return end

	self.scroll:GetCanvas():Clear()
	self.cards = {}

	local visible = self:GetVisibleItems()
	local cardH = Ss(340)
	local row

	local function RowLayout(panel, w, h)
		local cards = panel.cards or {}
		local gap = Ss(18)
		local cw = math.floor((w - gap) * 0.5)

		for ci, card in ipairs(cards) do
			card:SetPos((ci - 1) * (cw + gap), 0)
			card:SetSize(cw, h)
		end
	end

	for i, uniqueID in ipairs(visible) do
		if ((i - 1) % 2 == 0) then
			row = self.scroll:Add("Panel")
			row:Dock(TOP)
			row:SetTall(cardH)
			row:DockMargin(0, 0, 0, Ss(18))
			row.cards = {}
			row.PerformLayout = RowLayout
		end

		local card = row:Add("ixGratuaItemCard")
		card:SetItem(self:BuildCardData(uniqueID))
		row.cards[#row.cards + 1] = card
		card.uniqueID = uniqueID
		card:SetSelected(uniqueID == self.selectedID)
		card.DoClick = function()
			self:SelectItem(uniqueID)
		end

		if (bAnimate) then
			card:SetAlpha(0)
			card:AlphaTo(255, 0.15, 0.025 * (i - 1))
		end

		self.cards[#self.cards + 1] = card
	end

	if (#visible == 0) then
		local empty = self.scroll:Add("ixGratuaLabel")
		empty:SetPreset("sub")
		empty:SetTextSize(18)
		empty:SetText(L("vendorUiCatalogEmpty"))
		empty:Dock(TOP)
		empty:DockMargin(0, Ss(40), 0, 0)

		self.selectedID = nil
		self:RefreshDetail()
		return
	end

	local bFound = false
	for _, uniqueID in ipairs(visible) do
		if (uniqueID == self.selectedID) then
			bFound = true
			break
		end
	end

	if (!bFound) then
		self.selectedID = visible[1]
	end

	self:SelectItem(self.selectedID, !bAnimate)
end

function PANEL:SelectItem(uniqueID, bNoFlash)
	local bChanged = self.selectedID != uniqueID
	self.selectedID = uniqueID

	for _, card in ipairs(self.cards or {}) do
		card:SetSelected(card.uniqueID == uniqueID)
	end

	if (!bNoFlash and bChanged) then
		self.detailFlash = 1
	end

	self:RefreshDetail()
end

function PANEL:StatRow(parent, keyText, valueText)
	local row = parent:Add("Panel")
	row:Dock(TOP)
	row:SetTall(Ss(44))
	row:DockMargin(0, 0, 0, Ss(10))
	row.Paint = function(_, w, h)
		surface.SetDrawColor(ix.gratua.colors.redGhost)
		surface.DrawRect(0, h - 1, w, 1)
	end

	local key = row:Add("ixGratuaLabel")
	key:SetPreset("sub")
	key:SetTextSize(14)
	key:SetText(keyText)
	key:SetAlignY(TEXT_ALIGN_CENTER)
	key:Dock(LEFT)
	key:SetWide(Ss(250))

	local value = row:Add("ixGratuaLabel")
	value:SetPreset("disp")
	value:SetTextSize(22)
	value:SetText(valueText)
	value:SetAlignX(TEXT_ALIGN_RIGHT)
	value:SetAlignY(TEXT_ALIGN_CENTER)
	value:Dock(FILL)

	return value
end

function PANEL:RefreshDetail()
	if (!IsValid(self.detail)) then return end

	local uniqueID = self.selectedID
	local itemTable = uniqueID and ix.item.list[uniqueID]
	local entry = uniqueID and self.items[uniqueID]

	if (!itemTable or !entry) then
		self.detailName:SetText("—")
		self.detailSub:SetText("")
		self.statColumn:Clear()
		self.actionButton:SetDisabled(true)
		return
	end

	self.detailName:SetText(itemTable:GetName():utf8upper())
	self.detailSub:SetText(tostring(itemTable.category or "misc"):utf8upper())

	if (IsValid(self.modelPanel) and itemTable.model and self.modelPanel.lastModel != itemTable.model) then
		self.modelPanel.lastModel = itemTable.model
		self.modelPanel:SetModel(itemTable.model)
		self.modelPanel:SetAlpha(40)
		self.modelPanel:AlphaTo(255, 0.2, 0)

		local entity = self.modelPanel:GetEntity()

		if (IsValid(entity)) then
			local mins, maxs = entity:GetRenderBounds()
			local size = math.max(maxs.x - mins.x, maxs.y - mins.y, maxs.z - mins.z, 8)
			local center = (mins + maxs) * 0.5

			self.modelPanel:SetCamPos(center + Vector(size * 1.4, size * 1.4, size * 0.75))
			self.modelPanel:SetLookAt(center)
			self.modelPanel:SetFOV(42)
		end
	end

	self.statColumn:Clear()

	local price = self.bSellMode and entry.sell or entry.price
	self:StatRow(self.statColumn, L("vendorPriceTag"), string.Comma(price).." CR")

	if (entry.maxStock) then
		self:StatRow(self.statColumn, L("vendorStockLevel"), (entry.stock or 0).."/"..entry.maxStock)
	end

	local owned = self:GetOwnedCount(uniqueID)
	self:StatRow(self.statColumn, L("vendorOwned"), tostring(owned))

	if (self.snapshot.money) then
		self:StatRow(self.statColumn, L("vendorUiVendorMoney"):utf8upper(), string.Comma(self.snapshot.money).." CR")
	end

	local bCan, label

	if (self.bSellMode) then
		if (owned <= 0) then
			label = L("vendorUiNothingToSell")
		elseif (self.snapshot.money and self.snapshot.money < price) then
			label = L("vendorUiVendorBroke")
		else
			bCan = true
			label = L("vendorUiSell"):utf8upper().." · "..string.Comma(price)
		end
	else
		local character = LocalPlayer():GetCharacter()
		local money = character and character:GetMoney() or 0

		if (entry.maxStock and (entry.stock or 0) <= 0) then
			label = L("vendorUiOutOfStock")
		elseif (money < price) then
			label = L("vendorUiNoCredits")
		else
			bCan = true
			label = L("vendorUiBuy"):utf8upper().." · "..string.Comma(price)
		end
	end

	self.actionButton:SetActiveText(label)
	self.actionButton:SetDisabled(!bCan)
end

vgui.Register("ixVendorTrade", PANEL, "EditablePanel")
