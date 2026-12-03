local MOVEMENT = MOVEMENT

local RANGE = 1600
local THROW_SPEED = 2600
local FLIGHT_MIN = 0.08
local FLIGHT_MAX = 0.55

local CONE_RINGS = 3
local CONE_POINTS = 6
local CONE_SPREAD = 0.15
local CONE_TRIES = 3

local LEDGE_NORMAL_MAX = 0.4
local LEDGE_PROBE_IN = 45
local LEDGE_PROBE_UP = 45
local LEDGE_PROBE_DOWN = 35
local LEDGE_LIP = 14

local CLIMB_SPEED = 180
local DESCEND_SPEED = 200
local CLIMB_PULL = 120
local DESCEND_PULL = 0.5
local ROPE_SLACK = 30
local ROPE_MIN = 20
local ROPE_MAX = 2000
local TETHER_BLEND = 10
local ALONG_BLEND = 12

local SWING_ACCEL = 180
local ABSORB = 0.75

local ARRIVE_LEN = 55
local ARRIVE_PUSH = 250
local ARRIVE_LIFT = 380

local GRAVITY_MUL = 0.9
local GROUND_SETTLE = 0.35
local GROUND_RELEASE_SPEED = 140
local COOLDOWN = 0.4

local CLIMB_SOUND_GAP = 0.4
local CLIMB_SOUND_MIN = 55

local WINDUP_PITCH = 100
local WINDUP_PITCH_MAX = 150
local WINDUP_RAMP = 60

local HULL_MINS = Vector(-16, -16, 0)
local HULL_MAXS = Vector(16, 16, 72)

MOVEMENT:NetworkVar("Vector", "Anchor")
MOVEMENT:NetworkVar("Vector", "Target")
MOVEMENT:NetworkVar("Float", "Tether")
MOVEMENT:NetworkVar("Float", "Rope")
MOVEMENT:NetworkVar("Int", "FireTick")
MOVEMENT:NetworkVar("Int", "LandTick")
MOVEMENT:NetworkVar("Int", "NextTick")
MOVEMENT:NetworkVar("Bool", "Latched")
MOVEMENT:NetworkVar("Float", "Bow")
MOVEMENT:NetworkVar("Int", "GroundTick")
MOVEMENT:NetworkVar("Bool", "Flown")

local SOUND_DIR = "grappling_hook/"

local THROW_SOUNDS = {
	SOUND_DIR.."throw1.wav",
	SOUND_DIR.."throw2.wav"
}

local CLIMB_SOUNDS = {
	SOUND_DIR.."climb1.wav",
	SOUND_DIR.."climb2.wav",
	SOUND_DIR.."climb3.wav",
	SOUND_DIR.."climb4.wav"
}

local QUICK_SOUND = SOUND_DIR.."quick_throw.wav"
local FLY_SOUND = SOUND_DIR.."fly_loop.wav"
local HIT_SOUND = SOUND_DIR.."rope_hit1.wav"
local DESCEND_SOUND = SOUND_DIR.."descend_loop.wav"
local WINCH_SOUND = SOUND_DIR.."spin_loop.wav"
local TENSION_SOUND = SOUND_DIR.."tension.wav"
local RETRIEVE_SOUND = SOUND_DIR.."retrieve.wav"

local function StopLoop(client, key)
	local loops = client.ixGrappleLoops
	local patch = loops and loops[key]

	if (patch) then
		patch:Stop()
		loops[key] = nil
	end
end

local function StartLoop(client, key, path, volume, pitch)
	local loops = client.ixGrappleLoops

	if (!loops) then
		loops = {}
		client.ixGrappleLoops = loops
	end

	if (loops[key]) then return loops[key] end

	local patch = CreateSound(client, path)

	if (patch) then
		patch:PlayEx(volume, pitch)
		loops[key] = patch
	end

	return patch
end

