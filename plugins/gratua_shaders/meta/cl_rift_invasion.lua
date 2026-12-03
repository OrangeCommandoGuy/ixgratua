local RIFT = ix.meta.rift

if (ix.rift and ix.rift.ClearInvasion) then
	ix.rift.ClearInvasion()
end

for _, volume in pairs(ix.rift and ix.rift.stored or {}) do
	if (volume.invasion and volume.StopInvasion) then
		volume:StopInvasion(true)
	end
end

local SITE_LIMIT = 8
local PROBE_HEIGHTS = {0.5, 0.25, 0.75, 0.125, 0.875}
local SEED_MODULUS = 2147483647
local SEED_MULTIPLIER = 48271
local SURFACE_INSET = 0.5
local MINIMUM_HEIGHT = 16
local HALF_WIDTH = 12
local GRID_COLUMNS = 4
local GRID_ROWS = 2
local NORMAL_LIMIT = 0.98
local SEGMENTS = 6
local DRAW = {
	coreWidth = 0.65,
	plateWidth = 0.85,
	rootHeight = 0.045,
	ribHeight = 0.018,
	columnExtent = 0.94,
	floorLag = 32,
	channelWidth = 0.07,
	quantization = 9,
	shiftWidth = 0.08,
	trailDelay = 0.13,
	collapseThickness = 0.014
}
local DARK = Color(23, 21, 25)
local SHADOW = Color(11, 10, 13)
local BONE = Color(211, 205, 187)
local RED = Color(95, 8, 18)
local CONTACT = Color(130, 13, 24)
local BOX_ANGLE = Angle(0, 0, 0)
local AUDIO = {
	pressurePath = "sound/ambient/machines/transformer_loop.wav",
	contactPath = "sound/physics/metal/metal_solid_impact_hard1.wav",
	pressureGain = 0.035,
	contactGain = 0.055,
	maximumRange = 1536,
	minimumRange = 48,
	minimumGain = 0.001,
	contactCooldown = 5,
	retryGap = 5,
	requestLifetime = 2,
	maximumContactLength = 4
}
local MOTION = {
	frameGap = 0.1,
	proximitySqr = 160 * 160,
	gazeDot = 0.975,
	observedPrimaryRate = 0.35,
	cycleLength = 11.25,
	impactTime = 5.95,
	primarySpacing = 4,
	quietStage = 2
}
local STAGES = {
	{name = "extrude", finish = 4},
	{name = "hold", finish = 5.4},
	{name = "collapse", finish = 5.95},
	{name = "trails", finish = 7.15},
	{name = "contact", finish = 7.85},
	{name = "dissolve", finish = 9.45},
	{name = "rebuild", finish = 11.25}
}

local function UpdateStage(structure)
	local phase = (structure.clock + structure.phaseOffset) % MOTION.cycleLength
	local start = 0

	for index = 1, #STAGES do
		local stage = STAGES[index]

		if (phase < stage.finish) then
			structure.stage = stage.name
			structure.stageIndex = index
			structure.progress = (phase - start) / (stage.finish - start)

			return
		end

		start = stage.finish
	end
end

local function NextSeed(cache)
	cache.seed = cache.seed * SEED_MULTIPLIER % SEED_MODULUS

	return cache.seed / SEED_MODULUS
end

local function NewCache(volume)
	local mins, maxs = volume.mins, volume.maxs
	local width, depth = maxs.x - mins.x, maxs.y - mins.y
	local halfWidth = math.min(HALF_WIDTH * volume.scale, width / 32, depth / 16)
	local cache = {
		seed = (volume.patternSeed or 0) + 1,
		sites = {},
		structures = {},
		cursor = 1,
		step = 1,
		complete = false,
		mins = Vector(mins.x, mins.y, mins.z),
		maxs = Vector(maxs.x, maxs.y, maxs.z),
		scale = volume.scale,
		patternSeed = volume.patternSeed,
		contactPosition = Vector(),
		trace = {
			start = Vector(),
			endpos = Vector(),
			mins = Vector(-halfWidth, -halfWidth, 0),
			maxs = Vector(halfWidth, halfWidth, 0),
			mask = MASK_SOLID_BRUSHONLY,
			filter = {game.GetWorld()},
			whitelist = true
		}
	}

	for index = 1, SITE_LIMIT do
		local column = (index - 1) % GRID_COLUMNS
		local row = math.floor((index - 1) / GRID_COLUMNS)
		cache.sites[index] = {
			probe = 1,
			x = mins.x + width * (column + 0.3 + NextSeed(cache) * 0.4) / GRID_COLUMNS,
			y = mins.y + depth * (row + 0.3 + NextSeed(cache) * 0.4) / GRID_ROWS,
			halfWidth = halfWidth,
			phaseOffset = NextSeed(cache) * 4,
			seed = cache.seed,
			position = Vector(),
			drawMins = Vector(),
			drawMaxs = Vector()
		}
	end

	return cache
