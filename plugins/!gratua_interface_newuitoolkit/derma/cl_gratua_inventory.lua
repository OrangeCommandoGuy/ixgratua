local GC = ix.gratua

local INV_GAP = 3

local function SlotPaint(slot, w, h)
	local g = math.max(1, GC.Scale(INV_GAP))
	local x, y, cw, ch = g, g, w - g * 2, h - g * 2
	local hovered = slot:IsHovered()

	surface.SetDrawColor(GC.WithAlpha(GC.colors.ink, 175))
	surface.DrawRect(x, y, cw, ch)

	if (hovered) then
		surface.SetDrawColor(GC.WithAlpha(GC.colors.red, 26))
		surface.DrawRect(x, y, cw, ch)
	end

	surface.SetDrawColor(hovered and GC.colors.red or GC.colors.redLine)
	surface.DrawOutlinedRect(x, y, cw, ch, math.max(1, GC.Scale(1)))
end

local DROP_ANIM = 0.4

local function SlotOver(slot, w, h)
	if (slot:GetParent().previewPanel) then return end
	local g = math.max(1, GC.Scale(INV_GAP))

	slot._g = GC.Approach(slot._g, slot:IsHovered() and 1 or 0, 10)
	if (slot._g > 0.01) then
		surface.SetDrawColor(GC.WithAlpha(GC.colors.red, 26 * slot._g))
		surface.DrawRect(g, g, w - g * 2, h - g * 2)
		surface.SetDrawColor(GC.WithAlpha(GC.colors.red, 255 * slot._g))
		surface.DrawOutlinedRect(g, g, w - g * 2, h - g * 2, math.max(1, GC.Scale(2)))
	end

	if (slot.dropAnim) then
		local t = (CurTime() - slot.dropAnim) / DROP_ANIM
		if (t >= 1) then
			slot.dropAnim = nil
		else
			local fullW = w - g * 2
			local cw = fullW * math.min(1, t * 1.7)
			surface.SetDrawColor(GC.WithAlpha(GC.colors.red, 200 * (1 - t)))
			surface.DrawRect(g + (fullW - cw) * 0.5, g, cw, h - g * 2)
		end
	end
end

local function InsetIconToCell(icon, inv, slot)
	local iconSize = inv.iconSize or 0
	if (iconSize <= 0) then return end

	local g = math.max(1, ix.gratua.Scale(INV_GAP))
	local sx, sy = slot:GetPos()
	icon:SetSize((icon.gridW or 1) * iconSize - g * 2, (icon.gridH or 1) * iconSize - g * 2)
	icon:SetPos(sx + g, sy + g)
end

local function ResyncIconSlots(icon, panel)
	if (icon.slots) then
		for _, s in ipairs(icon.slots) do
			if (IsValid(s) and s.item == icon) then
				s.item = nil
			end
		end
	end

	icon.slots = {}
	for cx = 0, (icon.gridW or 1) - 1 do
		for cy = 0, (icon.gridH or 1) - 1 do
			local col = panel.slots and panel.slots[icon.gridX + cx]
			local s = col and col[icon.gridY + cy]
			if (IsValid(s)) then
				s.item = icon
				icon.slots[#icon.slots + 1] = s
			end
		end
	end
end

local function FadeIconIn(icon)
	if (!icon.gratuaFadeHooked) then
		icon.gratuaFadeHooked = true
		local baseThink = icon.Think

		icon.Think = function(self2)
			if (baseThink) then
				baseThink(self2)
			end

			if (self2.landStart) then
				local t = (CurTime() - self2.landStart) / DROP_ANIM
				if (t >= 1) then
					self2.landStart = nil
					self2:SetAlpha(255)
				else
					self2:SetAlpha(math.Clamp(255 * t, 0, 255))
				end
			end
		end
	end

	icon.landStart = CurTime()
	icon:SetAlpha(0)
end

local function ItemSelector(icon, slot, w, h)
	icon._g = GC.Approach(icon._g, icon:IsHovered() and 1 or 0, 10)
	if (icon._g > 0.01) then
		GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.red, 30 * icon._g))
	end
