local SOURCE = ix.meta.nbAtlasSource or {}
SOURCE.__index = SOURCE
ix.meta.nbAtlasSource = SOURCE

local finite = ix.nbSpace.Finite
local MAX_AREAS = 65536
local MAX_EDGES = 524288
local EYE_HEIGHT = 48
local RAY_LENGTH = 384
local ROOF_LENGTH = 16384
local DIAGONAL = math.sqrt(0.5)
local DIRECTIONS = {
	{1, 0},
	{DIAGONAL, DIAGONAL},
	{0, 1},
	{-DIAGONAL, DIAGONAL},
	{-1, 0},
	{-DIAGONAL, -DIAGONAL},
	{0, -1},
	{DIAGONAL, -DIAGONAL}
}

local function ExcludeEntities()
	return false
end

local function CopyPoint(point)
	if (type(point) != "table" and !isvector(point)) then return end
	if (!finite(point.x) or !finite(point.y) or !finite(point.z)) then return end

	return Vector(point.x, point.y, point.z)
end

local function ValidID(value)
	return finite(value) and value >= 0 and value == math.floor(value)
end

local function ValidMask(value)
	return finite(value) and value >= -2147483648 and value <= 4294967295 and value == math.floor(value)
end

function SOURCE:New(options)
	options = options or {}

	return setmetatable({
		nav = options.nav or navmesh,
		trace = options.trace or (util and util.TraceLine),
		clock = options.clock or SysTime,
		handles = {},
		mode = "navOnly",
		bspReason = "bspUnprepared"
	}, self)
end

