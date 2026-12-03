local JUMP_ADD = 260
local JUMP_FLOOR = 500
local JUMP_RETAIN = 0.55
local JUMP_LIFT = 250

MOVEMENT:NetworkVar("Int", "DJSpentTick")

local function CanClimb(client, mv)
	local ang = mv:GetMoveAngles()
	local forward = ang:Forward()
	forward.z = 0
	forward:Normalize()

	local trace = util.TraceHull({
		start = mv:GetOrigin(),
		endpos = mv:GetOrigin() + forward * 16,
		mins = client:OBBMins(),
		maxs = client:OBBMaxs(),
		filter = client,
		mask = MASK_SOLID_BRUSHONLY
	})

	if (trace.Hit) then
		local eye_y = math.NormalizeAngle(ang.y)
		local wall_facing_y = math.NormalizeAngle((-trace.HitNormal):Angle().y)

		if (math.abs(math.AngleDifference(wall_facing_y, eye_y)) > 15) then
			return
		end

		return true
	end
end

function MOVEMENT:Move(client, mv)
	if (ix.movement.RunGate("PlayerCanUseDoubleJump", client) == false) then
		return
	end

	if (ix.movement.State(client, "mantle", "TraversalKind", 0) != 0) then return end
	if (ix.movement.State(client, "grapple", "Anchor", vector_origin):LengthSqr() > 0) then return end

	if (self:PGet(client, "DJSpentTick", 0) > 0) then return end

	local lastGround = self:PGetEx(client, "LastGroundTick", "jumpassist", 0)

	local bWallrun = self:PGetEx(client, "WallRunning", "wallrun", false)
	if (!bWallrun
		and !client:IsOnGround() and mv:KeyPressed(IN_JUMP) and !CanClimb(client, mv)
		and !(client.CanWallBounce and client:CanWallBounce(mv))
		and client.ixWallBounceTick != CurTime()
		and !(lastGround > 0 and (ix.movement.Tick() - lastGround) < ix.movement.TickAt(0.12))) then
		self:PSet(client, "DJSpentTick", ix.movement.Tick())

		local ang = mv:GetMoveAngles()
		local forward = ang:Forward()
		local right = ang:Right()
		forward.z = 0
		right.z = 0
		forward:Normalize()
		right:Normalize()
		local direction = Vector(0, 0, 0)

		local shuffleSequence = "wos_bs_shared_b_shuffle_"

		if (mv:KeyDown(IN_FORWARD)) then
			shuffleSequence = shuffleSequence.."forward"
			direction = direction + forward
		end

		if (mv:KeyDown(IN_BACK)) then
			shuffleSequence = shuffleSequence.."back"
			direction = direction - forward
		end

		if (mv:KeyDown(IN_MOVELEFT)) then
			shuffleSequence = shuffleSequence.."left"
			direction = direction - right
		end

		if (mv:KeyDown(IN_MOVERIGHT)) then
			shuffleSequence = shuffleSequence.."right"
			direction = direction + right
		end

		direction:Normalize()

		if (SERVER) then
			client:PlayGestureAnimationEx("gmod_jump_delta", true, GESTURE_SLOT_JUMP, 1)
			client:PlayGestureAnimationEx(shuffleSequence, true, GESTURE_SLOT_VCD, 0.5)
			client:AddGestureWeightTween(0, GESTURE_SLOT_VCD, 0.6, "inOutQuad")
			client:EmitSound("roach/er/asn/c501004101.mp3")
		end

		local vel = mv:GetVelocity()
		local horizontal = Vector(vel.x, vel.y, 0)

		if (direction:LengthSqr() < 0.001) then
			direction = (horizontal:LengthSqr() > 1) and horizontal:GetNormalized() or forward
		end

		local boosted = ix.movement.Impulse(horizontal, direction, JUMP_ADD, JUMP_FLOOR, JUMP_RETAIN)

		mv:SetVelocity(Vector(boosted.x, boosted.y, math.max(vel.z, JUMP_LIFT)))
		ix.movement.MarkJump(client)
	end
end

function MOVEMENT:OnPlayerHitGround(client, inWater, onFloater, speed)
	self:PSet(client, "DJSpentTick", 0)
end

function MOVEMENT:PlayerSpawn(client)
	self:PSet(client, "DJSpentTick", 0)
end
