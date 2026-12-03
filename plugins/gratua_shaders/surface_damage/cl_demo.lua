ix.surfaceDamage = ix.surfaceDamage or {}

if (ix.surfaceDamage.StopDemo) then
	ix.surfaceDamage.StopDemo()
end

local TIMER_NAME = "ixSurfaceDamageDemo"
local TRACE_DISTANCE = 1536
local FLOOR_FORWARD_OFFSET = 144
local FLOOR_VERTICAL_OFFSET = -128
local WALL_NORMAL_Z = 0.2
local FLOOR_NORMAL_Z = 0.85
local COOLING = 6
local RETENTION = 180
local CURVE_POINTS = 12
local CURVE_STEP = 0.1
local CURVE_HALF_WIDTH = 22
local CURVE_AMPLITUDE = 4
local GROOVE_WIDTH = 2.2
local LIVE_ROW = 30
local LIVE_DURATION = 6
local LIVE_INTERVAL = 0.05
local MAX_LIVE_SAMPLES = 120
local CONTACT_DISTANCE = 4
local CONTACT_TOLERANCE = 0.5
local CONTACT_NORMAL_DOT = 0.99
local SURFACE_SEED_STRIDE = 100
local BASE_MARKS_PER_SURFACE = 6
local OVERLAP_MARKS_PER_SURFACE = 2
local IMPACTS = {
	{
		x = -16,
		y = -12,
		radius = 4.5,
		age = 0
	},
	{
		x = 0,
		y = -12,
		radius = 5,
		age = 3
	},
	{
		x = 16,
		y = -12,
		radius = 4.5,
		age = 9
	}
}
local GROOVES = {
	{y = 2, age = 2},
	{y = 16, age = 9}
}
local OVERLAPS = {
	{
		x = -4,
		y = -28,
		radius = 5,
		age = 0.5
	},
	{
		x = 2,
		y = -28,
		radius = 5,
		age = 2
	}
}
local CARDINALS = {
	Vector(1, 0, 0),
	Vector(0, 1, 0),
	Vector(-1, 0, 0),
	Vector(0, -1, 0),
	Vector(0, 0, -1)
}

local function Notify(key)
	local text = L(key)

	if (chat and chat.AddText) then
		chat.AddText(text)
	else
		print(text)
	end
end

local function Reject(key)
	Notify(key)

	return nil, key
end

local function WorldContact(trace)
	if (!ix.surfaceDamage.IsSuitableTrace(trace) or !trace.HitWorld) then
		return
	end

	if (!ix.surfaceDamage.IsFiniteVector(trace.HitPos)) then return end

	local normal = ix.surfaceDamage.NormalizeNormal(trace.HitNormal)
	if (!normal) then return end

	return trace.HitPos, normal
end

local function TraceLine(client, start, finish)
	return util.TraceLine({
		start = start,
		endpos = finish,
		filter = client,
		mask = MASK_SOLID
	})
end

local function SurfaceFromTrace(trace)
	local origin, normal = WorldContact(trace)
	if (!origin) then return end

	local kind

	if (math.abs(normal.z) < WALL_NORMAL_Z) then
		kind = "wall"
	elseif (normal.z > FLOOR_NORMAL_Z) then
		kind = "floor"
	else
		return
	end

	local reference = math.abs(normal.z) > ix.surfaceDamage.FRAME_REFERENCE_THRESHOLD
		and Vector(1, 0, 0) or Vector(0, 0, 1)
	local tangent = normal:Cross(reference):GetNormalized()

	return {
		kind = kind,
		origin = origin,
		normal = normal,
		tangent = tangent,
		bitangent = normal:Cross(tangent)
	}
end

local function PointOnSurface(contactSurface, x, y)
	return contactSurface.origin + contactSurface.tangent * x + contactSurface.bitangent * y
end

local function CurvePoint(contactSurface, row, fraction)
	return PointOnSurface(
		contactSurface,
		CURVE_HALF_WIDTH * (2 * fraction - 1),
		row + math.sin(fraction * math.pi * 2) * CURVE_AMPLITUDE
	)
end

local function ContactAt(client, contactSurface, position)
	local offset = contactSurface.normal * CONTACT_DISTANCE
	local hit, normal = WorldContact(TraceLine(client, position + offset, position - offset))

	if (!hit or normal:Dot(contactSurface.normal) < CONTACT_NORMAL_DOT
		or hit:DistToSqr(position) > CONTACT_TOLERANCE * CONTACT_TOLERANCE) then
		return
	end

	return hit
end

local function FootprintSupported(client, contactSurface, position, radius)
	if (!ContactAt(client, contactSurface, position)) then return false end

	for _, x in ipairs({-radius, radius}) do
		for _, y in ipairs({-radius, radius}) do
			local corner = position + contactSurface.tangent * x + contactSurface.bitangent * y
			if (!ContactAt(client, contactSurface, corner)) then return false end
		end
	end

	return true
end

