local PLUGIN = PLUGIN

ix.spaceFlights = ix.spaceFlights or {}
ix.spaceFlights.planets = ix.spaceFlights.planets or {}
ix.spaceFlights.locations = ix.spaceFlights.locations or {}
ix.spaceFlights.currentPlanetID = ix.spaceFlights.currentPlanetID or ""
ix.spaceFlights.fuel = ix.spaceFlights.fuel or 0

function ix.spaceFlights:RegisterPlanet(uniqueID, displayName)
	if (!isstring(uniqueID)) then
		ErrorNoHalt("Attempted to register a planet without a valid uniqueID.\n")
		return
	end

	local planet = setmetatable({}, ix.meta.planet)
	planet.uniqueID = uniqueID
	planet.displayName = displayName or uniqueID
	planet.mapPos = {x = 0, y = 0}
	planet.locations = {}
	planet.links = {}
	planet.stats = {}
	planet.spaceProps = {}

	self.planets[uniqueID] = planet
	return planet
end

function ix.spaceFlights:RegisterLocation(planetID, uniqueID, displayName)
	if (!isstring(uniqueID)) then
		ErrorNoHalt("Attempted to register a location without a valid uniqueID.\n")
		return
	end

	local planet

	if (planetID != nil) then
		planet = self.planets[planetID]

		if (!planet) then
			ErrorNoHalt("Attempted to register location '"..uniqueID.."' under unknown planet '"..tostring(planetID).."'.\n")
			return
		end
	end

	local location = setmetatable({}, ix.meta.location)
	location.uniqueID = uniqueID
	location.displayName = displayName or uniqueID
	location.planetID = planet and planetID or ""
	location.savedEnts = {}

	self.locations[uniqueID] = location
	self.locationsByMap = nil

	if (planet) then
		planet:AddLocation(uniqueID)
	end

	return location
end

function ix.spaceFlights.GetPlanet(id)
	return ix.spaceFlights.planets[id]
end

function ix.spaceFlights.GetLocation(id)
	return ix.spaceFlights.locations[id]
end

function ix.spaceFlights.GetLocationByMap(map)
	map = string.lower(map or game.GetMap())

	local index = ix.spaceFlights.locationsByMap

	if (!index) then
		index = {}

		for _, location in pairs(ix.spaceFlights.locations) do
			local locMap = location:GetMap()

			if (locMap != "") then
				index[string.lower(locMap)] = location
			end
		end

		ix.spaceFlights.locationsByMap = index
	end

	return index[map]
end

function ix.spaceFlights.GetHubLocation()
	for _, location in pairs(ix.spaceFlights.locations) do
		if (location:IsHub()) then
			return location
		end
	end
end

function ix.spaceFlights.GetCurrentPlanetID()
	return ix.spaceFlights.currentPlanetID or ""
end

function ix.spaceFlights.GetCurrentPlanet()
	return ix.spaceFlights.GetPlanet(ix.spaceFlights.GetCurrentPlanetID())
end

function ix.spaceFlights.IsInHyperspace()
	return GetNetVar("ixInHyperspace", false)
end

function ix.spaceFlights.GetDistance(from, to)
	if (!from or !to) then return 0 end

	local a, b = from:GetMapPos(), to:GetMapPos()
	local dx, dy = a.x - b.x, a.y - b.y
	return math.sqrt(dx * dx + dy * dy)
end

function ix.spaceFlights.GetDisplayDistance(from, to)
	return ix.spaceFlights.GetDistance(from, to) * ix.config.Get("spaceFlightDistanceScale", 0.025)
end

function ix.spaceFlights.GetTravelTime(from, to)
	local minTime = ix.config.Get("spaceFlightMinTravelTime", 4)

	local override = to and to:GetTravelTimeOverride()
	if (override) then
		return math.max(minTime, override)
	end

	if (!from or !to) then return minTime end

	local perUnit = ix.config.Get("spaceFlightTimePerUnit", 0.02)
	return math.max(minTime, ix.spaceFlights.GetDistance(from, to) * perUnit)
end

function ix.spaceFlights.GetFuel()
	return ix.spaceFlights.fuel or 0
end

function ix.spaceFlights.GetMaxFuel()
	return ix.config.Get("spaceFlightMaxFuel", 100)
end

function ix.spaceFlights.HasFuel(amount)
	return ix.spaceFlights.GetFuel() >= (amount or 0)
end

function ix.spaceFlights.GetFuelCost(from, to)
	if (!from or !to or from == to) then return 0 end

	local perUnit = ix.config.Get("spaceFlightFuelPerUnit", 0.1)
	return math.ceil(ix.spaceFlights.GetDistance(from, to) * perUnit)
end

function ix.spaceFlights.ZoneContains(zone, pos)
	if (!istable(zone)) then return true end

	if (zone.min and zone.max) then
		if (ix.transfer and isfunction(ix.transfer.ZoneContains)) then
			return ix.transfer.ZoneContains(zone, pos)
		end

		return true
	end

	if (!zone.pos) then return true end

	return pos:DistToSqr(zone.pos) <= (zone.radius or 512) ^ 2
end

function ix.spaceFlights.GetPlayersOutsideZone(zone, radius)
	if (isvector(zone)) then
		zone = {pos = zone, radius = radius}
	end

	local out = {}

	for _, client in ipairs(player.GetAll()) do
		if (IsValid(client) and client:Alive() and !ix.spaceFlights.ZoneContains(zone, client:GetPos())) then
			out[#out + 1] = client
		end
	end

	return out
end

function ix.spaceFlights.IsEveryoneInLandingZone(zone, radius)
	return #ix.spaceFlights.GetPlayersOutsideZone(zone, radius) == 0
end

function ix.spaceFlights.GetHubMap()
	return string.lower(PLUGIN.hubMap or "gm_construct")
end

function ix.spaceFlights.IsHubMap(map)
	return string.lower(map or game.GetMap()) == ix.spaceFlights.GetHubMap()
end

function ix.spaceFlights.LoadGalaxy(directory)
	local files, dirs = file.Find(directory.."/*", "LUA")

	for _, fileName in ipairs(files) do
		ix.util.Include(directory.."/"..fileName)
	end

	for _, dir in ipairs(dirs) do
		local subFiles = file.Find(directory.."/"..dir.."/*", "LUA")
		for _, fileName in ipairs(subFiles) do
			ix.util.Include(directory.."/"..dir.."/"..fileName)
		end
	end
end
