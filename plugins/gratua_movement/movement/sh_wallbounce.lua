local PLAYER = FindMetaTable("Player")
local MOVEMENT = MOVEMENT

MOVEMENT:NetworkVar("Int", "BounceCount")
MOVEMENT:NetworkVar("Float", "BounceNext")

local BOUNCE_DIST = 34
local PUSH_SPEED = 250
local TANGENT_KEEP = 0.9
local MAX_BOUNCES = 3
local COOLDOWN = 0.25

local function GetProbeDirs(client, mv)
	local dirs = {}

	local vel = mv:GetVelocity()
	local horizontal = Vector(vel.x, vel.y, 0)
	if (horizontal:Length() > 30) then
		dirs[#dirs + 1] = horizontal:GetNormalized()
	end

	local ang = mv:GetMoveAngles()
	local forward = ang:Forward()
	forward.z = 0
	forward:Normalize()

	local right = ang:Right()
	right.z = 0
	right:Normalize()

	dirs[#dirs + 1] = forward
	dirs[#dirs + 1] = right
	dirs[#dirs + 1] = -right
	dirs[#dirs + 1] = -forward

	return dirs
end

function PLAYER:FindWallBounce(mv)
	local origin = self:GetPos() + Vector(0, 0, 40)
	local bestNormal, bestFrac

	for _, dir in ipairs(GetProbeDirs(self, mv)) do
		local tr = util.TraceLine({
			start = origin,
			endpos = origin + dir * BOUNCE_DIST,
			filter = self,
			mask = MASK_SOLID_BRUSHONLY
		})

		if (tr.Hit and math.abs(tr.HitNormal.z) < 0.4 and (!bestFrac or tr.Fraction < bestFrac)) then
			bestNormal = tr.HitNormal
			bestFrac = tr.Fraction
		end
	end

	return bestNormal
end

function PLAYER:CanWallBounce(mv)
	if (ix.movement.RunGate("PlayerCanUseWallBounce", self) == false) then return false end
	if (self:OnGround() or ix.movement.State(self, "wallrun", "WallRunning", false)
		or ix.movement.State(self, "grapple", "Anchor", vector_origin):LengthSqr() > 0
		or self.ixWallJumpTime == CurTime()) then return false end
	if (CurTime() < MOVEMENT:PGet(self, "BounceNext", 0)) then return false end
	if (MOVEMENT:PGet(self, "BounceCount", 0) >= MAX_BOUNCES) then return false end

	local normal = self:FindWallBounce(mv)
	if (!normal) then return false end

	local horizontal = mv:GetVelocity()
	horizontal.z = 0

	local facing = math.abs(math.AngleDifference(
		math.NormalizeAngle((-normal):Angle().y),
		math.NormalizeAngle(mv:GetAngles().y)
	))

	if (facing < 25 and horizontal:Length() <= self:GetRunSpeed()) then return false end

	return normal
end

local translateSnd = {"A", "B", "C", "D", "E"}
function MOVEMENT:SetupMove(client, mv, cmd)
	if (!mv:KeyPressed(IN_JUMP)) then return end

	local normal = client:CanWallBounce(mv)
	if (!normal) then return end

	local vel = mv:GetVelocity()
	local horizontal = Vector(vel.x, vel.y, 0)

	local tangential = horizontal - normal * horizontal:Dot(normal)
	local push = tangential * TANGENT_KEEP + normal * PUSH_SPEED

	local bounceVel = Vector(push.x, push.y, math.max(vel.z, client:GetJumpPower() * 1.1))
	mv:SetVelocity(bounceVel)
	ix.movement.MarkJump(client)

	self:PSet(client, "BounceCount", self:PGet(client, "BounceCount", 0) + 1)
	self:PSet(client, "BounceNext", CurTime() + COOLDOWN)
	client.ixWallBounceTick = CurTime()
	client.ixWallRunNext = nil

	if (SERVER) then
		client:EmitSound(
			"gratua/bank/warframe/character/TennoVaultUpGeneric"..translateSnd[math.random(1, #translateSnd)]..".wav",
			75,
			math.random(95, 110),
			0.5,
			CHAN_BODY
		)
		client:PlayGestureAnimationEx("gmod_jump_delta", true, GESTURE_SLOT_JUMP, 1)
	end

	hook.Run("OnPlayerWallBounce", client, normal)
end

function MOVEMENT:OnPlayerHitGround(client)
	self:PSet(client, "BounceCount", 0)
	self:PSet(client, "BounceNext", 0)
end
