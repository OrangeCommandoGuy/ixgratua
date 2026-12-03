ix.nbZone = ix.nbZone or {}
ix.nbZone.list = ix.nbZone.list or {}
ix.nbZone.tickInterval = 1

ix.nbZonePolicies = ix.nbZonePolicies or {}

ix.nbZonePolicies.keepToppedUp = {
	Update = function(zone)
		zone:KeepToppedUp()
	end
}

ix.nbZonePolicies.wave = {
	Update = function(zone)
		zone:SpawnWave()
	end
}

function ix.nbZone.Register(id, def)
	if (ix.nbZone.list[id]) then
		ix.nbZone.list[id]:DespawnAll()
	end

	setmetatable(def, ix.meta.nbZone)
	ix.meta.nbZone.Initialize(def, id)

	ix.nbZone.list[id] = def

	return def
end

function ix.nbZone.Get(id)
	return ix.nbZone.list[id]
end

function ix.nbZone.Remove(id)
	local zone = ix.nbZone.list[id]
	if (zone) then
		zone:DespawnAll()
	end

	ix.nbZone.list[id] = nil
end

function ix.nbZone.Clear()
	for _, zone in pairs(ix.nbZone.list) do
		zone:DespawnAll()
	end

	ix.nbZone.list = {}
end

function ix.nbZone.Count()
	return table.Count(ix.nbZone.list)
end

local function SavePath()
	return "gratua_nb/zones_"..game.GetMap()..".json"
end

local function ShapeToData(shape)
	if (shape.kind == "sphere") then
		local p = shape.pos

		return {
			kind = "sphere",
			x = p.x,
			y = p.y,
			z = p.z,
			radius = shape.radius
		}
	elseif (shape.kind == "polygon") then
		return {
			kind = "polygon",
			points = shape.points,
			zMin = shape.zMin,
			zMax = shape.zMax
		}
	end
end

local function ShapeFromData(d)
	if (d.kind == "sphere") then
		return {kind = "sphere", pos = Vector(d.x, d.y, d.z), radius = d.radius}
	elseif (d.kind == "polygon") then
		return {
			kind = "polygon",
			points = d.points,
			zMin = d.zMin,
			zMax = d.zMax
		}
	end
end

local PERSIST_KEYS = {
	"class",
	"faction",
	"cap",
	"spawnPerCycle",
	"activationPad",
	"emptyGrace",
	"policy",
	"guardRadius",
	"waveRespawnAt"
}

function ix.nbZone.Save()
	local data = {}

	for id, zone in pairs(ix.nbZone.list) do
		local shape = ShapeToData(zone.shape)

		if (!shape) then
			ErrorNoHalt("[gratua_nextbots] zone '"..tostring(id).."': shape kind '"..tostring(zone.shape and zone.shape.kind).."' has no serialiser - not saved\n")
			continue
		end

		local entry = {id = id, shape = shape}
		for i = 1, #PERSIST_KEYS do
			entry[ PERSIST_KEYS[i] ] = zone[ PERSIST_KEYS[i] ]
		end
		data[#data + 1] = entry
	end

	file.CreateDir("gratua_nb")
	file.Write(SavePath(), util.TableToJSON(data, true))

	return #data
end

function ix.nbZone.Load()
	local raw = file.Read(SavePath(), "DATA")
	if (!raw) then return 0 end

	local data = util.JSONToTable(raw) or {}

	for _, d in ipairs(data) do
		local shape = d.shape and ShapeFromData(d.shape)
		if (shape and d.id) then
			local def = {shape = shape}
			for i = 1, #PERSIST_KEYS do
				def[ PERSIST_KEYS[i] ] = d[ PERSIST_KEYS[i] ]
			end
			ix.nbZone.Register(d.id, def)
		end
	end

	return #data
end

function ix.nbZone.Think()
	for _, zone in pairs(ix.nbZone.list) do
		zone:DirectorStep()
	end
end

timer.Create("ixNbZoneDirector", ix.nbZone.tickInterval, 0, ix.nbZone.Think)
