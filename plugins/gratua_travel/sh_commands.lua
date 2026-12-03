ix.command.Add("GalaxyTravel", {
	description = "@cmdGalaxyTravel",
	adminOnly = true,
	privilege = "Pilot Galaxy Flights",
	arguments = {ix.type.string},
	OnRun = function(self, client, planetID)
		local ok, err = ix.spaceFlights:TravelToPlanet(planetID)
		return ok and L("cmdGalaxyTravelOk", planetID) or L(err)
	end
})

ix.command.Add("LocationTravel", {
	description = "@cmdLocationTravel",
	adminOnly = true,
	privilege = "Pilot Galaxy Flights",
	arguments = {ix.type.string},
	OnRun = function(self, client, locationID)
		local ok, err = ix.spaceFlights:TravelToLocation(locationID)
		return ok and L("cmdLocationTravelOk", locationID) or L(err)
	end
})

ix.command.Add("GalaxyReturn", {
	description = "@cmdGalaxyReturn",
	adminOnly = true,
	privilege = "Pilot Galaxy Flights",
	OnRun = function(self, client)
		local ok, err = ix.spaceFlights:ReturnToHub()
		return ok and L("cmdGalaxyReturnOk") or L(err)
	end
})

ix.command.Add("LocationTransfer", {
	description = "@cmdLocationTransfer",
	adminOnly = true,
	privilege = "Manage Location Transfers",
	arguments = {ix.type.string},
	OnRun = function(self, client, locationID)
		if (!ix.transfer.CanManage(client)) then return L("trNoAccess") end

		local ok, err = ix.transfer.Start(locationID, {gm = true, initiator = client})
		return ok and L("cmdLocationTransferOk", locationID) or L(err)
	end
})

ix.command.Add("LocationTransferCancel", {
	description = "@cmdLocationTransferCancel",
	adminOnly = true,
	privilege = "Manage Location Transfers",
	OnRun = function(self, client)
		if (!ix.transfer.CanManage(client)) then return L("trNoAccess") end

		ix.transfer.Stop()
		return L("cmdLocationTransferCancelOk")
	end
})

ix.command.Add("TransferZone", {
	description = "@cmdTransferZone",
	adminOnly = true,
	privilege = "Manage Location Transfers",
	arguments = {ix.type.string},
	OnRun = function(self, client, locationID)
		if (!ix.transfer.CanManage(client)) then return L("trNoAccess") end

		if (!ix.spaceFlights.GetLocation(locationID)) then
			return L("sfUnknownLocation")
		end

		netstream.Start(client, "ixTrZoneEdit", locationID)
	end
})

ix.command.Add("TransferZoneMain", {
	description = "@cmdTransferZoneMain",
	adminOnly = true,
	privilege = "Manage Location Transfers",
	OnRun = function(self, client)
		if (!ix.transfer.CanManage(client)) then return L("trNoAccess") end

		netstream.Start(client, "ixTrZoneEdit", ix.transfer.MAIN_ZONE)
	end
})

ix.command.Add("TransferZoneRemove", {
	description = "@cmdTransferZoneRemove",
	adminOnly = true,
	privilege = "Manage Location Transfers",
	arguments = {ix.type.string},
	OnRun = function(self, client, locationID)
		if (!ix.transfer.CanManage(client)) then return L("trNoAccess") end

		return ix.transfer.RemoveZone(locationID) and L("trZoneRemoved", locationID) or L("trZoneMissing")
	end
})

