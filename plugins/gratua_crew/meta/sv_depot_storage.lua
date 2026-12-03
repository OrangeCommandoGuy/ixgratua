local DEPOT = ix.meta.depot

function DEPOT:GetSaveItems()
	return self.legacyItems or {}
end

function DEPOT:GetSyncData()
	return {
		id = self.id,
		credits = self.credits,
		rawMaterials = self.rawMaterials,
		materials = self.materials,
		hqMaterials = self.hqMaterials,
		items = table.Copy(self.items or {}),
		ready = self.ready == true,
		pendingItems = self.pendingItems or 0
	}
end

function DEPOT:IsInventoryCurrent(inventory, state)
	if (!self:IsInventoryStateCurrent(state)) then return false end

	if (!rawequal(ix.item.inventories[inventory:GetID()], inventory)
		or !rawequal(inventory.ixCrewDepot, self) or inventory.owner != 0
		or inventory.vars.isBag != "crewDepot" or inventory.w != 1 or inventory.h != 1
		or next(inventory.slots)) then
		state.invalid = true
		self.ready = false

		return false
	end

	return true
end

function DEPOT:CompleteInventory(inventory, state)
	if (!self:IsInventoryCurrent(inventory, state)) then return end

	state.inventory = inventory
	state.loading = false
	self:InitializeInventory(inventory)
end

function DEPOT:CommitLegacyItems(inventory, state)
	if (!self:IsInventoryCurrent(inventory, state) or state.clearingLegacy) then return end

	state.clearingLegacy = true
	local query = mysql:Update("ix_crew_depots")
	query:Update("items", util.TableToJSON({}))
	query:Where("id", self:GetID())
	query:Callback(function(_, status)
		if (!self:IsInventoryCurrent(inventory, state) or status == false) then return end

		self.legacyItems = nil
		self:CompleteInventory(inventory, state)
	end)
	query:Execute()
end

function DEPOT:ImportLegacyItems(inventory, state)
	if (!self:IsInventoryCurrent(inventory, state) or state.importingLegacy) then return end

	if (self.legacyItems == nil or istable(self.legacyItems) and !next(self.legacyItems)) then
		self:CompleteInventory(inventory, state)

		return
	end

	if (!istable(self.legacyItems)) then
		state.invalid = true

		return
	end

	local counts, deficits = {}, {}

	for _, item in pairs(inventory:GetItems()) do
		counts[item.uniqueID] = (counts[item.uniqueID] or 0) + 1
	end

	for uniqueID, entry in pairs(self.legacyItems) do
		local definition = ix.item.list[uniqueID]
		local amount = istable(entry) and entry.amount
		if (!isstring(uniqueID) or !definition or definition.isBag
			or !ix.crew:IsDepotInventoryID(amount)) then
			state.invalid = true

			return
		end

		deficits[uniqueID] = math.max(0, amount - (counts[uniqueID] or 0))
	end

	state.importingLegacy = true
	local remaining = 0

	for _, amount in pairs(deficits) do
		remaining = remaining + amount
	end

	if (remaining == 0) then
		self:CommitLegacyItems(inventory, state)

		return
	end

	for uniqueID, amount in pairs(deficits) do
		for _ = 1, amount do
			self.pendingItems = self.pendingItems + 1
			ix.item.Instance(inventory:GetID(), uniqueID, {}, 1, 1, function(item)
				if (!self:IsInventoryCurrent(inventory, state)) then
					if (state.deleted) then
						local deletion = mysql:Delete("ix_items")
						deletion:Where("item_id", item:GetID())
						deletion:Where("inventory_id", inventory:GetID())
						deletion:Execute()

						if (rawequal(ix.item.instances[item:GetID()], item)) then
							ix.item.instances[item:GetID()] = nil
						end
					end

					return
				end

				self.pendingItems = self.pendingItems - 1
				item.gridX = 1
				item.gridY = 1
				inventory.ixDepotItems[item:GetID()] = item
				remaining = remaining - 1
				self:SyncField("pendingItems", false)

				if (remaining == 0) then
					self:CommitLegacyItems(inventory, state)
				end
			end)
		end
	end

	self:SyncField("pendingItems", false)
end

