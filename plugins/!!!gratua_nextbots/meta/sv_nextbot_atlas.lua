local ATLAS = ix.meta.nbAtlas or {}
ATLAS.__index = ATLAS
ix.meta.nbAtlas = ATLAS

ATLAS.maxAreas = 65536
ATLAS.maxEdges = 524288
ATLAS.maxMemory = 33554432
ATLAS.maxExpansion = 128

local finite = ix.nbSpace.Finite
local MAX_TRACES = 8
local MAX_OPERATIONS = 256
local STEP_HISTORY = 128
local MILLISECONDS = 1000
local MIN_PORTAL_WIDTH = 96
local MAX_FLOOR_STEP = 24
local MAX_VERTICAL_SPAN = 96
local MIN_CONFIDENCE = 0.6
local AREA_BYTES = 1536
local EDGE_BYTES = 64
local PORTAL_BYTES = 256
local SPACE_BYTES = 640
local SAMPLE_COUNT = 13
local SERVICE_INTERVAL = 0.05
local CELL_SIZE = 512
local MAX_EXPORT = 64
local MAX_QUERY_EDGES = 512
local CELL_OFFSETS = {0, -1, 1}
local NON_WALK_ATTRIBUTES = {1, 2, 16384, 1073741824}

local function WalkAttributes(attributes)
	if (!finite(attributes)) then return false end

	for index = 1, #NON_WALK_ATTRIBUTES do
		if (math.floor(attributes / NON_WALK_ATTRIBUTES[index]) % 2 == 1) then return false end
	end

	return true
end

local function CellKey(x, y, z)
	return x..":"..y..":"..z
end

local function PointValid(point)
	return (type(point) == "table" or isvector(point)) and finite(point.x) and finite(point.y) and finite(point.z)
end

local function ValidID(value)
	return finite(value) and value >= 0 and value == math.floor(value)
end

function ATLAS:New(generation, source, options)
	options = options or {}
	local atlas = setmetatable({
		generation = generation,
		source = source,
		areas = {},
		order = {},
		spaces = {},
		buckets = {},
		areaCount = 0,
		edgeCount = 0,
		status = "building",
		state = "building",
		phase = "begin",
		cursor = {areaIndex = 1, stage = "ray", sampleIndex = 1},
		clock = options.clock or (source and source.clock) or SysTime,
		traces = 0,
		sampleSlots = 0,
		completedSamples = 0,
		overruns = 0,
		maxOperationMs = 0,
		maxStepMs = 0,
		stepHistory = {},
		stepCount = 0,
		ownedBytes = 0,
		peakOwnedBytes = 0,
		cpuMs = 0,
		maxAreas = math.min(options.maxAreas or self.maxAreas, self.maxAreas),
		maxEdges = math.min(options.maxEdges or self.maxEdges, self.maxEdges),
		maxMemory = math.min(options.maxMemory or self.maxMemory, self.maxMemory)
	}, self)
	atlas.startedAt = atlas.clock()

	return atlas
end

function ATLAS:Discard(status, reason)
	self.discardedAreas, self.discardedEdges = self.areaCount, self.edgeCount
	self.areas, self.order, self.spaces = {}, {}, {}
	self.areaCount, self.edgeCount = 0, 0
	self.ownedBytes = 0
	self.status, self.state, self.reason = status, status, reason
	self.finishedAt = self.clock()

	if (self.source) then
		self.mode, self.bspReason = self.source.mode, self.source.bspReason
		self.prewarmMs, self.prewarmSharedBytes = self.source.prewarmMs, self.source.prewarmSharedBytes
	end

	if (self.source and self.source.Release) then
		self.source:Release()
	end
	self.source = nil
	self.pendingEdges, self.roofPoint = nil, nil
	self.pendingPortal, self.activeSpace, self.flood, self.buckets = nil, nil, nil, nil

	return false, reason
end

function ATLAS:ReserveMemory(bytes)
	self.ownedBytes = self.ownedBytes + bytes
	self.peakOwnedBytes = math.max(self.peakOwnedBytes, self.ownedBytes)
	if (self.ownedBytes > self.maxMemory) then return self:Discard("error", "memoryCap") end

	return true
end

