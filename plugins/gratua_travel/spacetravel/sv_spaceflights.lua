local PLUGIN = PLUGIN

ix.spaceFlights = ix.spaceFlights or {}

function ix.spaceFlights.CanPlayerTravel(client, planet)
	if (!IsValid(client)) then return true end

	local override = hook.Run("CanPlayerUseGalaxyFlight", client, planet)
	if (override != nil) then return override end

	if (ix.config.Get("spaceFlightAdminOnly", true)) then
		return CAMI.PlayerHasAccess(client, "Helix - Pilot Galaxy Flights")
	end

	return true
end

function ix.spaceFlights:SetCurrentPlanet(planetID)
	planetID = planetID or ""

	self.currentPlanetID = planetID
	self.store.SaveStateNow()
	netstream.Start(player.GetAll(), "ixSpaceFlightsCurrentPlanet", planetID)
end

function ix.spaceFlights:SetFuel(amount)
	amount = math.Clamp(math.Round(amount or 0), 0, self.GetMaxFuel())

	self.fuel = amount
	self.store.MarkStateDirty()
	netstream.Start(player.GetAll(), "ixSpaceFlightsFuel", amount)
	hook.Run("OnSpaceFuelChanged", amount)
end

function ix.spaceFlights:AddFuel(amount)
	self:SetFuel(self.GetFuel() + (amount or 0))
end

function ix.spaceFlights:ConsumeFuel(amount)
	self:SetFuel(self.GetFuel() - (amount or 0))
end

function ix.spaceFlights:EnterHyperspace()
	local hsButton = ents.FindByName("hyper_on")[1]
	if (hsButton) then
		hsButton:Fire("Press")
	end

	SetNetVar("ixInHyperspace", true)
	hook.Run("OnEnterHyperspace")
end

function ix.spaceFlights:LeaveHyperspace()
	local heButton = ents.FindByName("hyper_off")[1]
	if (heButton) then
		heButton:Fire("Press")
	end

	SetNetVar("ixInHyperspace", false)
	hook.Run("OnLeaveHyperspace")
end

function ix.spaceFlights:TravelToPlanet(planet, opts)
	opts = opts or {}

	if (isstring(planet)) then
		planet = self.GetPlanet(planet)
	end

	if (!planet) then
		return false, "sfUnknownPlanet"
	end

	if (!self.IsHubMap()) then
		return false, "sfHubOnly"
	end

	if (self.IsInHyperspace()) then
		return false, "sfInHyperspace"
	end

	local current = self.GetCurrentPlanet()
	if (current and current == planet) then
		return false, "sfAtPlanet"
	end

	local fuelCost = self.GetFuelCost(current, planet)
	if (!self.HasFuel(fuelCost)) then
		return false, "sfNoFuel"
	end

	self:ConsumeFuel(fuelCost)
	self:EnterHyperspace()

	if (current) then
		current:Depart()
	end

	local travelTime = opts.travelTime or ix.spaceFlights.GetTravelTime(current, planet)

	SetNetVar("ixJumpFrom", current and current:GetID() or "")
	SetNetVar("ixJumpTo", planet:GetID())
	SetNetVar("ixJumpStart", CurTime())
	SetNetVar("ixJumpEnd", CurTime() + travelTime)

	timer.Create("ixSpaceFlightArrive", travelTime, 1, function()
		self:LeaveHyperspace()
		self:SetCurrentPlanet(planet:GetID())

		timer.Simple(1, function()
			if (!ix.spaceFlights.IsInHyperspace() and ix.spaceFlights.GetCurrentPlanetID() == planet:GetID()) then
				planet:Arrive()
			end
		end)

		timer.Simple(math.min(2, ix.config.Get("spaceFlightMinTravelTime", 4)), function()
			ix.gratua.SendGrandNotify(false, {
				type  = "location",
				title = L("sfArriveTitle"),
				sub   = L("sfArriveSub", planet:GetName(), string.FormattedTime(travelTime, "%02i:%02i"))
			})
		end)

		netstream.Start(player.GetAll(), "ixSpaceFlightsArrived", planet:GetID())
		hook.Run("OnGalaxyFlightFinished", planet)
	end)

	hook.Run("OnGalaxyFlightStarted", planet)
	return true
end

