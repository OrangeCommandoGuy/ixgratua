MOVEMENT:NetworkVar("Int", "JumpTick")

local JUMP_WINDOW = 0.35

local function ApplyScriptedJump(client, onGround)
	local tick = ix.movement.State(client, "animations", "JumpTick", 0)
	if (tick <= 0) then return end

	local elapsed = (ix.movement.Tick() - tick) * engine.TickInterval()
	if (elapsed < 0 or elapsed > JUMP_WINDOW or onGround) then return end

	local tbl = client:GetTable()
	if (tbl.m_bJumping) then return end

	tbl.m_bJumping = true
	tbl.m_bFirstJumpFrame = true
	tbl.m_flJumpStartTime = CurTime()
end

local function ForceSequence(client, seqID, cycle)
	if (client:GetSequence() != seqID) then
		client:SetSequence(seqID)
		client:SetCycle(cycle or 0)
	elseif (cycle != nil) then
		client:SetCycle(cycle)
	end

	client.ixForcedAnimRate = 1
end

local TRAVERSAL_VAULT = 1
local SIDE_BACK, SIDE_LEFT, SIDE_RIGHT = 1, 2, 3

local TRAVERSAL_RATE = {
	["pb_rifle_mantle_vault_over_36"] = 1,
	["pb_rifle_mantle_over_low_f_36"] = 0.9,
	["pb_rifle_mantle_over_low_b_36"] = 0.9,
	["pb_rifle_mantle_over_low_l_36"] = 0.9,
	["pb_rifle_mantle_over_low_r_36"] = 0.8,
	["pb_rifle_mantle_wall_jump_in_l_32"] = 1,
	["pb_rifle_mantle_wall_jump_in_r_32"] = 1,
	["pb_rifle_mantle_wall_jump_in_32"] = 1,
	["pb_rifle_mantle_on_b_32"] = 1,
	["pb_rifle_mantle_wall_jump_in_60"] = 1
}

local CLIMB_SEQUENCE = "pb_rifle_mantle_wall_jump_in_60"
local CLIMB_TIME = 0.9

local function TraversalSequence(client, kind, side, sprinting)
	if (kind == TRAVERSAL_VAULT) then
		if (side == SIDE_BACK) then return "pb_rifle_mantle_over_low_b_36" end
		if (side == SIDE_LEFT) then return "pb_rifle_mantle_over_low_l_36" end
		if (side == SIDE_RIGHT) then return "pb_rifle_mantle_over_low_r_36" end

		return sprinting and "pb_rifle_mantle_vault_over_36" or "pb_rifle_mantle_over_low_f_36"
	end

	if (side == SIDE_LEFT) then return "pb_rifle_mantle_wall_jump_in_l_32" end
	if (side == SIDE_RIGHT) then return "pb_rifle_mantle_wall_jump_in_r_32" end
	if (side == SIDE_BACK) then return "pb_rifle_mantle_on_b_32" end

	local ground = util.TraceLine({
		start = client:GetPos() + Vector(0, 0, 2),
		endpos = client:GetPos() - Vector(0, 0, 30),
		filter = client,
		mask = MASK_PLAYERSOLID
	})

	return ground.Hit and "pb_rifle_mantle_wall_jump_in_32" or "pb_rifle_mantle_wall_jump_in_60"
end

local function PlayScripted(client, seqName, startTime, fallbackDuration)
	local seqID = client:LookupSequence(seqName)
	if (!seqID or seqID <= 0) then return end

	local rate = TRAVERSAL_RATE[seqName] or 1
	local duration = client:SequenceDuration(seqID)

	if (!duration or duration <= 0) then
		duration = fallbackDuration or 0.7
	end

	local cycle = math.Clamp((CurTime() - startTime) / (duration / math.max(0.01, rate)), 0, 0.99)

	if (client:GetSequence() != seqID) then
		client:SetSequence(seqID)
	end

	client:SetCycle(cycle)
	client:SetPlaybackRate(rate)
	client.ixForcedAnimRate = rate

	return seqID
end

