local CLIMB_POWER = 360
local CLIMB_CAP = 500
local CLIMB_KEEP = 0.75
local COOLDOWN = 3
local REACH = 35

MOVEMENT:NetworkVar("Float", "WallClimbNext")

MOVEMENT:NetworkVar("Float", "ClimbTime")

local function GetWallClimbData(client, forward, range)
	if (client:GetMoveType() == MOVETYPE_NOCLIP or client:GetMoveType() == MOVETYPE_LADDER or client:WaterLevel() >= 2) then
		return false
	end

	local plyPos = client:GetPos()
	local _, standMaxs = client:GetHull()
	local targetHeight = standMaxs.z

	local groundTr = util.TraceLine({
		start = plyPos + Vector(0, 0, 5),
		endpos = plyPos - Vector(0, 0, 30),
		filter = client,
		mask = MASK_SOLID_BRUSHONLY
	})

	if (!client:IsOnGround() and !groundTr.Hit) then return false end

	local headroom = util.TraceHull({
		start = plyPos,
		endpos = plyPos + Vector(0, 0, targetHeight),
		mins = Vector(-16, -16, 0),
		maxs = Vector(16, 16, targetHeight),
		filter = client,
		mask = MASK_PLAYERSOLID
	})

	if (headroom.Hit) then return false end

	local wall = util.TraceHull({
		start = plyPos + Vector(0, 0, 90),
		endpos = plyPos + Vector(0, 0, 90) + forward * range,
		mins = Vector(-12, -12, 0),
		maxs = Vector(12, 12, 5),
		filter = client,
		mask = MASK_SOLID_BRUSHONLY
	})

	if (!wall.Hit or wall.HitSky or !wall.Entity:IsWorld()) then return false end

	local tall = util.TraceHull({
		start = plyPos + Vector(0, 0, 140),
		endpos = plyPos + Vector(0, 0, 140) + forward * (range + 10),
		mins = Vector(-16, -16, 0),
		maxs = Vector(16, 16, targetHeight),
		filter = client,
		mask = MASK_PLAYERSOLID
	})

	if (tall.Hit) then return false end

	return true, wall.HitPos, wall.HitNormal
end

function MOVEMENT:Move(client, mv)
	if (ix.movement.RunGate("CanUseClimb", client) == false) then return end
	if (client:IsOnGround() or client:Crouching() or mv:KeyDown(IN_DUCK)) then return end
	local S = ix.movement.State
	if (S(client, "mantle", "TraversalKind", 0) != 0 or S(client, "slide", "Sliding", false)
		or S(client, "wallrun", "WallRunning", false)
		or S(client, "grapple", "Anchor", vector_origin):LengthSqr() > 0
		or S(client, "dodge", "DodgeDir", vector_origin):LengthSqr() > 0) then return end
	if (!mv:KeyDown(IN_JUMP)) then return end
	if (CurTime() < self:PGet(client, "WallClimbNext", 0)) then return end

	local forward = mv:GetMoveAngles():Forward()
	forward.z = 0
	forward:Normalize()

	local ok, _, wallNormal = GetWallClimbData(client, forward, REACH)
	if (!ok) then return end

	local gravityScale = math.max(1, (cvars.Number("sv_gravity", 600) * (client:GetGravity() or 1)) / 600)
	local power = math.min(CLIMB_POWER * math.sqrt(gravityScale), CLIMB_CAP)

	local vel = mv:GetVelocity()
	mv:SetOrigin(mv:GetOrigin() + wallNormal * 2)

	local climbVel = Vector(vel.x * CLIMB_KEEP, vel.y * CLIMB_KEEP, math.max(vel.z, power))
	mv:SetVelocity(climbVel)

	self:PSet(client, "WallClimbNext", CurTime() + COOLDOWN)
	self:PSet(client, "ClimbTime", CurTime())

	if (SERVER) then
		client:EmitSound("bo3iii_movements_sounds_package/wall_start.wav", 75, math.random(95, 110), 0.6)
	end
end

function MOVEMENT:OnPlayerHitGround(client)
	self:PSet(client, "WallClimbNext", 0)
	self:PSet(client, "ClimbTime", 0)
end

function MOVEMENT:PlayerSpawn(client)
	self:PSet(client, "WallClimbNext", 0)
	self:PSet(client, "ClimbTime", 0)
end