end

local function ItemExtra(icon, w, h)
	GC.DrawNotchedBorder(0, 0, w, h, icon:IsHovered() and GC.colors.red or GC.colors.redLine, math.max(1, GC.Scale(1)))

	surface.SetDrawColor(GC.colors.red)
	surface.DrawRect(0, 0, GC.Scale(6), GC.Scale(6))
end

local EQUIP_NAME = {
	Head = "gcSlotHead",
	Glasses = "gcSlotGoggles",
	Face = "gcSlotFace",
	Torso = "gcSlotTorso",
	Hands = "gcSlotHands",
	Legs = "gcSlotLegs",
	Shoes = "gcSlotBoots",
	Satchel = "gcSlotMSuit",
	Bag = "gcSlotBSuit",
	model = "gcSlotSuit"
}
local EQUIP_CODE = {
	Head = "HEAD",
	Glasses = "OPTI",
	Face = "FACE",
	Torso = "TORS",
	Hands = "ARMS",
	Legs = "LEGS",
	Shoes = "BOOT",
	Satchel = "PRIM",
	Bag = "SIDE",
	model = "UTIL"
}
local CATEGORY_BY_INDEX = {
	"Head",
	"Glasses",
	"Face",
	"Torso",
	"Hands",
	"Legs",
	"Shoes",
	"Satchel",
	"Bag",
	"model"
}