local function StopAllLoops(client)
	StopLoop(client, "fly")
	StopLoop(client, "descend")
	StopLoop(client, "winch")
end

local function SwingCenter(client, mv)
	return mv:GetOrigin() + client:GetViewOffset() * 0.5
end

local function FlightTicks(dist)
	return ix.movement.TickAt(math.Clamp(dist / THROW_SPEED, FLIGHT_MIN, FLIGHT_MAX))
end

local function ProbeAnchor(client, eye, dir)
	local tr = util.TraceLine({
		start = eye,
		endpos = eye + dir * RANGE,
		filter = client,
		mask = MASK_SOLID_BRUSHONLY
	})

	if (!tr.Hit or tr.HitSky or tr.HitPos:Distance(eye) < 1) then return nil end

	local hitPos = tr.HitPos
	local normal = tr.HitNormal

	if (!normal or math.abs(normal.z) > LEDGE_NORMAL_MAX) then return hitPos, normal, false end

	local inward = hitPos - normal * LEDGE_PROBE_IN
	local top = util.TraceLine({
		start = inward + Vector(0, 0, LEDGE_PROBE_UP),
		endpos = inward - Vector(0, 0, LEDGE_PROBE_DOWN),
		filter = client,
		mask = MASK_SOLID_BRUSHONLY
	})

	if (!top.Hit or top.StartSolid) then return hitPos, normal, false end

	return Vector(hitPos.x, hitPos.y, top.HitPos.z + LEDGE_LIP), top.HitNormal, true
end

