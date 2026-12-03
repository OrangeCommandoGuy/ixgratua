local INVENTORY = ix.meta.inventory
local DEPOT = ix.meta.depot

function INVENTORY:InitializeDepotInventory(depot)
	self.ixCrewDepot = depot
	self.ixDepotItems = self.ixDepotItems or {}
	self.owner = 0
	self.noSave = false
	self.vars.isBag = "crewDepot"
	self.GetItems = INVENTORY.GetDepotItems
	self.GetItemByID = INVENTORY.GetDepotItemByID
	self.FindEmptySlot = INVENTORY.FindDepotSlot
	self.Add = INVENTORY.AddDepotItem
	self.Remove = INVENTORY.RemoveDepotItem
	self.OnCheckAccess = INVENTORY.DenyDepotAccess
	self.CanItemFit = INVENTORY.DenyDepotAccess
	self.AddReceiver = INVENTORY.DenyDepotAccess
	self.Sync = INVENTORY.DenyDepotAccess
	self.SendSlot = INVENTORY.DenyDepotAccess
end

function INVENTORY:DenyDepotAccess()
	return false
end

function INVENTORY:GetDepotItems()
	return self.ixDepotItems
end

function INVENTORY:GetDepotItemByID(id)
	return self.ixDepotItems[id]
end

function INVENTORY:FindDepotSlot()
	if (self.ixCrewDepot:GetTotalItemCount() < ix.config.Get("crewItemCapacity", 100)) then
		return 1, 1
	end
end

function INVENTORY:AddDepotItem(id, quantity)
	local item = ix.item.instances[id]
	local context = item and item.ixDepotTransfer

	if (!context or context.target != self or context.depot != self.ixCrewDepot
		or context.source != ix.item.inventories[item.invID]
		or !self.ixCrewDepot.ready or quantity and quantity != 1) then
		return false, "notAllowed"
	end

	if (self.ixCrewDepot:GetTotalItemCount() >= ix.config.Get("crewItemCapacity", 100)) then
		return false, "recipeDepotFull"
	end

	if (hook.Run("CanTransferItem", item, context.source, self, 1, 1) == false) then
		return false, "notAllowed"
	end

	local oldInventory = context.source
	self.ixDepotItems[id] = item
	item.invID = self:GetID()
	item.gridX = 1
	item.gridY = 1

	local query = mysql:Update("ix_items")
	query:Update("inventory_id", self:GetID())
	query:Update("x", 1)
	query:Update("y", 1)
	query:Where("item_id", id)
	query:Execute()

	self.ixCrewDepot:SyncItems()
	hook.Run("InventoryItemAdded", oldInventory, self, item)

	return 1, 1, self:GetID()
end

function INVENTORY:RemoveDepotItem(id, noReplication, noDelete, transferring)
	local item = self.ixDepotItems[id]
	if (!item) then return false end

	self.ixDepotItems[id] = nil

	if (!noDelete) then
		if (item.OnRemoved) then
			item:OnRemoved()
		end

		local query = mysql:Delete("ix_items")
		query:Where("item_id", id)
		query:Execute()
		ix.item.instances[id] = nil
	end

	self.ixCrewDepot:SyncItems()

	if (!transferring) then
		hook.Run("InventoryItemRemoved", self, item)
	end

	return 1, 1
end

function DEPOT:InitializeInventory(inventory)
	inventory:InitializeDepotInventory(self)
	self.inventoryID = inventory:GetID()
	self.ready = true
	self:SyncItems()
	self:SyncField("ready", false)
end

function DEPOT:GetInventory()
	local inventory = ix.item.inventories[self.inventoryID]

	if (inventory and rawequal(inventory.ixCrewDepot, self)) then return inventory end
end

function DEPOT:SyncItems()
	local inventory = self:GetInventory()
	self.items = {}

	for id, item in pairs(inventory and inventory:GetItems() or {}) do
		self.items[tostring(id)] = {
			id = id,
			uniqueID = item.uniqueID,
			data = table.Copy(item.data or {}),
			characterID = item.characterID,
			playerID = item.playerID
		}
	end

	self:SyncField("items", true)
end

function DEPOT:TransferItem(item, target, client)
	local source = ix.item.inventories[item.invID]
	local previous = item.ixDepotTransfer

	item.ixDepotTransfer = {
		depot = self,
		source = source,
		target = target,
		client = client
	}

	local ok, success, reason = pcall(item.Transfer, item, target:GetID(), nil, nil, client)
	item.ixDepotTransfer = previous

	if (!ok) then
		ErrorNoHalt("[gratua] depot transfer failed: "..tostring(success).."\n")

		return false, "depotTransferFailed"
	end

	return success, reason
end