ix.command.Add("TransferZoneList", {
	description = "@cmdTransferZoneList",
	adminOnly = true,
	privilege = "Manage Location Transfers",
	OnRun = function(self, client)
		local lines = {}
		for locationID in SortedPairs(ix.transfer.zones) do
			lines[#lines + 1] = locationID
		end

		return #lines > 0 and table.concat(lines, ", ") or L("trZoneNone")
	end
})

ix.command.Add("GalaxyRefuel", {
	description = "@cmdGalaxyRefuel",
	adminOnly = true,
	privilege = "Pilot Galaxy Flights",
	OnRun = function(self, client)
		ix.spaceFlights:SetFuel(ix.spaceFlights.GetMaxFuel())
		return L("cmdGalaxyRefuelOk", ix.spaceFlights.GetFuel())
	end
})

ix.command.Add("GalaxyFuel", {
	description = "@cmdGalaxyFuel",
	adminOnly = true,
	privilege = "Pilot Galaxy Flights",
	arguments = {ix.type.number},
	OnRun = function(self, client, amount)
		ix.spaceFlights:SetFuel(amount)
		return L("cmdGalaxyFuelOk", ix.spaceFlights.GetFuel())
	end
})

ix.command.Add("GalaxyEdit", {
	description = "@cmdGalaxyEdit",
	adminOnly = true,
	privilege = "Manage Galaxy Props",
	OnRun = function(self, client)
		local ok, result = ix.spaceFlights:BeginEdit()
		if (!ok) then return L(result) end

		return L("cmdGalaxyEditOk", result:GetID())
	end
})

ix.command.Add("GalaxyEditSave", {
	description = "@cmdGalaxyEditSave",
	adminOnly = true,
	privilege = "Manage Galaxy Props",
	OnRun = function(self, client)
		local ok, result, adopted = ix.spaceFlights:EndEdit(true)
		if (!ok) then return L(result) end

		if ((adopted or 0) > 0) then
			return L("cmdGalaxyEditSaveAdopted", result:GetID(), adopted)
		end

		return L("cmdGalaxyEditSaveOk", result:GetID())
	end
})

ix.command.Add("GalaxyEditCancel", {
	description = "@cmdGalaxyEditCancel",
	adminOnly = true,
	privilege = "Manage Galaxy Props",
	OnRun = function(self, client)
		local ok, result = ix.spaceFlights:EndEdit(false)
		return ok and L("cmdGalaxyEditCancelOk") or L(result)
	end
})

ix.command.Add("GalaxyPropAdd", {
	description = "@cmdGalaxyPropAdd",
	adminOnly = true,
	privilege = "Manage Galaxy Props",
	arguments = {ix.type.string, bit.bor(ix.type.number, ix.type.optional)},
	argumentNames = {"model", "skin"},
	OnRun = function(self, client, model, skin)
		if (!ix.spaceFlights.IsHubMap()) then
			return L("cmdPropNoHub")
		end

		local planet = ix.spaceFlights.GetCurrentPlanet()
		if (!planet) then
			return L("cmdPropNoPlanet")
		end

		if (!util.IsValidModel(model)) then
			return L("cmdPropBadModel")
		end

		local trace = client:GetEyeTrace()
		local pos = trace.Hit and trace.HitPos or (client:EyePos() + client:GetAimVector() * 512)

		local ok, err = ix.spaceFlights:AddProp(planet:GetID(), {
			model = model,
			pos = pos,
			ang = Angle(0, client:EyeAngles().y, 0),
			skin = skin
		})

		return ok and L("cmdGalaxyPropAddOk", planet:GetID()) or L(err)
	end
})

ix.command.Add("GalaxyPropRemove", {
	description = "@cmdGalaxyPropRemove",
	adminOnly = true,
	privilege = "Manage Galaxy Props",
	OnRun = function(self, client)
		local ok, err = ix.spaceFlights:RemovePropEntity(client:GetEyeTrace().Entity)
		return ok and L("cmdGalaxyPropRemoveOk") or L(err)
	end
})

ix.command.Add("GalaxyList", {
	description = "@cmdGalaxyList",
	adminOnly = true,
	privilege = "Pilot Galaxy Flights",
	OnRun = function(self, client)
		local current = ix.spaceFlights.GetCurrentPlanetID()
		local lines = {L("cmdGalaxyListHeader", current != "" and current or L("cmdGalaxyListNone"))}

		for id, planet in SortedPairs(ix.spaceFlights.planets) do
			lines[#lines + 1] = L("cmdGalaxyListLine", id, #planet:GetLocations(), #planet:GetSpaceProps())
		end

		return table.concat(lines, "\n")
	end
})
