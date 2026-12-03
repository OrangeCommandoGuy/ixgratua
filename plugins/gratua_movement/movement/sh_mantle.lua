local PLAYER = FindMetaTable("Player")
local MOVEMENT = MOVEMENT

local TRAVERSAL_VAULT, TRAVERSAL_MANTLE = 1, 2
local SIDES = {forward = 0, back = 1, left = 2, right = 3}

MOVEMENT:NetworkVar("Int", "TraversalKind")
MOVEMENT:NetworkVar("Vector", "TravStart")
MOVEMENT:NetworkVar("Vector", "TravEnd")
MOVEMENT:NetworkVar("Float", "TravTime")
MOVEMENT:NetworkVar("Int", "TravDurMs")

MOVEMENT:NetworkVar("Float", "TravNext")

MOVEMENT:NetworkVar("Int", "TravSide")
MOVEMENT:NetworkVar("Bool", "TravSprint")

local TRAVERSAL_RANGE = 35
local COOLDOWN = 0.5
local MAX_ENTRY_SPEED = 350

local RISE_END = 0.3
local DESC_START = 0.85
local PULL_BACK = 8

local vaultSounds = {
	"black_ops_3/fly/traversals/high_trav.wav",
	"black_ops_3/fly/traversals/low_trav_one_hand.wav",
	"black_ops_3/fly/traversals/low_trav_over_no_hands.wav",
	"black_ops_3/fly/traversals/low_trav_over_sideways_left.wav",
	"black_ops_3/fly/traversals/low_trav_over_sideways_right.wav",
	"black_ops_3/fly/traversals/mid_trav_two_hands.wav"
}

local function ProbeFilter(client)
	return player.GetAll()
end

local function GetVaultData(client, plyPos, forward, range, extendedReach)
	if (client:GetMoveType() == MOVETYPE_NOCLIP or client:GetMoveType() == MOVETYPE_LADDER or client:WaterLevel() >= 2) then
		return false
	end
	local _, standMaxs = client:GetHull()
	local targetHeight = standMaxs.z
	local filter = ProbeFilter(client)

	local waist = util.TraceHull({
		start = plyPos + Vector(0, 0, 2),
		endpos = plyPos + Vector(0, 0, 2) + forward * range,
		mins = Vector(-4, -4, 0),
		maxs = Vector(4, 4, targetHeight),
		filter = filter,
		mask = MASK_PLAYERSOLID
	})

	if (!waist.Hit or waist.HitSky) then return false end

	local ent = waist.Entity
	if (IsValid(ent)) then
		local mt = ent:GetMoveType()

		if (mt == MOVETYPE_FLY or mt == MOVETYPE_FLYGRAVITY
			or ent:GetCollisionGroup() == COLLISION_GROUP_DEBRIS) then
			return false
		end

		if (ent.IsPlayerHolding and ent:IsPlayerHolding()) then return false end
	end

	local wallDir = -waist.HitNormal

	local headroom = util.TraceHull({
		start = plyPos,
		endpos = plyPos + Vector(0, 0, targetHeight),
		mins = Vector(-16, -16, 0),
		maxs = Vector(16, 16, 15),
		filter = filter,
		mask = MASK_PLAYERSOLID
	})

	if (headroom.Hit) then return false end

	local top = util.TraceHull({
		start = waist.HitPos + wallDir * 12 + Vector(0, 0, 45),
		endpos = waist.HitPos + wallDir * 12 - Vector(0, 0, 45),
		mins = Vector(-16, -16, 0),
		maxs = Vector(16, 16, 2),
		filter = filter,
		mask = MASK_PLAYERSOLID
	})

	if (!top.Hit or top.HitNormal.z < 0.75) then return false end

	local gateway = util.TraceHull({
		start = top.HitPos + Vector(0, 0, 20),
		endpos = top.HitPos + Vector(0, 0, 20),
		mins = Vector(-16, -16, 0),
		maxs = Vector(16, 16, 40),
		filter = filter,
		mask = MASK_PLAYERSOLID
	})

	if (gateway.Hit) then return false end

	local reach = extendedReach and 52 or 26

	local landingTarget = top.HitPos + forward * reach + Vector(0, 0, -20)

	local clearance = util.TraceHull({
		start = landingTarget,
		endpos = landingTarget,
		mins = Vector(-17, -17, 0),
		maxs = Vector(17, 17, targetHeight),
		filter = filter,
		mask = MASK_PLAYERSOLID
	})

	if (clearance.Hit) then return false end

	local thickness = util.TraceHull({
		start = top.HitPos + wallDir * 14,
		endpos = top.HitPos + wallDir * 14,
		mins = Vector(-5, -5, -20),
		maxs = Vector(5, 5, 20),
		filter = filter
	})

	if (thickness.Hit) then return false end

	local heightDiff = top.HitPos.z - plyPos.z
	if (heightDiff < 25 or heightDiff > 45) then return false end

	return true, landingTarget
