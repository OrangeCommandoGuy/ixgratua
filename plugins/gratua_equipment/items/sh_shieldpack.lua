ITEM.name = "Deflector Pack"
ITEM.base = "base_bgclothes"
ITEM.description = "A belt-slung deflector generator. Worn, it rebuilds a collapsed shield; without one a shield never comes back on its own."
ITEM.category = "Outfit"
ITEM.outfitCategory = "Satchel"
ITEM.model = "models/items/combine_rifle_ammo01.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.isShieldPack = true

function ITEM:ResolveClient(passed)
	if (IsValid(passed) and passed.IsPlayer and passed:IsPlayer()) then
		return passed
	end

	return self.player or self:GetOwner()
end

function ITEM:SetPackState(client, bEquipped)
	if (!IsValid(client)) then
		ErrorNoHalt("[ixShieldPack] cannot "..(bEquipped and "grant" or "revoke")
			.." the pack: no owning player resolved for item "..tostring(self:GetID()).."\n")
		return
	end

	ix.shield.SetGenerator(client, bEquipped)
end

function ITEM:OnEquip(client)
	self:SetPackState(self:ResolveClient(client), true)
end

ITEM:PostHook("Equip", function(item, passed)
	item:SetPackState(item:ResolveClient(passed), true)
end)

function ITEM:RemoveOutfit(client)
	self:SetPackState(self:ResolveClient(client), false)

	self.baseTable.RemoveOutfit(self, client)
end

function ITEM:OnLoadout()
	if (self:GetData("equip")) then
		self:SetPackState(self:ResolveClient(), true)
	end
end
