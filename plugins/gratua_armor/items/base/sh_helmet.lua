ITEM.name = "Gratua Helmets"
ITEM.base = "base_bgclothes"
ITEM.description = "A helmet."
ITEM.category = "Outfit"
ITEM.outfitCategory = "model"
ITEM.model = "models/weapons/w_pistol.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.compatibleArmor = {
	["mandalorianarmor"] = true
}
ITEM.bodyGroups = {
	["Head"] = 1
}
ITEM.exRender = true

function ITEM:RemoveOutfit(client)
	local char = client.GetCharacter and client:GetCharacter()

	self:SetData("equip", false)
	client:SetNetVar("ixHelmet", nil)

	local groups = char:GetData("groups", {})

	if (self.bodyGroups) then
		for k in pairs(self.bodyGroups) do
			local index = client:FindBodygroupByName(k)

			if (index > -1) then
				groups[index] = 0
				char:SetData("groups", groups)
				client:SetBodygroup(index, 0)

				netstream.Start(client, "ItemEquipBodygroups", index, 0)
			end
		end
	end
end

function ITEM:OnLoadout()
	if (!self:GetData("equip")) then return end

	local client = self.player or self:GetOwner()

	if (!IsValid(client)) then return end

	client:SetNetVar("ixHelmet", self.compatibleArmor)
end

function ITEM:OnEquip(client)
	if (!IsValid(client)) then return end

	client:SetNetVar("ixHelmet", self.compatibleArmor)
end

function ITEM:CanEquipOutfit(client)
	if (!client.ixArmor or !self.compatibleArmor[client.ixArmor.uniqueID]) then
		return false
	end

	return true
end