end

local function GetMantleData(client, plyPos, forward, range)
	if (client:GetMoveType() == MOVETYPE_NOCLIP or client:GetMoveType() == MOVETYPE_LADDER or client:WaterLevel() >= 2) then
		return false
	end

	local onGround = client:IsOnGround()
	local _, standMaxs = client:GetHull()
	local targetHeight = standMaxs.z
	local filter = ProbeFilter(client)

	local groundTr = util.TraceLine({
		start = plyPos + Vector(0, 0, 2),
		endpos = plyPos - Vector(0, 0, 35),
		filter = filter
	})

	local shoulder = util.TraceHull({
		start = plyPos + Vector(0, 0, 2),
		endpos = plyPos + Vector(0, 0, 2) + forward * range,
		mins = Vector(-4, -4, 0),
		maxs = Vector(4, 4, targetHeight),
		filter = filter,
		mask = MASK_PLAYERSOLID
	})

	if (!shoulder.Hit or shoulder.HitSky) then return false end

	local ent = shoulder.Entity
	if (IsValid(ent)) then
		local mt = ent:GetMoveType()

		if (mt == MOVETYPE_FLY or mt == MOVETYPE_FLYGRAVITY
			or ent:GetCollisionGroup() == COLLISION_GROUP_DEBRIS) then
			return false
		end

		if (ent.IsPlayerHolding and ent:IsPlayerHolding()) then return false end
	end

	local wallDir = -shoulder.HitNormal

	local headroom = util.TraceHull({
		start = plyPos,
		endpos = plyPos + Vector(0, 0, targetHeight),
		mins = Vector(-16, -16, 0),
		maxs = Vector(16, 16, 30),
		filter = filter,
		mask = MASK_PLAYERSOLID
	})

	if (headroom.Hit) then return false end

	local top = util.TraceHull({
		start = shoulder.HitPos + wallDir * 16 + Vector(0, 0, 60),
		endpos = shoulder.HitPos + wallDir * 16 - Vector(0, 0, 60),
		mins = Vector(-16, -16, 0),
		maxs = Vector(16, 16, 2),
		filter = filter,
		mask = MASK_PLAYERSOLID
	})

	if (!top.Hit or top.HitNormal.z < 0.95) then return false end

	local mantleTarget = top.HitPos + Vector(0, 0, 2)

	local clearance = util.TraceHull({
		start = mantleTarget,
		endpos = mantleTarget,
		mins = Vector(-17, -17, 0),
		maxs = Vector(17, 17, targetHeight),
		filter = filter,
		mask = MASK_PLAYERSOLID
	})

	if (clearance.Hit) then return false end

	local tooHighToVault = !onGround and !groundTr.Hit
	if (!tooHighToVault) then
		local thickness = util.TraceHull({
			start = top.HitPos + wallDir * 21,
			endpos = top.HitPos + wallDir * 21,
			mins = Vector(-5, -5, -5),
			maxs = Vector(5, 5, 5),
			filter = filter
		})

		if (!thickness.Hit) then return false end
	end

	local heightDiff = top.HitPos.z - plyPos.z
	if (heightDiff < 30 or heightDiff > 60) then return false end

	return true, mantleTarget
