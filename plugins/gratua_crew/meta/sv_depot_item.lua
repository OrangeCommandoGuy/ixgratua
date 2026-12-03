local ITEM = ix.meta.item

ITEM.ixDepotOriginalRemove = ITEM.ixDepotOriginalRemove or ITEM.Remove
ITEM.ixDepotOriginalSetData = ITEM.ixDepotOriginalSetData or ITEM.SetData

function ITEM:CheckDepotTransfer(invID, client)
	local source = ix.item.inventories[self.invID or 0]
	local target = ix.item.inventories[invID or 0]
	local depot = source and source.ixCrewDepot or target and target.ixCrewDepot
	if (!depot) then return true end

	local context = self.ixDepotTransfer

	if (!context or !rawequal(context.depot, depot) or context.source != source
		or context.target != target or context.client != client or !depot.ready
		or !rawequal(ix.crew.depotList[depot:GetID()], depot)) then
		return false
	end

	if (target.ixCrewDepot and (!ix.crew:CanStoreDepotItemData(self.data, self.isBag)
		or isfunction(self.GetInventory) and self:GetInventory())) then
		return false
	end

	return true
end

function ITEM:Remove(noReplication, noDelete)
	local inventory = ix.item.inventories[self.invID or 0]

	if (inventory and inventory.ixCrewDepot) then
		return inventory:Remove(self:GetID(), noReplication, noDelete) != false
	end

	return ITEM.ixDepotOriginalRemove(self, noReplication, noDelete)
end

function ITEM:SetData(key, value, receivers, noSave, noCheckEntity)
	local result = ITEM.ixDepotOriginalSetData(self, key, value, receivers, noSave, noCheckEntity)
	local inventory = ix.item.inventories[self.invID or 0]

	if (inventory and inventory.ixCrewDepot) then
		inventory.ixCrewDepot:SyncItems()
	end

	return result
end
