ITEM.name = "Ammunition"
ITEM.description = "Loose blaster charge."
ITEM.category = "Ammunition"
ITEM.model = "models/weapons/star_wars_battlefront/damage.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.ammoType = "standard"
ITEM.charge = 1
ITEM.maxCharge = 1

function ITEM:GetMaxCharge()
	return self.maxCharge or 1
end

function ITEM:GetCharge()
	return math.Clamp(self:GetData("charge", self.charge), 0, self:GetMaxCharge())
end

function ITEM:GetPercent()
	return math.floor(self:GetCharge() * 100 + 0.5)
end

function ITEM:GetRoundsFor(capacity)
	return math.floor(math.max(1, capacity or 1) * self:GetCharge())
end

function ITEM:GetDescription()
	return self.description.."\n"..L("wepItemChargePct", self:GetPercent())
end

ITEM.extendedInfoAur = "CHARGE DATA"
ITEM.extendedInfoAccent = "amber"

function ITEM:GetExtendedInfo()
	local def = ix.gcammo.Get(self.ammoType)

	local rows = {
		{L("gcAmmoKind"), L(def.phrase)},
		{L("gcAmmoCharge"), self:GetPercent().."%"},
		{L("gcAmmoDamage"), string.format("%+d%%", math.floor(((def.damageMul or 1) - 1) * 100 + 0.5))}
	}

	return rows
end

if (CLIENT) then
	function ITEM:PaintOver(item, w, h)
		local pct = math.Clamp(item:GetCharge(), 0, 1)
		local col = ix.gcammo.KindColor(item.ammoType)

		surface.SetDrawColor(0, 0, 0, 160)
		surface.DrawRect(4, h - 8, w - 8, 4)
		surface.SetDrawColor(col.r, col.g, col.b, 235)
		surface.DrawRect(4, h - 8, (w - 8) * pct, 4)
	end
end

ITEM.functions.Split = {
	name = "Split",
	icon = "icon16/arrow_divide.png",
	OnClick = function(item)
		if (ix.ammoUI and ix.ammoUI.OpenSplit) then
			ix.ammoUI.OpenSplit(item)
		else
			LocalPlayer():NotifyLocalized("wepItemSplitUnavailable")
		end

		return false
	end,
	OnRun = function()
		return false
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity) and item:GetCharge() > 0.02
	end
}

ITEM.functions.combine = {
	OnRun = function(item, data)
		local other = ix.item.instances[ data and data[1] ]

		if (!other) then return false end

		if (other.base == "base_gcmag") then
			local ok, fault = ix.wepItems.FillMag(other, item)

			if (!ok and fault) then
				item.player:NotifyLocalized(fault)
			end

			return false
		end

		local ok, fault = ix.wepItems.CombineCells(other, item)

		if (!ok and fault) then
			item.player:NotifyLocalized(fault)
		end

		return false
	end,
	OnCanRun = function(item, data)
		local other = ix.item.instances[ data and data[1] ]

		if (!other) then return false end
		if (other.base == "base_gcmag") then return true end

		return other.base == "base_gcammo" and other.ammoType == item.ammoType and other != item
	end
}

ITEM.functions.Load = {
	name = "Load Into Magazine",
	icon = "icon16/arrow_in.png",
	OnRun = function(item)
		local client = item.player
		local character = client:GetCharacter()

		if (!character) then return false end

		local target, targetSpace

		for _, other in pairs(character:GetInventory():GetItems()) do
			if (other.base == "base_gcmag") then
				local space = ix.magcomp.Space(other:GetComp())

				if (space > 0 and (!target or space > targetSpace)) then
					target = other
					targetSpace = space
				end
			end
		end

		if (!target) then
			client:NotifyLocalized("wepItemNoMagSpace")

			return false
		end

		local ok, fault = ix.wepItems.FillMag(target, item)

		if (!ok and fault) then
			client:NotifyLocalized(fault)
		end

		return false
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity) and item:GetCharge() > 0
	end
}
