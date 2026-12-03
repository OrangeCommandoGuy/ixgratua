local RIFT = ix.meta.rift or {}
RIFT.__index = RIFT
RIFT.enabled = true
RIFT.intensity = 1
RIFT.distortion = 0.65
RIFT.displacement = 1
RIFT.emission = 1
RIFT.scale = 1
RIFT.speed = 1
RIFT.feather = 24
RIFT.density = 0.65
RIFT.membrane = 0.7

local SEED_MULTIPLIER = 31
local SEED_MODULUS = 65521

function RIFT:New(id, data)
	data.id = id
	data.patternSeed = 0

	for index = 1, #id do
		data.patternSeed = (data.patternSeed * SEED_MULTIPLIER + id:byte(index)) % SEED_MODULUS
	end

	data.center = Vector(
		(data.mins.x + data.maxs.x) * 0.5,
		(data.mins.y + data.maxs.y) * 0.5,
		(data.mins.z + data.maxs.z) * 0.5
	)
	data.radiusSqr = data.center:DistToSqr(data.maxs)
	data.region = ix.region.Create("rift:"..id, {
		shape = "box",
		verts = {
			{x = data.mins.x, y = data.mins.y},
			{x = data.maxs.x, y = data.mins.y},
			{x = data.maxs.x, y = data.maxs.y},
			{x = data.mins.x, y = data.maxs.y}
		},
		zMin = data.mins.z,
		zMax = data.maxs.z
	})

	return setmetatable(data, self)
end

function RIFT:Contains(pos)
	return self.region:Contains(pos)
end

function RIFT:DistanceSqr(pos)
	local x = math.max(self.mins.x - pos.x, 0, pos.x - self.maxs.x)
	local y = math.max(self.mins.y - pos.y, 0, pos.y - self.maxs.y)
	local z = math.max(self.mins.z - pos.z, 0, pos.z - self.maxs.z)

	return x * x + y * y + z * z
end

function RIFT:RemoveRegion()
	local id = "rift:"..self.id

	if (rawequal(ix.region.Get(id), self.region)) then
		ix.region.Remove(id)
	end
end

function RIFT:GetSaveData()
	return {
		id = self.id,
		mins = Vector(self.mins.x, self.mins.y, self.mins.z),
		maxs = Vector(self.maxs.x, self.maxs.y, self.maxs.z),
		enabled = self.enabled,
		intensity = self.intensity,
		distortion = self.distortion,
		displacement = self.displacement,
		emission = self.emission,
		scale = self.scale,
		speed = self.speed,
		feather = self.feather,
		density = self.density,
		membrane = self.membrane
	}
end

ix.meta.rift = RIFT
