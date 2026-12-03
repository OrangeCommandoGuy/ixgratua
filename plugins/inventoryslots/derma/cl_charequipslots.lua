local PANEL = {}

local mainColor = Color(223, 62, 50)
local backMainColor = Color(201, 50, 35)

local partPaintsDefault = {
	[1] = {name = string.utf8upper("глва"), category = "Head"},
	[2] = {name = string.utf8upper("очки"), category = "Glasses"},
	[3] = {name = string.utf8upper("лицо"), category = "Face"},
	[4] = {name = string.utf8upper("торс"), category = "Torso"},
	[5] = {name = string.utf8upper("руки"), category = "Hands"},
	[6] = {name = string.utf8upper("ноги"), category = "Legs"},
	[7] = {name = string.utf8upper("обвь"), category = "Shoes"},
	[8] = {name = string.utf8upper("м-су"), category = "Satchel"},
	[9] = {name = string.utf8upper("б-су"), category = "Bag"},
	[10] = {name = string.utf8upper("кстм"), category = "model"},
}

function PANEL:PaintParts()
	local parent = self:GetParent()
	local openedStorage = (!ix.gui.openedStorage or ix.gui.openedStorage and !IsValid(ix.gui.openedStorage)) or false

	for k, v in pairs(self:GetChildren()) do
		local partPaints = hook.Run("GetEquipSlotsPartPaints", self, openedStorage) or partPaintsDefault
		if (!partPaints[k]) then continue end
		if (!partPaints[k].name) then continue end
		if (!partPaints[k].category) then continue end

		v.Paint = function(this, w, h)
			ix.util.DrawBlur(this)

			local char = LocalPlayer():GetCharacter()
			local faction = char and char.GetFaction and char:GetFaction()
			local noEquipFactions = hook.Run("GetNoEquipFactions")
			local isNoEquipFaction = !openedStorage and self.isNoEquipFaction or faction and noEquipFactions and noEquipFactions[faction]

			local bNoEquip = hook.Run("CanEquipSlot", self, openedStorage, k) == false

			local bClr = (isNoEquipFaction or bNoEquip) and Color(201, 50, 35) or Color(22, 22, 22)
			bClr.a = 100 * (255 / (IsValid(ix.gui.menu) and ix.gui.menu:GetAlpha() or 1))

			surface.SetDrawColor(bClr)
			surface.DrawRect(0, 0, w, h)

			ix.gratuaDraw.TitleText(partPaints[k].name, 2, "GCSubTitleFontSmall", w * .5, h * .25, mainColor, backMainColor, TEXT_ALIGN_CENTER)

			if (isNoEquipFaction or bNoEquip) then
				surface.SetDrawColor(backMainColor)
				surface.DrawLine( 1, 1, w - SScaleMin(2 / 3), h - SScaleMin(2 / 3) )
				surface.DrawLine( 1, w - SScaleMin(2 / 3), h - SScaleMin(2 / 3), 1 )
			end

			surface.SetDrawColor(backMainColor)
			surface.DrawOutlinedRect(1, 1, w - SScaleMin(2 / 3), h - SScaleMin(2 / 3))
		end

		v.clothingCategory = partPaints[k].category
		if (k > 5) then
			local cX, cY = v:GetPos()
			v:SetPos(cX + (SScaleMin(90 / 3) * 4.8), cY - (SScaleMin(90 / 3) * 4))
		end
	end

end

vgui.Register("ixEquipSlots", PANEL, "ixInventory")
