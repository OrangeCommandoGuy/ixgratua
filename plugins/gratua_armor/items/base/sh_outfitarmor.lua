ITEM.name = "Gratua Armory"
ITEM.base = "base_outfit"
ITEM.description = "An armor."
ITEM.category = "Outfit"
ITEM.outfitCategory = "model"
ITEM.model = "models/weapons/w_pistol.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.armorType = ""
ITEM.basicDurabilityValues = {
	[1] = 400,
	[2] = 500,
	[3] = 450,
	[4] = 200,
	[5] = 200,
	[6] = 200,
	[7] = 200
}
ITEM.breakSounds = {
	"hfg/effects/green_lightning1.mp3",
	"hfg/effects/green_lightning2.mp3",
	"hfg/effects/green_lightning3.mp3"
}
ITEM.repairSounds = {"hfg/player/enlightenment.mp3"}
ITEM.impactSounds = {"lvs/hit_receive1.wav", "lvs/hit_receive2.wav"}
ITEM.maxDurability = {
	[1] = {name = "armorHelmet", durability = 0},
	[2] = {name = "armorChest", durability = 0},
	[3] = {name = "armorAbdomen", durability = 0},
	[4] = {name = "armorLeftArm", durability = 0},
	[5] = {name = "armorRightArm", durability = 0},
	[6] = {name = "armorLeftLeg", durability = 0},
	[7] = {name = "armorRightLeg", durability = 0}
}
ITEM.resist = 1
ITEM.maxUpgrades = 2
ITEM.durabilityPerUpgrade = 50
ITEM.resistPerUpgrade = 0.2
ITEM.exRender = true

ITEM.functions.Repair = {
	name = "armorRepair",
	tip = "repairTip",
	icon = "icon16/wrench.png",
	OnRun = function(item)
		item:Repair()
		return false
	end,
	OnCanRun = function(item)
		local client = item.player
		return (
			item:GetData("equip") == false
			and !IsValid(item.entity)
			and IsValid(client)
			and (client.nextRepair or 0) <= CurTime()
		)
	end
}

ITEM.functions.Equip = {
	name = "Equip",
	tip = "equipTip",
	icon = "icon16/tick.png",
	OnRun = function(item, creationClient)
		local client = item.player or creationClient
		local char = client:GetCharacter()
		local items = char:GetInventory():GetItems()

		for _, v in pairs(items) do
			if (v.id != item.id) then
				local itemTable = ix.item.instances[v.id]

				if (itemTable.pacData and v.outfitCategory == item.outfitCategory and itemTable:GetData("equip")) then
					client:NotifyLocalized(item.equippedNotify or "outfitAlreadyEquipped")
					return false
				end
			end
		end

		item:AddOutfit(client)
		return false
	end,
	OnCanRun = function(item, creationClient)
		local client = item.player or creationClient

		return !IsValid(item.entity) and IsValid(client) and item:GetData("equip") != true and item:CanEquipOutfit(client) and
			hook.Run("CanPlayerEquipItem", client, item) != false
	end
}

function ITEM:CanTransfer(oldInventory, newInventory)
	if (hook.Run("CanTransferBGClothes", oldInventory, newInventory) != false) then
		return true
	end

	if (newInventory and self:GetData("equip")) then
		return false
	end

	return true
end

if (CLIENT) then
	function ITEM:PaintOver(item, w, h)
		if (item:GetData("equip")) then

		end
	end
end

