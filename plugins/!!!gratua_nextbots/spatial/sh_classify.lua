ix.nbSpace = ix.nbSpace or {}

local RAY_COUNT = 8
local ROOF_COUNT = 5
local RAY_LENGTH = 384
local OPEN_DISTANCE = 320
local ENCLOSED_DISTANCE = 256
local MIN_ROOF_SAMPLES = 3
local MIN_MATCHING_SAMPLES = 3
local MIN_OPEN_RAYS = 6
local MIN_ENCLOSED_RAYS = 6
local CORRIDOR_RATIO = 3
local CORRIDOR_SHORT_SPAN = 256
local PORTAL_EPSILON = 1

function ix.nbSpace.Finite(value)
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

function ix.nbSpace.Classify(features)
	if (type(features) != "table" or type(features.rays) != "table" or type(features.roof) != "table") then
		return "unknown", 0
	end

	local open, enclosed = 0, 0

	for index = 1, RAY_COUNT do
		local distance = features.rays[index]
		if (!ix.nbSpace.Finite(distance) or distance < 0 or distance > RAY_LENGTH) then return "unknown", 0 end

		if (distance >= OPEN_DISTANCE) then
			open = open + 1
		end

		if (distance < ENCLOSED_DISTANCE) then
			enclosed = enclosed + 1
		end
	end

	local roof, sky = 0, 0

	for index = 1, ROOF_COUNT do
		if (features.roof[index] == "roof") then
			roof = roof + 1
		end

		if (features.roof[index] == "sky") then
			sky = sky + 1
		end
	end

	local valid = roof + sky
	if (valid < MIN_ROOF_SAMPLES) then return "unknown", 0 end

	local coverage = valid / ROOF_COUNT

	if (sky >= MIN_MATCHING_SAMPLES and open >= MIN_OPEN_RAYS) then return "open", coverage end

	local shortest, longest = math.huge, 0

	for index = 1, RAY_COUNT / 2 do
		local span = features.rays[index] + features.rays[index + RAY_COUNT / 2]
		shortest, longest = math.min(shortest, span), math.max(longest, span)
	end

	if (shortest > 0 and shortest <= CORRIDOR_SHORT_SPAN and longest / shortest >= CORRIDOR_RATIO) then
		return "corridor", coverage * 0.8
	end

	if (roof >= MIN_MATCHING_SAMPLES and enclosed >= MIN_ENCLOSED_RAYS) then return "room", coverage * 0.8 end
	if (roof >= MIN_MATCHING_SAMPLES and open >= MIN_OPEN_RAYS) then return "roofedOpen", coverage * 0.8 end
	if (sky >= MIN_MATCHING_SAMPLES) then return "open", coverage * 0.6 end

	return "unknown", 0
end

local function ValidBounds(bounds)
	return type(bounds) == "table" and ix.nbSpace.Finite(bounds.minX) and ix.nbSpace.Finite(bounds.maxX)
		and ix.nbSpace.Finite(bounds.minY) and ix.nbSpace.Finite(bounds.maxY)
		and bounds.minX < bounds.maxX and bounds.minY < bounds.maxY
end

local function BoundsFromCorners(record)
	if (ValidBounds(record)) then return record end
	if (type(record) != "table" or type(record.corners) != "table") then return end

	local bounds = {minX = math.huge, minY = math.huge, maxX = -math.huge, maxY = -math.huge}

	for index = 1, 4 do
		local point = record.corners[index]
		if (!point or !ix.nbSpace.Finite(point.x) or !ix.nbSpace.Finite(point.y)) then return end

		bounds.minX, bounds.maxX = math.min(bounds.minX, point.x), math.max(bounds.maxX, point.x)
		bounds.minY, bounds.maxY = math.min(bounds.minY, point.y), math.max(bounds.maxY, point.y)
	end

	if (!ValidBounds(bounds)) then return end

	for index = 1, 4 do
		local point = record.corners[index]
		if ((point.x != bounds.minX and point.x != bounds.maxX) or (point.y != bounds.minY and point.y != bounds.maxY)) then return end
	end

	return bounds
end

function ix.nbSpace.Portal(a, b)
	a, b = BoundsFromCorners(a), BoundsFromCorners(b)
	if (!a or !b) then return end

	local axis, boundary

	if (math.abs(a.maxX - b.minX) <= PORTAL_EPSILON) then
		axis, boundary = "x", (a.maxX + b.minX) / 2
	elseif (math.abs(b.maxX - a.minX) <= PORTAL_EPSILON) then
		axis, boundary = "x", (b.maxX + a.minX) / 2
	elseif (math.abs(a.maxY - b.minY) <= PORTAL_EPSILON) then
		axis, boundary = "y", (a.maxY + b.minY) / 2
	elseif (math.abs(b.maxY - a.minY) <= PORTAL_EPSILON) then
		axis, boundary = "y", (b.maxY + a.minY) / 2
	else
		return
	end

	local low = axis == "x" and math.max(a.minY, b.minY) or math.max(a.minX, b.minX)
	local high = axis == "x" and math.min(a.maxY, b.maxY) or math.min(a.maxX, b.maxX)
	local midpoint = (low + high) / 2

	return {
		width = math.max(0, high - low),
		x = axis == "x" and boundary or midpoint,
		y = axis == "y" and boundary or midpoint,
		axis = axis,
		low = low,
		high = high
	}
end

function ix.nbSpace.PortalWidth(a, b)
	local portal = ix.nbSpace.Portal(a, b)

	return portal and portal.width
end
