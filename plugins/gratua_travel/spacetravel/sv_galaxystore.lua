local PLUGIN = PLUGIN

ix.spaceFlights = ix.spaceFlights or {}
ix.spaceFlights.store = ix.spaceFlights.store or {}

local SCENES = "ix_galaxy_scenes"
local PROPS = "ix_galaxy_props"
local ZONES = "ix_galaxy_zones"
local STATE = "ix_galaxy_state"

local STATE_ID = "ship"

local LEGACY_PROPS = "ixSpaceFlightsProps"
local LEGACY_PLANET = "ixSpaceFlightsCurrentPlanet"
local LEGACY_FUEL = "ixSpaceFlightsFuel"
local LEGACY_ZONES = "transferZones"

function ix.spaceFlights.store.GenerateID()
	return os.time()..string.sub(util.CRC(SysTime().."_"..math.random(1, 1e9)), 1, 6)
end

function ix.spaceFlights.store.MarkScene(planetID)
	local delete = mysql:Delete(SCENES)
	delete:Where("planet", planetID)
	delete:Execute()

	local query = mysql:Insert(SCENES)
	query:Insert("planet", planetID)
	query:Insert("savedAt", os.time())
	query:Execute()
end

function ix.spaceFlights.store.ClearScene(planetID)
	local delete = mysql:Delete(SCENES)
	delete:Where("planet", planetID)
	delete:Execute()

	local props = mysql:Delete(PROPS)
	props:Where("planet", planetID)
	props:Execute()
end

local function WriteProp(query, planetID, def, order)
	local pos = def.pos or vector_origin
	local ang = def.ang or angle_zero
	local color = def.color

	query:Insert("id", def.id)
	query:Insert("planet", planetID)
	query:Insert("sortOrder", order)
	query:Insert("class", def.class or "prop_dynamic")
	query:Insert("model", def.model or "")
	query:Insert("posX", pos.x)
	query:Insert("posY", pos.y)
	query:Insert("posZ", pos.z)
	query:Insert("angP", ang.p)
	query:Insert("angY", ang.y)
	query:Insert("angR", ang.r)
	query:Insert("scale", def.scale or 1)
	query:Insert("skin", def.skin or 0)
	query:Insert("solid", def.solid and 1 or 0)
	query:Insert("material", def.material or "")
	query:Insert("colorR", color and color.r or -1)
	query:Insert("colorG", color and color.g or -1)
	query:Insert("colorB", color and color.b or -1)
	query:Insert("colorA", color and color.a or -1)
	query:Insert("bodygroups", istable(def.bodygroups) and util.TableToJSON(def.bodygroups) or "")
end

local function ReadProp(row)
	local def = {
		id = row.id,
		class = row.class or "prop_dynamic",
		model = row.model or "",
		pos = Vector(tonumber(row.posX) or 0, tonumber(row.posY) or 0, tonumber(row.posZ) or 0),
		ang = Angle(tonumber(row.angP) or 0, tonumber(row.angY) or 0, tonumber(row.angR) or 0),
		scale = tonumber(row.scale) or 1,
		skin = tonumber(row.skin) or 0,
		solid = tonumber(row.solid) == 1
	}

	if (row.material and row.material != "") then
		def.material = row.material
	end

	local r = tonumber(row.colorR) or -1
	if (r >= 0) then
		def.color = Color(r, tonumber(row.colorG) or 255, tonumber(row.colorB) or 255, tonumber(row.colorA) or 255)
	end

	if (row.bodygroups and row.bodygroups != "") then
		local decoded = util.JSONToTable(row.bodygroups)

		if (istable(decoded)) then
			local bodygroups = {}
			for index, value in pairs(decoded) do
				bodygroups[tonumber(index) or index] = tonumber(value) or value
			end

			def.bodygroups = bodygroups
		end
	end

	return def
end

function ix.spaceFlights.store.SaveProp(planetID, def, order)
	if (!def.id) then
		def.id = ix.spaceFlights.store.GenerateID()
	end

	local delete = mysql:Delete(PROPS)
	delete:Where("id", def.id)
	delete:Execute()

	local query = mysql:Insert(PROPS)
	WriteProp(query, planetID, def, order or 1)
	query:Execute()

	return def.id
end

function ix.spaceFlights.store.DeleteProp(id)
	if (!id) then return end

	local delete = mysql:Delete(PROPS)
	delete:Where("id", id)
	delete:Execute()
end

function ix.spaceFlights.store.WriteScene(planetID, defs)
	local delete = mysql:Delete(PROPS)
	delete:Where("planet", planetID)
	delete:Execute()

	for order, def in ipairs(defs or {}) do
		if (!def.id) then
			def.id = ix.spaceFlights.store.GenerateID()
		end

		local query = mysql:Insert(PROPS)
		WriteProp(query, planetID, def, order)
		query:Execute()
	end

	ix.spaceFlights.store.MarkScene(planetID)
end

function ix.spaceFlights.store.SaveScene(planetID)
	local planet = ix.spaceFlights.GetPlanet(planetID)
	if (!planet) then return false end

	ix.spaceFlights.store.WriteScene(planetID, planet:GetSpaceProps())

	return true
