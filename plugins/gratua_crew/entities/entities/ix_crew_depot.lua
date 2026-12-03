AddCSLuaFile()

ENT.Base = "ix_crew_container"
ENT.Type = "anim"
ENT.PrintName = "Crew Depot"
ENT.Author = "Naast"
ENT.Category = "[Gra'tua Cuun] Crews"
ENT.Spawnable = true
ENT.AdminOnly = true

ENT.CrewStructureID = "depot"
ENT.NameKey = "structureDepot"
ENT.DescriptionKey = "structureDepotDesc"
ENT.Model = "models/niksacokica/tech/tech_armory_locker.mdl"
ENT.OpenModel = "models/niksacokica/tech/tech_armory_locker_open.mdl"
ENT.startingShot = 1

if (SERVER) then
	function ENT:CanAccessDepot(client, bInteraction)
		if (!IsValid(client) or !client:IsPlayer() or !client:Alive()) then
			return false, "depotUnavailable"
		end

		local character = client:GetCharacter()
		local crew = character and character:HasCrew(true)
		local owner = self:GetOwnerCrew()
		if (owner == "") then return false, "depotUnassigned" end

		if (!crew or crew:GetID() != owner or !crew:GetMember(character:GetID())) then
			return false, "depotAccessDenied"
		end

		if (!self:IsConstructed() or self:GetDemolitionProgress() > 0 or IsValid(self:GetBuilderWorker())) then
			return false, "depotUnavailable"
		end

		if (client:GetPos():DistToSqr(self:GetPos()) > self.useRange * self.useRange) then
			return false, "crewBuilderTooFar"
		end

		if (bInteraction and (self:GetUser() != client or client:Get3D2DInteraction() != self)) then
			return false, "depotUnavailable"
		end

		local depot = ix.crew.depotList[owner]
		if (!depot) then return false, "recipeNoDepot" end

		return true, nil, crew, depot, character
	end

	function ENT:Use(activator)
		local allowed, reason = self:CanAccessDepot(activator)
		if (!allowed) then
			if (IsValid(activator) and activator:IsPlayer()) then
				activator:NotifyLocalized(reason)
			end

			return
		end

		if (IsValid(self:GetUser())) then
			activator:NotifyLocalized("depotBusy")

			return
		end

		scripted_ents.GetStored("ix_crew_structure").t.Use(self, activator)
		if (self:GetUser() == activator and activator:Get3D2DInteraction() == self) then
			ix.crew:InitialSyncCrew(activator)
		end
	end

	function ENT:OpenDepot(client)
		local allowed, reason = self:CanAccessDepot(client, true)
		if (!allowed) then return false, reason end

		self:SetOpen(true)

		return true, "depotOpened"
	end

	function ENT:CloseDepot(client)
		local allowed, reason = self:CanAccessDepot(client, true)
		if (!allowed) then return false, reason end

		self:SetOpen(false)

		return true, "depotClosed"
	end

	function ENT:HandleDepotAction(client, action, itemID, amount)
		if (action == "open") then return self:OpenDepot(client) end
		if (action == "close") then return self:CloseDepot(client) end

		if (action != "withdraw" and action != "deposit") then return false, "depotInvalidRequest" end

		local allowed, reason, crew, depot, character = self:CanAccessDepot(client, true)
		if (!allowed) then return false, reason end
		if (!self:GetOpen()) then return false, "depotMustOpen" end
		if (amount != 1) then return false, "depotInvalidRequest" end

		local inventory = character:GetInventory()
		if (!inventory) then return false, "depotNoInventory" end

		local transferred
		if (action == "withdraw") then
			if (!crew:MemberHasPermission(character:GetID(), "manageItems")) then
				return false, "crewNoPermission"
			end

			if (!crew:CanSpendResources(character:GetID(), amount)) then return false, "crewQuotaExceeded" end

			transferred, reason = depot:WithdrawToInventory(inventory, itemID, amount, client)
			if (transferred > 0) then
				crew:RecordResourceSpend(character:GetID(), transferred)
			end
		else
			if (amount != 1) then return false, "depotInvalidRequest" end

			transferred, reason = depot:DepositFromInventory(inventory, itemID, client)
		end

		if (transferred <= 0) then return false, reason or "depotTransferFailed" end

		ix.log.Add(client, "crewDepotTransfer", action, itemID, transferred, crew:GetID())

		return true, action == "withdraw" and "depotWithdrawn" or "depotDeposited", transferred
	end
end

if (CLIENT) then
	function ENT:GetDepotData()
		local owner = self:GetOwnerCrew()
		if (owner == "") then return nil, nil, "depotUnassigned" end

		local client = LocalPlayer()
		local character = IsValid(client) and client:GetCharacter()
		if (!character or character:GetCrew() != owner) then return nil, nil, "depotAccessDenied" end

		local crew = ix.crew.list[owner]
		local depot = ix.crew.depotList[owner]
		if (!crew or !depot) then return nil, nil, "depotSyncing" end

		local members = crew.members or {}
		local characterID = character:GetID()
		if (!members[characterID] and !members[tostring(characterID)]) then
			return nil, nil, "depotAccessDenied"
		end

		return crew, depot
	end

	ENT.storedPanels = {
		["ixGCDepotTerminal"] = {
			pos = Vector(16, -9.05, 49),
			ang = Angle(0, 90, 90),
			res = 0.01
		}
	}

	ENT.shots = {
		[1] = {
			pos = Vector(46.768054962158, -0.37211608886719, 29.968503952026 + 12),
			ang = Angle(1.8563472032547, 178.87463378906, 0),
			fov = 67,
			associatedPanels = {"ixGCDepotTerminal"}
		}
	}
end