end

local function AdvanceSite(cache)
	cache.cursor = cache.cursor + 1
	cache.step = 1
	cache.complete = cache.cursor > #cache.sites
end

local function PrepareTrace(cache, site)
	local data = cache.trace
	local mins, maxs = cache.mins, cache.maxs
	local middle = mins.z + (maxs.z - mins.z) * PROBE_HEIGHTS[site.probe]

	if (cache.step > 2) then
		middle = (site.floor + site.ceiling) * 0.5
	end
	data.start.x, data.start.y, data.start.z = site.x, site.y, middle
	data.endpos.x, data.endpos.y, data.endpos.z = site.x, site.y, middle
	data.mins.z, data.maxs.z = 0, 0

	if (cache.step == 1) then
		data.endpos.z = mins.z
	elseif (cache.step == 2) then
		data.endpos.z = maxs.z
	else
		data.mins.z = site.floor - middle
		data.maxs.z = site.ceiling - middle

		if (cache.step == 3) then
			data.endpos.x = mins.x + site.halfWidth
		elseif (cache.step == 4) then
			data.endpos.x = maxs.x - site.halfWidth
		elseif (cache.step == 5) then
			data.endpos.y = mins.y + site.halfWidth
		else
			data.endpos.y = maxs.y - site.halfWidth
		end
	end

	return data
end

