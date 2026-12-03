OBJECTIVE.name = "questEscortToPoint"
OBJECTIVE.description = "questEscortDestinationHelp"

local DEFAULT_RADIUS = 128
local MIN_RADIUS = 16
local MAX_RADIUS = 1024
local MAP_LIMIT = 16384

OBJECTIVE.arguments = {
	{key = "tag", type = "escortTag", name = "questTargetTag"},
	{key = "x", type = "number", name = "X"},
	{key = "y", type = "number", name = "Y"},
	{key = "z", type = "number", name = "Z"},
	{key = "radius", type = "number", name = "questRadius", default = DEFAULT_RADIUS},
	{key = "trackFinish", type = "bool", name = "questEscortTrackFinish", default = false}
}

local function Coordinate(value)
	value = tonumber(value)

	return value and math.abs(value) <= MAP_LIMIT and value or nil
end

function OBJECTIVE:GetDestination(args)
	if (!isstring(args.tag) or args.tag == "") then return end

	local radius = tonumber(args.radius)
	if (!radius or radius != radius) then radius = DEFAULT_RADIUS end
	radius = math.Clamp(radius, MIN_RADIUS, MAX_RADIUS)

	if (args.trackFinish == true) then
		local entity = ix.quest.escortEntities and ix.quest.escortEntities[args.tag]
		local route = IsValid(entity) and entity.ixEscortTrack
		if (!route) then return end

		local finish = route:Sample(route.length)

		return finish, radius
	end

	local x, y, z = Coordinate(args.x), Coordinate(args.y), Coordinate(args.z)
	if (!x or !y or !z) then return end

	return Vector(x, y, z), radius
end

function OBJECTIVE:GetMarker(args)
	local pos, radius = self:GetDestination(args)
	if (!pos) then return end

	return {pos = {x = pos.x, y = pos.y, z = pos.z}, radius = radius}
end
