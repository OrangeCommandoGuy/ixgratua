AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")
include("shared.lua")

local REFRESH_INTERVAL = 2
local INVENTORY_INTERVAL = 0.5

function ENT:CanAccessTerminal(client)
	if (!IsValid(client) or !client:IsPlayer() or !client:Alive()) then
		return false, "mobUnavailable"
	end

	local character = client:GetCharacter()
	local crew = character and character:HasCrew(true)
	local owner = self:GetOwnerCrew()

	if (owner == "") then
		return false, "mobUnassigned"
	end

	if (!crew or crew:GetID() != owner or !crew:GetMember(character:GetID())) then
		return false, "mobAccessDenied"
	end

	if (!self:IsConstructed() or self:GetDemolitionProgress() > 0 or IsValid(self:GetBuilderWorker())) then
		return false, "mobUnavailable"
	end

	if (client:GetPos():DistToSqr(self:GetPos()) > self.useRange * self.useRange) then
		return false, "crewBuilderTooFar"
	end

	return true, nil, crew
end

function ENT:OpenMOBInventory(client)
	local allowed, _, crew = self:CanAccessTerminal(client)

	if (!allowed or self:GetUser() != client or client:Get3D2DInteraction() != self
		or !ix.crew.mobInventoriesReady) then
		return false
	end

	if ((client.ixMOBInventoryAt or 0) > CurTime() or ix.crew.mobInventoryRequests[client]) then
		return false
	end

	client.ixMOBInventoryAt = CurTime() + INVENTORY_INTERVAL
	ix.crew.mobInventoryRequests[client] = {
		entity = self,
		character = client:GetCharacter(),
		characterID = client:GetCharacter():GetID(),
		crew = crew,
		crewID = crew:GetID(),
		expires = CurTime() + ix.crew.MOB_INVENTORY_TIMEOUT
	}
	crew:RequestMOBInventory()

	return true
end

function ENT:CanCompleteMOBInventory(client, request)
	local allowed, _, crew = self:CanAccessTerminal(client)

	if (!IsValid(self) or !allowed or request.expires <= CurTime()
		or self:GetUser() != client or client:Get3D2DInteraction() != self
		or !rawequal(client:GetCharacter(), request.character)
		or client:GetCharacter():GetID() != request.characterID or !rawequal(crew, request.crew)) then
		return false
	end

	return true
end

function ENT:FinishMOBInventory(client, request, inventory)
	if (ix.crew.mobInventoryRequests[client] != request) then return false end

	ix.crew.mobInventoryRequests[client] = nil

	if (!self:CanCompleteMOBInventory(client, request)) then return false end

	if (inventory.storageInfo and inventory.storageInfo.entity != self) then
		inventory:CloseMOBSessions()
	end

	client:CloseMOBInventory()
	local previous = client.ixOpenStorage

	if (previous and previous != inventory) then
		net.Start("ixStorageExpired")
		net.WriteUInt(previous:GetID(), 32)
		net.Send(client)
		ix.storage.RemoveReceiver(client, previous)
	end

	client:Set3D2DInteraction(nil)
	self:SetUser(nil)
	timer.Remove("ix3D2DUse"..self:EntIndex())
	inventory.ixMOBSessions[client] = request
	client.ixMOBInventory = inventory
	self.ixMOBInventory = inventory
	ix.storage.Open(client, inventory, {
		name = "@mobInventoryTitle",
		entity = self,
		bMultipleUsers = true,
		searchTime = 0,
		searchText = "@storageSearching",
		data = {},
		OnPlayerClose = FindMetaTable("Player").OnMOBStorageClosed
	})

	return true
end

function ENT:CloseMOBInventory()
	for client, request in pairs(ix.crew.mobInventoryRequests) do
		if (request.entity == self) then
			ix.crew.mobInventoryRequests[client] = nil
		end
	end

	if (self.ixMOBInventory) then
		self.ixMOBInventory:CloseMOBSessions(self)
		self.ixMOBInventory = nil
	end
end

function ENT:OnRemove(fullUpdate)
	self:CloseMOBInventory()
	scripted_ents.GetStored("ix_crew_structure").t.OnRemove(self, fullUpdate)
end

function ENT:Use(activator)
	local allowed, reason = self:CanAccessTerminal(activator)

	if (!allowed) then
		if (IsValid(activator) and activator:IsPlayer()) then
			activator:NotifyLocalized(reason)
		end

		return
	end

	scripted_ents.GetStored("ix_crew_structure").t.Use(self, activator)
	self:RefreshTerminal(activator)
end

function ENT:RefreshTerminal(client)
	local allowed, _, crew = self:CanAccessTerminal(client)

	if (!allowed or self:GetUser() != client or client:Get3D2DInteraction() != self) then
		return false
	end

	if ((client.ixMOBRefreshAt or 0) > CurTime()) then
		return false
	end

	local depot = ix.crew.depotList[crew:GetID()]

	if (!depot) then
		return false
	end

	client.ixMOBRefreshAt = CurTime() + REFRESH_INTERVAL
	netstream.Start(client, "ixCrewMOBSync", self, {
		id = crew:GetID(),
		name = crew.name,
		level = crew.level,
		xp = crew.xp,
		members = crew.members,
		ranks = crew.ranks or ix.crew:DefaultRanks(),
		activeQuest = crew.activeQuest or false,
		structures = crew.structures or {},
		orbitalCooldowns = crew.orbitalCooldowns or {}
	}, depot:GetSyncData())

	return true
end