local function ScanForAnchor(client, mv)
	local eye = mv:GetOrigin() + client:GetViewOffset()
	local angles = mv:GetAngles()
	local aim = angles:Forward()
	local anchor, normal, bLedge = ProbeAnchor(client, eye, aim)

	if (anchor) then
		local bow = ix.movement.GrappleBow(client, eye, anchor)

		if (bow) then return anchor, bow, normal, bLedge end
	end

	local right = angles:Right()
	local up = right:Cross(aim)

	right:Normalize()
	up:Normalize()

	local candidates = {}

	for ring = 1, CONE_RINGS do
		local spread = (ring / CONE_RINGS) * CONE_SPREAD

		for step = 1, CONE_POINTS do
			local theta = (step / CONE_POINTS) * math.pi * 2
			local dir = aim + right * (math.cos(theta) * spread) + up * (math.sin(theta) * spread)
			dir:Normalize()

			local found, foundNormal, foundLedge = ProbeAnchor(client, eye, dir)

			if (found) then
				candidates[#candidates + 1] = {
					pos = found,
					normal = foundNormal,
					ledge = foundLedge,
					dot = aim:Dot((found - eye):GetNormalized())
				}
			end
		end
	end

	table.sort(candidates, function(a, b) return a.dot > b.dot end)

	for i = 1, math.min(#candidates, CONE_TRIES) do
		local candidate = candidates[i]
		local bow = ix.movement.GrappleBow(client, eye, candidate.pos)

		if (bow) then return candidate.pos, bow, candidate.normal, candidate.ledge end
	end

	return nil
end

local function Aim(client, mv)
	if (SERVER) then
		if (!client.ixGrappleAiming) then
			client.ixGrappleAiming = CurTime()
		end

		local patch = StartLoop(client, "winch", WINCH_SOUND, 0.4, WINDUP_PITCH)

		if (patch) then
			patch:ChangePitch(
				math.min(
					WINDUP_PITCH + (CurTime() - client.ixGrappleAiming) * WINDUP_RAMP,
					WINDUP_PITCH_MAX
				),
				0.1
			)
		end

		return
	end

	if (!IsFirstTimePredicted()) then return end

	local target, bow, normal, bLedge = ScanForAnchor(client, mv)

	client.ixGrappleAim = target
	client.ixGrappleAimBow = bow
	client.ixGrappleAimNormal = normal
	client.ixGrappleAimLedge = bLedge
end

local function StopAim(client)
	if (SERVER) then
		if (client.ixGrappleAiming) then
			client.ixGrappleAiming = nil
			StopLoop(client, "winch")
		end

		return
	end

	client.ixGrappleAim = nil
	client.ixGrappleAimBow = nil
	client.ixGrappleAimNormal = nil
	client.ixGrappleAimLedge = nil
end

local function Fire(client, mv, target, bow)
	local tick = ix.movement.Tick()
	local landTick = tick + FlightTicks(target:Distance(SwingCenter(client, mv)))

	MOVEMENT:PSet(client, "Bow", bow)
	MOVEMENT:PSet(client, "Target", target)
	MOVEMENT:PSet(client, "FireTick", tick)
	MOVEMENT:PSet(client, "LandTick", landTick)
	MOVEMENT:PSet(client, "NextTick", tick + ix.movement.TickAt(COOLDOWN))

	if (!SERVER) then return end

	client:EmitSound(QUICK_SOUND, 80, math.random(95, 105), 0.6, CHAN_WEAPON)
	client:EmitSound(THROW_SOUNDS[math.random(#THROW_SOUNDS)], 80, math.random(95, 105), 1, CHAN_WEAPON)
	client:PlayGestureAnimationEx("range_crossbow", true, GESTURE_SLOT_ATTACK_AND_RELOAD, 1)
	StartLoop(client, "fly", FLY_SOUND, 0.5, 100)

	local interval = engine.TickInterval()

	local grappleHook = ents.Create("ix_grapple_hook")
	if (!IsValid(grappleHook)) then return end

	grappleHook:SetPos(mv:GetOrigin() + client:GetViewOffset())
	grappleHook:SetStartPos(mv:GetOrigin() + client:GetViewOffset())
	grappleHook:SetTargetPos(target)
	grappleHook:SetBow(bow)
	grappleHook:SetFireTime(tick * interval)
	grappleHook:SetLandTime(landTick * interval)
	grappleHook:SetThrower(client)
	grappleHook:Spawn()

	client.ixGrappleHook = grappleHook
end

local function Attach(client, mv)
	local target = MOVEMENT:PGet(client, "Target", vector_origin)
	local dist = target:Distance(SwingCenter(client, mv))

	MOVEMENT:PSet(client, "Anchor", target)
	MOVEMENT:PSet(client, "Target", vector_origin)
	MOVEMENT:PSet(client, "Tether", dist)
	MOVEMENT:PSet(client, "Rope", dist)

	client.ixGrappleAnchor = target

	if (!SERVER) then return end

	StopLoop(client, "fly")
	client:EmitSound(HIT_SOUND, 75, math.random(90, 110), 1, CHAN_ITEM)
end

local function Detach(client)
	local anchored = MOVEMENT:PGet(client, "Anchor", vector_origin):LengthSqr() > 0
	local flying = MOVEMENT:PGet(client, "Target", vector_origin):LengthSqr() > 0

	MOVEMENT:PSet(client, "Anchor", vector_origin)
	MOVEMENT:PSet(client, "Target", vector_origin)
	MOVEMENT:PSet(client, "Tether", 0)
	MOVEMENT:PSet(client, "Rope", 0)
	MOVEMENT:PSet(client, "FireTick", 0)
	MOVEMENT:PSet(client, "LandTick", 0)
	MOVEMENT:PSet(client, "Bow", 0)
	MOVEMENT:PSet(client, "GroundTick", 0)
	MOVEMENT:PSet(client, "Flown", false)

	client.ixGrappleAnchor = nil
	client:SetGravity(1)

	if (!SERVER) then return end

	StopAllLoops(client)
	client.ixGrappleTaut = nil
	client.ixGrappleClimbNext = nil

	if (IsValid(client.ixGrappleHook)) then
		client.ixGrappleHook:Remove()
	end

	client.ixGrappleHook = nil

	if (anchored or flying) then
		client:EmitSound(RETRIEVE_SOUND, 75, math.random(95, 105), 1, CHAN_WEAPON)
	end
end

local function ReelSounds(client, climbing, descending, dist, speed)
	if (!SERVER) then return end

	if (climbing) then
		StopLoop(client, "descend")

		if (dist > CLIMB_SOUND_MIN and CurTime() >= (client.ixGrappleClimbNext or 0)) then
			client.ixGrappleClimbNext = CurTime() + CLIMB_SOUND_GAP
			client:EmitSound(CLIMB_SOUNDS[math.random(#CLIMB_SOUNDS)], 70, math.random(95, 105), 0.6, CHAN_WEAPON)
		end

		return
	end

	if (!descending) then
		StopLoop(client, "descend")

		return
	end

	local patch = StartLoop(client, "descend", DESCEND_SOUND, 0.15, 95)

	if (patch) then
		local fraction = math.Clamp(speed / DESCEND_SPEED, 0, 1)

		patch:ChangeVolume(0.15 + fraction * 0.65, 0.1)
		patch:ChangePitch(95 + fraction * 20, 0.1)
	end
end

function MOVEMENT:Swing(client, mv, anchor, tick)
	local vel = mv:GetVelocity()
	local climbing = mv:KeyDown(IN_JUMP)

	local onGround = client:OnGround()
	local flown = self:PGet(client, "Flown", false) or !onGround
	local groundTick = self:PGet(client, "GroundTick", 0)

	if (!onGround) then
		groundTick = 0
	elseif (groundTick == 0) then
		groundTick = tick
	end

	self:PSet(client, "Flown", flown)
	self:PSet(client, "GroundTick", groundTick)

	local settled = flown and groundTick > 0 and !climbing
		and (tick - groundTick) > ix.movement.TickAt(GROUND_SETTLE)
		and Vector(vel.x, vel.y, 0):Length() < GROUND_RELEASE_SPEED

	if (!client:Alive() or client:InVehicle() or settled) then
		Detach(client)
		return
	end

	local center = SwingCenter(client, mv)
	local toAnchor = anchor - center
	local dist = toAnchor:Length()
	local dir = dist > 1 and (toAnchor / dist) or vector_up
	local dt = FrameTime()
	local descending = !climbing and mv:KeyDown(IN_DUCK)
	local ropeSpeed, alongTarget = 0, nil

	if (climbing) then
		ropeSpeed = -CLIMB_SPEED
		alongTarget = CLIMB_PULL
	elseif (descending) then
		ropeSpeed = DESCEND_SPEED
		alongTarget = -DESCEND_SPEED * DESCEND_PULL
	end

	local rope = math.Clamp(
		self:PGet(client, "Rope", dist) + ropeSpeed * dt,
		math.max(ROPE_MIN, dist - ROPE_SLACK),
		math.min(ROPE_MAX, dist + ROPE_SLACK)
	)
	local tether = ix.movement.Damp(self:PGet(client, "Tether", dist), rope, TETHER_BLEND, dt)

	self:PSet(client, "Rope", rope)
	self:PSet(client, "Tether", tether)

	ReelSounds(client, climbing, descending, dist, vel:Length())

	local angles = mv:GetMoveAngles()
	local forward = angles:Forward()
	local right = angles:Right()
	local wish = Vector(0, 0, 0)

	forward.z = 0
	right.z = 0
	forward:Normalize()
	right:Normalize()

	if (mv:KeyDown(IN_FORWARD)) then
		wish = wish + forward
	end

	if (mv:KeyDown(IN_BACK)) then
		wish = wish - forward
	end

	if (mv:KeyDown(IN_MOVERIGHT)) then
		wish = wish + right
	end

	if (mv:KeyDown(IN_MOVELEFT)) then
		wish = wish - right
	end

	if (wish:LengthSqr() > 0) then
		wish:Normalize()

		local tangent = wish - dir * wish:Dot(dir)

		if (tangent:LengthSqr() > 0) then
			tangent:Normalize()
			vel = vel + tangent * SWING_ACCEL * dt
		end
	end

	if (alongTarget) then
		local along = vel:Dot(dir)

		vel = vel + dir * (ix.movement.Damp(along, alongTarget, ALONG_BLEND, dt) - along)
	end

	if (tether <= ARRIVE_LEN) then
		local out = Vector(dir.x, dir.y, 0)

		if (out:LengthSqr() > 0) then
			out:Normalize()
		end

		mv:SetVelocity(out * ARRIVE_PUSH + Vector(0, 0, ARRIVE_LIFT))
		Detach(client)

		return
	end

	if (dist > tether) then
		local along = vel:Dot(dir)

		if (along < 0) then
			vel = vel - dir * (along * ABSORB)
		end

		if (SERVER and !client.ixGrappleTaut) then
			client.ixGrappleTaut = true
			client:EmitSound(TENSION_SOUND, 70, math.random(98, 102), 0.5, CHAN_BODY)
		end

		local origin = mv:GetOrigin()
		local goal = origin + (anchor - dir * tether - center)
		local tr = util.TraceHull({
			start = origin,
			endpos = goal,
			mins = HULL_MINS,
			maxs = HULL_MAXS,
			filter = client,
			mask = MASK_SOLID_BRUSHONLY
		})

		mv:SetOrigin(tr.Hit and tr.HitPos or goal)
	elseif (SERVER) then
		client.ixGrappleTaut = nil
	end

	mv:SetVelocity(vel)
	client:SetGravity(GRAVITY_MUL)
end

function MOVEMENT:SetupMove(client, mv, cmd)
	local anchor = self:PGet(client, "Anchor", vector_origin)
	local target = self:PGet(client, "Target", vector_origin)
	local tethered = anchor:LengthSqr() > 0
	local flying = target:LengthSqr() > 0
	local tick = ix.movement.Tick()

	if (tethered or flying) then
		StopAim(client)

		if (mv:KeyPressed(IN_GRENADE2)) then
			Detach(client)
			self:PSet(client, "Latched", true)

			return
		end

		if (flying) then
			if (tick >= self:PGet(client, "LandTick", 0)) then
				Attach(client, mv)
			end

			return
		end

		self:Swing(client, mv, anchor, tick)

		return
	end

	if (self:PGet(client, "Latched", false)) then
		StopAim(client)

		if (!mv:KeyDown(IN_GRENADE2)) then
			self:PSet(client, "Latched", false)
		end

		return
	end

	if (mv:KeyDown(IN_GRENADE2)) then
		Aim(client, mv)

		return
	end

	local released = mv:KeyReleased(IN_GRENADE2)

	StopAim(client)

	if (!released) then return end
	if (tick < self:PGet(client, "NextTick", 0)) then return end
	if (ix.movement.RunGate("PlayerCanUseGrapple", client) == false) then return end

	local found, bow = ScanForAnchor(client, mv)

	if (found) then
		Fire(client, mv, found, bow)
	end
end

function MOVEMENT:PlayerSpawn(client)
	Detach(client)
	StopAim(client)
	self:PSet(client, "NextTick", 0)
	self:PSet(client, "Latched", false)
end

function MOVEMENT:CreateMove(client, cmd)
	local active = ix.movement.State(client, "grapple", "Anchor", vector_origin):LengthSqr() > 0
		or ix.movement.State(client, "grapple", "Target", vector_origin):LengthSqr() > 0

	if (ix.gratua.IsInputBlocked() and !active) then return end

	if (input.IsKeyDown(ix.movement.GrappleKey())) then
		cmd:SetButtons(bit.bor(cmd:GetButtons(), IN_GRENADE2))
	end
end
