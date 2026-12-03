ix.transfer = ix.transfer or {}

ix.transfer.SPOOL_TIME = 3.6

ix.transfer.MAIN_ZONE = "@main"

function ix.transfer.Majority(total)
	return math.floor(total / 2) + 1
end

function ix.transfer.IsMainZone(locationID)
	return locationID == ix.transfer.MAIN_ZONE
end

function ix.transfer.ResolveMain()
	local sf = ix.spaceFlights

	if (!sf.IsHubMap()) then
		return sf.GetHubLocation()
	end

	local planet = sf.GetCurrentPlanet()
	if (!planet) then return end

	return planet:GetMainLocation()
end

function ix.transfer.ZoneDestination(locationID)
	if (ix.transfer.IsMainZone(locationID)) then
		return ix.transfer.ResolveMain()
	end

	return ix.spaceFlights.GetLocation(locationID)
end