local function SupportRadius(radius)
	local defaults = ix.surfaceDamage.DEFAULTS

	return radius * (1 + defaults.irregularity + defaults.scorchSpread) + ix.surfaceDamage.PATCH_MARGIN
end

local function ImpactSupported(client, contactSurface, fixture)
	return FootprintSupported(
		client,
		contactSurface,
		PointOnSurface(contactSurface, fixture.x, fixture.y),
		SupportRadius(fixture.radius)
	)
end

local function SurfaceSupported(client, contactSurface, overlaps)
	for _, fixture in ipairs(IMPACTS) do
		if (!ImpactSupported(client, contactSurface, fixture)) then return false end
	end

	if (overlaps) then
		for _, fixture in ipairs(OVERLAPS) do
			if (!ImpactSupported(client, contactSurface, fixture)) then return false end
		end
	end

	local rows = {GROOVES[1].y, GROOVES[2].y, LIVE_ROW}
	local radius = SupportRadius(GROOVE_WIDTH / 2)

	for _, row in ipairs(rows) do
		for index = 0, CURVE_POINTS - 1 do
			local point = CurvePoint(contactSurface, row, index / (CURVE_POINTS - 1))

			if (!FootprintSupported(client, contactSurface, point, radius)) then
				return false
			end
		end
	end

	return true
end

