local THRUSTER_BONES = {"j1", "poncho1"}

local SYMX = 5
local SYMZ = -4
local SYMY = 2
local LEFT_POS = Vector(SYMX, SYMY, SYMZ)
local LEFT_ANG = Angle(180, 180, 90)
local RIGHT_POS = Vector(SYMX, SYMY, -SYMZ)
local RIGHT_ANG = Angle(180, 180, 90)

local THRUSTERS = {
	{pos = LEFT_POS, ang = LEFT_ANG},
	{pos = RIGHT_POS, ang = RIGHT_ANG}
}

local GLOW_MATERIAL = Material("sprites/light_glow02_add")
local BEAM_MATERIAL = Material("sprites/physbeam")

local GLOW_COLOR = Color(120, 190, 255, 200)
local GLOW_SIZE = 40
local CORE_COLOR = Color(240, 250, 255, 255)
local CORE_SIZE = 13

local BEAM_SEGMENTS = 1
local BEAM_LENGTH = 24
local BEAM_WIDTH = 32
local BEAM_TIP_WIDTH = 32
local BEAM_WANDER = 2.5
local BEAM_CURL = 18
local BEAM_HALO_SCALE = 3.4
local BEAM_HALO_COLOR = Color(50, 135, 255, 70)
local BEAM_CORE_COLOR = Color(215, 240, 255, 180)

local FLAME_MATERIALS = {
	"effects/lvs_base/flamelet1",
	"effects/lvs_base/flamelet2",
	"effects/lvs_base/flamelet3",
	"effects/lvs_base/flamelet4",
	"effects/lvs_base/flamelet5"
}

local FLAME_INTERVAL = 0.001
local FLAME_ORIGIN = 0.55
local FLAME_SPEED = 260
local FLAME_SPREAD = 40
local FLAME_DRAG = 90
local FLAME_LIFE = 0.34
local FLAME_START_SIZE = 4
local FLAME_END_SIZE = 8
local FLAME_HOT = Color(190, 230, 255)
local FLAME_COOL = Color(40, 110, 235)

local SMOKE_INTERVAL = 0.001
local SMOKE_ORIGIN = 0.2
local SMOKE_SPEED = 180
local SMOKE_SPREAD = 128
local SMOKE_DRAG = 170
local SMOKE_LIFE = 0.8
local SMOKE_START_SIZE = 5
local SMOKE_END_SIZE = 36
local SMOKE_INHERIT = 1
local SMOKE_COLOR = Color(150, 164, 184)
local SMOKE_ALPHA = 15
local SMOKE_LIFT = 95

local WIND_INTERVAL = 0.05
local WIND_RANGE = 240
local WIND_SPEED = 420
local WIND_DUST = 3
local WIND_DEBRIS = 2
local WIND_MIN_STRENGTH = 0.05
local WIND_DROP = Vector(0, 0, -WIND_RANGE)
local WIND_LIFT = Vector(0, 0, 10)
local DUST_GRAVITY = Vector(0, 0, 100)
local DEBRIS_GRAVITY = Vector(0, 0, -600)
local DEBRIS_RISE = Vector(0, 0, 150)
local WIND_SURFACE_DENY = {
	["water"] = true,
	["slipperyslime"] = true,
	["wade"] = true,
	["glass"] = true,
	["grate"] = true,
	["metalgrate"] = true
}

local SMOKE_SPRITES = {}

for i = 1, 16 do
	SMOKE_SPRITES[i] = string.format("particle/smokesprites_%04d", i)
end

local DEBRIS_MATERIALS = {
	"effects/lvs_base/particle_debris_01",
	"effects/lvs_base/particle_debris_02"
}

local TRAIL_LIFE = 0.45
local TRAIL_SAMPLES = 16
local SAMPLE_INTERVAL = 0.03
local EXHAUST_SPEED = 620
local EXHAUST_DRAG = 6
local EXHAUST_INHERIT = 1
local EXHAUST_BUOYANCY = 60
local PLUME_WIDTH = 20
local PLUME_PRESET = "thruster"
local SMOKE_PRESET = "thruster_smoke"
local PLUME_COLOR = Color(255, 255, 255)
local PLUME_INTENSITY = 0.8
local SMOKE_INTENSITY = 0.8

