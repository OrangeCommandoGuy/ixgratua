local MOVEMENT = MOVEMENT

local THRUST_TIME = 3
local COOLDOWN = 0.75
local CLIMB_SPEED = 230
local CLIMB_ACCEL = 1500
local UP_CAP = 350
local REDIRECT_RATE = 7
local MIN_REDIRECT_SPEED = 320

MOVEMENT:NetworkVar("Float", "ThrustFuel")
MOVEMENT:NetworkVar("Float", "ThrustSession")
MOVEMENT:NetworkVar("Int", "ThrustWindowFor")
MOVEMENT:NetworkVar("Bool", "Thrusting")
MOVEMENT:NetworkVar("Float", "ThrustNext")
MOVEMENT:NetworkVar("Int", "ThrustArmTick")
MOVEMENT:NetworkVar("Bool", "HasPack")

function MOVEMENT:IsPackEquipped(client)
	return self:PGet(client, "HasPack", false) == true
end

function MOVEMENT:SetPackEquipped(client, bEquipped)
	if (!SERVER) then return end

	self:PSet(client, "HasPack", bEquipped == true)
end

local function ThrustRemaining(client)
	if (MOVEMENT:PGet(client, "ThrustWindowFor", 0) == 0) then return 0 end

	local fuel = MOVEMENT:PGet(client, "ThrustFuel", THRUST_TIME)
	local session = MOVEMENT:PGet(client, "ThrustSession", 0)
	if (session > 0) then
		fuel = fuel - (CurTime() - session)
	end

	return math.max(0, fuel)
end

MOVEMENT.thrustTime = THRUST_TIME

function MOVEMENT:GetThrustRemaining(client)
	return ThrustRemaining(client)
end

local function GravityScale(client)
	local total = cvars.Number("sv_gravity", 600) * (client:GetGravity() or 1)

	return math.max(1, total / 600)
end

local SOUND_DIR = "everfall/equipment/jumppack/"

local START_SOUNDS = {
	SOUND_DIR.."thrustsecondary/sw02_gadgets_jetpack_jumpcop_thrust_secondary_var_01.mp3",
	SOUND_DIR.."thrustsecondary/sw02_gadgets_jetpack_jumpcop_thrust_secondary_var_02.mp3",
	SOUND_DIR.."thrustsecondary/sw02_gadgets_jetpack_jumpcop_thrust_secondary_var_03.mp3"
}

local LOOP_SOUND = SOUND_DIR.."sw02_gadgets_jetpack_jumpcop_gliding_loop_01.mp3"
local STOP_SOUND = SOUND_DIR.."sw02_gadgets_jetpack_boba_fett_landingsweetener_var_01.mp3"
local EMPTY_SOUND = SOUND_DIR.."sw02_gadgets_jetpack_jumpcop_outoffuel_01.mp3"

local function StopLoopSound(client)
	local patch = client.ixThrustLoop

	if (patch) then
		patch:Stop()
		client.ixThrustLoop = nil
	end
end

