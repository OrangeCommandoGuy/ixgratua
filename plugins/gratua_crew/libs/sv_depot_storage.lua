ix.crew = ix.crew or {}
ix.crew.depotInventoryStates = ix.crew.depotInventoryStates or {}

function ix.crew:CreateDepotInventoryTable(callback)
	self.depotInventoriesReady = false
	self.depotInventoryLoadSerial = (self.depotInventoryLoadSerial or 0) + 1
	local serial = self.depotInventoryLoadSerial
	local loadSerial = self.loadSerial
	local query = mysql:Create("ix_crew_depot_inventories")
	query:Create("id", "VARCHAR(255) NOT NULL")
	query:Create("inventoryID", "INT NOT NULL")
	query:PrimaryKey("id")
	query:Callback(function(_, status)
		if (status == false or loadSerial != self.loadSerial or serial != self.depotInventoryLoadSerial) then return end

		self:LoadDepotInventories(callback)
	end)
	query:Execute()
end

function ix.crew:LoadDepotInventories(callback)
	self.depotInventoriesReady = false
	self.depotInventoryLoadSerial = (self.depotInventoryLoadSerial or 0) + 1
	local serial = self.depotInventoryLoadSerial
	local loadSerial = self.loadSerial
	local query = mysql:Select("ix_crew_depot_inventories")
	query:Select("id")
	query:Select("inventoryID")
	query:Callback(function(result, status)
		if (serial != self.depotInventoryLoadSerial or loadSerial != self.loadSerial
			or status != true) then return end

		if (result == nil and mysql.module == "sqlite") then
			result = {}
		end

		if (!istable(result)) then return end

		local owners, mapped = {}, {}

		for _, row in ipairs(result) do
			if (!istable(row) or !isstring(row.id) or row.id == "") then return end

			local inventoryID = tonumber(row.inventoryID)
			local state = self.depotInventoryStates[row.id]
			if (!state or state.inventoryID != inventoryID) then
				state = {}
			end

			state.inventoryID = inventoryID
			state.invalid = state.invalid or !self:IsDepotInventoryID(inventoryID) or mapped[row.id] == true
			self.depotInventoryStates[row.id] = state
			mapped[row.id] = true

			if (self:IsDepotInventoryID(inventoryID)) then
				local previous = owners[inventoryID]
				if (previous) then
					previous.invalid = true
					state.invalid = true
				else
					owners[inventoryID] = state
				end
			end
		end

		for id, state in pairs(self.depotInventoryStates) do
			if (state.inventoryID and !mapped[id]) then
				state.invalid = true
			end

			if (state.invalid and self.depotList[id]) then
				self.depotList[id].ready = false
			end
		end

		self.depotInventoriesReady = true
		if (callback) then
			callback()
		end
	end)
	query:Execute()
end

function ix.crew:RemoveDepotInventoryRows(inventoryID)
	if (!self:IsDepotInventoryID(inventoryID)) then return end

	for id, item in pairs(ix.item.instances) do
		if (item.invID == inventoryID) then
			ix.item.instances[id] = nil
		end
	end

	ix.item.inventories[inventoryID] = nil
	local items = mysql:Delete("ix_items")
	items:Where("inventory_id", inventoryID)
	items:Execute()
	local inventory = mysql:Delete("ix_inventories")
	inventory:Where("inventory_id", inventoryID)
	inventory:Where("inventory_type", "crewDepot")
	inventory:Where("character_id", 0)
	inventory:Execute()
end

function ix.crew:DeleteDepotInventory(crewID)
	local state = self.depotInventoryStates[crewID] or {}
	state.deleted = true
	state.invalid = true
	self.depotInventoryStates[crewID] = state
	local depot = self.depotList[crewID] or state.depot
	if (depot) then
		depot.ready = false
		depot.items = {}
	end

	local mapping = mysql:Delete("ix_crew_depot_inventories")
	mapping:Where("id", crewID)
	mapping:Execute()
	local inventoryID = state.inventoryID or state.allocatedInventory and state.allocatedInventory:GetID()
	state.inventory = nil
	state.allocatedInventory = nil
	state.depot = nil
	if (!self:IsDepotInventoryID(inventoryID)) then return end

	for id, other in pairs(self.depotInventoryStates) do
		if (id != crewID and other.inventoryID == inventoryID and !other.deleted) then return end
	end

	if (state.validated) then
		self:RemoveDepotInventoryRows(inventoryID)

		return
	end

	local query = mysql:Select("ix_inventories")
	query:Select("inventory_id")
	query:Select("inventory_type")
	query:Select("character_id")
	query:Where("inventory_id", inventoryID)
	query:Callback(function(result, status)
		if (self.depotInventoryStates[crewID] != state or !state.deleted or status == false) then return end

		local row = istable(result) and #result == 1 and result[1]
		if (row and row.inventory_type == "crewDepot" and tonumber(row.character_id) == 0) then
			self:RemoveDepotInventoryRows(inventoryID)
		end
	end)
	query:Execute()
end

function ix.crew:IsDepotInventoryID(value)
	return isnumber(value) and value > 0 and value < math.huge and value == math.floor(value)
end