local THROTTLE_RISE = 9
local THROTTLE_FALL = 5
local THROTTLE_CUT = 0.02
local KICK_GAIN = 0.8
local KICK_DECAY = 7

local HALO_SIZE = 26
local HALO_OFFSET = 2
local HALO_INTENSITY = 0.25
local HALO_COLOR = Color(255, 255, 255)
local NOZZLE_HAZE_REACH = 18
local NOZZLE_HAZE_RADIUS = 18
local NOZZLE_HAZE_STRENGTH = 0.35

local WASH_SIZE_MIN = 60
local WASH_SIZE_MAX = 150
local WASH_RING_SCALE = 1.3
local WASH_RING_RATE = 2.2
local WASH_LIFT = 1.5
local WASH_HAZE_LIFT = 12
local WASH_HAZE_FLOOR = 8
local WASH_HAZE_RADIUS = 20
local WASH_HAZE_STRENGTH = 0.3
local WASH_COLOR = Color(120, 170, 240, 45)
local WASH_RING_COLOR = Color(120, 170, 240, 60)

local DRAW_DISTANCE = 3000
local DRAW_DISTANCE_SQR = DRAW_DISTANCE * DRAW_DISTANCE

local LIGHT_KEY_BASE = 31200
local LIGHT_COLOR = Color(70, 150, 255)
local LIGHT_SIZE = 200
local LIGHT_BRIGHTNESS = 2.5

local TIME_WRAP = 4096
local UP = Vector(0, 0, 1)

local trails = setmetatable({}, {__mode = "k"})
local ribbon = {}
local nozzles = {}
local lastFrame = -1
local emitter
local nextJet = 0
local nextSmoke = 0
local nextWind = 0

for i = 1, TRAIL_SAMPLES + 1 do
	ribbon[i] = {pos = Vector(), u = 0, alpha = 0}
end

for i = 1, #THRUSTERS do
	nozzles[i] = {}
end

local plumeScratch = {color = PLUME_COLOR, scroll = 1 / TRAIL_LIFE}
local smokeScratch = {color = PLUME_COLOR, scroll = 1 / TRAIL_LIFE}
local haloScratch = {color = HALO_COLOR}
local washScratch = {color = WASH_COLOR}
local ringScratch = {color = WASH_RING_COLOR}

local function WindFilter(ent)
	return !ent:IsPlayer()
end

local function GetEmitter(pos)
	if (emitter and !emitter:IsValid()) then
		emitter = nil
	end

	if (!emitter) then
		emitter = ParticleEmitter(pos, false)
	end

	if (emitter) then
		emitter:SetPos(pos)
	end

	return emitter
end

local function ReleaseEmitter()
	if (emitter) then
		emitter:Finish()
		emitter = nil
	end
end

local function ResolveBone(client)
	local cache = client.ixJumpPackBone
	local model = client:GetModel()

	if (!cache or cache.model != model) then
		cache = {model = model}

		for i = 1, #THRUSTER_BONES do
			local index = client:LookupBone(THRUSTER_BONES[i])
			if (index) then
				cache.index = index
				break
			end
		end

		client.ixJumpPackBone = cache
	end

	return cache.index
end

local function IsThrusting(client)
	local get = client.GetixMove_jumppack_Thrusting
	if (get) then
		return get(client) == true
	end

	return client.ixThrusting == true
end

