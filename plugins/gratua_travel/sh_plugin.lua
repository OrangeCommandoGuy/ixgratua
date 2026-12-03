local PLUGIN = PLUGIN
PLUGIN.name = "Gra'tua Galaxy Flight"
PLUGIN.description = "Galaxy flight from the hub ship (props spawned in space, no map change) and location travel within a planet (map switching)."
PLUGIN.author = "Naast"

PLUGIN.hubMap = "rp_gratua_aggressor"

CAMI.RegisterPrivilege({
	Name = "Helix - Pilot Galaxy Flights",
	MinAccess = "admin"
})

CAMI.RegisterPrivilege({
	Name = "Helix - Manage Location Transfers",
	MinAccess = "admin"
})

CAMI.RegisterPrivilege({
	Name = "Helix - Manage Galaxy Props",
	MinAccess = "admin"
})

ix.util.IncludeDir(PLUGIN.folder.."/spacetravel", true)
ix.util.IncludeDir(PLUGIN.folder.."/meta", true)

local hub = ix.spaceFlights:RegisterLocation(nil, "hub", "Agressor-class Cruiser")
hub:SetType("ship")
hub:SetSubtitle("AGRESSOR-CLASS CRUISER · MOBILE HOME PORT")
hub.isHub = true

ix.spaceFlights.LoadGalaxy(PLUGIN.folder.."/galaxy")

ix.util.IncludeDir(PLUGIN.folder.."/locations", true)

ix.util.Include("sv_hooks.lua")
ix.util.Include("cl_hooks.lua")
ix.util.Include("sh_commands.lua")

ix.config.Add("spaceFlightStartPlanet", "keto",
	"Planet the ship is parked at before anyone has travelled.", nil, {
		category = "Galaxy Flight"
	})

ix.config.Add("spaceFlightAdminOnly", true,
	"Only admins may pilot the ship / set landing courses.", nil, {
		category = "Galaxy Flight"
	})

ix.config.Add("allowLocationTransfer", true,
	"Players can initiate location transfers from transfer zones (locations flagged gmOnly are excluded).", nil, {
		category = "Galaxy Flight"
	})

ix.config.Add("spaceFlightMinTravelTime", 4,
	"Minimum hyperspace time (seconds) to reach any planet, regardless of distance.", nil, {
		data = {min = 0, max = 120, decimals = 1},
		category = "Galaxy Flight"
	})

ix.config.Add("spaceFlightTimePerUnit", 0.02,
	"Hyperspace seconds added per unit of galaxy-chart distance between planets.", nil, {
		data = {min = 0, max = 1, decimals = 3},
		category = "Galaxy Flight"
	})

ix.config.Add("spaceFlightMaxFuel", 100,
	"Maximum hyperdrive fuel the ship can hold.", function(oldValue, newValue)
		if (SERVER and ix.spaceFlights.SetFuel) then
			ix.spaceFlights:SetFuel(ix.spaceFlights.GetFuel())
		end
	end, {
		data = {min = 1, max = 100000},
		category = "Galaxy Flight"
	})

ix.config.Add("spaceFlightFuelPerUnit", 0.1,
	"Hyperdrive fuel burned per unit of galaxy-chart distance on a jump.", nil, {
		data = {min = 0, max = 10, decimals = 2},
		category = "Galaxy Flight"
	})

ix.config.Add("spaceFlightDistanceScale", 0.025,
	"Display distance (parsecs) shown per unit of galaxy-chart distance.", nil, {
		data = {min = 0, max = 10, decimals = 3},
		category = "Galaxy Flight"
	})