function ix.spaceFlights:TravelToLocation(location, opts)
	opts = opts or {}

	if (isstring(location)) then
		location = self.GetLocation(location)
	end

	if (!location) then
		return false, "sfUnknownLocation"
	end

	if (location.isHub) then
		local hubZone = opts.zone or location:GetLandingZone()

		if (hubZone and !ix.spaceFlights.IsEveryoneInLandingZone(hubZone)) then
			return false, "sfZoneNotClear"
		end

		return self:ReturnToHub(opts)
	end

	local map = location:GetMap()
	if (!map or map == "") then
		return false, "sfNoMap"
	end

	if (string.lower(map) == string.lower(game.GetMap())) then
		return false, "sfAtLocation"
	end

	if (!location:IsMultiDimensional()) then
		local planet = location:GetPlanet()
		local current = self.GetCurrentPlanet()
		if (planet and current and planet != current) then
			return false, "sfWrongPlanet"
		end
	end

	local zone = opts.zone or location:GetLandingZone()
	if (zone and !ix.spaceFlights.IsEveryoneInLandingZone(zone)) then
		return false, "sfZoneNotClear"
	end

	hook.Run("OnLocationTravelStarted", location)

	local delay = opts.delay or 3

	timer.Create("ixSpaceFlightChangelevel", delay, 1, function()
		hook.Run("PreLocationChangelevel", location)
		RunConsoleCommand("changelevel", map)
	end)

	return true
end

function ix.spaceFlights:ReturnToHub(opts)
	opts = opts or {}

	local hub = self.GetHubMap()
	if (string.lower(game.GetMap()) == hub) then
		return false, "sfAtHub"
	end

	local delay = opts.delay or 3
	timer.Create("ixSpaceFlightChangelevel", delay, 1, function()
		hook.Run("PreReturnToHub")
		RunConsoleCommand("changelevel", hub)
	end)

	return true
end

function ix.spaceFlights.ApplyStoredState(planetID, fuel)
	if (!isstring(planetID) or planetID == "") then
		planetID = ix.config.Get("spaceFlightStartPlanet", "")
	end

	ix.spaceFlights.currentPlanetID = planetID or ""
	ix.spaceFlights.fuel = math.Clamp(fuel or ix.spaceFlights.GetMaxFuel(), 0, ix.spaceFlights.GetMaxFuel())

	SetNetVar("ixInHyperspace", false)
end

function ix.spaceFlights.RestoreOnMapLoad()
	if (!ix.spaceFlights.bStoreLoaded or !ix.spaceFlights.bWorldReady) then return end
	if (ix.spaceFlights.bRestored) then return end

	ix.spaceFlights.bRestored = true

	netstream.Start(player.GetAll(), "ixSpaceFlightsCurrentPlanet", ix.spaceFlights.GetCurrentPlanetID())
	netstream.Start(player.GetAll(), "ixSpaceFlightsFuel", ix.spaceFlights.GetFuel())

	local planet = ix.spaceFlights.GetCurrentPlanet()
	if (!planet) then return end

	if (ix.spaceFlights.IsHubMap()) then
		planet:Arrive()
	end
end

netstream.Hook("ixSpaceFlightsRequestTravel", function(client, planetID)
	local planet = ix.spaceFlights.GetPlanet(planetID)
	if (!planet) then return end

	if (!ix.spaceFlights.CanPlayerTravel(client, planet)) then
		client:NotifyLocalized("navNotCleared")
		return
	end

	local ok, err = ix.spaceFlights:TravelToPlanet(planet)
	if (!ok and err) then
		client:NotifyLocalized(err)
	end
end)

netstream.Hook("ixSpaceFlightsRequestLocation", function(client, locationID)
	local location = ix.spaceFlights.GetLocation(locationID)
	if (!location) then return end

	if (!ix.spaceFlights.CanPlayerTravel(client, location:GetPlanet())) then
		client:NotifyLocalized("navNotClearedCourse")
		return
	end

	local ok, err = ix.spaceFlights:TravelToLocation(location)
	if (!ok and err) then
		client:NotifyLocalized(err)
	end
end)

netstream.Hook("ixSpaceFlightsRequestSync", function(client)
	netstream.Start(client, "ixSpaceFlightsCurrentPlanet", ix.spaceFlights.currentPlanetID or "")
	netstream.Start(client, "ixSpaceFlightsFuel", ix.spaceFlights.GetFuel())
end)
