local PLAYER = FindMetaTable("Player")

function PLAYER:GetGroundAcceleration()
	return self.ixGroundAccel or ix.movement.ACCEL
end

function PLAYER:SetGroundAcceleration(rate)
	self.ixGroundAccel = rate
end

function PLAYER:GetGroundDeceleration()
	return self.ixGroundDecel or ix.movement.BRAKE
end

function PLAYER:SetGroundDeceleration(rate)
	self.ixGroundDecel = rate
end

local COAST_CUTOFF = 12

local DIR_FORWARD = 1.0
local DIR_DIAGONAL = 0.9
local DIR_BACK = 0.75
local DIR_STRAFE = 0.65

local TACTICAL_RAMP = 2
local TACTICAL_MUL = 1.5

local AIR_ACCEL = 150
local AIR_BRAKE = 50

local CROUCH_BRAKE = 900

local function CrouchSpeedFor(client)
	local scale = client.GetCrouchedWalkSpeed and client:GetCrouchedWalkSpeed() or 1

	return client:GetWalkSpeed() * scale
end

MOVEMENT:NetworkVar("Int", "SprintHoldTick")

MOVEMENT:NetworkVar("Int", "TacArmTick")
MOVEMENT:NetworkVar("Bool", "Tactical")

local DOUBLE_TAP = 0.25

local MIN_GAP = 0.06

local function UpdateTactical(movement, client, mv)
	local holding = mv:KeyDown(IN_SPEED) and !mv:KeyDown(IN_DUCK) and !client:Crouching()
		and mv:KeyDown(IN_FORWARD)

	if (!holding and movement:PGet(client, "Tactical", false)) then
		movement:PSet(client, "Tactical", false)
		movement:PSet(client, "SprintHoldTick", 0)
	end

	if (!mv:KeyPressed(IN_SPEED)) then return end

	local tick = ix.movement.Tick()
	local arm = movement:PGet(client, "TacArmTick", 0)

	local gap = tick - arm

	if (holding and client:OnGround() and arm > 0
		and gap >= ix.movement.TickAt(MIN_GAP) and gap <= ix.movement.TickAt(DOUBLE_TAP)) then
		movement:PSet(client, "TacArmTick", 0)
		movement:PSet(client, "Tactical", true)
		movement:PSet(client, "SprintHoldTick", tick)
	else
		movement:PSet(client, "TacArmTick", tick)
	end
end

local function GetDirectionalScale(forward, side)
	if (forward > 0) then
		return side != 0 and DIR_DIAGONAL or DIR_FORWARD
	elseif (forward < 0) then
		return DIR_BACK
	elseif (side != 0) then
		return DIR_STRAFE
	end

	return DIR_FORWARD
end

local SPRINT_DRAIN = 12
local SPRINT_MIN_SPEED = 100

local function IsSprinting(client, mv)
	return mv:KeyDown(IN_SPEED) and !mv:KeyDown(IN_DUCK) and !client:Crouching()
		and client:OnGround()
		and mv:GetVelocity():Length2D() >= SPRINT_MIN_SPEED
end

local function IsOwnedElsewhere(client)
	local S = ix.movement.State

	return S(client, "slide", "Sliding", false)
		or S(client, "shuffle", "ShuffleSlideEnd", 0) > 0
		or S(client, "dodge", "DodgeDir", vector_origin):LengthSqr() > 0
		or S(client, "downed", "Downed", false)
		or S(client, "wallrun", "WallRunning", false)
		or S(client, "grapple", "Anchor", vector_origin):LengthSqr() > 0
		or S(client, "mantle", "TraversalKind", 0) != 0
		or S(client, "jumppack", "Thrusting", false)
		or S(client, "levitation", "LevSavedVel", vector_origin):LengthSqr() > 0
end

