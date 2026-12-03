ITEM.name = "Magazine"
ITEM.description = "A power magazine."
ITEM.category = "Ammunition"
ITEM.model = "models/niksacokica/containers/con_crate_crystal_cylinder_closed.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.capacity = 30
ITEM.capacityMul = 1
ITEM.caliber = "blaster"

function ITEM:GetCapacityFor(weapon)
	local primary = weapon and weapon.Primary
	local size = primary and primary.ClipSize

	if (size and size > 0) then
		return math.max(1, math.floor(size * (self.capacityMul or 1)))
	end

	return self.capacity
end

ITEM.extendedInfoAur = "CELL DATA"
ITEM.extendedInfoAccent = "cyan"

function ITEM:GetExtendedInfo()
	local mul = self.capacityMul or 1
	local class = (mul <= 0.75 and "gcClassCompact") or (mul >= 1.5 and "gcClassExtended") or "gcClassStandard"
	local comp = self:GetComp()

	local rows = {
		{L("gcMagClass"), L("gcMagShare", L(class), math.floor(mul * 100 + 0.5))},
		{L("gcWepCaliber"), tostring(self.caliber or "blaster")},
		{L("gcMagFill"), self:GetPercent().."%"}
	}

	for _, seg in ipairs(ix.magcomp.Segments(comp)) do
		rows[#rows + 1] = {L(ix.gcammo.Get(seg.kind).phrase),
			math.floor(seg.count / math.max(1, comp.cap) * 100 + 0.5).."%"}
	end

	return rows
end

function ITEM:GetPercent()
	local comp = self:GetComp()

	return math.floor(ix.magcomp.Count(comp) / math.max(1, comp.cap) * 100 + 0.5)
end

function ITEM:GetComp()
	local comp = self:GetData("comp")

	if (comp and ix.magcomp.IsValid(comp)) then
		return comp
	end

	return ix.magcomp.New(self.capacity)
end

function ITEM:GetDescription()
	local comp = self:GetComp()
	local cap = math.max(1, comp.cap)
	local description = self.description.."\n"..L("wepItemMag", self:GetPercent())

	for _, seg in ipairs(ix.magcomp.Segments(comp)) do
		description = description.."\n· "..math.floor(seg.count / cap * 100 + 0.5).."% "
			..L(ix.gcammo.Get(seg.kind).phrase)
	end

	return description
end

ITEM.functions.combine = {
	OnRun = function(item, data)
		local other = ix.item.instances[ data and data[1] ]

		if (!other or other.base != "base_gcammo") then return false end

		local ok, fault = ix.wepItems.FillMag(item, other)

		if (!ok and fault) then
			item.player:NotifyLocalized(fault)
		end

		return false
	end,
	OnCanRun = function(item, data)
		local other = ix.item.instances[ data and data[1] ]

		return other != nil and other.base == "base_gcammo"
	end
}

for _, kind in ipairs({"standard", "ap", "ion"}) do
	ITEM.functions["Load_"..kind] = {
		name = "Load "..kind:sub(1, 1):upper()..kind:sub(2),
		icon = "icon16/arrow_in.png",
		OnRun = function(item)
			ix.wepItems.FillMagFromKind(item, kind)

			return false
		end,
		OnCanRun = function(item)
			if (IsValid(item.entity) or ix.magcomp.Space(item:GetComp()) < 1) then return false end

			local character = item.player and item.player:GetCharacter()

			if (!character) then return false end

			for _, other in pairs(character:GetInventory():GetItems()) do
				if (other.base == "base_gcammo" and other.ammoType == kind and other:GetCharge() > 0) then
					return true
				end
			end

			return false
		end
	}
end

ITEM.functions.Unload = {
	name = "Unload",
	icon = "icon16/arrow_out.png",
	OnRun = function(item)
		local client = item.player

		if (!client:GetCharacter()) then return false end

		local comp = item:GetComp()

		ix.wepItems.ReturnRounds(client, ix.magcomp.Unload(comp), comp.cap)
		item:SetData("comp", comp)

		return false
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity) and ix.magcomp.Count(item:GetComp()) > 0
	end
}
