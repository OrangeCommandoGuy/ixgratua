local MOVEMENT = MOVEMENT

local IMPACT_SPEED = 600
local CEILING_SPEED = 150
local RAGDOLL_TIME = 3
local COOLDOWN = 1.5

local IMPACT_SPEED_SQR = IMPACT_SPEED * IMPACT_SPEED

local LOOKAHEAD = 1.25

local WALL_NORMAL = 0.5

local HEADON = 0.5

local PROBE_HALF = 8
local TORSO_LOW, TORSO_HIGH = 0.3, 0.85
local HEAD_LOW = 0.7

local SNAP_BACK = 24

local function ProbeBox(client, low, high)
	local mins, maxs = client:GetCollisionBounds()
	local height = maxs.z - mins.z

	return Vector(-PROBE_HALF, -PROBE_HALF, mins.z + height * low),
		Vector(PROBE_HALF, PROBE_HALF, mins.z + height * high)
end

local function SnapClear(client, origin, normal)
	local mins, maxs = client:GetCollisionBounds()
	local from = origin + normal * SNAP_BACK

	local tr = util.TraceHull({
		start = from,
		endpos = origin,
		mins = mins,
		maxs = maxs,
		filter = client,
		mask = MASK_PLAYERSOLID
	})

	if (tr.StartSolid) then return end

	client:SetPos(from + (origin - from) * tr.Fraction)
end

local function IsScripted(client)
	local S = ix.movement.State

	return S(client, "mantle", "TraversalKind", 0) != 0
		or S(client, "grapple", "Anchor", vector_origin):LengthSqr() > 0
end

function MOVEMENT:Move(client, mv)
	if (!SERVER) then return end

	local velocity = mv:GetVelocity()
	local flatSqr = velocity.x * velocity.x + velocity.y * velocity.y
	local rising = velocity.z > CEILING_SPEED

	if (flatSqr < IMPACT_SPEED_SQR and !rising) then return end

	if (CurTime() < (client.ixImpactNext or 0)) then return end
	if (!client:Alive() or client:InVehicle()) then return end
	if (IsValid(client.ixRagdoll)) then return end
	if (client:GetMoveType() != MOVETYPE_WALK) then return end
	if (IsScripted(client)) then return end
	if (ix.melee and ix.melee.IsArmed and ix.melee.IsArmed(client)) then return end

	local origin = mv:GetOrigin()
	local ft = engine.TickInterval()
	local kind, speed, normal

	if (flatSqr >= IMPACT_SPEED_SQR) then
		local flat = math.sqrt(flatSqr)
		local dir = Vector(velocity.x / flat, velocity.y / flat, 0)
		local probeMins, probeMaxs = ProbeBox(client, TORSO_LOW, TORSO_HIGH)
		local tr = util.TraceHull({
			start = origin,
			endpos = origin + dir * (flat * ft * LOOKAHEAD),
			mins = probeMins,
			maxs = probeMaxs,
			filter = client,
			mask = MASK_PLAYERSOLID
		})

		if (tr.Hit and math.abs(tr.HitNormal.z) < WALL_NORMAL) then
			local face = Vector(tr.HitNormal.x, tr.HitNormal.y, 0)

			if (face:LengthSqr() > 0 and -dir:Dot(face:GetNormalized()) > HEADON) then
				kind, speed, normal = "wall", flat, tr.HitNormal
			end
		end
	end

	if (!kind and rising and !client:OnGround()) then
		local probeMins, probeMaxs = ProbeBox(client, HEAD_LOW, 1)
		local tr = util.TraceHull({
			start = origin,
			endpos = origin + Vector(0, 0, velocity.z * ft * LOOKAHEAD),
			mins = probeMins,
			maxs = probeMaxs,
			filter = client,
			mask = MASK_PLAYERSOLID
		})

		if (tr.Hit and tr.HitNormal.z < -WALL_NORMAL) then
			kind, speed, normal = "ceiling", velocity.z, tr.HitNormal
		end
	end

	if (!kind) then return end
	if (ix.movement.RunGate("PlayerCanImpactRagdoll", client, kind) == false) then return end

	client.ixImpactNext = CurTime() + COOLDOWN

	SnapClear(client, origin, normal)
	client:SetRagdolled(true, RAGDOLL_TIME)
	client:EmitSound("physics/body/body_medium_break"..math.random(2, 4)..".wav", 80, math.random(90, 105))

	hook.Run("OnPlayerImpact", client, kind, speed)
end

function MOVEMENT:PlayerSpawn(client)
	client.ixImpactNext = nil
end
