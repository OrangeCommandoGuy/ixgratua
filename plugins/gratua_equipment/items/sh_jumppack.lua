ITEM.name = "Jump Pack"
ITEM.base = "base_bgclothes"
ITEM.description = "A shoulder-slung repulsor pack. Worn, it turns a spent double jump into a sustained boost."
ITEM.category = "Outfit"
ITEM.outfitCategory = "Satchel"
ITEM.model = "models/Items/car_battery01.mdl"
ITEM.width = 1
ITEM.height = 1
ITEM.isJumpPack = true
ITEM.bodyGroups = {
	["Jetpack"] = 1
}

function ITEM:ResolveClient(passed)
	if (IsValid(passed) and passed.IsPlayer and passed:IsPlayer()) then
		return passed
	end

	return self.player or self:GetOwner()
end

function ITEM:SetPackState(client, bEquipped)
	local get = ix.movement and ix.movement.Get
	local module = get and get("jumppack")

	if (!module) then return end

	if (!IsValid(client)) then
		ErrorNoHalt("[ixJumpPack] cannot "..(bEquipped and "grant" or "revoke")
			.." the pack: no owning player resolved for item "..tostring(self:GetID()).."\n")
		return
	end

	module:SetPackEquipped(client, bEquipped)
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
