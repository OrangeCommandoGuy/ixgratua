local DEPOT = ix.meta.depot or {}
DEPOT.__index = DEPOT
DEPOT.id = ""
DEPOT.credits = 0
DEPOT.rawMaterials = 0
DEPOT.materials = 0
DEPOT.hqMaterials = 0
DEPOT.items = {}

function DEPOT:New(id)
	return setmetatable({
		id = id,
		credits = 0,
		rawMaterials = 0,
		materials = 0,
		hqMaterials = 0,
		items = {},
		ready = false,
		pendingItems = 0
	}, self)
end

function DEPOT:FromRow(data)
	return setmetatable({
		id = data.id,
		credits = tonumber(data.credits),
		rawMaterials = tonumber(data.rawMaterials),
		materials = tonumber(data.materials),
		hqMaterials = tonumber(data.hqMaterials),
		items = {},
		legacyItems = data.items == nil and {} or (util.JSONToTable(data.items) or false),
		ready = false,
		pendingItems = 0
	}, self)
end

local materialTypes = {
	rawMaterials = true,
	materials = true,
	hqMaterials = true
}

function DEPOT:GetCrew()
	return ix.crew.list[self:GetID()]
end

function DEPOT:GetItems()
	return self.items
end

function DEPOT:GetRawMaterials()
	return self.rawMaterials
end

function DEPOT:GetMaterials()
	return self.materials
end

function DEPOT:GetHQMaterials()
	return self.hqMaterials
end

function DEPOT:GetCredits()
	return self.credits
end

function DEPOT:UpdateDB()
	ix.crew:UpdateCrewDepot(self:GetID(), self)
end

function DEPOT:SyncField(key, bJSON)
	local crew = self:GetCrew()
	if (!crew) then
		return
	end

	ix.crew:SyncCrewDepot(crew:GetActiveMembers(), self:GetID(), key, self[key], bJSON)
end

function DEPOT:VerifyMaterial(material)
	return materialTypes[material] == true
end

function DEPOT:GetMaterialCapacity(material)
	local crew = self:GetCrew()

	return ix.crew:GetMaterialCapacity(material, crew and crew:GetLevel() or 1)
end

function DEPOT:AddMaterials(material, amount)
	if (!self:VerifyMaterial(material)) then
		ErrorNoHalt("Trying to add unknown material: ", material)

		return 0
	end

	if (amount <= 0) then
		return 0
	end

	local capacity = self:GetMaterialCapacity(material)
	local stored = math.Clamp(self[material] + amount, 0, capacity)
	local added = stored - self[material]

	self[material] = stored
	self:UpdateDB()
	self:SyncField(material, false)

	return added
end

function DEPOT:TakeMaterials(material, amount)
	if (!self:VerifyMaterial(material)) then
		return ErrorNoHalt("Trying to take unknown material: ", material)
	end

	self[material] = math.max(0, self[material] - amount)
	self:UpdateDB()
	self:SyncField(material, false)
end

function DEPOT:HasEnoughMaterials(material, amount)
	if (!self:VerifyMaterial(material)) then
		return ErrorNoHalt("Trying to check unknown material: ", material)
	end

	return self[material] >= amount
end

function DEPOT:AddCredits(amount)
	amount = tonumber(amount) or 0
	if (amount <= 0) then
		return 0
	end

	self.credits = self.credits + amount
	self:UpdateDB()
	self:SyncField("credits", false)

	return amount
end

function DEPOT:HasCredits(amount)
	return self.credits >= (tonumber(amount) or 0)
end

function DEPOT:TakeCredits(amount)
	amount = tonumber(amount) or 0
	if (amount <= 0 or self.credits < amount) then
		return 0
	end

	self.credits = self.credits - amount
	self:UpdateDB()
	self:SyncField("credits", false)

	return amount
end

function DEPOT:ApplyDecay(rate)
	if (!rate or rate <= 0) then
		return 0
	end

	local lost = 0

	for material in pairs(materialTypes) do
		local current = self[material]
		if (current > 0) then
			local after = math.max(0, current - math.floor(current * rate))
			lost = lost + (current - after)
			self[material] = after
		end
	end

	if (lost <= 0) then
		return 0
	end

	self:UpdateDB()

	for material in pairs(materialTypes) do
		self:SyncField(material, false)
	end

	hook.Run("OnCrewDepotDecay", self, lost)

	return lost
end

function DEPOT:GetTotalItemCount()
	return ix.crew:GetDepotItemCount(self)
end