function SOURCE:Begin()
	if (!self.nav or type(self.nav.GetAllNavAreas) != "function") then return nil, "noNavmesh" end
	local ok, areas = pcall(self.nav.GetAllNavAreas)
	if (!ok or type(areas) != "table") then return nil, "navUnavailable" end
	if (next(areas) == nil) then return nil, "noNavmesh" end
	if (#areas > MAX_AREAS) then return nil, "areaCap" end
	self.pending, self.pendingKey = areas, nil
	self.expectedAreas = #areas

	return true
end

local function ReadArea(area)
	if (!IsValid(area)) then return nil, "invalidArea" end
	local id, center = area:GetID(), CopyPoint(area:GetCenter())
	if (!ValidID(id) or !center) then return nil, "invalidArea" end
	local corners = {}
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge

	for index = 0, 3 do
		local point = CopyPoint(area:GetCorner(index))
		if (!point) then return nil, "invalidCorner" end
		corners[index + 1] = point
		minX, minY, minZ = math.min(minX, point.x), math.min(minY, point.y), math.min(minZ, point.z)
		maxX, maxY, maxZ = math.max(maxX, point.x), math.max(maxY, point.y), math.max(maxZ, point.z)
	end

	local attributes = area:GetAttributes()
	if (!ValidMask(attributes) or minX >= maxX or minY >= maxY) then return nil, "invalidGeometry" end

	return {
		id = id,
		center = center,
		corners = corners,
		minZ = minZ,
		maxZ = maxZ,
		attributes = attributes,
		outgoing = {},
		kind = "unknown",
		confidence = 0,
		features = {rays = {}, roof = {}}
	}
end

function SOURCE:ReadArea(area)
	local ok, data, reason = pcall(ReadArea, area)
	if (!ok) then return nil, "invalidArea" end

	return data, reason
end

function SOURCE:NextArea()
	local key, area = next(self.pending, self.pendingKey)
	self.pendingKey = key
	if (!key) then
		self.pending = nil

		return nil, "complete"
	end

	local record, reason = self:ReadArea(area)
	if (!record) then return nil, reason end
	self.handles[record.id] = area

	return record
end

function SOURCE:Release()
	self.handles, self.pending, self.pendingKey = {}, nil, nil
	self.map, self.prepared, self.brushesEnabled = nil, false, false
end

local function ReadNeighbors(area)
	if (!IsValid(area)) then return nil, "invalidArea" end
	local adjacent = area:GetAdjacentAreas()
	if (type(adjacent) != "table") then return nil, "invalidNeighbors" end
	local result, count = {}, 0

	for _, neighbor in pairs(adjacent) do
		if (!IsValid(neighbor)) then return nil, "invalidNeighbor" end
		local id = neighbor:GetID()
		if (!ValidID(id)) then return nil, "invalidNeighbor" end
		result[id] = true
		count = count + 1

		if (count > MAX_EDGES) then return nil, "edgeCap" end
	end

	return result
end

function SOURCE:ReadNeighbors(area)
	if (type(area) == "number") then
		area = self.handles[area]
	end
	local ok, data, reason = pcall(ReadNeighbors, area)
	if (!ok) then return nil, "invalidNeighbors" end

	return data, reason
end

function SOURCE:SampleFloor(area, position)
	if (type(area) == "number") then
		area = self.handles[area]
	end
	if (!IsValid(area) or !CopyPoint(position)) then return end
	local ok, point = pcall(area.GetClosestPointOnArea, area, position)
	if (ok) then return CopyPoint(point) end
end

function SOURCE:StaticTrace(start, finish)
	if (!self.trace) then return nil, 0 end
	local ok, result = pcall(self.trace, {
		start = start,
		endpos = finish,
		mask = MASK_SOLID,
		filter = ExcludeEntities,
		ignoreworld = false
	})
	if (!ok or type(result) != "table" or result.StartSolid or result.AllSolid) then return nil, 1 end
	if (!finite(result.Fraction) or result.Fraction < 0 or result.Fraction > 1) then return nil, 1 end
	if (result.Hit == true and result.HitWorld != true) then return nil, 1 end
	if (result.Hit != true and result.Hit != false) then return nil, 1 end
	if (!result.Hit and result.Fraction != 1) then return nil, 1 end

	return result, 1
end

function SOURCE:SampleRay(record, index)
	local direction = DIRECTIONS[index]
	local center = CopyPoint(record.center)
	if (!direction or !center) then return nil, 0 end

	center.z = center.z + EYE_HEIGHT

	local result, used = self:StaticTrace(center, Vector(
		center.x + direction[1] * RAY_LENGTH,
		center.y + direction[2] * RAY_LENGTH,
		center.z
	))
	if (!result) then return nil, used end

	return result.Fraction * RAY_LENGTH, used
end

function SOURCE:RoofPoint(record, index)
	local point = CopyPoint(record.center)
	if (index > 1) then
		local corner = record.corners[index - 1]
		point = Vector(
			point.x + (corner.x - point.x) * 0.25,
			point.y + (corner.y - point.y) * 0.25,
			point.z + (corner.z - point.z) * 0.25
		)
	end

	return self:SampleFloor(record.id, point)
end

function SOURCE:SampleRoof(point)
	point = CopyPoint(point)
	if (!point) then return "unknown", 0 end
	point.z = point.z + EYE_HEIGHT
	local result, used = self:StaticTrace(point, Vector(point.x, point.y, point.z + ROOF_LENGTH))
	if (!result) then return "unknown", used end
	if (!result.Hit) then return "unknown", used end
	if (result.HitSky) then return "sky", used end

	return "roof", used
end

local MAX_LEAF_BRUSHES = 16
local MAX_BRUSH_SIDES = 64
local MAX_PREWARM_MS = 50

local function DenseCount(values, limit)
	if (type(values) != "table") then return end

	local count, maximum = 0, 0

	for key in pairs(values) do
		if (!ValidID(key) or key < 1 or key > limit) then return end

		count, maximum = count + 1, math.max(maximum, key)

		if (count > limit) then return end
	end

	if (count != maximum) then return end

	return count
end

local function LeafMetadata(map, position)
	local leaf = map:PointInLeaf(0, position)
	if (type(leaf) != "table" or type(leaf.GetIndex) != "function" or type(leaf.GetArea) != "function"
		or type(leaf.GetCluster) != "function" or type(leaf.GetContents) != "function") then return end
	local data = {
		bspLeaf = leaf:GetIndex(),
		bspArea = leaf:GetArea(),
		bspCluster = leaf:GetCluster(),
		leafContents = leaf:GetContents()
	}
	for _, value in pairs(data) do
		if (!ValidID(value)) then return end
	end
	if (data.bspLeaf == nil or data.bspArea == nil or data.bspCluster == nil or data.leafContents == nil) then return end
	return data, leaf
end

local function BrushEvidence(leaf, position)
	if (type(leaf.GetBrushes) != "function") then return end
	local brushes = leaf:GetBrushes()
	local count = DenseCount(brushes, MAX_LEAF_BRUSHES)
	if (!count) then return end
	local evidence = {brushContents = {}, solidBoundaries = 0, brushPlanes = 0}
	local nearest = math.huge

	for index = 1, count do
		local brush = brushes[index]
		if (type(brush) != "table" or type(brush.GetSides) != "function" or type(brush.GetContents) != "function") then return end
		local contents, sides = brush:GetContents(), brush:GetSides()
		local sideCount = DenseCount(sides, MAX_BRUSH_SIDES)
		if (!ValidID(contents) or !sideCount or sideCount == 0) then return end
		if (type(brush.GetNumSides) == "function" and brush:GetNumSides() != sideCount) then return end
		evidence.brushContents[index] = contents

		for sideIndex = 1, sideCount do
			local side = sides[sideIndex]
			local plane = type(side) == "table" and side.plane
			if (type(plane) != "table" or !finite(plane.dist)) then return end
			local normal = CopyPoint(plane.normal)
			if (!normal) then return end
			local length = normal.x * normal.x + normal.y * normal.y + normal.z * normal.z
			if (length < 0.99 or length > 1.01) then return end
			local distance = math.abs(normal.x * position.x + normal.y * position.y + normal.z * position.z - plane.dist)
			evidence.brushPlanes = evidence.brushPlanes + 1

			if (contents % 2 == 1 and math.abs(normal.z) <= 0.3 and distance <= RAY_LENGTH) then
				evidence.solidBoundaries = evidence.solidBoundaries + 1
				if (distance < nearest) then
					nearest = distance
					evidence.boundaryPlane = {
						normal = {x = normal.x, y = normal.y, z = normal.z},
						distance = plane.dist
					}
				end
			end
		end
	end

	return evidence
end

function SOURCE:ReadLeaf(position)
	if (!self.prepared) then return nil, "bspUnprepared" end
	if (ix.nbLab and ix.nbLab.active and !ix.nbLab.active.closed) then return nil, "activeRun" end

	position = CopyPoint(position)
	if (!position) then return nil, "invalidPosition" end

	local ok, data, leaf = pcall(LeafMetadata, self.map, position)
	if (!ok or !data) then return nil, "invalidLeaf" end

	if (self.brushesEnabled) then
		local valid, evidence = pcall(BrushEvidence, leaf, position)
		if (valid and evidence) then
			for key, value in pairs(evidence) do
				data[key] = value
			end
		else
			self.brushesEnabled, self.mode, self.bspReason = false, "navOnly", "unsupportedBrushes"
		end
	end

	return data
end

local function WarmMap(map, position)
	local brushes = map:GetBrushes()
	if (type(brushes) != "table") then return false end
	local data, leaf = LeafMetadata(map, position)
	if (!data) then return false end

	local ok, evidence = pcall(BrushEvidence, leaf, position)

	return true, ok and evidence != nil
end

function SOURCE:PrewarmBrushes(options)
	options = options or {}
	if (options.explicit != true) then return false, "explicitAnalysisRequired" end
	if (ix.nbLab and ix.nbLab.active and !ix.nbLab.active.closed and ix.nbLab.active.state != "idle") then return false, "activeRun" end
	local map = NikNaks and NikNaks.CurrentMap
	self.mode, self.prepared = "navOnly", false

	if (!map or type(map.PointInLeaf) != "function" or type(map.GetBrushes) != "function") then
		self.bspReason = "bspUnavailable"
		return false, self.bspReason
	end
	local position = CopyPoint(options.position)
	if (!position) then return false, "invalidPosition" end
	local started, memory = self.clock(), collectgarbage("count")
	local ok, valid, brushSupport = pcall(WarmMap, map, position)
	self.prewarmMs = (self.clock() - started) * 1000
	self.prewarmSharedBytes = math.max(0, collectgarbage("count") - memory) * 1024

	if (self.prewarmMs > MAX_PREWARM_MS) then
		self.bspReason = "bspTooExpensive"
		return false, self.bspReason
	end

	if (!ok or !valid) then
		self.bspReason = "invalidBSP"
		return false, self.bspReason
	end
	self.prepared, self.map = true, map
	self.brushesEnabled = brushSupport
	self.mode = brushSupport and "bspEnriched" or "navOnly"
	self.bspReason = nil
	if (!brushSupport) then
		self.bspReason = "unsupportedBrushes"
	end

	return true
end