function DEPOT:ValidateInventoryRows(rows, state)
	local restored, ids = {}, {}

	for _, row in ipairs(rows) do
		if (!istable(row)) then return end

		local id = tonumber(row.item_id)
		local definition = ix.item.list[row.unique_id]
		local data = row.data == nil and {} or util.JSONToTable(row.data)
		if (!ix.crew:IsDepotInventoryID(id) or ids[id]
			or tonumber(row.inventory_id) != state.inventoryID
			or !definition or definition.isBag or !istable(data)) then return end

		local existing = ix.item.instances[id]
		if (existing and (existing.uniqueID != row.unique_id or existing.invID != state.inventoryID)) then return end

		ids[id] = true
		restored[#restored + 1] = {id = id, row = row, data = data}
	end

	return restored
end

function DEPOT:RestoreInventory(state)
	if (!self:IsInventoryStateCurrent(state)) then return end

	local query = mysql:Select("ix_inventories")
	query:Select("inventory_id")
	query:Select("inventory_type")
	query:Select("character_id")
	query:Where("inventory_id", state.inventoryID)
	query:Callback(function(result, status)
		if (!self:IsInventoryStateCurrent(state)) then return end

		local row = istable(result) and #result == 1 and result[1]
		if (status == false or !row or tonumber(row.inventory_id) != state.inventoryID
			or row.inventory_type != "crewDepot" or tonumber(row.character_id) != 0) then
			state.invalid = true

			return
		end

		state.validated = true

		local existing = ix.item.inventories[state.inventoryID]
		if (existing) then
			local owner = existing.ixCrewDepot
			if (!owner or owner:GetID() != self:GetID() or existing.owner != 0
				or existing.vars.isBag != "crewDepot" or !istable(existing.ixDepotItems)
				or existing.w != 1 or existing.h != 1 or next(existing.slots)
				or owner.pendingItems != 0 or !owner.ready) then
				state.invalid = true

				return
			end

			existing:InitializeDepotInventory(self)
			self:ImportLegacyItems(existing, state)

			return
		end

		local inventory = ix.inventory.Create(1, 1, state.inventoryID)
		inventory:InitializeDepotInventory(self)
		local itemsQuery = mysql:Select("ix_items")

		for _, field in ipairs({"item_id", "inventory_id", "unique_id", "data", "character_id", "player_id"}) do
			itemsQuery:Select(field)
		end

		itemsQuery:Where("inventory_id", state.inventoryID)
		itemsQuery:Callback(function(items, itemStatus)
			if (!self:IsInventoryCurrent(inventory, state)) then return end

			if (items == nil and itemStatus == true and mysql.module == "sqlite") then
				items = {}
			end

			if (itemStatus != true or !istable(items)) then
				state.invalid = true

				return
			end

			local restored = self:ValidateInventoryRows(items, state)
			if (!restored) then
				state.invalid = true

				return
			end

			for _, entry in ipairs(restored) do
				if (!self:IsInventoryCurrent(inventory, state)) then return end

				local itemRow = entry.row
				local item = ix.item.New(itemRow.unique_id, entry.id)
				item.data = entry.data
				item.invID = state.inventoryID
				item.gridX = 1
				item.gridY = 1
				item.characterID = tonumber(itemRow.character_id)
				local playerID = itemRow.player_id and tostring(itemRow.player_id)
				item.playerID = playerID != "" and playerID != "NULL" and playerID or nil
				inventory.ixDepotItems[item:GetID()] = item

				if (item.OnRestored) then
					item:OnRestored(item, state.inventoryID)
				end
			end

			self:ImportLegacyItems(inventory, state)
		end)
		itemsQuery:Execute()
	end)
	query:Execute()
end

function DEPOT:IsInventoryStateCurrent(state)
	return ix.crew.depotInventoryStates[self:GetID()] == state
		and rawequal(ix.crew.depotList[self:GetID()], self)
		and rawequal(state.depot, self)
		and !state.invalid
		and (state.loadSerial == nil or ix.crew.loadSerial == state.loadSerial)
end

function DEPOT:RequestInventory()
	if (!ix.crew.depotInventoriesReady or !rawequal(ix.crew.depotList[self:GetID()], self)) then return end

	local registration = ix.item.inventoryTypes.crewDepot
	if (!registration or registration.w != 1 or registration.h != 1) then
		self.ready = false

		return
	end

	local state = ix.crew.depotInventoryStates[self:GetID()]
	if (state and (state.invalid or state.loading)) then return end

	if (state and state.inventory and rawequal(state.depot, self) and self.ready
		and rawequal(ix.item.inventories[state.inventoryID], state.inventory)) then
		if (self:IsInventoryCurrent(state.inventory, state)) then return state.inventory end

		return
	end

	state = state or {}
	state.depot = self
	state.loadSerial = ix.crew.loadSerial
	state.loading = true
	state.importingLegacy = nil
	state.clearingLegacy = nil
	ix.crew.depotInventoryStates[self:GetID()] = state
	self.ready = false

	if (state.inventoryID) then
		self:RestoreInventory(state)

		return
	end

	ix.inventory.New(0, "crewDepot", function(inventory)
		inventory:InitializeDepotInventory(self)
		if (!self:IsInventoryStateCurrent(state)) then
			if (state.deleted) then
				ix.crew:RemoveDepotInventoryRows(inventory:GetID())
			end

			return
		end

		state.allocatedInventory = inventory
		state.validated = true
		local query = mysql:Insert("ix_crew_depot_inventories")
		query:Insert("id", self:GetID())
		query:Insert("inventoryID", inventory:GetID())
		query:Callback(function(_, status)
			if (!self:IsInventoryStateCurrent(state)) then
				if (state.deleted) then
					ix.crew:RemoveDepotInventoryRows(inventory:GetID())
					local deletion = mysql:Delete("ix_crew_depot_inventories")
					deletion:Where("id", self:GetID())
					deletion:Where("inventoryID", inventory:GetID())
					deletion:Execute()
				end

				return
			end

			if (status == false) then return end

			state.inventoryID = inventory:GetID()
			self:ImportLegacyItems(inventory, state)
		end)
		query:Execute()
	end)
end