function DEPOT:AddItem(uniqueID, amount, data, callback)
	amount = amount or 1
	local inventory = self:GetInventory()
	local definition = ix.item.list[uniqueID]

	if (!self.ready or !inventory) then return 0, "depotSyncing" end

	if (!definition or !isnumber(amount) or amount <= 0 or amount >= math.huge
		or amount != math.floor(amount)
		or !ix.crew:CanStoreDepotItemData(data, definition.isBag)) then
		return 0, "depotInvalidRequest"
	end

	if (self:GetTotalItemCount() + amount > ix.config.Get("crewItemCapacity", 100)) then
		return 0, "recipeDepotFull"
	end

	self.pendingItems = self.pendingItems + amount
	self:SyncField("pendingItems", false)
	local completed, created = 0, 0

	for _ = 1, amount do
		ix.item.Instance(inventory:GetID(), uniqueID, data, 1, 1, function(item)
			self.pendingItems = self.pendingItems - 1
			completed = completed + 1

			if (self:GetInventory() == inventory and rawequal(ix.crew.depotList[self:GetID()], self)) then
				item.gridX = 1
				item.gridY = 1
				inventory.ixDepotItems[item:GetID()] = item
				created = created + 1
				hook.Run("InventoryItemAdded", nil, inventory, item)
				self:SyncItems()
				self:SyncField("pendingItems", false)
			else
				local query = mysql:Delete("ix_items")
				query:Where("item_id", item:GetID())
				query:Execute()
				ix.item.instances[item:GetID()] = nil
			end

			if (completed == amount and callback) then
				callback(created)
			end
		end)
	end

	return amount
end

function DEPOT:HasItem(item, amount)
	amount = amount or 1
	if (!self.ready or !isnumber(amount) or amount <= 0 or amount >= math.huge
		or amount != math.floor(amount)) then return false end

	if (isnumber(item)) then return amount == 1 and self.items[tostring(item)] != nil end

	return ix.crew:GetDepotItemCountByID(self, item) >= amount
end

function DEPOT:RemoveItem(uniqueID, amount)
	amount = amount or 1
	if (!self:HasItem(uniqueID, amount)) then return 0 end

	local inventory = self:GetInventory()
	local ids = {}

	for id, item in pairs(inventory:GetItems()) do
		if (item.uniqueID == uniqueID or id == uniqueID) then
			ids[#ids + 1] = id
		end
	end

	table.sort(ids)
	local removed = 0

	for index = 1, amount do
		if (!inventory:GetItemByID(ids[index]):Remove()) then break end

		removed = removed + 1
	end

	return removed
end

function DEPOT:OnItemTaken(item) end

function DEPOT:TakeItem(item, amount)
	if (self:HasItem(item, amount)) then
		if (self:RemoveItem(item, amount) != (amount or 1)) then return false end
		self:OnItemTaken(item)

		return true
	end

	return false
end

function DEPOT:WithdrawToInventory(inventory, itemID, amount, client)
	if (amount != 1 or !isnumber(itemID) or itemID <= 0 or itemID >= math.huge
		or itemID != math.floor(itemID)) then
		return 0, "depotInvalidRequest"
	end

	local stored = self:GetInventory()
	if (!self.ready or !stored) then return 0, "depotSyncing" end

	local item = stored:GetItemByID(itemID, true)
	if (!item or item.invID != stored:GetID()) then return 0, "depotItemUnavailable" end

	local success, reason = self:TransferItem(item, inventory, client)

	return success and 1 or 0, reason
end

function DEPOT:DepositFromInventory(inventory, itemID, client)
	if (!isnumber(itemID) or itemID <= 0 or itemID >= math.huge or itemID != math.floor(itemID)) then
		return 0, "depotInvalidRequest"
	end

	local stored = self:GetInventory()
	if (!self.ready or !stored) then return 0, "depotSyncing" end

	local item = inventory:GetItemByID(itemID, true)
	if (!item or item.invID != inventory:GetID() or !ix.item.list[item.uniqueID]) then
		return 0, "depotItemUnavailable"
	end

	if (!ix.crew:CanStoreDepotItemData(item.data, item.isBag)
		or isfunction(item.GetInventory) and item:GetInventory()) then
		return 0, "depotCustomItem"
	end

	if (self:GetTotalItemCount() >= ix.config.Get("crewItemCapacity", 100)) then
		return 0, "recipeDepotFull"
	end

	local success, reason = self:TransferItem(item, stored, client)

	return success and 1 or 0, reason
end

function DEPOT:__tostring()
	return "DEPOT-"..self.id
end

function DEPOT:__eq(other)
	return self:GetID() == other:GetID()
end

function DEPOT:GetID()
	return self.id
end

ix.meta.depot = DEPOT