local function AddFlame(pos, direction, velocity)
	local em = GetEmitter(pos)
	if (!em) then return end

	local root = pos + direction * BEAM_LENGTH * FLAME_ORIGIN
	local hot = math.Rand(0, 1)
	local particle = em:Add(FLAME_MATERIALS[math.random(#FLAME_MATERIALS)], root)
	if (!particle) then return end

	particle:SetVelocity(direction * FLAME_SPEED + VectorRand() * FLAME_SPREAD + velocity)
	particle:SetLifeTime(0)
	particle:SetDieTime(FLAME_LIFE * math.Rand(0.7, 1))
	particle:SetStartAlpha(220)
	particle:SetEndAlpha(0)
	particle:SetStartSize(FLAME_START_SIZE)
	particle:SetEndSize(FLAME_END_SIZE)
	particle:SetRoll(math.Rand(0, 360))
	particle:SetRollDelta(math.Rand(-2.5, 2.5))
	particle:SetAirResistance(FLAME_DRAG)
	particle:SetColor(
		Lerp(hot, FLAME_COOL.r, FLAME_HOT.r),
		Lerp(hot, FLAME_COOL.g, FLAME_HOT.g),
		Lerp(hot, FLAME_COOL.b, FLAME_HOT.b)
	)
	particle:SetCollide(false)
	particle:SetGravity(vector_origin)
end

local function AddSmoke(pos, direction, velocity)
	local em = GetEmitter(pos)
	if (!em) then return end

	local root = pos + direction * BEAM_LENGTH * SMOKE_ORIGIN
	local particle = em:Add(SMOKE_SPRITES[math.random(#SMOKE_SPRITES)], root)
	if (!particle) then return end

	particle:SetVelocity(
		direction * SMOKE_SPEED + VectorRand() * SMOKE_SPREAD + velocity * SMOKE_INHERIT
	)
	particle:SetLifeTime(0)
	particle:SetDieTime(SMOKE_LIFE * math.Rand(0.75, 1))
	particle:SetStartAlpha(SMOKE_ALPHA)
	particle:SetEndAlpha(0)
	particle:SetStartSize(SMOKE_START_SIZE)
	particle:SetEndSize(SMOKE_END_SIZE)
	particle:SetRoll(math.Rand(0, 360))
	particle:SetRollDelta(math.Rand(-0.6, 0.6))
	particle:SetAirResistance(SMOKE_DRAG)
	particle:SetColor(SMOKE_COLOR.r, SMOKE_COLOR.g, SMOKE_COLOR.b)
	particle:SetGravity(direction * -SMOKE_LIFT)
	particle:SetCollide(false)
end

local function AddGroundWind(client, trail)
	trail.washStrength = 0

	local origin = client:GetPos()
	local trace = util.TraceLine({
		start = origin,
		endpos = origin + WIND_DROP,
		filter = WindFilter,
		mask = MASK_SOLID
	})

	if (!trace.Hit) then return end
	if (WIND_SURFACE_DENY[util.GetSurfacePropName(trace.SurfaceProps)]) then return end

	local strength = 1 - trace.Fraction

	if (strength < WIND_MIN_STRENGTH) then return end

	trail.washStrength = strength
	trail.washPos:Set(trace.HitPos)
	trail.washNormal:Set(trace.HitNormal)

	local em = GetEmitter(trace.HitPos)
	if (!em) then return end

	local tint = render.GetLightColor(trace.HitPos + WIND_LIFT) * 0.5 + Vector(0.3, 0.25, 0.15)

	for i = 1, WIND_DUST do
		local yaw = math.rad(math.Rand(0, 360))
		local outward = Vector(math.cos(yaw), math.sin(yaw), 0)
		local particle = em:Add(SMOKE_SPRITES[math.random(#SMOKE_SPRITES)], trace.HitPos + WIND_LIFT)
		if (!particle) then continue end

		particle:SetVelocity(outward * WIND_SPEED * strength)
		particle:SetDieTime(math.Rand(0.5, 1))
		particle:SetAirResistance(150)
		particle:SetStartAlpha(50 * strength)
		particle:SetEndAlpha(0)
		particle:SetStartSize(-80)
		particle:SetEndSize(400)
		particle:SetColor(tint.x * 255, tint.y * 255, tint.z * 255)
		particle:SetGravity(DUST_GRAVITY)
		particle:SetCollide(false)
	end

	for i = 1, WIND_DEBRIS do
		local particle = em:Add(DEBRIS_MATERIALS[math.random(#DEBRIS_MATERIALS)], trace.HitPos + VectorRand(-10, 10))
		if (!particle) then continue end

		particle:SetVelocity(VectorRand() * 90 + DEBRIS_RISE * strength)
		particle:SetDieTime(0.25)
		particle:SetAirResistance(60)
		particle:SetStartAlpha(255)
		particle:SetEndAlpha(0)
		particle:SetStartSize(6)
		particle:SetEndSize(22)
		particle:SetRoll(math.Rand(-1, 1) * 100)
		particle:SetColor(tint.x * 130, tint.y * 100, tint.z * 60)
		particle:SetGravity(DEBRIS_GRAVITY)
		particle:SetCollide(false)
	end
end

local function LightPack(client, pos, throttle)
	local dlight = DynamicLight(LIGHT_KEY_BASE + client:EntIndex() % 64)
	if (!dlight) then return end

	dlight.Pos = pos
	dlight.r = LIGHT_COLOR.r
	dlight.g = LIGHT_COLOR.g
	dlight.b = LIGHT_COLOR.b
	dlight.Brightness = LIGHT_BRIGHTNESS * throttle
	dlight.Size = LIGHT_SIZE
	dlight.Decay = LIGHT_SIZE * 5
	dlight.DieTime = CurTime() + 0.1
end

local function NewNozzle()
	local ring = {}

	for k = 1, TRAIL_SAMPLES do
		ring[k] = {pos = Vector(), velocity = Vector(), born = 0, throttle = 0}
	end

	return {ring = ring, head = 0, count = 0}
end

local function GetTrail(client)
	local trail = trails[client]
	if (!trail) then
		trail = {
			throttle = 0,
			thrusting = false,
			kick = -1,
			nextSample = 0,
			washStrength = 0,
			washPos = Vector(),
			washNormal = Vector(0, 0, 1),
			nozzles = {}
		}

		for i = 1, #THRUSTERS do
			trail.nozzles[i] = NewNozzle()
		end

		trails[client] = trail
	end

	return trail
end

local function PushParcel(nozzle, pos, exhaust, velocity, throttle, now)
	local head = nozzle.head % TRAIL_SAMPLES + 1
	local parcel = nozzle.ring[head]

	parcel.pos:Set(pos)
	parcel.velocity:Set(exhaust)
	parcel.velocity:Mul(EXHAUST_SPEED)
	parcel.velocity:Add(velocity * EXHAUST_INHERIT)
	parcel.born = now
	parcel.throttle = throttle

	nozzle.head = head
	nozzle.count = math.min(nozzle.count + 1, TRAIL_SAMPLES)
end

local function BuildRibbon(nozzle, nozzlePos, throttle, now)
	local first = ribbon[1]

	first.pos:Set(nozzlePos)
	first.u = 0
	first.alpha = throttle

	local count = 1

	for j = 0, nozzle.count - 1 do
		local parcel = nozzle.ring[(nozzle.head - 1 - j) % TRAIL_SAMPLES + 1]
		local age = now - parcel.born

		if (age >= TRAIL_LIFE) then break end

		count = count + 1

		local sample = ribbon[count]
		local travel = (1 - math.exp(-EXHAUST_DRAG * age)) / EXHAUST_DRAG

		sample.pos:Set(parcel.velocity)
		sample.pos:Mul(travel)
		sample.pos:Add(parcel.pos)
		sample.pos.z = sample.pos.z + EXHAUST_BUOYANCY * age * age
		sample.u = age / TRAIL_LIFE
		sample.alpha = parcel.throttle
	end

	return count
end

local function Throttle(trail, thrusting, now, frameTime)
	local target = thrusting and 1 or 0
	local rate = thrusting and THROTTLE_RISE or THROTTLE_FALL

	if (thrusting and !trail.thrusting) then
		trail.kick = now
	end

	trail.thrusting = thrusting
	trail.throttle = trail.throttle + (target - trail.throttle) * (1 - math.exp(-rate * frameTime))

	if (!thrusting and trail.throttle < THROTTLE_CUT) then
		trail.throttle = 0
	end
end

local function Kick(trail, now)
	if (trail.kick < 0) then return 0 end

	return KICK_GAIN * math.exp(-(now - trail.kick) * KICK_DECAY)
end

local function DrawColumn(throttle, now)
	render.SetMaterial(BEAM_MATERIAL)
	for i = 1, #THRUSTERS do
		local slot = nozzles[i]
		local flicker = slot.flicker
		local reach = BEAM_LENGTH * flicker
		local from = slot.pos

		for step = 1, BEAM_SEGMENTS do
			local frac = step / BEAM_SEGMENTS
			local wave = now * BEAM_CURL + step * 2.1 + i * 4
			local drift = (slot.right * math.sin(wave) + slot.up * math.cos(wave * 1.3))
				* BEAM_WANDER * frac
			local to = slot.pos + slot.exhaust * reach * frac + drift

			local width = Lerp(frac, BEAM_WIDTH, BEAM_TIP_WIDTH) * flicker
			local fade = (1 - frac * 0.75) * throttle

			render.DrawBeam(
				from,
				to,
				width * BEAM_HALO_SCALE,
				0,
				1,
				ColorAlpha(BEAM_HALO_COLOR, BEAM_HALO_COLOR.a * fade)
			)
			render.DrawBeam(
				from,
				to,
				width,
				0,
				1,
				ColorAlpha(BEAM_CORE_COLOR, BEAM_CORE_COLOR.a * fade)
			)

			from = to
		end
	end
end

local function DrawGlows(throttle, viewOrigin, shaders)
	render.SetMaterial(GLOW_MATERIAL)
	for i = 1, #THRUSTERS do
		local slot = nozzles[i]
		local size = slot.flicker * throttle

		render.DrawSprite(slot.pos, GLOW_SIZE * size, GLOW_SIZE * size, ColorAlpha(GLOW_COLOR, GLOW_COLOR.a * throttle))
		render.DrawSprite(slot.pos, CORE_SIZE * size, CORE_SIZE * size, ColorAlpha(CORE_COLOR, CORE_COLOR.a * throttle))
	end

	if (!shaders) then return end

	haloScratch.intensity = throttle * HALO_INTENSITY

	for i = 1, #THRUSTERS do
		local slot = nozzles[i]
		local toEye = viewOrigin - slot.pos
		toEye:Normalize()

		ix.shader.DrawField(slot.pos + slot.exhaust * HALO_OFFSET, toEye, HALO_SIZE, "nozzle", haloScratch)
		ix.shader.haze.Add(slot.pos + slot.exhaust * NOZZLE_HAZE_REACH, NOZZLE_HAZE_RADIUS, throttle * NOZZLE_HAZE_STRENGTH)
	end
end

local function DrawWash(trail, throttle, now)
	local strength = trail.washStrength * throttle

	if (strength <= 0) then return end

	local normal = trail.washNormal
	local pos = trail.washPos + normal * WASH_LIFT
	local size = Lerp(strength, WASH_SIZE_MIN, WASH_SIZE_MAX)

	washScratch.intensity = strength
	ringScratch.intensity = strength
	ringScratch.pulse = (now * WASH_RING_RATE) % 1

	ix.shader.DrawField(pos, normal, size, "wash", washScratch)
	ix.shader.DrawField(pos, normal, size * WASH_RING_SCALE, "washring", ringScratch)
	ix.shader.haze.Add(
		trail.washPos + UP * WASH_HAZE_LIFT,
		WASH_HAZE_FLOOR + WASH_HAZE_RADIUS * strength,
		strength * WASH_HAZE_STRENGTH
	)
end

hook.Add("PostDrawTranslucentRenderables", "ixJumpPackFX", function(bDrawingDepth, _, bDrawing3DSkybox)
	if (bDrawingDepth or bDrawing3DSkybox) then return end

	local now = CurTime()
	local frame = FrameNumber()
	local simulate = frame != lastFrame
	local frameTime = FrameTime()
	local viewOrigin = EyePos()
	local shaders = ix.shader and ix.shader.IsReady()
	local clock = now % TIME_WRAP
	local emit = now >= nextJet
	local puff = now >= nextSmoke
	local blow = now >= nextWind
	local lit = false

	lastFrame = frame
	plumeScratch.time = clock
	smokeScratch.time = clock

	for _, client in ipairs(player.GetAll()) do
		local trail = trails[client]

		if (!client:Alive()) then
			trails[client] = nil
			continue
		end

		local thrusting = !client:GetNoDraw() and !client:IsDormant() and IsThrusting(client)

		if (!trail and (!thrusting or client:GetPos():DistToSqr(viewOrigin) > DRAW_DISTANCE_SQR)) then continue end

		local bone = ResolveBone(client)
		if (!bone) then
			trails[client] = nil
			continue
		end

		trail = trail or GetTrail(client)

		if (simulate) then
			Throttle(trail, thrusting, now, frameTime)
		end

		client:SetupBones()

		local matrix = client:GetBoneMatrix(bone)
		if (!matrix) then continue end

		local bonePos, boneAng = matrix:GetTranslation(), matrix:GetAngles()
		local velocity = client:GetVelocity()
		local throttle = trail.throttle
		local sample = simulate and throttle > THROTTLE_CUT and now >= trail.nextSample
		local live = false

		plumeScratch.intensity = PLUME_INTENSITY * (1 + Kick(trail, now))
		smokeScratch.intensity = SMOKE_INTENSITY

		for i = 1, #THRUSTERS do
			local thruster = THRUSTERS[i]
			local pos, ang = LocalToWorld(thruster.pos, thruster.ang, bonePos, boneAng)
			local slot = nozzles[i]

			slot.pos = pos
			slot.exhaust = ang:Forward()
			slot.right = ang:Right()
			slot.up = ang:Up()
			slot.flicker = 0.85 + 0.15 * math.sin(now * 30 + i * 2)

			local nozzle = trail.nozzles[i]

			if (sample) then
				PushParcel(nozzle, pos, slot.exhaust, velocity, throttle, now)
			end

			local count = BuildRibbon(nozzle, pos, throttle, now)
			if (count > 1) then
				live = true

				if (shaders) then
					smokeScratch.aspect = nil
					plumeScratch.aspect = nil
					ix.shader.DrawPlume(ribbon, count, PLUME_WIDTH, SMOKE_PRESET, smokeScratch)
					ix.shader.DrawPlume(ribbon, count, PLUME_WIDTH, PLUME_PRESET, plumeScratch)
				end
			end
		end

		if (throttle > 0) then
			live = true

			DrawColumn(throttle, now)

			DrawGlows(throttle, viewOrigin, shaders)

			LightPack(client, bonePos, throttle)
		end

		if (thrusting) then
			lit = true

			if (emit or puff) then
				for i = 1, #THRUSTERS do
					local slot = nozzles[i]

					if (emit) then
						AddFlame(slot.pos, slot.exhaust, velocity)
					end

					if (puff) then
						AddSmoke(slot.pos, slot.exhaust, velocity)
					end
				end
			end

			if (blow) then
				AddGroundWind(client, trail)
			end
		end

		if (shaders and throttle > 0) then
			DrawWash(trail, throttle, now)
		end

		if (sample) then
			trail.nextSample = now + SAMPLE_INTERVAL
		end

		if (!live) then
			trails[client] = nil
		end
	end

	if (emit) then
		nextJet = now + FLAME_INTERVAL
	end

	if (puff) then
		nextSmoke = now + SMOKE_INTERVAL
	end

	if (blow) then
		nextWind = now + WIND_INTERVAL
	end

	if (!lit) then
		ReleaseEmitter()
	end
end)
