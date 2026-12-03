ix.meta = ix.meta or {}
local TRACK = ix.meta.escortTrack or {}
TRACK.__index = TRACK
TRACK.MAX_KNOTS = 64
TRACK.MOVE_TICK = 0.05
ix.meta.escortTrack = TRACK

local MAP_LIMIT = 16384
local MIN_PLANAR_SPAN = 0.0625
local PARAMETER_TOLERANCE = 0.125
local RELATIVE_LENGTH_TOLERANCE = 0.001
local MAX_DEPTH = 18
local MAX_SAMPLES = 4096
local RAMP_TIME = 0.5
local STEP_DISTANCE = 4
local MAX_CHORD = 5

local INVALID = "questEscortTrackInvalid"
local DEGENERATE = "questEscortTrackDegenerate"
local TOO_COMPLEX = "questEscortTrackTooComplex"

local function IsFinite(value)
	return isnumber(value) and math.abs(value) < math.huge
end

local function IsBoundedPoint(value)
	return isnumber(value.x) and math.abs(value.x) <= MAP_LIMIT
		and isnumber(value.y) and math.abs(value.y) <= MAP_LIMIT
		and isnumber(value.z) and math.abs(value.z) <= MAP_LIMIT
end

local function IsBoundedVector(value)
	return isvector(value) and IsBoundedPoint(value)
end

local function PlanarLengthSqr(delta)
	return delta.x * delta.x + delta.y * delta.y
end

local function PlanarDot(a, b)
	return a.x * b.x + a.y * b.y
end

local function Length(delta)
	return math.sqrt(PlanarLengthSqr(delta) + delta.z * delta.z)
end

local function AddScaled(a, b, scale)
	return {x = a.x + b.x * scale, y = a.y + b.y * scale, z = a.z + b.z * scale}
end

local function Difference(a, b)
	return AddScaled(a, b, -1)
end

local function Scale(delta, scale)
	return {x = delta.x * scale, y = delta.y * scale, z = delta.z * scale}
end

local function ReadKnots(rawKnots)
	if (!istable(rawKnots)) then return nil, INVALID end

	local count, last = 0, 0
	for key in pairs(rawKnots) do
		if (!isnumber(key) or key < 1 or key > TRACK.MAX_KNOTS or key % 1 != 0) then return nil, INVALID end

		count = count + 1
		last = math.max(last, key)
	end

	if (count < 2 or count != last) then return nil, INVALID end

	local knots = {}
	for index = 1, count do
		local knot = rawKnots[index]
		if (!istable(knot) or !IsBoundedVector(knot.pos)) then return nil, INVALID end

		local incoming, outgoing = knot.inOffset, knot.outOffset
		if ((incoming != nil and !IsBoundedVector(incoming)) or (outgoing != nil and !IsBoundedVector(outgoing))) then
			return nil, INVALID
		end

		for _, previous in ipairs(knots) do
			local pos = previous.pos
			if (pos.x == knot.pos.x and pos.y == knot.pos.y and pos.z == knot.pos.z) then return nil, DEGENERATE end
		end

		local pos = Scale(knot.pos, 1)
		local neighbor = knots[index - 1]
		if (neighbor and PlanarLengthSqr(Difference(pos, neighbor.pos)) < MIN_PLANAR_SPAN * MIN_PLANAR_SPAN) then
			return nil, DEGENERATE
		end

		knots[index] = {pos = pos, inOffset = incoming, outOffset = outgoing}
	end

	return knots
end

local function DefaultHandle(pos, previous, following)
	if (!previous and !following) then return Scale(pos, 0) end
	if (!previous) then return Scale(Difference(following.pos, pos), 1 / 3) end
	if (!following) then return Scale(Difference(pos, previous.pos), 1 / 3) end

	local before, after = Difference(pos, previous.pos), Difference(following.pos, pos)
	local beforeLength, afterLength = Length(before), Length(after)
	if (beforeLength == 0 or afterLength == 0) then return Scale(pos, 0) end

	local bisector = AddScaled(Scale(before, 1 / beforeLength), after, 1 / afterLength)

	return Scale(bisector, math.min(beforeLength, afterLength) / 6)
end

function TRACK:ResolveControls(knots, index)
	local knot = knots[index]
	local incoming, outgoing = knot.inOffset, knot.outOffset
	if (!incoming and !outgoing) then
		outgoing = DefaultHandle(knot.pos, knots[index - 1], knots[index + 1])
	end

	local inControl = AddScaled(knot.pos, incoming or outgoing, incoming and 1 or -1)
	local outControl = AddScaled(knot.pos, outgoing or incoming, outgoing and 1 or -1)

	return inControl, outControl
end