local function ApplyTrace(cache, site, result)
	if (!result) then
		AdvanceSite(cache)

		return
	end

	if (result.StartSolid or result.AllSolid) then
		if (cache.step == 1 and site.probe < #PROBE_HEIGHTS) then
			site.probe = site.probe + 1
		else
			AdvanceSite(cache)
		end

		return
	end

	local contact = result.Hit and result.HitWorld and !result.HitSky
	local step = cache.step

	if (step == 1) then
		if (contact and result.HitNormal.z < NORMAL_LIMIT) then
			AdvanceSite(cache)

			return
		end

		site.groundContact = contact and true or false
		site.floor = (contact and math.max(cache.mins.z, result.HitPos.z) or cache.mins.z) + SURFACE_INSET
	elseif (step == 2) then
		if (contact and result.HitNormal.z > -NORMAL_LIMIT) then
			AdvanceSite(cache)

			return
		end
		if (!contact and !site.groundContact) then
			AdvanceSite(cache)

			return
		end

		site.indoors = contact and true or false
		site.ceiling = math.min(cache.maxs.z, result.Hit and result.HitPos.z or cache.maxs.z) - SURFACE_INSET
		site.root = site.indoors and site.ceiling or site.floor

		local height = site.ceiling - site.floor
		if (height < MINIMUM_HEIGHT) then
			AdvanceSite(cache)

			return
		end

		site.columnExtent = 1 - math.min(height * (1 - DRAW.columnExtent), DRAW.floorLag * cache.scale) / height
	else
		local axis = step <= 4 and "x" or "y"
		local coordinate = contact and result.HitPos[axis] or cache.trace.endpos[axis]
		local side = step % 2 == 1 and -1 or 1
		local edge = coordinate + side * (site.halfWidth - SURFACE_INSET)
		site[step == 3 and "left" or step == 4 and "right" or step == 5 and "back" or "front"] = edge
	end

	cache.step = step + 1

	if (step == 6) then
		cache.structures[#cache.structures + 1] = site
		AdvanceSite(cache)
	end
end

local function CacheMatches(volume, cache)
	local mins, maxs = volume.mins, volume.maxs

	return cache.scale == volume.scale and cache.patternSeed == volume.patternSeed
		and cache.mins.x == mins.x and cache.mins.y == mins.y and cache.mins.z == mins.z
		and cache.maxs.x == maxs.x and cache.maxs.y == maxs.y and cache.maxs.z == maxs.z
end

local function StopAudio(cache)
	cache.audioEnabled = false
	cache.pressureRequest, cache.contactRequest = nil, nil

	if (IsValid(cache.pressureChannel)) then
		cache.pressureChannel:Stop()
	end

	if (IsValid(cache.contactChannel)) then
		cache.contactChannel:Stop()
	end

	cache.pressureChannel, cache.contactChannel = nil, nil
end

local function ConfigureChannel(channel, cache, request)
	channel:SetVolume(request.kind == "pressure" and cache.pressureGain or request.gain)

	if (request.kind == "pressure") then
		channel:SetPan(cache.pressurePan)
		channel:EnableLooping(true)
	else
		channel:SetPos(cache.contactPosition)
		channel:Set3DFadeDistance(AUDIO.minimumRange, request.range)
		cache.contactUntil = RealTime() + math.min(channel:GetLength(), AUDIO.maximumContactLength)
	end

	channel:Play()
end

local function RequestAudio(volume, cache, kind, now, gain, range)
	local requestKey, channelKey = kind.."Request", kind.."Channel"
	local path = AUDIO[kind.."Path"]
	local presentKey = kind.."Present"

	if (cache[presentKey] == nil) then
		cache[presentKey] = file.Exists(path, "GAME")
	end
	if (!cache[presentKey]) then return end

	local request = {
		kind = kind,
		time = now,
		gain = gain,
		range = range
	}
	cache[requestKey] = request
	local flags = kind == "pressure" and "noplay noblock" or "3d mono noplay"
	sound.PlayFile(path, flags, function(channel)
		local current = rawequal(volume.invasion, cache) and cache[requestKey] == request
		local active = current and cache.audioEnabled and volume.enabled and volume.intensity > 0
			and rawequal(ix.rift.stored[volume.id], volume) and system.HasFocus()
			and !(ix.shadermask and ix.shadermask.Suppressed())
			and RealTime() - request.time <= AUDIO.requestLifetime

		if (current) then
			cache[requestKey] = nil
		end

		if (!IsValid(channel)) then return end
		if (!active) then
			channel:Stop()

			return
		end

		cache[channelKey] = channel
		local success = pcall(ConfigureChannel, channel, cache, request)

		if (!success) then
			channel:Stop()
			cache[channelKey] = nil
		end
	end)
end

local function AdvanceAudio(volume, cache, now, origin, forward, allowed, distance, nearest)
	if (!allowed or !nearest or nearest.stageIndex == MOTION.quietStage or !system.HasFocus()
		or ix.shadermask and ix.shadermask.Suppressed()) then
		StopAudio(cache)

		return
	end

	local range = math.min(math.max(distance or AUDIO.maximumRange, 0), AUDIO.maximumRange)
	local dx, dy = nearest.x - origin.x, nearest.y - origin.y
	local z = math.Clamp(origin.z, nearest.floor, nearest.ceiling)
	local dz = z - origin.z
	local distanceSqr = dx * dx + dy * dy + dz * dz
	local rangeSqr = range * range
	local falloff = rangeSqr > 0 and math.max(0, 1 - distanceSqr / rangeSqr) or 0
	cache.pressureGain = AUDIO.pressureGain * falloff * falloff * volume.intensity

	if (cache.pressureGain <= AUDIO.minimumGain) then
		StopAudio(cache)

		return
	end

	cache.audioEnabled = true

	if (cache.pressureRequest and now - cache.pressureRequest.time > AUDIO.requestLifetime) then
		cache.pressureRequest = nil
	end

	if (cache.contactRequest and now - cache.contactRequest.time > AUDIO.requestLifetime) then
		cache.contactRequest = nil
	end

	local horizontal = math.sqrt(dx * dx + dy * dy)
	cache.pressurePan = horizontal > 0 and math.Clamp((dx * forward.y - dy * forward.x) / horizontal, -1, 1) or 0

	if (IsValid(cache.pressureChannel)) then
		cache.pressureChannel:SetVolume(cache.pressureGain)
		cache.pressureChannel:SetPan(cache.pressurePan)
	elseif (!cache.pressureRequest and now >= (cache.pressureRetry or 0)) then
		cache.pressureRetry = now + AUDIO.retryGap
		RequestAudio(volume, cache, "pressure", now, cache.pressureGain, range)
	end

	if (IsValid(cache.contactChannel) and now >= cache.contactUntil) then
		cache.contactChannel:Stop()
		cache.contactChannel = nil
	end

	if (cache.contactRequest or IsValid(cache.contactChannel) or now < (cache.nextContact or 0)) then return end

	for index = 1, #cache.structures do
		local structure = cache.structures[index]

		if (structure.impact) then
			local position = cache.contactPosition
			position.x, position.y, position.z = structure.x, structure.y, structure.floor
			local contactFalloff = math.max(0, 1 - position:DistToSqr(origin) / rangeSqr)
			local gain = AUDIO.contactGain * contactFalloff * contactFalloff * volume.intensity

			if (gain > AUDIO.minimumGain) then
				cache.nextContact = now + AUDIO.contactCooldown
				RequestAudio(volume, cache, "contact", now, gain, range)
				break
			end
		end
	end
end

function RIFT:StopInvasion(clearLayout)
	local cache = self.invasion
	if (!cache) then return end

	cache.lastTime = nil
	StopAudio(cache)

	if (clearLayout) then
		self.invasion = nil
	end
end

function RIFT:GenerateInvasion(traceBudget)
	local cache = self.invasion

	if (cache and !CacheMatches(self, cache)) then
		self:StopInvasion(true)
		cache = nil
	end

	if (!cache) then
		cache = NewCache(self)
		self.invasion = cache
	end

	local used = 0
	traceBudget = math.max(0, math.floor(traceBudget or 0))

	while (!cache.complete and used < traceBudget) do
		local site = cache.sites[cache.cursor]
		local result = util.TraceHull(PrepareTrace(cache, site))
		used = used + 1
		ApplyTrace(cache, site, result)
	end

	return cache, used
end

local function DrawBox(structure, xMin, yMin, zMin, xMax, yMax, zMax, color)
	xMin, xMax = math.max(structure.left, xMin), math.min(structure.right, xMax)
	yMin, yMax = math.max(structure.back, yMin), math.min(structure.front, yMax)
	zMin, zMax = math.max(structure.floor, zMin), math.min(structure.ceiling, zMax)

	if (xMax <= xMin or yMax <= yMin or zMax <= zMin) then return end

	local position, mins, maxs = structure.position, structure.drawMins, structure.drawMaxs
	position.x, position.y, position.z = structure.x, structure.y, structure.floor
	mins.x, mins.y, mins.z = xMin - position.x, yMin - position.y, zMin - position.z
	maxs.x, maxs.y, maxs.z = xMax - position.x, yMax - position.y, zMax - position.z
	render.DrawBox(position, BOX_ANGLE, mins, maxs, color)
end

local function DrawSegment(structure, index, collapse, extent, width, color)
	local height = structure.ceiling - structure.floor
	local length = height * extent / SEGMENTS
	local lower, upper

	if (structure.indoors) then
		upper = structure.ceiling - (index - 1) * length
		lower = upper - length
	else
		lower = structure.floor + (index - 1) * length
		upper = lower + length
	end

	local restingLower = structure.floor + (index - 1) * height * DRAW.collapseThickness
	local restingUpper = restingLower + height * DRAW.collapseThickness
	lower = lower + (restingLower - lower) * collapse
	upper = upper + (restingUpper - upper) * collapse
	local tick = math.floor((structure.clock or 0) * DRAW.quantization)
	local shift = collapse * structure.halfWidth * DRAW.shiftWidth
		* math.sin(tick + index + structure.seed)
	local x = structure.x + shift
	local y, half = structure.y, structure.halfWidth * width
	DrawBox(structure, x - half, y - half, lower, x + half, y + half, upper, color)

	if (color != DARK) then return end

	local plate = half * DRAW.plateWidth
	local plateTop = math.min(upper, lower + height * DRAW.ribHeight)
	DrawBox(structure, x - plate, y - plate, lower, x + plate, y + plate, plateTop, BONE)

	if (index % 3 == structure.seed % 3) then
		local strip = half * DRAW.channelWidth
		DrawBox(structure, x - strip, y - half, lower, x + strip, y + half, upper, RED)
	end
end

function RIFT:DrawInvasion()
	local cache = self.invasion
	if (!cache) then return end

	for index = 1, #cache.structures do
		local structure = cache.structures[index]
		local stage, progress = structure.stageIndex or 1, structure.progress or 0
		local height = structure.ceiling - structure.floor
		local rootHeight = height * DRAW.rootHeight
		local lower = structure.indoors and structure.ceiling - rootHeight or structure.floor
		local upper = lower + rootHeight
		local half = structure.halfWidth
		local x, y = structure.x, structure.y
		DrawBox(structure, x - half, y - half, lower, x + half, y + half, upper, SHADOW)

		if (structure.indoors) then
			DrawBox(structure, structure.left, y - half * 0.5, lower,
				structure.right, y + half * 0.5, upper, DARK)
			local ribZ = structure.ceiling - height * 0.16
			DrawBox(structure, x - half * 0.4, structure.back, ribZ,
				x + half * 0.4, structure.front, ribZ + height * DRAW.ribHeight, BONE)
		end

		local extent = stage == 1 and structure.columnExtent * progress or structure.columnExtent
		local collapse = stage == 3 and progress * progress or stage >= 4 and stage <= 6 and 1 or 0
		local width = DRAW.coreWidth

		if (stage == 6) then
			width = width * (1 - progress)
		end

		if (stage == 7) then
			extent = DRAW.rootHeight * progress
		end

		for segment = 1, SEGMENTS do
			DrawSegment(structure, segment, collapse, extent, width, DARK)

			if (stage == 4) then
				local delay = segment * DRAW.trailDelay
				local trailing = math.Clamp((progress - delay) / DRAW.trailDelay, 0, 1)
				local trailWidth = DRAW.plateWidth * (1 - trailing)
				DrawSegment(structure, segment, trailing, structure.columnExtent, trailWidth, BONE)
			end
		end

		if (structure.groundContact and (stage == 4 or stage == 5)) then
			DrawBox(structure, x - half, y - half, structure.floor,
				x + half, y + half, structure.floor + height * DRAW.ribHeight, CONTACT)
		end
	end
end

function RIFT:AdvanceInvasion(now, origin, forward, audioAllowed, audioDistance)
	local cache = self.invasion
	if (!cache) then return 0 end

	local elapsed = cache.lastTime and math.Clamp(now - cache.lastTime, 0, MOTION.frameGap) or 0
	cache.lastTime = now
	local impacts = 0
	local nearest, nearestDistance
	local speed = math.Clamp(self.speed, 0, 3)

	for index = 1, #cache.structures do
		local structure = cache.structures[index]
		structure.clock = structure.clock or 0
		local dx, dy = structure.x - origin.x, structure.y - origin.y
		local dz = (structure.floor + structure.ceiling) * 0.5 - origin.z
		local distanceSqr = dx * dx + dy * dy + dz * dz
		local columnDZ = math.Clamp(origin.z, structure.floor, structure.ceiling) - origin.z
		local columnDistanceSqr = dx * dx + dy * dy + columnDZ * columnDZ

		if (!nearestDistance or columnDistanceSqr < nearestDistance) then
			nearest, nearestDistance = structure, columnDistanceSqr
		end

		local dot = dx * forward.x + dy * forward.y + dz * forward.z
		local gazed = dot > 0 and dot * dot > distanceSqr * MOTION.gazeDot * MOTION.gazeDot
		local observed = gazed or columnDistanceSqr < MOTION.proximitySqr
		structure.frozen = observed and (index - 1) % MOTION.primarySpacing != 0
		local rate = structure.frozen and 0 or observed and MOTION.observedPrimaryRate or 1
		local previous = structure.clock + structure.phaseOffset
		structure.clock = structure.clock + elapsed * speed * rate
		local current = structure.clock + structure.phaseOffset
		local previousImpact = math.floor((previous - MOTION.impactTime) / MOTION.cycleLength)
		local currentImpact = math.floor((current - MOTION.impactTime) / MOTION.cycleLength)
		structure.impact = structure.groundContact and currentImpact > previousImpact

		if (structure.impact) then
			impacts = impacts + 1
		end

		UpdateStage(structure)
	end

	AdvanceAudio(self, cache, now, origin, forward, audioAllowed, audioDistance, nearest)

	return impacts
end
