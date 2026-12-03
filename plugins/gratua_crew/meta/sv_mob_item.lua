local ITEM = ix.meta.item

ITEM.ixMOBOriginalTransfer = ITEM.ixMOBOriginalTransfer or ITEM.Transfer

function ITEM:Transfer(invID, x, y, client, noReplication, isLogical)
	if (self.CheckDepotTransfer and !self:CheckDepotTransfer(invID, client)) then
		return false, "notAllowed"
	end

	local current = ix.item.inventories[self.invID or 0]
	local target = ix.item.inventories[invID or 0]
	local currentMOB = current and current.ixMOBCrewID
	local targetMOB = target and target.ixMOBCrewID

	if (currentMOB or targetMOB) then
		if (!IsValid(client)) then
			client = IsValid(self.player) and self.player
				or current and current.GetOwner and current:GetOwner()
		end

		if (!IsValid(client) or !client:IsPlayer()
			or !current or !current:OnCheckAccess(client)
			or !target or !target:OnCheckAccess(client)) then
			return false, "notAllowed"
		end

		if (targetMOB and (self.isBag or isfunction(self.GetInventory) and self:GetInventory())) then
			return false, "notAllowed"
		end
	end

	return ITEM.ixMOBOriginalTransfer(self, invID, x, y, client, noReplication, isLogical)
end
