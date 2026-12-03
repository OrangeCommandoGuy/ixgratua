local MOVEMENT = MOVEMENT

MOVEMENT:NetworkVar("Float", "LandBrake")

local SOFT_FALL = 160
local HARD_FALL = 300
local MAX_BRAKE = 500
local BRAKE_DECAY = 9

local function IsOwnedElsewhere(client)
	local S = ix.movement.State

	return S(client, "dodge", "DodgeDir", vector_origin):LengthSqr() > 0
		or S(client, "slide", "Sliding", false)
		or S(client, "shuffle", "ShuffleSlideEnd", 0) > 0
		or S(client, "mantle", "TraversalKind", 0) != 0
		or S(client, "grapple", "Anchor", vector_origin):LengthSqr() > 0
end

function MOVEMENT:Move(client, mv)
	if (client:GetMoveType() != MOVETYPE_WALK) then return end

	local vel = mv:GetVelocity()

	if (!client:OnGround()) then
		local fall = -math.min(vel.z, 0)
		local armed = 0

		if (fall > SOFT_FALL) then
			armed = math.Remap(
				math.Clamp(fall, SOFT_FALL, HARD_FALL),
				SOFT_FALL,
				HARD_FALL,
				0,
				MAX_BRAKE
			)
		end

		self:PSet(client, "LandBrake", armed)

		return
	end

	local brake = self:PGet(client, "LandBrake", 0)

	if (brake <= 1) then
		if (brake != 0) then
			self:PSet(client, "LandBrake", 0)
		end

		return
	end

	if (vel.z > 0 or IsOwnedElsewhere(client)
		or ix.movement.RunGate("PlayerCanUseLandingSlow", client) == false) then
		self:PSet(client, "LandBrake", 0)

		return
	end

	local ft = FrameTime()
	local horizontal = Vector(vel.x, vel.y, 0)
	local speed = horizontal:Length()

	if (speed > 0) then
		local braked = math.max(speed - brake * ft, 0)
		horizontal = horizontal * (braked / speed)

		mv:SetVelocity(Vector(horizontal.x, horizontal.y, vel.z))
	end

	self:PSet(client, "LandBrake", ix.movement.Damp(brake, 0, BRAKE_DECAY, ft))
end

function MOVEMENT:PlayerSpawn(client)
	self:PSet(client, "LandBrake", 0)
end
