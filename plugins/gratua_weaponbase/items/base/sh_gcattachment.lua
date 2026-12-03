ITEM.name = "Attachment"
ITEM.description = "A weapon attachment."
ITEM.category = "Attachments"
ITEM.model = "models/items/ammo_gaussenergy.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.slot = "optic"
ITEM.modifiers = {}

local STAT_PHRASES = {
	damageMul = "wcStatDamage",
	rpmMul = "wcStatRPM",
	spreadMul = "wcStatSpread",
	recoilMul = "wcStatRecoil",
	reloadTimeMul = "wcStatReload"
}

local SLOT_PHRASES = {
	optic = "wcOptic",
	barrel = "wcBarrel",
	magazine = "wcMagwell",
	finish = "wcFinish"
}

function ITEM:GetDescription()
	local description = self.description.."\n"..L(SLOT_PHRASES[self.slot] or "wcOptic")

	for key, value in pairs(self.modifiers) do
		local phrase = STAT_PHRASES[key]

		if (phrase and value != 1) then
			local delta = math.Round((value - 1) * 100)
			description = description.."\n· "..L(phrase, (delta > 0 and "+" or "")..delta.."%")
		end
	end

	return description
end

ITEM.functions.Install = {
	name = "Install",
	icon = "icon16/add.png",
	OnRun = function(item)
		local client = item.player
		local _, weaponItem = ix.wepItems.GetEquipped(client)

		if (!weaponItem) then
			client:NotifyLocalized("wepItemNoWeapon")

			return false
		end

		local ok, fault = ix.wepItems.InstallAttachment(client, weaponItem, item)

		if (!ok and fault) then
			client:NotifyLocalized(fault)
		end

		return false
	end,
	OnCanRun = function(item)
		return !IsValid(item.entity)
	end
}