end

function ix.spaceFlights.store.LoadScene(planetID, callback)
	local sceneQuery = mysql:Select(SCENES)
	sceneQuery:Where("planet", planetID)
	sceneQuery:Callback(function(scenes)
		if (!istable(scenes) or #scenes == 0) then
			if (callback) then
				callback(nil)
			end

			return
		end

		local propQuery = mysql:Select(PROPS)
		propQuery:Where("planet", planetID)
		propQuery:OrderByAsc("sortOrder")
		propQuery:Callback(function(props)
			local defs = {}

			for _, row in ipairs(props or {}) do
				defs[#defs + 1] = ReadProp(row)
			end

			if (callback) then
				callback(defs)
			end
		end)
		propQuery:Execute()
	end)
	sceneQuery:Execute()
end

function ix.spaceFlights.store.LoadProps(callback)
	local sceneQuery = mysql:Select(SCENES)
	sceneQuery:Callback(function(scenes)
		local authored = {}

		for _, row in ipairs(scenes or {}) do
			authored[row.planet] = {}
		end

		local propQuery = mysql:Select(PROPS)
		propQuery:OrderByAsc("sortOrder")
		propQuery:Callback(function(props)
			for _, row in ipairs(props or {}) do
				local defs = authored[row.planet]

				if (defs) then
					defs[#defs + 1] = ReadProp(row)
				end
			end

			for planetID, defs in pairs(authored) do
				local planet = ix.spaceFlights.GetPlanet(planetID)

				if (planet) then
					planet:SetSpaceProps(defs)
				end
			end

			if (callback) then
				callback(authored)
			end
		end)
		propQuery:Execute()
	end)
	sceneQuery:Execute()
end

local function ZoneID(map, locationID)
	return map.."/"..locationID
end

function ix.spaceFlights.store.SaveZone(map, locationID, min, max)
	local id = ZoneID(map, locationID)

	local delete = mysql:Delete(ZONES)
	delete:Where("id", id)
	delete:Execute()

	local query = mysql:Insert(ZONES)
	query:Insert("id", id)
	query:Insert("map", map)
	query:Insert("location", locationID)
	query:Insert("minX", min.x)
	query:Insert("minY", min.y)
	query:Insert("minZ", min.z)
	query:Insert("maxX", max.x)
	query:Insert("maxY", max.y)
	query:Insert("maxZ", max.z)
	query:Execute()
end

function ix.spaceFlights.store.DeleteZone(map, locationID)
	local delete = mysql:Delete(ZONES)
	delete:Where("id", ZoneID(map, locationID))
	delete:Execute()
end

function ix.spaceFlights.store.LoadZones(map, callback)
	local query = mysql:Select(ZONES)
	query:Where("map", map)
	query:Callback(function(result)
		local zones = {}

		for _, row in ipairs(result or {}) do
			zones[row.location] = {
				min = Vector(tonumber(row.minX) or 0, tonumber(row.minY) or 0, tonumber(row.minZ) or 0),
				max = Vector(tonumber(row.maxX) or 0, tonumber(row.maxY) or 0, tonumber(row.maxZ) or 0)
			}
		end

		if (callback) then
			callback(zones)
		end
	end)
	query:Execute()
end

function ix.spaceFlights.store.SaveState(planetID, fuel)
	local delete = mysql:Delete(STATE)
	delete:Where("id", STATE_ID)
	delete:Execute()

	local query = mysql:Insert(STATE)
	query:Insert("id", STATE_ID)
	query:Insert("planet", planetID or "")
	query:Insert("fuel", math.Round(fuel or 0))
	query:Execute()
end

function ix.spaceFlights.store.SaveStateNow()
	ix.spaceFlights.store.stateDirty = nil
	timer.Remove("ixGalaxyStateDirty")

	ix.spaceFlights.store.SaveState(ix.spaceFlights.GetCurrentPlanetID(), ix.spaceFlights.GetFuel())
end

function ix.spaceFlights.store.FlushState()
	if (!ix.spaceFlights.store.stateDirty) then return end

	ix.spaceFlights.store.SaveStateNow()
end

function ix.spaceFlights.store.MarkStateDirty()
	ix.spaceFlights.store.stateDirty = true

	timer.Create("ixGalaxyStateDirty", 0.6, 1, function()
		ix.spaceFlights.store.FlushState()
	end)
end

function ix.spaceFlights.store.LoadState(callback)
	local query = mysql:Select(STATE)
	query:Where("id", STATE_ID)
	query:Callback(function(result)
		local row = istable(result) and result[1]

		if (callback) then
			callback(row and row.planet or nil, row and tonumber(row.fuel) or nil)
		end
	end)
	query:Execute()
end

local function MigrateProps()
	local stored = ix.data.Get(LEGACY_PROPS, nil, false, true)
	if (!istable(stored)) then return 0 end

	local count = 0

	for planetID, defs in pairs(stored) do
		if (isstring(planetID) and istable(defs)) then
			for _, def in ipairs(defs) do
				def.id = def.id or ix.spaceFlights.store.GenerateID()
				count = count + 1
			end

			ix.spaceFlights.store.WriteScene(planetID, defs)
		end
	end

	ix.data.Set(LEGACY_PROPS, nil, false, true)

	return count
end

local function MigrateZones()
	local stored = ix.data.Get(LEGACY_ZONES, nil)
	if (!istable(stored)) then return 0 end

	local map = string.lower(game.GetMap())
	local count = 0

	for locationID, zone in pairs(stored) do
		if (isstring(locationID) and istable(zone) and zone.min and zone.max) then
			ix.spaceFlights.store.SaveZone(map, locationID, Vector(zone.min), Vector(zone.max))
			count = count + 1
		end
	end

	ix.data.Set(LEGACY_ZONES, nil)

	return count
end

local function MigrateState()
	local planetID = ix.data.Get(LEGACY_PLANET, nil, false, true)
	local fuel = ix.data.Get(LEGACY_FUEL, nil, false, true)

	if (planetID == nil and fuel == nil) then return false end

	ix.spaceFlights.store.SaveState(isstring(planetID) and planetID or "", tonumber(fuel) or ix.spaceFlights.GetMaxFuel())

	ix.data.Set(LEGACY_PLANET, nil, false, true)
	ix.data.Set(LEGACY_FUEL, nil, false, true)

	return true
end

function ix.spaceFlights.store.Migrate()
	local props = MigrateProps()
	local zones = MigrateZones()
	local state = MigrateState()

	if (props > 0 or zones > 0 or state) then
		MsgC(Color(0, 255, 150), string.format(
			"[gratua_travel] migrated ix.data -> database: %d prop(s), %d zone(s), ship state: %s\n",
			props,
			zones,
			state and "yes" or "no"
		))
	end
end

function ix.spaceFlights.store.Load()
	ix.spaceFlights.store.Migrate()

	ix.spaceFlights.store.LoadState(function(planetID, fuel)
		ix.spaceFlights.ApplyStoredState(planetID, fuel)

		ix.spaceFlights.store.LoadProps(function()
			ix.transfer.LoadZones(function()
				ix.spaceFlights.bStoreLoaded = true
				ix.spaceFlights.RestoreOnMapLoad()
			end)
		end)
	end)
end

function PLUGIN:DatabaseConnected()
	local sceneQuery = mysql:Create(SCENES)
	sceneQuery:Create("planet", "VARCHAR(255) NOT NULL")
	sceneQuery:Create("savedAt", "INT(11)")
	sceneQuery:PrimaryKey("planet")
	sceneQuery:Callback(function()
		local propQuery = mysql:Create(PROPS)
		propQuery:Create("id", "VARCHAR(255) NOT NULL")
		propQuery:Create("planet", "VARCHAR(255) NOT NULL")
		propQuery:Create("sortOrder", "INT(11)")
		propQuery:Create("class", "VARCHAR(64)")
		propQuery:Create("model", "TEXT")
		propQuery:Create("posX", "FLOAT")
		propQuery:Create("posY", "FLOAT")
		propQuery:Create("posZ", "FLOAT")
		propQuery:Create("angP", "FLOAT")
		propQuery:Create("angY", "FLOAT")
		propQuery:Create("angR", "FLOAT")
		propQuery:Create("scale", "FLOAT")
		propQuery:Create("skin", "INT(11)")
		propQuery:Create("solid", "INT(11)")
		propQuery:Create("material", "TEXT")
		propQuery:Create("colorR", "INT(11)")
		propQuery:Create("colorG", "INT(11)")
		propQuery:Create("colorB", "INT(11)")
		propQuery:Create("colorA", "INT(11)")
		propQuery:Create("bodygroups", "TEXT")
		propQuery:PrimaryKey("id")
		propQuery:Callback(function()
			local zoneQuery = mysql:Create(ZONES)
			zoneQuery:Create("id", "VARCHAR(255) NOT NULL")
			zoneQuery:Create("map", "VARCHAR(64)")
			zoneQuery:Create("location", "VARCHAR(255)")
			zoneQuery:Create("minX", "FLOAT")
			zoneQuery:Create("minY", "FLOAT")
			zoneQuery:Create("minZ", "FLOAT")
			zoneQuery:Create("maxX", "FLOAT")
			zoneQuery:Create("maxY", "FLOAT")
			zoneQuery:Create("maxZ", "FLOAT")
			zoneQuery:PrimaryKey("id")
			zoneQuery:Callback(function()
				local stateQuery = mysql:Create(STATE)
				stateQuery:Create("id", "VARCHAR(255) NOT NULL")
				stateQuery:Create("planet", "VARCHAR(255)")
				stateQuery:Create("fuel", "INT(11)")
				stateQuery:PrimaryKey("id")
				stateQuery:Callback(function()
					ix.spaceFlights.store.Load()
				end)
				stateQuery:Execute()
			end)
			zoneQuery:Execute()
		end)
		propQuery:Execute()
	end)
	sceneQuery:Execute()
end