local function EquipSlotPaint(slot, w, h, category)
	slot._g = GC.Approach(slot._g, slot:IsHovered() and 1 or 0, 10)
	local pad = slot.iconPad or GC.Scale(9)
	local box = slot.iconBox or (h - pad * 2)
	local iy = (h - box) * 0.5
	local n = GC.Notch(GC.Scale(9), "tr")

	local parent = slot:GetParent()
	local inv = IsValid(parent) and parent.invID and ix.item.inventories[parent.invID]
	local occupied = inv and inv:GetItemAt(slot.gridX or 1, slot.gridY or 1) != nil
	slot._occ = GC.Approach(slot._occ, occupied and 1 or 0, 10)
	local lit = math.max(slot._occ, slot._g)

	GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.ink, 200), n)
	if (lit > 0.01) then
		GC.DrawNotchedRect(0, 0, w, h, GC.WithAlpha(GC.colors.red, 22 * lit), n)
	end

	local outerBorder = GC.LerpColor(lit, GC.colors.redLine, GC.colors.red)
	GC.DrawNotchedBorder(0, 0, w, h, outerBorder, math.max(1, GC.Scale(2)), n)

	GC.DrawNotchedRect(pad, iy, box, box, GC.colors.bg2)
	local iconBorder = GC.LerpColor(
		lit,
		GC.WithAlpha(GC.colors.redLine, 200),
		GC.colors.red
	)
	GC.DrawNotchedBorder(pad, iy, box, box, iconBorder, math.max(1, GC.Scale(1)))

	if (!occupied) then
		GC.DrawText(
			"+",
			GC.GetFont("disp", 18),
			pad + box * 0.5,
			iy + box * 0.5,
			GC.WithAlpha(GC.colors.redDim, 150 * (1 - slot._occ)),
			TEXT_ALIGN_CENTER,
			TEXT_ALIGN_CENTER
		)
	end

	local tx = pad + box + GC.Scale(12)
	local name = EQUIP_NAME[category] and L(EQUIP_NAME[category]) or tostring(category or ""):utf8upper()
	GC.DrawText(name, GC.GetFont("cond", 15), tx, h * 0.5 - GC.Scale(7),
		GC.LerpColor(lit, GC.colors.txDim, GC.colors.tx), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
	GC.DrawAurText(EQUIP_CODE[category] or GC.Codeify(name), GC.GetFont("aur", 9), tx, h * 0.5 + GC.Scale(10),
		GC.WithAlpha(GC.colors.redDim, 160), TEXT_ALIGN_LEFT, TEXT_ALIGN_CENTER)
end

do
	local BASE = baseclass.Get("ixInventory")
	local PANEL = {}

	function PANEL:BuildSlots()
		BASE.BuildSlots(self)
		self.bGratuaInventory = true

		for x = 1, self.gridW or 0 do
			for y = 1, self.gridH or 0 do
				local slot = self.slots and self.slots[x] and self.slots[x][y]
				if (IsValid(slot)) then
					slot.Paint = SlotPaint
					slot.PaintOver = SlotOver
				end
			end
		end
	end

	function PANEL:AddIcon(...)
		local icon = BASE.AddIcon(self, ...)
		if (IsValid(icon)) then
			icon.PaintSelector = ItemSelector
			icon.ExtraPaint = ItemExtra

			local slot = self.slots[icon.gridX] and self.slots[icon.gridX][icon.gridY]
			if (IsValid(slot)) then
				InsetIconToCell(icon, self, slot)
			end

			if (!icon.gratuaMoveHooked) then
				icon.gratuaMoveHooked = true
				local baseMove = icon.Move

				icon.Move = function(self2, newX, newY, givenInv, bNoSend)
					baseMove(self2, newX, newY, givenInv, bNoSend)

					local invObj = IsValid(givenInv) and givenInv.bGratuaInventory and givenInv.invID and ix.item.inventories[givenInv.invID]
					local col = invObj and invObj.slots and invObj.slots[newX]
					local moved = col and self2.itemTable and col[newY] == self2.itemTable
					if (moved) then
						self2.gridX, self2.gridY = newX, newY
						ResyncIconSlots(self2, givenInv)
					end

					local destSlot = moved and givenInv.slots
					and givenInv.slots[newX] and givenInv.slots[newX][newY]
					if (IsValid(destSlot)) then
						InsetIconToCell(self2, givenInv, destSlot)
						destSlot.dropAnim = CurTime()
						FadeIconIn(self2)
					end
				end
			end
		end

		return icon
	end

	function PANEL:Think()
		local owner = self.storageView or ix.gui.menu

		if (!IsValid(owner)) then
			self:Remove()
		end
	end

	function PANEL:OnRemove()
		if (ix.gui.inv1 == self) then
			ix.gui.inv1 = nil
		end

		if (self.invID and ix.gui["inv"..self.invID] == self) then
			ix.gui["inv"..self.invID] = nil
		end
	end

	vgui.Register("ixGratuaInventory", PANEL, "ixInventory")
end

function ix.gratua.EnsureEquipSlots()
	local BASE = baseclass.Get("ixEquipSlots")
	if (!BASE or !isfunction(BASE.PaintParts)) then
		return false
	end

	local INV = baseclass.Get("ixInventory")
	local PANEL = {}

	function PANEL:LayoutWideRows()
		if (!self.slots or !self.slots[1]) then
			return
		end

		local w = self:GetWide()
		local parent = self:GetParent()
		if (w < 8 and IsValid(parent)) then
			w = parent:GetWide()
		end

		if (w < 8) then
			return
		end

		local rowH = GC.Scale(58)
		local gap = GC.Scale(12)
		local pad = GC.Scale(9)
		local rowW = math.min(GC.Scale(190), (w - gap) * 0.5)
		local iconBox = rowH - pad * 2
		local rightX = w - rowW

		local totalH = 5 * rowH + 4 * gap
		local startY = math.max(0, (self:GetTall() - totalH) * 0.5)

		for y = 1, 10 do
			local slot = self.slots[1][y]
			if (IsValid(slot)) then
				local left = (y <= 5)
				local idx = left and (y - 1) or (y - 6)
				slot:SetPos(left and 0 or rightX, startY + idx * (rowH + gap))
				slot:SetSize(rowW, rowH)
				slot.iconBox = iconBox
				slot.iconPad = pad
			end
		end

		for _, icon in ipairs(self:GetChildren()) do
			if (IsValid(icon) and icon:GetParent() == self and icon.gridW and icon.gridH) then
				local slot = self.slots[icon.gridX] and self.slots[icon.gridX][icon.gridY]
				if (IsValid(slot)) then
					local sx, sy = slot:GetPos()
					icon:SetSize(iconBox, iconBox)
					icon:SetPos(sx + pad, sy + (rowH - iconBox) * 0.5)
				end
			end
		end

		self.bRowsLaid = true
	end

	function PANEL:BuildSlots()
		INV.BuildSlots(self)

		for y = 1, (self.gridH or 0) do
			local slot = self.slots[1] and self.slots[1][y]
			if (IsValid(slot)) then
				local category = CATEGORY_BY_INDEX[y]
				slot.clothingCategory = category
				slot.Paint = function(this, w, h) EquipSlotPaint(this, w, h, category) end
				slot.PaintOver = nil
			end
		end

		self:LayoutWideRows()
	end

	function PANEL:PaintParts()
		self:LayoutWideRows()
	end

	function PANEL:PerformLayout(w, h)
		if (isfunction(INV.PerformLayout)) then
			INV.PerformLayout(self, w, h)
		end

		self:LayoutWideRows()
	end

	function PANEL:AddIcon(...)
		local icon = INV and INV.AddIcon(self, ...)
		if (IsValid(icon)) then
			local slot = self.slots[icon.gridX] and self.slots[icon.gridX][icon.gridY]
			if (IsValid(slot)) then
				local box = slot.iconBox or self.iconSize
				local sx, sy = slot:GetPos()
				icon:SetSize(box, box)
				icon:SetPos(sx + (slot.iconPad or 0), sy + (slot:GetTall() - box) * 0.5)
			end
		end

		return icon
	end

	function PANEL:SlotAt(x, y)
		if (!self.bRowsLaid) then
			self:LayoutWideRows()
		end

		for gy = 1, (self.gridH or 10) do
			local slot = self.slots[1] and self.slots[1][gy]
			if (IsValid(slot)) then
				local sx, sy = slot:GetPos()
				local sw, sh = slot:GetSize()
				if (x >= sx and x <= sx + sw and y >= sy and y <= sy + sh) then
					return slot
				end
			end
		end
	end

	function PANEL:ReceiveDrop(panels, bDropped, menuIndex, x, y)
		local panel = panels[1]
		if (!IsValid(panel)) then
			self.previewPanel = nil
			return
		end

		if (bDropped) then
			local inventory = ix.item.inventories[self.invID]
			local slot = self:SlotAt(x, y)
			if (inventory and panel.OnDrop and IsValid(slot)) then
				panel:OnDrop(true, self, inventory, slot.gridX, slot.gridY)
			end

			self.previewPanel = nil
		else
			self.previewPanel = panel
			self.previewX = x
			self.previewY = y
		end
	end

	function PANEL:PaintDragPreview(width, height, mouseX, mouseY, itemPanel)
		local slot = self:SlotAt(mouseX, mouseY)
		if (!IsValid(slot)) then
			return
		end

		local GC = ix.gratua
		local box = slot.iconBox or slot:GetTall()
		local sx, sy = slot:GetPos()
		local iy = sy + (slot:GetTall() - box) * 0.5
		local ix2 = sx + (slot.iconPad or 0)

		GC.DrawNotchedRect(ix2, iy, box, box, GC.WithAlpha(GC.colors.red, 70))
		GC.DrawNotchedBorder(ix2, iy, box, box, GC.colors.red, math.max(1, GC.Scale(2)))
	end

	vgui.Register("ixGratuaEquipSlots", PANEL, "ixEquipSlots")

	return true
end

ix.gratua.EnsureEquipSlots()
hook.Add("InitPostEntity", "ixGratuaEquipSlots", function() ix.gratua.EnsureEquipSlots() end)
hook.Add("OnReloaded", "ixGratuaEquipSlots", function() ix.gratua.EnsureEquipSlots() end)
