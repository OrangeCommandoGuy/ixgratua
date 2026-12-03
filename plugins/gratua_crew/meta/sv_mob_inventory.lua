local CREW = ix.meta.crew
local INVENTORY = ix.meta.inventory
local PLAYER = FindMetaTable("Player")

function INVENTORY:InitializeMOBInventory(crewID)
	self.ixMOBCrewID = crewID
	self.ixMOBSessions = self.ixMOBSessions or {}
	self.owner = 0
	self.noSave = false
	self.vars.isBag = "crewMOB"
	self.OnCheckAccess = INVENTORY.CheckMOBAccess
end

function INVENTORY:CloseMOBReceiver(client)
	local openStorage = client.ixOpenStorage

	if (IsValid(client) and openStorage == self) then
		net.Start("ixStorageExpired")
		net.WriteUInt(self:GetID(), 32)
		net.Send(client)
	end

	if (self.storageInfo) then
		local closing = client.ixMOBClosingInventory
		client.ixMOBClosingInventory = self
		ix.storage.RemoveReceiver(client, self)
		client.ixMOBClosingInventory = closing
	else
		self:RemoveReceiver(client)
	end

	self.ixMOBSessions[client] = nil

	if (client.ixMOBInventory == self) then
		client.ixMOBInventory = nil
	end

	if (openStorage != self) then
		client.ixOpenStorage = openStorage
	elseif (client.ixOpenStorage == self) then
		client.ixOpenStorage = nil
	end
end

function INVENTORY:CheckMOBAccess(client)
	local session = self.ixMOBSessions[client]
	local entity = session and session.entity
	local allowed, _, crew

	if (IsValid(entity)) then
		allowed, _, crew = entity:CanAccessTerminal(client)
	end

	local state = ix.crew.mobInventoryStates[self.ixMOBCrewID]

	if (!allowed or !state or state.inventory != self or !self.storageInfo
		or self.storageInfo.entity != entity or !rawequal(crew, session.crew)
		or !rawequal(client:GetCharacter(), session.character)
		or client:GetCharacter():GetID() != session.characterID
		or client.ixOpenStorage != self or client.ixMOBInventory != self
		or !table.HasValue(self:GetReceivers(), client)) then
		if (session or self.receivers[client]) then
			self:CloseMOBReceiver(client)
		end

		return false
	end

	return true
end

function INVENTORY:CloseMOBSessions(entity)
	for client, session in pairs(self.ixMOBSessions) do
		if (!entity or session.entity == entity) then
			self:CloseMOBReceiver(client)
		end
	end
end

function INVENTORY:SweepMOBReceivers()
	for client in pairs(self.ixMOBSessions) do
		self:CheckMOBAccess(client)
	end

	for client in pairs(self.receivers) do
		if (!self.ixMOBSessions[client]) then
			self:CloseMOBReceiver(client)
		end
	end
end

function PLAYER:CloseMOBInventory()
	ix.crew.mobInventoryRequests[self] = nil

	if (self.ixMOBInventory) then
		self.ixMOBInventory:CloseMOBReceiver(self)
	end
end

function PLAYER:OnMOBStorageClosed()
	local inventory = self.ixMOBClosingInventory or self.ixOpenStorage

	if (inventory and inventory.ixMOBSessions) then
		inventory.ixMOBSessions[self] = nil

		if (self.ixMOBInventory == inventory) then
			self.ixMOBInventory = nil
		end
	end
end

function CREW:FailMOBInventory(state)
	state.loading = nil
	state.invalid = true
	ix.crew:FailMOBInventoryRequests(self:GetID())
end

function CREW:RestoreMOBInventory(state)
	local id = self:GetID()
	local query = mysql:Select("ix_inventories")
	query:Select("inventory_id")
	query:Select("inventory_type")
	query:Select("character_id")
	query:Where("inventory_id", state.inventoryID)
	query:Callback(function(result)
		local row = istable(result) and result[1]

		if (!row or tonumber(row.inventory_id) != state.inventoryID
			or row.inventory_type != "crewMOB" or tonumber(row.character_id) != 0) then
			self:FailMOBInventory(state)

			return
		end

		ix.inventory.Restore(state.inventoryID, 4, 3, function(inventory)
			inventory:InitializeMOBInventory(id)
			state.inventory = inventory
			state.loading = nil
			ix.crew:CompleteMOBInventoryRequests(id)
		end)
		ix.item.inventories[state.inventoryID]:InitializeMOBInventory(id)
	end)
	query:Execute()
end

function CREW:RequestMOBInventory()
	local id = self:GetID()
	local definition = ix.item.inventoryTypes.crewMOB

	if (!definition or definition.w != 4 or definition.h != 3) then
		ix.crew:FailMOBInventoryRequests(id)

		return
	end

	local state = ix.crew.mobInventoryStates[id]

	if (!state) then
		state = {}
		ix.crew.mobInventoryStates[id] = state
	end

	if (state.invalid) then
		ix.crew:FailMOBInventoryRequests(id)

		return
	end

	if (state.inventory) then
		ix.crew:CompleteMOBInventoryRequests(id)

		return
	end

	if (state.loading) then return end

	state.loading = true

	if (state.inventoryID) then
		self:RestoreMOBInventory(state)

		return
	end

	ix.inventory.New(0, "crewMOB", function(inventory)
		inventory:InitializeMOBInventory(id)
		local query = mysql:Insert("ix_crew_mob_inventories")
		query:Insert("id", id)
		query:Insert("inventoryID", inventory:GetID())
		query:Callback(function()
			state.inventoryID = inventory:GetID()
			state.inventory = inventory
			state.loading = nil
			ix.crew:CompleteMOBInventoryRequests(id)
		end)
		query:Execute()
	end)
end
