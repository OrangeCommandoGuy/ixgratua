util.AddNetworkString("ixInventoryShiftMove")
util.AddNetworkString("ixReturnToMenu")

CAMI.RegisterPrivilege({
	Name = "Helix - Bypass CharSwap Disable",
	MinAccess = "admin"
})

net.Receive("ixInventoryShiftMove", function(length, client)
	local itemTable = net.ReadFloat()
	local storageTable = net.ReadFloat()

	if (!itemTable or !storageTable) then return end

	itemTable = ix.item.instances[itemTable]
	storageTable = ix.item.inventories[storageTable]

	if (!itemTable or !storageTable) then return end

	if (itemTable.invID == storageTable.id) then
		local targetInventoryID = client:GetCharacter():GetInventory():GetID()

		itemTable:Transfer(targetInventoryID)
	else
		itemTable:Transfer(storageTable.id)
	end
end)

net.Receive("ixReturnToMenu", function(length, client)
	local character = client:GetCharacter()

	if (!character) then return end

	if (!CAMI.PlayerHasAccess(client, "Helix - Bypass CharSwap Disable")) then
		local nextSwap = client:GetData("nextCharacterSwap", -1)
		local bTimeLocked = nextSwap == 0 or (isnumber(nextSwap) and nextSwap >= os.time())

		if (ix.config.Get("charSwapDisabled") == true or bTimeLocked) then
			client:NotifyLocalized("gcSwapProhibited")
			return
		end
	end

	ix.log.Add(client, "characterUnloaded", client:GetName())
	character:Save()
	character:Kick()
end)

ix.log.AddType("characterUnloaded", function(client, name)
	return Format("%s has unloaded their \"%s\" character.", client:SteamName(), name)
end)
