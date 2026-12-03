ix.region = ix.region or {}

local geo = ix.region.geo
local REGION = ix.meta.region or {}
REGION.__index = REGION

REGION.id = ""
REGION.name = ""
REGION.map = ""
REGION.shape = "poly"
REGION.zMin = 0
REGION.zMax = 0

function REGION:New(id, data)
	data = data or {}

	local region = setmetatable({
		id = id,
		name = data.name or id,
		map = data.map or ix.region.CurrentMap(),
		shape = data.shape or "poly",
		verts = data.verts or {},
		zMin = data.zMin or 0,
		zMax = data.zMax or 0,
		members = {}
	}, self)

	region:ComputeAABB()

	return region
end

function REGION:__tostring()
	return "region["..self.id.."]"
end

function REGION:__eq(other)
	return self.id == other.id
end

function REGION:GetID()
	return self.id
end

function REGION:GetName()
	return self.name
end

function REGION:ComputeAABB()
	self._aabb = geo.AABB(self.verts or {})

	return self._aabb
end

function REGION:Contains(pos)
	local z = pos.z
	if (z and (z < self.zMin or z > self.zMax)) then
		return false
	end

	local box = self._aabb or self:ComputeAABB()
	if (!geo.InAABB(pos.x, pos.y, box)) then
		return false
	end

	if (self.shape == "box") then
		return true
	end

	return geo.PointInPolygon(pos.x, pos.y, self.verts)
end

function REGION:GetCentroid()
	return geo.Centroid(self.verts or {})
end

function REGION:GetMembers()
	return self.members or {}
end

function REGION:GetSaveData()
	return {
		id = self.id,
		name = self.name,
		map = self.map,
		shape = self.shape,
		verts = self.verts,
		zMin = self.zMin,
		zMax = self.zMax
	}
end

ix.meta.region = REGION