end

local function StartTraversal(client, kind, startPos, endPos, side, duration, sprinting)
	MOVEMENT:PSet(client, "TraversalKind", kind == "vault" and TRAVERSAL_VAULT or TRAVERSAL_MANTLE)
	MOVEMENT:PSet(client, "TravStart", startPos)
	MOVEMENT:PSet(client, "TravEnd", endPos)
	MOVEMENT:PSet(client, "TravTime", CurTime())
	MOVEMENT:PSet(client, "TravDurMs", math.Round(duration * 1000))
	MOVEMENT:PSet(client, "TravSide", SIDES[side] or 0)
	MOVEMENT:PSet(client, "TravSprint", sprinting == true)

	client.ixTraversal = kind
	client.ixTraversalTime = CurTime()
	client.ixTraversalSide = side
	client.ixTraversalDuration = duration

	client.ixTraversalOldSolid = client:GetSolidFlags()
	client:SetSolidFlags(FSOLID_NOT_SOLID)

	if (!SERVER) then return end

	local closeToGround = util.TraceLine({
		start = client:GetPos() + Vector(0, 0, 2),
		endpos = client:GetPos() - Vector(0, 0, 30),
		filter = client,
		mask = MASK_PLAYERSOLID
	}).Hit

	if (kind == "vault") then
		client:EmitSound(vaultSounds[math.random(#vaultSounds)], 75, math.random(90, 110))
	else
		client:EmitSound(
			closeToGround and "black_ops_3/fly/traversals/low_trav_no_hands.wav"
			or "black_ops_3/fly/traversals/mid_trav_one_hand.wav",
			75,
			math.random(90, 110)
		)
	end
end

local function StopTraversal(client)
	client.ixTraversal = nil
	MOVEMENT:PSet(client, "TraversalKind", 0)
	MOVEMENT:PSet(client, "TravNext", CurTime() + COOLDOWN)

	client:SetSolidFlags(client.ixTraversalOldSolid or FSOLID_NOT_STANDABLE)
	client.ixTraversalOldSolid = nil
end

local function TraversalPath(progress, startPos, endPos, arcHeight)
	local peak = math.max(startPos.z, endPos.z) + arcHeight
	local along = ix.movement.Smoothstep(ix.movement.Smoothstep(progress))
	local z

	if (progress < RISE_END) then
		z = Lerp(math.sin((progress / RISE_END) * math.pi * 0.5), startPos.z, peak)
	elseif (progress < DESC_START) then
		z = peak
	else
		z = Lerp(ix.movement.Smoothstep((progress - DESC_START) / (1 - DESC_START)), peak, endPos.z)
	end

	local pos = Vector(Lerp(along, startPos.x, endPos.x), Lerp(along, startPos.y, endPos.y), z)

	if (progress < RISE_END) then
		local dir = Vector(endPos.x - startPos.x, endPos.y - startPos.y, 0)

		if (dir:LengthSqr() > 0) then
			dir:Normalize()
			pos = pos - dir * (PULL_BACK * math.sin((progress / RISE_END) * math.pi))
		end
	end

	return pos
end

local function SweepTo(client, mv, target)
	local mins, maxs = client:GetHull()
	local tr = util.TraceHull({
		start = mv:GetOrigin(),
		endpos = target,
		mins = mins,
		maxs = maxs,
		filter = client,
		mask = MASK_SOLID_BRUSHONLY
	})

	mv:SetOrigin(tr.Hit and tr.HitPos or target)

	return !tr.Hit
end

function MOVEMENT:Move(client, mv)
	local ang = mv:GetMoveAngles()
	local forward = ang:Forward()
	local right = ang:Right()
	forward.z = 0
	right.z = 0
	forward:Normalize()
	right:Normalize()

	local checkDir, side = forward, "forward"

	local hasDirection = true

	if (mv:KeyDown(IN_FORWARD)) then
	elseif (mv:KeyDown(IN_BACK)) then
		checkDir, side = -forward, "back"
	elseif (mv:KeyDown(IN_MOVELEFT)) then
		checkDir, side = -right, "left"
	elseif (mv:KeyDown(IN_MOVERIGHT)) then
		checkDir, side = right, "right"
	else
		hasDirection = false
	end

	local kind = self:PGet(client, "TraversalKind", 0)
	if (kind > 0) then
		mv:SetButtons(bit.band(mv:GetButtons(), bit.bnot(bit.bor(IN_JUMP, IN_DUCK))))
		mv:SetForwardSpeed(0)
		mv:SetSideSpeed(0)
		mv:SetUpSpeed(0)

		local startPos = self:PGet(client, "TravStart", vector_origin)
		local endPos = self:PGet(client, "TravEnd", vector_origin)
		local sTime = self:PGet(client, "TravTime", 0)
		local duration = self:PGet(client, "TravDurMs", 500) / 1000

		if (sTime == 0) then return end

		local progress = math.Clamp((CurTime() - sTime) / duration, 0, 1)

		if (progress < 1) then
			local arcHeight = (kind == TRAVERSAL_VAULT) and 30 or 15

			SweepTo(client, mv, TraversalPath(progress, startPos, endPos, arcHeight))
			mv:SetVelocity(vector_origin)
		else
			local exitVel = vector_origin
			if (kind == TRAVERSAL_VAULT) then
				exitVel = (endPos - startPos) / duration + Vector(0, 0, -170)
			end

			if (!SweepTo(client, mv, endPos)) then
				local held = mv:GetOrigin()

				SweepTo(client, mv, Vector(held.x, held.y, endPos.z))
				SweepTo(client, mv, endPos)
			end

			mv:SetVelocity(exitVel)

			StopTraversal(client)
		end

		return
	end

	if (CurTime() < self:PGet(client, "TravNext", 0)) then return end
	if (!hasDirection) then return end
	if (client:Crouching() or mv:KeyDown(IN_DUCK)) then return end

	local S = ix.movement.State
	if (S(client, "slide", "Sliding", false) or S(client, "wallrun", "WallRunning", false)
		or S(client, "grapple", "Anchor", vector_origin):LengthSqr() > 0
		or S(client, "dodge", "DodgeDir", vector_origin):LengthSqr() > 0) then return end

	local vel = mv:GetVelocity()
	if (Vector(vel.x, vel.y, 0):Length() >= MAX_ENTRY_SPEED) then return end

	local airborne = !client:OnGround()
	local jumping = mv:KeyDown(IN_JUMP)
	local sprinting = mv:KeyDown(IN_SPEED)
	local primed = client:IsOnGround() and sprinting and mv:KeyDown(IN_FORWARD)

	if (!(airborne or jumping or primed)) then return end

	local origin = mv:GetOrigin()

	if (ix.movement.RunGate("PlayerCanUseMantle", client) != false) then
		local canMantle, mantleTarget = GetMantleData(client, origin, checkDir, TRAVERSAL_RANGE)
		if (canMantle) then
			StartTraversal(client, "mantle", origin, mantleTarget, side, 0.6, sprinting)
			return
		end
	end

	if (ix.movement.RunGate("PlayerCanUseVault", client) != false) then
		local extendedReach = sprinting and mv:KeyDown(IN_FORWARD)
		local canVault, vaultTarget = GetVaultData(client, origin, checkDir, TRAVERSAL_RANGE, extendedReach)
		if (canVault) then
			local duration = (side == "forward" and sprinting) and 0.4 or 0.5
			StartTraversal(client, "vault", origin, vaultTarget, side, duration, sprinting)
			return
		end
	end
end

function MOVEMENT:PlayerSpawn(client)
	if (client.ixTraversal or self:PGet(client, "TraversalKind", 0) != 0) then
		StopTraversal(client)
	end

	self:PSet(client, "TravNext", 0)
end
