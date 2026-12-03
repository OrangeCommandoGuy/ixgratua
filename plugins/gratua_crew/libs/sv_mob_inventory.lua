ix.crew = ix.crew or {}
ix.crew.mobInventoryStates = ix.crew.mobInventoryStates or {}
ix.crew.mobInventoryRequests = ix.crew.mobInventoryRequests or {}
ix.crew.MOB_INVENTORY_TIMEOUT = 30

local CLEANUP_INTERVAL = 0.5

function ix.crew:SweepMOBInventories()
	for client, request in pairs(self.mobInventoryRequests) do
		if (!IsValid(request.entity) or !request.entity:CanCompleteMOBInventory(client, request)) then
			self.mobInventoryRequests[client] = nil
		end
	end

	for _, state in pairs(self.mobInventoryStates) do
		if (state.inventory) then
			state.inventory:SweepMOBReceivers()
		end
	end
end

local function SweepMOBInventories()
	ix.crew:SweepMOBInventories()
end

timer.Create("ixCrewMOBInventory", CLEANUP_INTERVAL, 0, SweepMOBInventories)

function ix.crew:IsMOBInventoryID(value)
	return isnumber(value) and value > 0 and value < math.huge and value == math.floor(value)
end

function ix.crew:FailMOBInventoryRequests(crewID)
	for client, request in pairs(self.mobInventoryRequests) do
		if (request.crewID == crewID) then
			self.mobInventoryRequests[client] = nil

			if (IsValid(client) and client:IsPlayer()) then
				client:NotifyLocalized("mobUnavailable")
			end
		end
	end
end

function ix.crew:LoadMOBInventories(callback)
	self.mobInventoriesReady = false
	self.mobInventoryLoadSerial = (self.mobInventoryLoadSerial or 0) + 1
	local serial = self.mobInventoryLoadSerial
	local loadSerial = self.loadSerial
	local query = mysql:Select("ix_crew_mob_inventories")
	query:Select("id")
	query:Select("inventoryID")
	query:Callback(function(result, status)
		if (serial != self.mobInventoryLoadSerial or loadSerial != self.loadSerial
			or status != true) then return end

		if (result == nil and mysql.module == "sqlite") then
			result = {}
		end

		if (!istable(result)) then return end

		local owners = {}

		for _, row in ipairs(result) do
			local inventoryID = tonumber(row.inventoryID)
			local state = self.mobInventoryStates[row.id]

			if (state and state.inventoryID != inventoryID) then
				if (state.inventory) then
					state.inventory:CloseMOBSessions()
				end

				state = nil
			end

			state = state or {}
			state.inventoryID = inventoryID
			state.invalid = !self:IsMOBInventoryID(inventoryID)
			self.mobInventoryStates[row.id] = state

			if (!state.invalid) then
				local owner = owners[inventoryID]

				if (owner) then
					local previous = self.mobInventoryStates[owner]
					previous.invalid = true
					state.invalid = true

					if (previous.inventory) then
						previous.inventory:CloseMOBSessions()
					end

					if (state.inventory) then
						state.inventory:CloseMOBSessions()
					end
				else
					owners[inventoryID] = row.id
				end
			end
		end

		self.mobInventoriesReady = true

		if (callback) then
			callback()
		end
	end)
	query:Execute()
end

function ix.crew:CreateMOBInventoryTable(callback)
	self.mobInventoriesReady = false
	self.mobInventoryLoadSerial = (self.mobInventoryLoadSerial or 0) + 1
	local serial = self.mobInventoryLoadSerial
	local loadSerial = self.loadSerial
	local query = mysql:Create("ix_crew_mob_inventories")
	query:Create("id", "VARCHAR(255) NOT NULL")
	query:Create("inventoryID", "INT NOT NULL")
	query:PrimaryKey("id")
	query:Callback(function(_, status)
		if (serial != self.mobInventoryLoadSerial or loadSerial != self.loadSerial
			or status != true) then return end

		self:LoadMOBInventories(callback)
	end)
	query:Execute()
end

function ix.crew:CompleteMOBInventoryRequests(crewID)
	local state = self.mobInventoryStates[crewID]

	if (!state or !state.inventory) then return end

	for client, request in pairs(self.mobInventoryRequests) do
		if (request.crewID == crewID) then
			if (IsValid(request.entity)) then
				request.entity:FinishMOBInventory(client, request, state.inventory)
			else
				self.mobInventoryRequests[client] = nil
			end
		end
	end
end