function ITEM:GetArmorAppend()
	local character = LocalPlayer():GetCharacter()
	local armorAppend = {}

	if (character) then
		armorAppend[#armorAppend + 1] = L("armorArmour")
		local dur = self:GetData("durability")
		if (dur) then
			for k, v in pairs(dur) do
				if (k == 1) then
					if (self:HasHelmet(LocalPlayer())) then
						armorAppend[#armorAppend + 1] = L("armorSDhp", L(v.name), v.durability):utf8upper()
					else
						armorAppend[#armorAppend + 1] = L("armorSMissing", L(v.name)):utf8upper()
					end
				else
					armorAppend[#armorAppend + 1] = L("armorSDhp", L(v.name), v.durability):utf8upper()
				end
			end
		end
	end

	return table.concat(armorAppend, "")
end

function ITEM:GetUpgradeAppend()
	local character = LocalPlayer():GetCharacter()
	local upgradeAppend = {}

	if (character) then
		upgradeAppend[#upgradeAppend + 1] = L("armorItemInformation")

		if (self:GetData("maxUpgrades")) then
			upgradeAppend[#upgradeAppend + 1] = L("armorUpgradesLeftD", self:GetData("maxUpgrades")):utf8upper()
		end

		if (self:GetData("armorType")) then
			upgradeAppend[#upgradeAppend + 1] = L(
				"armorArmourTypeS",
				L(ix.armortypes:Get(self:GetData("armorType")).name)
			):utf8upper()
		end

		if (self:GetData("armorType")) then
			upgradeAppend[#upgradeAppend + 1] = L(
				"armorPenetrationChanceSS",
				ix.armortypes:Get(self:GetData("armorType")).chanceToBreakThrough,
				"%"
			):utf8upper()
		end
	end

	return table.concat(upgradeAppend, "")
end

function ITEM:GetColorAppendix()
	local info = {
		["red"] = self:GetArmorAppend(),
		["blue"] = self:GetUpgradeAppend()
	}

	return info
end

function ITEM:HasHelmet(client)
	local helmet = client:GetNetVar("ixHelmet")

	return istable(helmet) and helmet[self.uniqueID] == true
end

function ITEM:OnInstanced()
	self:SetData("durability", table.Copy(self.maxDurability))

	for i = 1, #self.basicDurabilityValues do
		self:SetPieceDurability(i, self.basicDurabilityValues[i])
	end

	self:SetData("maxUpgrades", self.maxUpgrades)
	self:SetData("resist", self.resist)
	self:SetData("armorType", self.armorType)
	self:SetData("upgradesDone", 1)
	self:SetData("brokenPieces", {})

	self.bodyGroups = table.Copy(ix.item.list[self.uniqueID].bodyGroups or {})
end

function ITEM:OnLoadout()
	if (self:GetData("equip")) then
		self.player.ixArmor = self
		self.player:SetNetVar("ixArmor", self:GetID())
	end

	self.bodyGroups = table.Copy(ix.item.list[self.uniqueID].bodyGroups or {})
end

function ITEM:ResolveArmorModel(client)
	local character = client.GetCharacter and client:GetCharacter()
	local stored = character and character.GetArmorModel and character:GetArmorModel()

	if (isstring(stored) and stored != "") then
		return stored
	end

	if (istable(self.armorLookup)) then
		return self.armorLookup[client:GetModel():lower()]
	end
end

function ITEM:OnEquipped(client)
	if (client and IsValid(client)) then
		client.ixArmor = self
		client:SetNetVar("ixArmor", self:GetID())

		local resolved = self:ResolveArmorModel(client)
		if (resolved) then
			net.Start("ixRefreshBodygroupsInventoryModel")
			net.WriteString(resolved)
			net.WriteUInt(self.newSkin or client:GetSkin(), 5)
			net.WriteTable(client:GetBodyGroups())
			net.Send(client)

			return
		end

		local replacements = self.replacements or self.replacement or client:GetModel()
		local skin = self.newSkin or client:GetSkin()
		local bodygroups = client:GetBodyGroups()
		local mdl

		if (istable(replacements)) then
			if (#replacements == 2 and isstring(replacements[1])) then
				mdl = client:GetModel():gsub(replacements[1], replacements[2])
			else
				for _, v in ipairs(replacements) do
					mdl = client:GetModel():gsub(v[1], v[2])
				end
			end
		end

		net.Start("ixRefreshBodygroupsInventoryModel")
		net.WriteString(mdl or replacements)
		net.WriteUInt(skin, 5)
		net.WriteTable(bodygroups)
		net.Send(client)
	end
end

function ITEM:OnUnequipped(client)
	if (client and IsValid(client)) then
		client.ixArmor = nil
		client:SetNetVar("ixArmor", nil)

		local replacements = client:GetModel()
		local skin = client:GetSkin()
		local bodygroups = client:GetBodyGroups()

		net.Start("ixRefreshBodygroupsInventoryModel")
		net.WriteString(replacements)
		net.WriteUInt(skin, 5)
		net.WriteTable(bodygroups)
		net.Send(client)
	end
end

function ITEM:Damage(dmginfo, hitgroup)
	local damageToApply = dmginfo:GetDamage()
	if (self:GetData("brokenPieces")[hitgroup]) then return 0 end

	if (dmginfo:IsExplosionDamage()) then
		damageToApply = damageToApply * 1.5
	end

	damageToApply = damageToApply / self:GetData("resist", self.resist)

	local before = self:GetPieceDurability(hitgroup)

	self:SetPieceDurability(hitgroup, -damageToApply, true)

	local spent = before - self:GetPieceDurability(hitgroup)

	if (self:GetPieceDurability(hitgroup) <= 0) then
		self:BreakPiece(hitgroup)
	end

	return spent
end

function ITEM:SetBroken(hitgroup, bWreck)
	local bp = self:GetData("brokenPieces", {})
	bp[hitgroup] = bWreck
	self:SetData("brokenPieces", bp)
end

function ITEM:IsBroken(hitgroup)
	return self:GetData("brokenPieces", {})[hitgroup]
end

function ITEM:BreakPiece(hitgroup)
	if (self:IsBroken(hitgroup)) then return end

	self:SetBroken(hitgroup, true)

	if (self:GetOwner()) then
		self:GetOwner():EmitSound(
			self.breakSounds[math.random(1, #self.breakSounds)],
			75,
			100,
			1,
			CHAN_VOICE
		)
	end
end

function ITEM:Repair()
	local dur = self:GetData("durability")

	for i = 1, #dur do
		self:RepairPiece(i)
	end
end

function ITEM:RepairPiece(hitgroup)
	self:SetBroken(hitgroup, false)
	self:SetPieceDurability(hitgroup, self:GetMaxPieceDurability(hitgroup), false)
	self.player:EmitSound(self.repairSounds[math.random(1, #self.repairSounds)], 75, 100, 1, CHAN_VOICE)
	self.player.nextRepair = CurTime() + 20
end

function ITEM:SetPieceDurability(hitgroup, durability, add)
	local durabilityTbl = self:GetData("durability")
	local hitgroupTbl = durabilityTbl[hitgroup]
	if (durabilityTbl and hitgroupTbl) then
		if (add) then
			durabilityTbl[hitgroup].durability = math.Clamp(
				hitgroupTbl.durability + durability,
				0,
				self:GetMaxPieceDurability(hitgroup)
			)
		else
			durabilityTbl[hitgroup].durability = durability
		end
	end

	self:SetData("durability", durabilityTbl)
end

function ITEM:GetPieceDurability(hitgroup)
	return self:GetData("durability")[hitgroup].durability
end

function ITEM:GetDurability()
	return self:GetData("durability")
end

function ITEM:GetMaxPieceDurability(hitgroup)
	if (!self.basicDurabilityValues[hitgroup]) then return end

	return self.basicDurabilityValues[hitgroup] + (self.durabilityPerUpgrade * self:GetData("upgradesDone", 1))
end

function ITEM:AddOutfit(client)
	local character = client:GetCharacter()

	self:SetData("equip", true)

	local groups = character:GetData("groups", {})

	if (!table.IsEmpty(groups)) then
		character:SetData("oldGroups"..self.outfitCategory, groups)
		character:SetData("groups", {})

		client:ResetBodygroups()
	end

	local resolved = self:ResolveArmorModel(client)
	if (resolved) then
		character:SetData("oldModel"..self.outfitCategory,
			character:GetData("oldModel"..self.outfitCategory, client:GetModel()))
		character:SetModel(resolved)
	elseif (isfunction(self.OnGetReplacement)) then
		character:SetData("oldModel"..self.outfitCategory,
			character:GetData("oldModel"..self.outfitCategory, client:GetModel()))
		character:SetModel(self:OnGetReplacement(client))
	elseif (self.replacement or self.replacements) then
		character:SetData("oldModel"..self.outfitCategory,
			character:GetData("oldModel"..self.outfitCategory, client:GetModel()))

		if (istable(self.replacements)) then
			local mdl
			if (#self.replacements == 2 and isstring(self.replacements[1])) then
				mdl = client:GetModel():gsub(self.replacements[1], self.replacements[2])
				character:SetModel(mdl)
			else
				for _, v in ipairs(self.replacements) do
					mdl = client:GetModel():gsub(v[1], v[2])
					character:SetModel(mdl)
				end
			end
		else
			character:SetModel(self.replacement or self.replacements)
		end
	end

	if (self.newSkin) then
		character:SetData("oldSkin"..self.outfitCategory, client:GetSkin())
		client:SetSkin(self.newSkin)
	end

	groups = self:GetData("groups", {})

	if (!table.IsEmpty(groups) and self:ShouldRestoreBodygroups()) then
		for k, v in pairs(groups) do
			client:SetBodygroup(k, v)
		end
	elseif (istable(self.bodyGroups)) then
		for k, v in pairs(self.bodyGroups) do
			local index = client:FindBodygroupByName(k)

			if (index > -1) then
				client:SetBodygroup(index, v)
			end
		end
	end

	local materials  = self:GetData("submaterial", {})

	if (!table.IsEmpty(materials) and self:ShouldRestoreSubMaterials()) then
		for k, v in pairs(materials) do
			if (!isnumber(k) or !isstring(v)) then
				continue
			end

			client:SetSubMaterial(k - 1, v)
		end
	end

	if (istable(self.attribBoosts)) then
		for k, v in pairs(self.attribBoosts) do
			character:AddBoost(self.uniqueID, k, v)
		end
	end

	self:OnEquipped(client)
end