local function DiscoverSurfaces(client, mode, overlaps)
	local eye = client:EyePos()
	local aim = client:GetAimVector()
	local horizontal = Vector(aim.x, aim.y, 0):GetNormalized()
	local directions = {
		aim,
		(horizontal * FLOOR_FORWARD_OFFSET + Vector(0, 0, FLOOR_VERTICAL_OFFSET)):GetNormalized()
	}

	for _, direction in ipairs(CARDINALS) do
		directions[#directions + 1] = direction
	end

	local surfaces, found = {}, {}
	local required = mode == "both" and 2 or 1

	for _, direction in ipairs(directions) do
		local contactSurface = SurfaceFromTrace(TraceLine(client, eye, eye + direction * TRACE_DISTANCE))

		if (contactSurface and !found[contactSurface.kind] and (mode == "both" or mode == contactSurface.kind)
			and SurfaceSupported(client, contactSurface, overlaps)) then
			surfaces[#surfaces + 1] = contactSurface
			found[contactSurface.kind] = true

			if (#surfaces == required) then return surfaces end
		end
	end
end

local function RememberHeat(state, options)
	state.heat[#state.heat + 1] = {
		options = options,
		emission = options.emission,
		glow = options.glow
	}
end

local function OwnMark(state, mark)
	state.marks[#state.marks + 1] = mark
	RememberHeat(state, mark.options)

	return mark
end

local function GrooveOptions(seed)
	return {
		width = GROOVE_WIDTH,
		depth = 1.6,
		cooling = COOLING,
		retention = RETENTION,
		tileSize = 128,
		seed = seed
	}
end

local function BeginGroove(state, contactSurface, row, seed)
	local handle = ix.surfaceDamage.BeginTrail(
		CurvePoint(contactSurface, row, 0),
		contactSurface.normal,
		nil,
		GrooveOptions(seed)
	)
	state.handles[#state.handles + 1] = handle
	RememberHeat(state, handle.options)
	OwnMark(state, handle.mark)

	return handle
end

local function StaticGroove(state, contactSurface, fixture, seed)
	local handle = BeginGroove(state, contactSurface, fixture.y, seed)
	local mark = handle.mark
	local origin, _, tangent, bitangent = mark:GetFrame()
	mark:AgeBy(fixture.age + (CURVE_POINTS - 1) * CURVE_STEP)
	local time = mark.born
	local ax, ay = 0, 0

	for index = 1, CURVE_POINTS - 1 do
		local offset = CurvePoint(contactSurface, fixture.y, index / (CURVE_POINTS - 1)) - origin
		local bx, by = offset:Dot(tangent), offset:Dot(bitangent)
		mark:QueueSegment(ax, ay, bx, by, time + (index - 1) * CURVE_STEP, time + index * CURVE_STEP)
		ax, ay = bx, by
	end

	handle:End()
end

local function BuildImpact(state, contactSurface, fixture, seed)
	local mark = OwnMark(state, ix.surfaceDamage.Impact(
		PointOnSurface(contactSurface, fixture.x, fixture.y),
		contactSurface.normal,
		nil,
		{
			radius = fixture.radius,
			depth = 2,
			cooling = COOLING,
			retention = RETENTION,
			seed = seed
		}
	))
	mark:AgeBy(fixture.age)
end

local function BuildSurface(state, contactSurface, seed)
	for index, fixture in ipairs(IMPACTS) do
		BuildImpact(state, contactSurface, fixture, seed + index)
	end

	for index, fixture in ipairs(GROOVES) do
		StaticGroove(state, contactSurface, fixture, seed + #IMPACTS + index)
	end

	local handle = BeginGroove(state, contactSurface, LIVE_ROW, seed + #IMPACTS + #GROOVES + 1)
	state.live[#state.live + 1] = {
		contactSurface = contactSurface,
		handle = handle,
		mark = handle.mark,
		started = CurTime(),
		lastTime = CurTime(),
		samples = 0
	}

	if (state.overlaps) then
		for index, fixture in ipairs(OVERLAPS) do
			BuildImpact(state, contactSurface, fixture, seed + BASE_MARKS_PER_SURFACE + index)
		end
	end
end

local function AdvanceStroke(state, stroke, now)
	local handle = stroke.handle
	if (handle.ended) then return end

	if (!IsValid(state.client) or !stroke.mark:IsValid(now) or now < stroke.lastTime
		or now - stroke.lastTime > ix.surfaceDamage.GAP_TIMEOUT or stroke.samples >= MAX_LIVE_SAMPLES) then
		handle:End()

		return
	end

	local fraction = math.Clamp((now - stroke.started) / LIVE_DURATION, 0, 1)
	local point = CurvePoint(stroke.contactSurface, LIVE_ROW, fraction)
	local position = ContactAt(state.client, stroke.contactSurface, point)

	if (!position) then
		handle:End()

		return
	end

	handle:Extend(position, stroke.contactSurface.normal, nil, now)
	stroke.lastTime = now
	stroke.samples = stroke.samples + 1

	if (fraction >= 1) then
		handle:End()
	end
end

local function TickDemo(state)
	if (ix.surfaceDamage.demo != state or state.lastFrame == FrameNumber()) then return end

	state.lastFrame = FrameNumber()
	local active = false
	local now = CurTime()

	for _, stroke in ipairs(state.live) do
		AdvanceStroke(state, stroke, now)

		if (!stroke.handle.ended) then
			active = true
		end
	end

	if (!active) then
		timer.Remove(TIMER_NAME)
	end
end

function ix.surfaceDamage.StopDemo()
	local state = ix.surfaceDamage.demo
	if (!state) then return end

	ix.surfaceDamage.demo = nil
	timer.Remove(TIMER_NAME)

	for _, handle in ipairs(state.handles) do
		handle:End()
	end

	for _, mark in ipairs(state.marks) do
		mark:Remove()
	end

	return state
end

function ix.surfaceDamage.Demo(mode)
	if (mode == nil) then
		mode = "both"
	end

	if (mode == "cold" or mode == "live") then
		local state = ix.surfaceDamage.demo
		if (!state) then return Reject("surfaceDamageDemoNoSurface") end

		state.cold = mode == "cold"

		for _, saved in ipairs(state.heat) do
			saved.options.emission = state.cold and 0 or saved.emission
			saved.options.glow = state.cold and 0 or saved.glow
		end

		Notify(state.cold and "surfaceDamageDemoCold" or "surfaceDamageDemoLive")

		return state
	end

	if (mode == "stop") then
		local previous = ix.surfaceDamage.StopDemo()
		Notify("surfaceDamageDemoStopped")

		return previous
	end

	if (mode != "wall" and mode != "floor" and mode != "both") then return Reject("surfaceDamageDemoModes") end

	ix.surfaceDamage.StopDemo()

	local client = LocalPlayer()
	if (!IsValid(client)) then return Reject("surfaceDamageDemoNoSurface") end

	local now = CurTime()

	if (!ix.surfaceDamage.IsFinite(now) or (ix.surfaceDamage.lastTime and now < ix.surfaceDamage.lastTime)) then
		return Reject("surfaceDamageDemoNoSurface")
	end

	local surfaceCount = mode == "both" and 2 or 1
	local availableMarks = ix.surfaceDamage.MAX_MARKS - #ix.surfaceDamage.marks
	local availableTrails = ix.surfaceDamage.MAX_ACTIVE_TRAILS - #ix.surfaceDamage.trails

	if (availableMarks < surfaceCount * BASE_MARKS_PER_SURFACE or availableTrails < surfaceCount) then
		return Reject("surfaceDamageDemoNoSurface")
	end

	local overlaps = availableMarks >= surfaceCount * (BASE_MARKS_PER_SURFACE + OVERLAP_MARKS_PER_SURFACE)
	local surfaces = DiscoverSurfaces(client, mode, overlaps)
	if (!surfaces) then return Reject("surfaceDamageDemoNoSurface") end

	local state = {
		marks = {},
		handles = {},
		surfaces = surfaces,
		live = {},
		heat = {},
		cold = false,
		overlaps = overlaps,
		client = client,
		lastFrame = FrameNumber()
	}
	ix.surfaceDamage.demo = state

	for index, contactSurface in ipairs(surfaces) do
		BuildSurface(state, contactSurface, index * SURFACE_SEED_STRIDE)
	end

	timer.Create(TIMER_NAME, LIVE_INTERVAL, 0, function() TickDemo(state) end)

	Notify("surfaceDamageDemoStarted")

	return state
end

concommand.Add("ix_surface_damage_demo", function(_, _, args)
	ix.surfaceDamage.Demo(args[1])
end, nil, L("cmdSurfaceDamageDemo"))