local function SetControls(knots)
	for index, knot in ipairs(knots) do
		knot.inControl, knot.outControl = TRACK:ResolveControls(knots, index)

		if (index > 1 and !IsBoundedPoint(knot.inControl)) then return nil, INVALID end
		if (index < #knots and !IsBoundedPoint(knot.outControl)) then return nil, INVALID end

		if ((index > 1 and PlanarLengthSqr(Difference(knot.pos, knot.inControl)) == 0)
			or (index < #knots and PlanarLengthSqr(Difference(knot.outControl, knot.pos)) == 0)) then
			return nil, DEGENERATE
		end
	end

	return true
end

local function CacheSpan(route, segment, a, b, c, d, from, to, depth)
	local chord = Difference(d, a)
	local first, middle, last = Difference(b, a), Difference(c, b), Difference(d, c)
	local polygonLength = Length(first) + Length(middle) + Length(last)
	local chordLength = Length(chord)
	local forward = PlanarDot(first, chord) > 0 and PlanarDot(middle, chord) > 0 and PlanarDot(last, chord) > 0
	local linear = Length(AddScaled(first, chord, -1 / 3)) <= PARAMETER_TOLERANCE
		and Length(AddScaled(last, chord, -1 / 3)) <= PARAMETER_TOLERANCE
		and polygonLength - chordLength <= chordLength * RELATIVE_LENGTH_TOLERANCE

	if (forward and linear) then
		local samples = route.samples
		if (#samples >= MAX_SAMPLES) then return nil, TOO_COMPLEX end

		route.length = route.length + polygonLength
		samples[#samples + 1] = {segment = segment, from = from, to = to, distance = route.length}

		return true
	end

	if (depth >= MAX_DEPTH) then return nil, forward and TOO_COMPLEX or DEGENERATE end

	local ab, bc, cd = AddScaled(a, first, 0.5), AddScaled(b, middle, 0.5), AddScaled(c, last, 0.5)
	local abc, bcd = AddScaled(ab, Difference(bc, ab), 0.5), AddScaled(bc, Difference(cd, bc), 0.5)
	local mid = AddScaled(abc, Difference(bcd, abc), 0.5)
	local split = (from + to) * 0.5
	local ok, reason = CacheSpan(route, segment, a, ab, abc, mid, from, split, depth + 1)
	if (!ok) then return nil, reason end

	return CacheSpan(route, segment, mid, bcd, cd, d, split, to, depth + 1)
end

function TRACK:New(rawKnots)
	local knots, reason = ReadKnots(rawKnots)
	if (!knots) then return nil, reason end

	local valid
	valid, reason = SetControls(knots)
	if (!valid) then return nil, reason end

	local route = setmetatable({length = 0, samples = {}}, TRACK)
	for index = 1, #knots - 1 do
		local first, last = knots[index], knots[index + 1]
		local a, b, c, d = first.pos, first.outControl, last.inControl, last.pos
		local segment = {
			a = a,
			b = b,
			c = c,
			d = d,
			ab = Difference(b, a),
			bc = Difference(c, b),
			cd = Difference(d, c)
		}
		local cached, cacheReason = CacheSpan(route, segment, a, b, c, d, 0, 1, 0)
		if (!cached) then return nil, cacheReason end
	end

	return route
end

function TRACK:Sample(distance)
	if (!isnumber(distance) or distance != distance) then return end

	distance = math.Clamp(distance, 0, self.length)
	local samples = self.samples
	local low, high = 1, #samples
	while (low < high) do
		local mid = math.floor((low + high) * 0.5)
		if (distance <= samples[mid].distance) then
			high = mid
		else
			low = mid + 1
		end
	end

	local span = samples[low]
	local previous = samples[low - 1]
	local startDistance = previous and previous.distance or 0
	local fraction = (distance - startDistance) / (span.distance - startDistance)
	local t = span.from + (span.to - span.from) * fraction
	local u = 1 - t
	local segment = span.segment
	local a, b, c, d = segment.a, segment.b, segment.c, segment.d
	local aa, bb, cc, dd = u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t
	local pos = Vector(
		aa * a.x + bb * b.x + cc * c.x + dd * d.x,
		aa * a.y + bb * b.y + cc * c.y + dd * d.y,
		aa * a.z + bb * b.z + cc * c.z + dd * d.z
	)

	local ab, bc, cd = segment.ab, segment.bc, segment.cd
	local x = u * u * ab.x + 2 * u * t * bc.x + t * t * cd.x
	local y = u * u * ab.y + 2 * u * t * bc.y + t * t * cd.y
	local z = u * u * ab.z + 2 * u * t * bc.z + t * t * cd.z
	local length = math.sqrt(x * x + y * y + z * z)

	return pos, Vector(x / length, y / length, z / length)
end

local function Schedule(length, cruiseSpeed)
	if (!IsFinite(cruiseSpeed) or cruiseSpeed <= 0) then return end

	local cruiseTime = length / cruiseSpeed
	local ramp = math.min(RAMP_TIME, cruiseTime)
	local duration = cruiseTime + ramp
	if (!IsFinite(duration)) then return end

	return duration, ramp
end

function TRACK:Duration(cruiseSpeed)
	local duration = Schedule(self.length, cruiseSpeed)

	return duration
end

function TRACK:DistanceAtTime(elapsed, cruiseSpeed)
	local duration, ramp = Schedule(self.length, cruiseSpeed)
	if (!duration or !isnumber(elapsed) or elapsed != elapsed) then return end
	if (elapsed <= 0) then return 0 end
	if (elapsed >= duration) then return self.length end

	local remaining = duration - elapsed
	if (elapsed < ramp) then return cruiseSpeed * elapsed * (elapsed / ramp) * 0.5 end
	if (remaining < ramp) then return self.length - cruiseSpeed * remaining * (remaining / ramp) * 0.5 end

	return cruiseSpeed * (elapsed - ramp * 0.5)
end

function TRACK:StepInterval(speed)
	local steps = math.max(1, math.ceil(speed * TRACK.MOVE_TICK / STEP_DISTANCE))

	return TRACK.MOVE_TICK / steps, steps
end

function TRACK:AdvanceHover(pos, elapsed, stepTime, speed, duration, move, owner)
	local nextElapsed = math.min(duration, elapsed + stepTime)
	local target, tangent = self:Sample(self:DistanceAtTime(nextElapsed, speed))
	local planar = Vector(target.x, target.y, pos.z)
	if (pos:DistToSqr(planar) > MAX_CHORD * MAX_CHORD) then return end

	local resolved = move(owner, pos, target)
	if (!resolved) then return end

	return resolved, tangent, nextElapsed, target
end
