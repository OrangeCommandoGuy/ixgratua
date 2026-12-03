ITEM.name = "Weapon"
ITEM.description = "A weapon."
ITEM.base = "base_weapons"
ITEM.category = "Weapons"
ITEM.model = "models/weapons/w_rif_ak47.mdl"
ITEM.width = 2
ITEM.height = 1
ITEM.class = ""
ITEM.weaponCategory = "primary"
ITEM.magCaliber = "blaster"
ITEM.isGCWeapon = true

ITEM.extendedInfoGroup = "gcGroupExtended"
ITEM.extendedInfoAur = "WEAPON DATA"
ITEM.extendedInfoAccent = "red"

local function FireMode(swep)
	if (swep.charge) then return L("gcModeCharge") end
	if (swep.beam) then return L("gcModeBeam") end
	if (swep.burst and swep.burst > 1) then return L("gcModeBurst", swep.burst) end
	if (swep.Primary and swep.Primary.Automatic) then return L("gcModeAuto") end

	return L("gcModeSemi")
end

function ITEM:GetExtendedInfo()
	local swep = weapons.GetStored(self.class)

	if (!swep or !swep.Primary) then return end

	local mods = ix.wepItems.Fold(self:GetData("attachments"), ix.wepItems.LookupDef)
	local rows = {}

	local function Stat(phrase, value, mul)
		if (!value) then return end

		local scaled = value * (mul or 1)
		local text = (math.abs(scaled - math.floor(scaled)) < 0.01) and tostring(math.floor(scaled))
			or string.format("%.2f", scaled)

		if (mul and math.abs(mul - 1) > 0.001) then
			text = text..string.format("  (%+d%%)", math.floor((mul - 1) * 100 + 0.5))
		end

		rows[#rows + 1] = {L(phrase), text}
	end

	Stat("gcWepDamage", swep.Primary.Damage, mods.damageMul)
	Stat("gcWepRPM", swep.Primary.RPM, mods.rpmMul)

	if (swep.Spread) then
		Stat("gcWepSpread", (swep.Spread.x + swep.Spread.y) * 500, mods.spreadMul)
	end

	Stat("gcWepRecoil", swep.recoil, mods.recoilMul)
	Stat("gcWepReload", swep.reloadTime, mods.reloadTimeMul)

	rows[#rows + 1] = {L("gcWepFireMode"), FireMode(swep)}
	rows[#rows + 1] = {L("gcWepCaliber"), tostring(swep.magCaliber or self.magCaliber or "blaster")}

	local mag = self:GetData("mag")

	if (mag and mag.comp and ix.magcomp.IsValid(mag.comp)) then
		local count, cap = ix.magcomp.Count(mag.comp), math.max(1, mag.comp.cap)
		rows[#rows + 1] = {L("gcWepLoaded"), math.floor(count / cap * 100 + 0.5).."%"}
	else
		rows[#rows + 1] = {L("gcWepLoaded"), L("gcNoCell")}
	end

	local attachments = self:GetData("attachments")

	if (attachments) then
		for _, slot in ipairs(ix.wepItems.slots) do
			local def = attachments[slot] and ix.wepItems.LookupDef(attachments[slot])

			if (def) then
				rows[#rows + 1] = {L("wc"..slot:sub(1, 1):upper()..slot:sub(2)), def.name}
			end
		end
	end

	return rows
end

function ITEM:GetDescription()
	local description = self.description
	local mag = self:GetData("mag")

	if (mag and mag.comp and ix.magcomp.IsValid(mag.comp)) then
		local count, cap = ix.magcomp.Count(mag.comp), math.max(1, mag.comp.cap)

		description = description.."\n"..L("wepItemMag", math.floor(count / cap * 100 + 0.5))
	else
		description = description.."\n"..L("wepItemNoMag")
	end

	for _, slot in ipairs(ix.wepItems.slots) do
		local uniqueID = (self:GetData("attachments") or {})[slot]
		local def = uniqueID and ix.wepItems.LookupDef(uniqueID)

		if (def) then
			description = description.."\n· "..def.name
		end
	end

	return description
end

function ITEM:OnEquipWeapon(client, weapon)
	ix.wepItems.SyncToSWEP(weapon)
end

function ITEM:OnSave()
	local owner = self:GetOwner()

	if (!IsValid(owner) or !self:GetData("equip")) then return end

	for _, swep in ipairs(owner:GetWeapons()) do
		if (swep.ixItem == self) then
			ix.wepItems.PersistSWEP(swep)

			break
		end
	end
end

ITEM.functions.combine = {
	OnRun = function(item, data)
		local client = item.player
		local other = ix.item.instances[ data and data[1] ]

		if (!other) then return false end

		local ok, fault

		if (other.base == "base_gcattachment") then
			ok, fault = ix.wepItems.InstallAttachment(client, item, other)
		elseif (other.base == "base_gcmag") then
			ok, fault = ix.wepItems.InsertMag(client, item, other)
		else
			return false
		end

		if (!ok and fault) then
			client:NotifyLocalized(fault)
		end

		return false
	end,
	OnCanRun = function(item, data)
		local other = ix.item.instances[ data and data[1] ]

		return other != nil and (other.base == "base_gcattachment" or other.base == "base_gcmag")
	end
}

ITEM.functions.EjectCell = {
	name = "Eject Cell",
	icon = "icon16/arrow_out.png",
	OnRun = function(item)
		local client = item.player

		for _, swep in ipairs(client:GetWeapons()) do
			if (swep.ixItem == item) then
				ix.wepItems.EjectMag(client, swep)

				return false
			end
		end

		local mag = item:GetData("mag")

		if (mag and mag.uid and mag.comp and ix.magcomp.IsValid(mag.comp)) then
			ix.wepItems.MaterializeMag(client, mag.uid, mag.comp)
			item:SetData("mag", nil)
		end

		return false
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity) and item:GetData("mag") != nil
	end
}

ITEM.functions.StripMods = {
	name = "Strip Attachments",
	icon = "icon16/wrench.png",
	OnRun = function(item)
		for _, slot in ipairs(ix.wepItems.slots) do
			ix.wepItems.UninstallAttachment(item.player, item, slot)
		end

		return false
	end,
	OnCanRun = function(item)
		local attachments = item:GetData("attachments")

		return !IsValid(item.entity) and attachments != nil and next(attachments) != nil
	end
}