local RIFLE_HOLDTYPES = {
	smg = true,
	ar2 = true,
	shotgun = true,
	crossbow = true,
	physgun = true
}

local TAC_SPRINT = "wos_mma_sprint_all"
local TAC_SPRINT_RIFLE = "wos_mma_sprint_rifle_all"

local function TacticalSequence(client)
	local wep = client:GetActiveWeapon()
	local holdType = IsValid(wep) and (wep.HoldType or wep:GetHoldType()) or "normal"

	return RIFLE_HOLDTYPES[holdType] and TAC_SPRINT_RIFLE or TAC_SPRINT
end

local function DtGet(client, id, name, default)
	local fn = client["GetixMove_"..id.."_"..name]

	if (fn) then
		return fn(client)
	end

	return default
end

function MOVEMENT:CalcMainActivity(client, velocity)
	local travKind = DtGet(client, "mantle", "TraversalKind", 0)

	if (travKind != 0) then
		local seqID = PlayScripted(
			client,
			TraversalSequence(
				client,
				travKind,
				DtGet(client, "mantle", "TravSide", 0),
				DtGet(client, "mantle", "TravSprint", false)
			),
			DtGet(client, "mantle", "TravTime", CurTime()),
			DtGet(client, "mantle", "TravDurMs", 500) / 1000
		)

		if (seqID) then
			client.ixAnimWRActive = false
			client.ixAnimSlide = nil
			client.ixAnimSlideStart = nil

			return ACT_HL2MP_IDLE, seqID
		end
	end

	local climbTime = DtGet(client, "wallclimb", "ClimbTime", 0)

	if (climbTime > 0 and (CurTime() - climbTime) < CLIMB_TIME) then
		local seqID = PlayScripted(client, CLIMB_SEQUENCE, climbTime, CLIMB_TIME)

		if (seqID) then
			return ACT_HL2MP_IDLE, seqID
		end
	end

	local isWR = DtGet(client, "wallrun", "WallRunning", false)
	local wrSide = DtGet(client, "wallrun", "SideRight", false) and "right" or "left"
	local isSliding = DtGet(client, "slide", "Sliding", false)
	local isThrusting = DtGet(client, "jumppack", "Thrusting", false)

	local onGround = client:IsOnGround()
	local isSwimming = client:WaterLevel() >= 2

	if (isWR) then
		if (!client.ixAnimWRActive) then
			client.ixAnimWRVariant = DtGet(client, "wallrun", "Variant", 0)
		end

		local seqID = client:LookupSequence("pb_rifle_wall_run_"..wrSide.."_loop_"..(client.ixAnimWRVariant or 0))

		if (seqID and seqID > 0) then
			client.ixAnimWRActive = true
			client.ixAnimWRLastSide = wrSide
			client.ixAnimWRJumpSeq = -1

			ForceSequence(client, seqID)
			return ACT_MP_RUN, seqID
		end
	else
		if (client.ixAnimWRActive and !onGround) then
			client.ixAnimWRActive = false

			local jumpedForward = DtGet(client, "wallrun", "JumpedForward", false)
			local realJump = velocity.z > 50

			if (jumpedForward or !realJump) then
				client.ixAnimWRJumpSeq = -1
			else
				local lastSide = client.ixAnimWRLastSide or "left"
				local sideChar = (lastSide == "right") and "r" or "l"
				local turn = (lastSide == "right") and "l90" or "r90"
				local seqID = client:LookupSequence("pb_rifle_fem_wall_run_"..sideChar.."_2_jump_"..turn)

				if (seqID and seqID > 0) then
					client.ixAnimWRJumpSeq = seqID
				end
			end
		elseif (onGround and client.ixAnimWRActive) then
			client.ixAnimWRActive = false
			client.ixAnimWRJumpSeq = -1
		end

		local jumpSeq = client.ixAnimWRJumpSeq or -1

		if (jumpSeq and jumpSeq > 0) then
			if (onGround or isSliding or isThrusting or (client:GetSequence() == jumpSeq and client:GetCycle() > 0.99)) then
				client.ixAnimWRJumpSeq = -1
			else
				ForceSequence(client, jumpSeq)
				return ACT_HL2MP_IDLE, jumpSeq
			end
		end
	end

	if (isSliding) then
		local diff = math.NormalizeAngle(velocity:Angle().y - client:EyeAngles().y)

		local seqName = "pb_rifle_fem_run_slide"
		if (diff > 25) then
			seqName = "pb_rifle_run_slide_l"
		elseif (diff < -25) then
			seqName = "pb_rifle_run_slide_r"
		end

		local seqID = client:LookupSequence(seqName)

		if (seqID and seqID > 0) then
			if (!client.ixAnimSlide) then
				client.ixAnimSlide = true
				client.ixAnimSlideStart = CurTime()
			end

			local dur = client:SequenceDuration(seqID)
			if (!dur or dur <= 0) then
				dur = 1
			end

			local cycle = math.Clamp((CurTime() - (client.ixAnimSlideStart or CurTime())) / dur, 0, 0.99)

			ForceSequence(client, seqID, cycle)
			return ACT_MP_RUN, seqID
		end
	else
		client.ixAnimSlide = nil
		client.ixAnimSlideStart = nil
	end

	if (isThrusting and !isSwimming) then
		if (!client.ixAnimThrustDone) then
			local seqName = "pb_rifle_fem_doublejump_loop"

			if (velocity:Length2D() > 20) then
				local diff = math.NormalizeAngle(velocity:Angle().y - client:EyeAngles().y)

				if (diff > 45 and diff <= 135) then
					seqName = "pb_rifle_fem_doublejump_loop_l"
				elseif (diff < -45 and diff >= -135) then
					seqName = "pb_rifle_fem_doublejump_loop_r"
				elseif (diff > 135 or diff < -135) then
					seqName = "pb_rifle_fem_doublejump_loop_b"
				end
			end

			local seqID = client:LookupSequence(seqName)

			if (seqID and seqID > 0) then
				client.ixAnimThrustDone = true
				client.ixAnimThrustActive = true
				client.ixAnimThrustSeq = seqID
			end
		end

		local seqID = client.ixAnimThrustSeq

		if (!seqID or seqID <= 0) then
			seqID = client:LookupSequence("pb_rifle_fem_doublejump_loop")
		end

		if (seqID and seqID > 0) then
			ForceSequence(client, seqID)
			return ACT_HL2MP_IDLE, seqID
		end
	else
		if (!isSwimming and client.ixAnimThrustActive and !onGround) then
			client.ixAnimThrustActive = false

			local fallSeq = client:LookupSequence("pb_rifle_fem_doublejump_fall_loop")
			if (fallSeq and fallSeq > 0) then
				client.ixAnimFallLoop = true
				client.ixAnimThrustSeq = fallSeq
			end
		elseif (isSwimming or onGround) then
			client.ixAnimThrustActive = false
			client.ixAnimThrustDone = false
		end

		if (!onGround and client.ixAnimFallLoop) then
			local seqID = client.ixAnimThrustSeq

			if (!seqID or seqID <= 0) then
				seqID = client:LookupSequence("pb_rifle_fem_doublejump_fall_loop")
			end

			if (seqID and seqID > 0) then
				ForceSequence(client, seqID)
				return ACT_HL2MP_IDLE, seqID
			end
		end
	end

	if (onGround or isSwimming) then
		client.ixAnimThrustSeq = nil
		client.ixAnimFallLoop = nil

		if (client.ixAnimThrustDone) then
			client.ixAnimThrustActive = false
			client.ixAnimThrustDone = false
		end
	end

	if (onGround and !isSwimming and DtGet(client, "sprint", "Tactical", false)) then
		local seqID = client:LookupSequence(TacticalSequence(client))

		if (seqID and seqID > 0) then
			if (client:GetSequence() != seqID) then
				client:SetSequence(seqID)
				client:SetCycle(client.ixAnimTacCycle or 0)
			end

			client.ixAnimTacCycle = client:GetCycle()
			client.ixForcedAnimRate = 1

			return ACT_MP_RUN, seqID
		end
	end

	ApplyScriptedJump(client, onGround)

	client.ixForcedAnimRate = nil
end