local function StartThrustSound(client)
	if (!SERVER) then return end

	client:EmitSound(START_SOUNDS[math.random(#START_SOUNDS)], 75, 100, 1, CHAN_AUTO)

	if (client.ixThrustLoop) then return end

	local patch = CreateSound(client, LOOP_SOUND)

	if (patch) then
		patch:Play()
		client.ixThrustLoop = patch
	end
end

local function StopThrust(client)
	local session = MOVEMENT:PGet(client, "ThrustSession", 0)
	if (session > 0) then
		MOVEMENT:PSet(
			client,
			"ThrustFuel",
			math.max(0, MOVEMENT:PGet(client, "ThrustFuel", THRUST_TIME) - (CurTime() - session))
		)
		MOVEMENT:PSet(client, "ThrustSession", 0)
	end

	if (SERVER) then
		StopLoopSound(client)
	end

	if (!MOVEMENT:PGet(client, "Thrusting", false)) then
		client.ixThrusting = false

		return
	end

	client.ixThrusting = false
	MOVEMENT:PSet(client, "Thrusting", false)
	MOVEMENT:PSet(client, "ThrustNext", CurTime() + COOLDOWN)

	if (!SERVER) then return end

	client:EmitSound(STOP_SOUND, 75, 100, 0.5, CHAN_AUTO)
end

local function ApplyThrust(client, mv)
	local startedNow = !MOVEMENT:PGet(client, "Thrusting", false)
	client.ixThrusting = true
	MOVEMENT:PSet(client, "Thrusting", true)

	if (MOVEMENT:PGet(client, "ThrustSession", 0) <= 0) then
		MOVEMENT:PSet(client, "ThrustSession", CurTime())
	end

	local vel = mv:GetVelocity()
	local horizontal = Vector(vel.x, vel.y, 0)
	local speed = horizontal:Length()
	local gravityScale = GravityScale(client)

	local climbTarget = CLIMB_SPEED * math.sqrt(gravityScale)
	if (vel.z < climbTarget) then
		vel.z = math.min(vel.z + CLIMB_ACCEL * engine.TickInterval(), climbTarget)
	end

	vel.z = math.min(vel.z, UP_CAP)

	local fwd = mv:GetForwardSpeed()
	local side = mv:GetSideSpeed()

	if (math.abs(fwd) > 10 or math.abs(side) > 10) then
		local ang = mv:GetMoveAngles()
		local forward = ang:Forward()
		local right = ang:Right()
		forward.z = 0
		right.z = 0
		forward:Normalize()
		right:Normalize()

		local targetDir = (forward * (fwd / 400)) + (right * (side / 400))
		targetDir:Normalize()

		local redirected = ix.movement.DampVector(
			horizontal,
			targetDir * math.max(speed, MIN_REDIRECT_SPEED),
			REDIRECT_RATE,
			FrameTime()
		)
		vel.x = redirected.x
		vel.y = redirected.y
	end

	mv:SetVelocity(vel)

	if (!SERVER) then return end

	if (startedNow) then
		StartThrustSound(client)
		client:PlayGestureAnimationEx("gmod_jump_delta", true, GESTURE_SLOT_JUMP, 1)
	end
end

function MOVEMENT:Move(client, mv)
	if (!self:IsPackEquipped(client)) then
		self:PSet(client, "ThrustArmTick", 0)
		StopThrust(client)
		return
	end

	if (ix.movement.RunGate("PlayerCanUseThrust", client) == false) then
		StopThrust(client)
		return
	end

	if (ix.movement.State(client, "mantle", "TraversalKind", 0) != 0) then
		StopThrust(client)
		return
	end

	local mt = client:GetMoveType()

	if (mt == MOVETYPE_LADDER or mt == MOVETYPE_NOCLIP or client:WaterLevel() >= 2) then
		self:PSet(client, "ThrustArmTick", 0)
		StopThrust(client)
		return
	end

	if (client:OnGround()) then
		self:PSet(client, "ThrustArmTick", 0)
		self:PSet(client, "ThrustWindowFor", 0)
		StopThrust(client)

		MOVEMENT:PSet(client, "ThrustNext", 0)

		return
	end

	if (ix.movement.State(client, "wallrun", "WallRunning", false)
		or ix.movement.State(client, "grapple", "Anchor", vector_origin):LengthSqr() > 0) then
		self:PSet(client, "ThrustArmTick", 0)
		StopThrust(client)
		return
	end

	local windowFor = self:PGet(client, "ThrustWindowFor", 0)

	if (windowFor == 0) then
		if (!mv:KeyPressed(IN_JUMP)) then
			StopThrust(client)
			return
		end

		windowFor = ix.movement.Tick()

		self:PSet(client, "ThrustWindowFor", windowFor)
		self:PSet(client, "ThrustArmTick", windowFor)
		self:PSet(client, "ThrustFuel", THRUST_TIME)
		self:PSet(client, "ThrustSession", 0)
	end

	if (ix.movement.Tick() <= windowFor) then
		StopThrust(client)
		return
	end

	if (self:PGet(client, "ThrustArmTick", 0) == 0 and !mv:KeyDown(IN_JUMP)) then
		self:PSet(client, "ThrustArmTick", ix.movement.Tick())
	end

	local sustaining = MOVEMENT:PGet(client, "Thrusting", false)

	local armTick = self:PGet(client, "ThrustArmTick", 0)

	if (armTick > 0 and ix.movement.Tick() > armTick
		and mv:KeyDown(IN_JUMP) and ThrustRemaining(client) > 0
		and (sustaining or CurTime() >= MOVEMENT:PGet(client, "ThrustNext", 0))) then
		ApplyThrust(client, mv)
	else
		local ranDry = MOVEMENT:PGet(client, "Thrusting", false) and ThrustRemaining(client) <= 0
		StopThrust(client)

		if (SERVER and ranDry and IsFirstTimePredicted()) then
			client:EmitSound(EMPTY_SOUND, 80, 100, 1, CHAN_AUTO)
		end
	end
end

function MOVEMENT:OnPlayerHitGround(client)
	self:PSet(client, "ThrustArmTick", 0)
	self:PSet(client, "ThrustWindowFor", 0)
	self:PSet(client, "ThrustSession", 0)
	StopThrust(client)
	self:PSet(client, "ThrustNext", 0)
end

function MOVEMENT:PlayerSpawn(client)
	client.ixThrusting = false
	self:PSet(client, "ThrustArmTick", 0)
	self:PSet(client, "ThrustSession", 0)
	self:PSet(client, "ThrustFuel", THRUST_TIME)
	self:PSet(client, "ThrustWindowFor", 0)
	self:PSet(client, "Thrusting", false)
	self:PSet(client, "ThrustNext", 0)

	if (SERVER) then
		StopLoopSound(client)
	end
end