function MOVEMENT:Move(client, mv)
	if (!client:Alive() or client:InVehicle()) then return end
	if (client:GetMoveType() != MOVETYPE_WALK) then return end

	UpdateTactical(self, client, mv)

	if (ix.movement.RunGate("PlayerCanUseMomentum", client) == false) then return end
	if (IsOwnedElsewhere(client)) then return end

	if ((ix.movement.State(client, "shuffle", "ShufNextTick", 0) - ix.movement.Tick()) > ix.movement.TickAt(0.15)) then return end

	local ft = FrameTime()
	local vel = mv:GetVelocity()
	local horizontal = Vector(vel.x, vel.y, 0)
	local currentSpeed = horizontal:Length()

	local forward = mv:GetForwardSpeed()
	local side = mv:GetSideSpeed()
	local hasInput = forward != 0 or side != 0
	local wishDir

	if (hasInput) then
		local angles = mv:GetMoveAngles()
		wishDir = angles:Forward() * forward + angles:Right() * side
		wishDir.z = 0
		wishDir:Normalize()
	end

	if (!client:OnGround()) then
		local steered = horizontal
		local turn = ix.movement.AIR_TURN

		if (hasInput and turn > 0) then
			steered = ix.movement.Steer(
				horizontal,
				wishDir,
				client:GetRunSpeed(),
				AIR_ACCEL,
				AIR_BRAKE,
				turn,
				ft
			)
		end

		steered = ix.movement.SoftCap(steered, client:GetRunSpeed(), ix.movement.AIR_DRAG, ft)
		steered = ix.movement.SoftCap(steered, ix.movement.CapFor(client), ix.movement.DRAG, ft)

		mv:SetVelocity(Vector(steered.x, steered.y, vel.z))

		return
	end

	local targetSpeed = 0
	local crouching = mv:KeyDown(IN_DUCK) or client:Crouching()

	if (hasInput) then
		local base

		if (crouching) then
			self:PSet(client, "SprintHoldTick", 0)
			base = CrouchSpeedFor(client)
		elseif (mv:KeyDown(IN_SPEED) and !ix.stamina.IsExhausted(client)) then
			local windup = 0

			if (forward > 0 and self:PGet(client, "Tactical", false)) then
				local started = self:PGet(client, "SprintHoldTick", 0)
				local held = (ix.movement.Tick() - started) * engine.TickInterval()

				windup = ix.movement.Smoothstep(held / TACTICAL_RAMP)
			end

			base = client:GetRunSpeed() * (1 + (TACTICAL_MUL - 1) * windup)
		else
			base = client:GetWalkSpeed()
		end

		targetSpeed = base * GetDirectionalScale(forward, side)
	else
		self:PSet(client, "SprintHoldTick", 0)

		if (currentSpeed < COAST_CUTOFF) then return end

		wishDir = horizontal / currentSpeed
	end

	local brake = crouching and CROUCH_BRAKE or client:GetGroundDeceleration()
	local steered = ix.movement.Steer(
		horizontal,
		wishDir,
		targetSpeed,
		client:GetGroundAcceleration(),
		brake,
		ix.movement.TURN,
		ft
	)

	local cap = crouching and CrouchSpeedFor(client) or ix.movement.CapFor(client)
	steered = ix.movement.SoftCap(steered, cap, ix.movement.DRAG, ft)

	local newSpeed = steered:Length()
	local newDir = (newSpeed > 0.01) and (steered / newSpeed) or wishDir

	mv:SetVelocity(Vector(steered.x, steered.y, vel.z))
	mv:SetMoveAngles(newDir:Angle())
	mv:SetForwardSpeed(newSpeed)
	mv:SetSideSpeed(0)
	mv:SetMaxSpeed(newSpeed)
	mv:SetMaxClientSpeed(newSpeed)
end

function MOVEMENT:OnPlayerHitGround(client)
	if (self:PGet(client, "Tactical", false)) then
		self:PSet(client, "Tactical", false)
	end

	self:PSet(client, "TacArmTick", 0)
end

function MOVEMENT:PlayerSpawn(client)
	self:PSet(client, "SprintHoldTick", 0)
	self:PSet(client, "Tactical", false)
	self:PSet(client, "TacArmTick", 0)
end

ix.stamina.AddDrain("sprint", function(client, mv)
	if (IsOwnedElsewhere(client)) then return 0 end
	if (!IsSprinting(client, mv)) then return 0 end

	return SPRINT_DRAIN
end)