function ATLAS:AddArea(record)
	if (self.status != "building") then return false, "notBuilding" end
	if (type(record) != "table" or !ValidID(record.id)) then return false, "invalidArea" end
	if (self.areas[record.id]) then return false, "duplicateArea" end
	if (self.areaCount >= self.maxAreas) then return self:Discard("error", "areaCap") end
	if (!self:ReserveMemory(AREA_BYTES)) then return false, "memoryCap" end
	record.generation = self.generation
	record.spaceID = nil
	record.outgoing = {}
	record.neighbors = {}
	record.portals = {}
	record.features = record.features or {rays = {}, roof = {}}
	record.kind = record.kind or "unknown"
	record.confidence = record.confidence or 0
	self.areas[record.id] = record
	self.order[#self.order + 1] = record.id
	self.areaCount = self.areaCount + 1

	if (PointValid(record.center)) then
		local key = CellKey(
			math.floor(record.center.x / CELL_SIZE),
			math.floor(record.center.y / CELL_SIZE),
			math.floor(record.center.z / CELL_SIZE)
		)
		local bucket = self.buckets[key]
		if (!bucket) then
			if (!self:ReserveMemory(128)) then return false, "memoryCap" end
			bucket = {}
			self.buckets[key] = bucket
		end
		bucket[#bucket + 1] = record.id
	end

	return true
end

function ATLAS:AddEdge(fromID, toID)
	if (self.status != "building") then return false, "notBuilding" end
	local from, target = self.areas[fromID], self.areas[toID]
	if (!from or !target) then return false, "missingArea" end
	if (from.outgoing[toID]) then return true end
	if (self.edgeCount >= self.maxEdges) then return self:Discard("error", "edgeCap") end
	if (!self:ReserveMemory(EDGE_BYTES)) then return false, "memoryCap" end
	from.outgoing[toID] = true
	from.neighbors[#from.neighbors + 1] = toID
	self.edgeCount = self.edgeCount + 1

	return true
end

function ATLAS:GetArea(id)
	return self.areas[id]
end

local FEATURE_VALUES = {
	"bspLeaf",
	"bspArea",
	"bspCluster",
	"leafContents",
	"solidBoundaries",
	"brushPlanes",
	"evidence",
	"terminal",
	"deadEnd",
	"exits",
	"entrances",
	"bspBoundary"
}

function ATLAS:ExportArea(id)
	local record = self.areas[id]
	if (!record or self.status != "ready") then return end

	local result = {
		id = record.id,
		generation = self.generation,
		kind = record.kind,
		confidence = record.confidence,
		spaceID = record.spaceID,
		attributes = record.attributes,
		center = Vector(record.center.x, record.center.y, record.center.z),
		corners = {},
		outgoing = {},
		portals = {},
		features = {rays = {}, roof = {}}
	}

	for index = 1, 4 do
		local point = record.corners[index]
		result.corners[index] = Vector(point.x, point.y, point.z)
	end

	for index = 1, 8 do
		result.features.rays[index] = record.features.rays[index]
	end

	for index = 1, 5 do
		result.features.roof[index] = record.features.roof[index]
	end

	for index = 1, #FEATURE_VALUES do
		local key = FEATURE_VALUES[index]
		result.features[key] = record.features[key]
	end

	if (record.features.brushContents) then
		result.features.brushContents = {}

		for index = 1, math.min(16, #record.features.brushContents) do
			result.features.brushContents[index] = record.features.brushContents[index]
		end
	end

	local plane = record.features.boundaryPlane
	if (plane) then
		result.features.boundaryPlane = {
			normal = {x = plane.normal.x, y = plane.normal.y, z = plane.normal.z},
			distance = plane.distance
		}
	end

	for index = 1, math.min(MAX_EXPORT, #record.neighbors) do
		local target = record.neighbors[index]
		result.outgoing[target] = true
		local portal = record.portals[target]
		if (portal) then
			result.portals[target] = {
				width = portal.width,
				x = portal.x,
				y = portal.y,
				floorDelta = portal.floorDelta
			}
		end
	end

	result.outgoingTruncated = #record.neighbors > MAX_EXPORT

	return result
end

local function NearestFirst(a, b)
	if (a.distance == b.distance) then return a.id < b.id end

	return a.distance < b.distance
end

function ATLAS:GetNearbyRecords(position, limit)
	local results, candidates = {}, {}
	local metadata = {
		expanded = 0,
		limited = false,
		generation = self.generation,
		scope = "localCells"
	}
	if (self.status != "ready" or !PointValid(position)) then return results, metadata end
	limit = finite(limit) and math.max(0, math.min(MAX_EXPORT, math.floor(limit))) or MAX_EXPORT
	if (limit == 0) then return results, metadata end
	local x, y, z = math.floor(position.x / CELL_SIZE), math.floor(position.y / CELL_SIZE), math.floor(position.z / CELL_SIZE)
	for xi = 1, #CELL_OFFSETS do
		for yi = 1, #CELL_OFFSETS do
			for zi = 1, #CELL_OFFSETS do
				local bucket = self.buckets[CellKey(x + CELL_OFFSETS[xi], y + CELL_OFFSETS[yi], z + CELL_OFFSETS[zi])]
				for index = 1, bucket and #bucket or 0 do
					if (metadata.expanded >= self.maxExpansion) then
						metadata.limited = true

						break
					end

					local record = self.areas[ bucket[index] ]
					local dx, dy, dz = record.center.x - position.x, record.center.y - position.y, record.center.z - position.z
					candidates[#candidates + 1] = {id = record.id, distance = dx * dx + dy * dy + dz * dz}
					metadata.expanded = metadata.expanded + 1
				end
			end
		end
	end

	table.sort(candidates, NearestFirst)

	for index = 1, math.min(limit, #candidates) do
		results[index] = self:ExportArea(candidates[index].id)
	end

	metadata.limited = metadata.limited or #candidates > limit

	return results, metadata
end

function ATLAS:QueryConnection(fromID, toID, limit)
	local metadata = {
		expanded = 0,
		edges = 0,
		limited = false,
		reachability = "navTopologyOnly"
	}
	if (self.status != "ready" or !self.areas[fromID] or !self.areas[toID]) then return "unknown", metadata end
	limit = finite(limit) and math.max(1, math.min(self.maxExpansion, math.floor(limit))) or self.maxExpansion
	local queue, seen, cursor = {fromID}, {[fromID] = true}, 1
	while (queue[cursor]) do
		if (metadata.expanded >= limit) then
			metadata.limited = true

			return "unknown", metadata
		end

		local id = queue[cursor]
		cursor, metadata.expanded = cursor + 1, metadata.expanded + 1
		if (id == toID) then return "connected", metadata end
		local neighbors = self.areas[id].neighbors
		for index = 1, #neighbors do
			if (metadata.edges >= MAX_QUERY_EDGES) then
				metadata.limited = true

				return "unknown", metadata
			end

			metadata.edges = metadata.edges + 1

			local target = neighbors[index]
			if (!seen[target]) then
				if (#queue >= limit) then
					metadata.limited = true

					return "unknown", metadata
				end

				seen[target], queue[#queue + 1] = true, target
			end
		end
	end

	return "unknown", metadata
end

function ATLAS:Advance()
	local source, cursor = self.source, self.cursor

	if (self.phase == "begin") then
		local ok, reason = source:Begin()
		if (!ok) then
			self:Discard(reason == "noNavmesh" and "unavailable" or "error", reason)

			return 0
		end

		self.expectedAreas = source.expectedAreas
		self.phase = "areas"
	elseif (self.phase == "areas") then
		local record, reason = source:NextArea()
		if (record) then
			local ok, failure = self:AddArea(record)
			if (!ok and self.status == "building") then
				self:Discard("error", failure)
			end
		elseif (reason == "complete") then
			table.sort(self.order)
			self.expectedAreas = self.areaCount
			self.phase = "edges"
		else
			self:Discard("error", reason)
		end
	elseif (self.phase == "edges") then
		local record = self.areas[ self.order[cursor.areaIndex] ]
		if (!record) then
			self.phase, cursor.areaIndex = "samples", 1
		elseif (!self.pendingEdges) then
			local edges, reason = source:ReadNeighbors(record.id)
			if (!edges) then
				self:Discard("error", reason)

				return 0
			end

			self.pendingEdges, self.edgeKey = edges, nil
		else
			local target = next(self.pendingEdges, self.edgeKey)
			self.edgeKey = target
			if (target) then
				local ok, reason = self:AddEdge(record.id, target)
				if (!ok and self.status == "building") then
					self:Discard("error", reason)
				end
			else
				table.sort(record.neighbors)
				self.pendingEdges = nil
				cursor.areaIndex = cursor.areaIndex + 1
			end
		end
	elseif (self.phase == "samples") then
		local record = self.areas[ self.order[cursor.areaIndex] ]
		if (!record) then
			self.phase, cursor.areaIndex, cursor.stage, cursor.sampleIndex = "portals", 1, "portal", 1
		elseif (cursor.stage == "ray") then
			local sample, used = source:SampleRay(record, cursor.sampleIndex)
			record.features.rays[cursor.sampleIndex] = sample
			self.sampleSlots = self.sampleSlots + 1
			cursor.sampleIndex = cursor.sampleIndex + 1
			if (cursor.sampleIndex > 8) then
				cursor.stage, cursor.sampleIndex = "floor", 1
			end

			return used
		elseif (cursor.stage == "floor") then
			self.roofPoint = source:RoofPoint(record, cursor.sampleIndex)
			cursor.stage = "roof"
		elseif (cursor.stage == "roof") then
			local sample, used = source:SampleRoof(self.roofPoint)
			record.features.roof[cursor.sampleIndex] = sample
			self.sampleSlots = self.sampleSlots + 1
			self.roofPoint = nil
			cursor.sampleIndex, cursor.stage = cursor.sampleIndex + 1, "floor"
			if (cursor.sampleIndex > 5) then
				cursor.stage = "leaf"
			end

			return used
		elseif (cursor.stage == "leaf") then
			local metadata = source:ReadLeaf(record.center)
			if (metadata) then
				if (!self:ReserveMemory(1024)) then return 0 end
				for key, value in pairs(metadata) do
					record.features[key] = value
				end
			end
			cursor.stage = "classify"
		else
			record.kind, record.confidence = ix.nbSpace.Classify(record.features)
			record.features.evidence = record.features.bspLeaf and "navTraceLeaf" or "navTrace"
			if ((record.kind == "room" or record.kind == "corridor") and (record.features.solidBoundaries or 0) > 0) then
				record.confidence = math.min(1, record.confidence + 0.05)
				record.features.evidence = "navTraceBrush"
			end
			self.completedSamples = self.completedSamples + 1
			cursor.areaIndex, cursor.sampleIndex, cursor.stage = cursor.areaIndex + 1, 1, "ray"
		end
	elseif (self.phase == "portals") then
		self:AdvancePortal()
	elseif (self.phase == "spaces") then
		self:AdvanceSpace()
	elseif (self.phase == "links") then
		self:AdvanceLink()
	else
		return nil
	end

	return 0
end

function ATLAS:CanMerge(a, b, portal, bounds)
	if (a.kind == "unknown" or !finite(a.confidence) or !finite(b.confidence)
		or a.confidence < MIN_CONFIDENCE or b.confidence < MIN_CONFIDENCE) then return false end
	if (a.kind != b.kind or !portal or !finite(portal.width) or portal.width < MIN_PORTAL_WIDTH) then return false end
	if (!a.outgoing[b.id] or !b.outgoing[a.id] or portal.walk != true) then return false end
	if (!finite(portal.floorDelta) or portal.floorDelta > MAX_FLOOR_STEP) then return false end
	if (!bounds or !finite(bounds.minZ) or !finite(bounds.maxZ) or !finite(b.minZ) or !finite(b.maxZ)) then return false end

	return math.max(bounds.maxZ, b.maxZ) - math.min(bounds.minZ, b.minZ) <= MAX_VERTICAL_SPAN
end

function ATLAS:AdvancePortal()
	local cursor = self.cursor
	local record = self.areas[ self.order[cursor.areaIndex] ]
	if (!record) then
		self.phase, cursor.areaIndex, cursor.sampleIndex = "spaces", 1, 1
		return
	end
	local target = self.areas[ record.neighbors[cursor.sampleIndex] ]
	if (!target) then
		cursor.areaIndex, cursor.sampleIndex = cursor.areaIndex + 1, 1
		return
	end
	if (!self.pendingPortal) then
		if (target.portals[record.id] != nil) then
			record.portals[target.id] = target.portals[record.id]
			cursor.sampleIndex = cursor.sampleIndex + 1
			return
		end
		local portal = ix.nbSpace.Portal(record, target)
		if (!portal) then
			record.portals[target.id] = false
			cursor.sampleIndex = cursor.sampleIndex + 1

			return
		end
		if (!self:ReserveMemory(PORTAL_BYTES)) then return end
		portal.floorDelta, portal.validFloor = 0, true
		portal.walk = WalkAttributes(record.attributes) and WalkAttributes(target.attributes)
		self.pendingPortal, self.portalSample = portal, 1
		return
	end
	local portal = self.pendingPortal
	local fraction = math.floor((self.portalSample - 1) / 2) / 2
	local coordinate = portal.low + (portal.high - portal.low) * fraction
	local area = self.portalSample % 2 == 1 and record or target
	local x, y = portal.axis == "x" and portal.x or coordinate, portal.axis == "y" and portal.y or coordinate
	local floor = self.source:SampleFloor(area.id, Vector(x, y, area.center.z))
	if (!floor or !finite(floor.z)) then
		portal.validFloor = false
	end
	if (self.portalSample % 2 == 1) then
		self.portalFloor = floor and floor.z
	elseif (self.portalFloor and floor) then
		portal.floorDelta = math.max(portal.floorDelta, math.abs(self.portalFloor - floor.z))
	end
	self.portalSample = self.portalSample + 1

	if (self.portalSample > 6) then
		if (!portal.validFloor) then
			portal.floorDelta = nil
		end
		portal.validFloor = nil
		record.portals[target.id] = portal
		self.pendingPortal, self.portalFloor = nil, nil
		cursor.sampleIndex = cursor.sampleIndex + 1
	end
end

function ATLAS:AdvanceSpace()
	local cursor = self.cursor
	if (!self.activeSpace) then
		local record = self.areas[ self.order[cursor.areaIndex] ]
		if (!record) then
			self.phase, cursor.areaIndex, cursor.sampleIndex = "links", 1, 1

			return
		end
		cursor.areaIndex = cursor.areaIndex + 1
		if (record.spaceID or record.kind == "unknown" or record.confidence < MIN_CONFIDENCE) then return end
		if (!self:ReserveMemory(SPACE_BYTES)) then return end
		local id = self.generation..":"..record.id
		local space = {
			id = id,
			minID = record.id,
			kind = record.kind,
			count = 1,
			minZ = record.minZ,
			maxZ = record.maxZ,
			outgoing = {},
			entrances = 0
		}
		self.spaces[id], self.activeSpace, record.spaceID = space, space, id
		self.flood, self.floodHead, self.floodTail, self.floodNeighbor = {record.id}, 1, 1, 1
		return
	end
	local record = self.areas[ self.flood[self.floodHead] ]
	if (!record) then
		self.activeSpace, self.flood = nil, nil

		return
	end
	local target = self.areas[ record.neighbors[self.floodNeighbor] ]
	if (!target) then
		self.flood[self.floodHead] = nil
		self.floodHead, self.floodNeighbor = self.floodHead + 1, 1
		return
	end
	self.floodNeighbor = self.floodNeighbor + 1
	local space = self.activeSpace
	if (!target.spaceID and self:CanMerge(record, target, record.portals[target.id], space)) then
		target.spaceID = space.id
		space.count = space.count + 1
		space.minZ, space.maxZ = math.min(space.minZ, target.minZ), math.max(space.maxZ, target.maxZ)
		self.floodTail = self.floodTail + 1
		self.flood[self.floodTail] = target.id
	end
end

function ATLAS:AdvanceLink()
	local cursor = self.cursor
	local record = self.areas[ self.order[cursor.areaIndex] ]
	if (!record) then
		self.status, self.state, self.phase = "ready", "ready", "complete"
		self.finishedAt = self.clock()
		self.mode, self.bspReason = self.source.mode, self.source.bspReason
		self.prewarmMs, self.prewarmSharedBytes = self.source.prewarmMs, self.source.prewarmSharedBytes
		self.source:Release()
		self.source = nil
		return
	end
	local target = self.areas[ record.neighbors[cursor.sampleIndex] ]
	if (!target) then
		record.features.terminal = #record.neighbors == 0
		record.features.deadEnd = #record.neighbors <= 1
		record.features.exits = #record.neighbors
		cursor.areaIndex, cursor.sampleIndex = cursor.areaIndex + 1, 1
		return
	end

	if (record.spaceID and target.spaceID and record.spaceID != target.spaceID) then
		self.spaces[record.spaceID].outgoing[target.spaceID] = true
		self.spaces[target.spaceID].entrances = self.spaces[target.spaceID].entrances + 1
		target.features.entrances = (target.features.entrances or 0) + 1
	end

	if (record.features.bspArea and target.features.bspArea and record.features.bspArea != target.features.bspArea) then
		record.features.bspBoundary = true
	end
	cursor.sampleIndex = cursor.sampleIndex + 1
end

function ATLAS:Step(deadline, maxTraces)
	local result = {operations = 0, traces = 0, overrun = false}
	if (self.status != "building" or !self.source or !finite(deadline)) then return result end
	maxTraces = finite(maxTraces) and math.max(0, math.min(MAX_TRACES, math.floor(maxTraces))) or MAX_TRACES
	local started = self.clock()
	while (self.status == "building" and result.operations < MAX_OPERATIONS and self.clock() < deadline) do
		local stage = self.cursor.stage
		if (self.phase == "samples" and (stage == "ray" or stage == "roof") and result.traces >= maxTraces) then break end
		local operationStart = self.clock()
		if (operationStart >= deadline) then break end
		local ok, traces = pcall(self.Advance, self)
		local ended = self.clock()
		self.maxOperationMs = math.max(self.maxOperationMs, (ended - operationStart) * MILLISECONDS)
		if (ended > deadline) then
			result.overrun = true
			self.overruns = self.overruns + 1
		end

		if (!ok) then
			result.operations = result.operations + 1
			self:Discard("error", "sourceError")

			break
		end
		if (traces == nil) then break end
		result.operations, result.traces = result.operations + 1, result.traces + traces
		self.traces = self.traces + traces
		if (result.overrun) then break end
	end
	local ended = self.clock()
	if (ended > deadline and !result.overrun) then
		result.overrun, self.overruns = true, self.overruns + 1
	end
	result.elapsedMs = (ended - started) * MILLISECONDS
	self.stepCount = self.stepCount + 1
	self.stepHistory[(self.stepCount - 1) % STEP_HISTORY + 1] = result.elapsedMs
	self.maxStepMs = math.max(self.maxStepMs, result.elapsedMs)
	self.cpuMs = self.cpuMs + result.elapsedMs

	return result
end

function ATLAS:GetStatus()
	local history = {}

	for index = 1, #self.stepHistory do
		history[index] = self.stepHistory[index]
	end

	table.sort(history)

	local source = self.source
	local expected = self.expectedAreas or self.areaCount
	local remaining = math.max(0, expected * SAMPLE_COUNT - self.sampleSlots)

	return {
		status = self.status,
		state = self.status,
		reason = self.reason,
		generation = self.generation,
		phase = self.phase,
		areaCount = self.areaCount,
		edgeCount = self.edgeCount,
		expectedAreas = expected,
		completedAreas = self.completedSamples,
		discardedAreas = self.discardedAreas,
		discardedEdges = self.discardedEdges,
		traces = self.traces,
		sampleSlots = self.sampleSlots,
		remainingSamples = remaining,
		remainingTraces = remaining,
		remainingTracesEstimate = true,
		sampleBudgetSeconds = math.ceil(remaining / MAX_TRACES) * SERVICE_INTERVAL,
		buildMs = ((self.finishedAt or self.clock()) - self.startedAt) * MILLISECONDS,
		cpuMs = self.cpuMs,
		maxStepMs = self.maxStepMs,
		p95StepMs = history[math.ceil(#history * 0.95)] or 0,
		stepHistoryCount = #history,
		maxOperationMs = self.maxOperationMs,
		overruns = self.overruns,
		ownedBytes = self.ownedBytes,
		peakOwnedBytes = self.peakOwnedBytes,
		memoryCapBytes = self.maxMemory,
		memoryAccounting = "conservativeOwnedEstimate",
		mode = (source and source.mode) or self.mode or "navOnly",
		bspReason = (source and source.bspReason) or self.bspReason,
		prewarmMs = (source and source.prewarmMs) or self.prewarmMs or 0,
		prewarmSharedBytes = (source and source.prewarmSharedBytes) or self.prewarmSharedBytes or 0,
		mutationDetection = "cleanupNavEditReloadOnly",
		reachability = "navTopologyOnly"
	}
end
