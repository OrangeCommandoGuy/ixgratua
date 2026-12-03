function ENT:GetSpatialBias(areaID)
	local atlas = ix.nbSpace and ix.nbSpace.Get and ix.nbSpace.Get()
	if (!atlas or atlas.status != "ready") then return 0 end

	local area = atlas:GetArea(areaID)
	if (!area or area.generation != atlas.generation or area.kind == "unknown") then return 0 end

	local preference = self.spacePreferences and self.spacePreferences[area.kind]
	local confidence = area.confidence

	if (type(preference) != "number" or preference != preference or math.abs(preference) == math.huge) then return 0 end
	if (type(confidence) != "number" or confidence != confidence) then return 0 end

	return preference * math.Clamp(confidence, 0, 1)
end

local MAX_FIGHT_CANDIDATES = 10
local MAX_LOCAL_AREAS = 128

function ENT:GetFightCandidates()
	if (!navmesh.IsLoaded()) then return nil, "noNavmesh" end

	local origin = self:GetPos()
	local areas = navmesh.Find(origin, self.spotSearchRadius, self.loco:GetStepHeight(), self.loco:GetDeathDropHeight())
	if (!areas or #areas == 0) then return nil, "noCandidates" end

	if (#areas > MAX_LOCAL_AREAS) then return nil, "queryCap" end

	local unique, order = {}, {}

	for i = 1, #areas do
		local area = areas[i]
		if (!IsValid(area)) then continue end

		local id = area:GetID()
		if (!unique[id]) then
			unique[id] = area
			order[#order + 1] = id
		end
	end

	table.sort(order)

	local candidates = {}
	local fromArea = navmesh.GetNearestNavArea(origin)

	for i = 1, math.min(#order, MAX_FIGHT_CANDIDATES) do
		local id = order[i]
		local portal = self:GetFightPortalPosition(fromArea, unique[id])
		local point = portal or unique[id]:GetCenter()
		candidates[#candidates + 1] = {
			areaID = id,
			position = Vector(point.x, point.y, point.z),
			kind = portal and "portal" or "center"
		}
	end

	return candidates
end

local VALIDATION_INTERVAL = 0.05
local MAX_DYNAMIC_TRACES = 8
local MAX_DYNAMIC_PATHS = 3
local validationWindow, validationTraces, validationPaths = -1, 0, 0
local FIGHT_EYE_HEIGHT = 50

function ENT:ValidateFightCandidate(candidate, observation)
	if (!candidate or !observation or !observation.position) then return false, "noContact" end

	local window = math.floor(CurTime() / VALIDATION_INTERVAL)
	if (window != validationWindow) then
		validationWindow, validationTraces, validationPaths = window, 0, 0
	end

	if (validationTraces + 2 > MAX_DYNAMIC_TRACES or validationPaths >= MAX_DYNAMIC_PATHS) then return false, "deferred" end

	validationTraces = validationTraces + 1

	local mins, maxs = self:GetCollisionBounds()
	local hull = util.TraceHull({
		start = candidate.position,
		endpos = candidate.position,
		mins = mins,
		maxs = maxs,
		filter = self,
		mask = self.solidMask or MASK_NPCSOLID
	})
	if (!hull or hull.StartSolid != false or hull.Hit != false) then return false, "rejectedHull" end
	if (!ix.nextbotManager.CanCompute(self)) then return false, "deferred" end

	validationPaths = validationPaths + 1

	local path = Path("Follow")
	path:SetMinLookAheadDistance(self.spotArriveTolerance)
	path:SetGoalTolerance(self.spotArriveTolerance)
	local started = SysTime()
	local complete = path:Compute(self, candidate.position)
	ix.nextbotManager.ReportCompute(SysTime() - started)
	local reachable = complete == true and path:IsValid()
	path:Invalidate()
	if (!reachable) then return false, "rejectedPath" end

	validationTraces = validationTraces + 1

	local sight = util.TraceLine({
		start = candidate.position + Vector(0, 0, FIGHT_EYE_HEIGHT),
		endpos = observation.eyePosition or observation.position,
		mask = MASK_SHOT,
		filter = {self, observation.entity}
	})
	if (!sight or sight.StartSolid != false or sight.Hit != false) then return false, "rejectedLOS" end

	return true, "accepted"
end

local PORTAL_EPSILON = 1
local PORTAL_INSET = 16

local function AreaBounds(area)
	if (!area.corners or #area.corners != 4) then return end

	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge

	for i = 1, 4 do
		local p = area.corners[i]
		if (!p or type(p.x) != "number" or type(p.y) != "number") then return end

		minX, minY = math.min(minX, p.x), math.min(minY, p.y)
		maxX, maxY = math.max(maxX, p.x), math.max(maxY, p.y)
	end

	return {minX = minX, minY = minY, maxX = maxX, maxY = maxY}
end

function ENT:GetFightPortalPosition(fromArea, toArea)
	local atlas = ix.nbSpace and ix.nbSpace.Get and ix.nbSpace.Get()
	if (!atlas or atlas.status != "ready" or !IsValid(fromArea) or !IsValid(toArea)) then return end

	local from, to = atlas:GetArea(fromArea:GetID()), atlas:GetArea(toArea:GetID())
	if (!from or !to or from.generation != atlas.generation or to.generation != atlas.generation) then return end
	if (!from.outgoing or !from.outgoing[to.id]) then return end

	local a, b = AreaBounds(from), AreaBounds(to)
	if (!a or !b) then return end

	local x, y

	if (math.abs(a.maxX - b.minX) <= PORTAL_EPSILON or math.abs(b.maxX - a.minX) <= PORTAL_EPSILON) then
		local low, high = math.max(a.minY, b.minY), math.min(a.maxY, b.maxY)
		if (high <= low) then return end

		x = math.abs(a.maxX - b.minX) <= PORTAL_EPSILON and b.minX or b.maxX
		y = (low + high) / 2
	elseif (math.abs(a.maxY - b.minY) <= PORTAL_EPSILON or math.abs(b.maxY - a.minY) <= PORTAL_EPSILON) then
		local low, high = math.max(a.minX, b.minX), math.min(a.maxX, b.maxX)
		if (high <= low) then return end

		x = (low + high) / 2
		y = math.abs(a.maxY - b.minY) <= PORTAL_EPSILON and b.minY or b.maxY
	else
		return
	end

	local center = toArea:GetCenter()
	local point = toArea:GetClosestPointOnArea(Vector(x, y, center.z))
	local fromPoint = fromArea:GetClosestPointOnArea(point)
	local height = point.z - fromPoint.z
	if (height > self.loco:GetStepHeight() or -height > self.loco:GetDeathDropHeight()) then return end

	local inward = center - point
	inward.z = 0

	return toArea:GetClosestPointOnArea(point + inward:GetNormalized() * math.min(PORTAL_INSET, inward:Length()))
end
