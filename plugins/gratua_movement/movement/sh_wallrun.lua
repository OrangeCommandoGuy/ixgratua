local MOVEMENT = MOVEMENT
local WR_TIME_LIMIT = 3
local SLIP_DURATION = 1.5
local REATTACH_DELAY = 0.5
local WALLJUMP_COOLDOWN = 0.25
local ATTACH_DIST = 25
local ANCHOR_DIST = 70
local MIN_SPEED = 150
local RUN_SPEED = 380
local STICK = 100
local WR_SPEED_BLEND = 1.5
local WR_VERT_BLEND = 8
local WALLJUMP_ADD = 60
local WALLJUMP_MAX = 1.6

local CORNER_DOT = -0.9

local LOOK_CONE = 24
local LOOK_WALL_RATIO = 3
local LOOK_PITCH_CONE = 50
local LOOK_TAG = "wallrun"

local function ReleaseLook(client)
	client.ixCamShoulderSign = nil

	if (client.ixClampCamTag != LOOK_TAG) then return end

	client.ixClampCamAng = nil
	client.ixClampCamTag = nil
end

MOVEMENT:NetworkVar("Bool", "WallRunning")
MOVEMENT:NetworkVar("Vector", "WallRunNormal")
MOVEMENT:NetworkVar("Bool", "WRJumpReady")
MOVEMENT:NetworkVar("Float", "WallJumpNext")

MOVEMENT:NetworkVar("Bool", "SideRight")
MOVEMENT:NetworkVar("Int", "Variant")
MOVEMENT:NetworkVar("Bool", "JumpedForward")

local function GetCustomWallStep(ent, dir)
	local tr = util.TraceLine({
		start = ent:EyePos(),
		endpos = ent:EyePos() + (dir * 70),
		filter = ent,
		mask = MASK_SOLID_BRUSHONLY
	})

	local matName = util.GetSurfacePropName(tr.SurfaceProps) or "concrete"
	if (matName == "" or matName == "default") then
		matName = "concrete"
	end

	if (matName:find("wood")) then
		matName = "wood"
	end

	if (matName:find("metal")) then
		matName = "metal"
	end

	if (matName:find("glass")) then
		matName = "glass"
	end

	local variation = math.random(0, 5)
	if (matName == "metal") then
		variation = math.random(0, 4)
	end

	if (matName == "glass") then
		variation = math.random(0, 1)
	end

	local soundPath = "bo3iii_movements_sounds_package/"..matName.."_0"..variation..".wav"

	if (!file.Exists("sound/"..soundPath, "GAME")) then
		matName = "concrete"
		soundPath = "bo3iii_movements_sounds_package/concrete_0"..math.random(0, 5)..".wav"
	end

	return soundPath, matName
end

local function SideVector(client, side)
	return client:EyeAngles():Right() * (side == "right" and 1 or -1)
end

local function StartWallSound(client, isNewWall)
	if (!SERVER) then return end

	local matName = client.ixWallMaterial or "concrete"

	client:EmitSound("bo3iii_movements_sounds_package/wall_start.wav", 80, math.random(90, 110))

	if (isNewWall) then
		client:EmitSound(
			"bo3iii_movements_sounds_package/wall_start_sci3_0"..math.random(0, 2)..".wav",
			80,
			math.random(90, 110)
		)

		local startSnd, vol = "", 1
		if (matName == "metal") then
			startSnd = "bo3iii_movements_sounds_package/metal_start_00.wav"
		end

		if (matName == "wood") then
			startSnd = "bo3iii_movements_sounds_package/wood_start_00.wav"
		end

		if (matName == "concrete") then
			vol = 0.5
			startSnd = "bo3iii_movements_sounds_package/wall_start_debris_rock_0"..math.random(0, 3)..".wav"
		end

		if (startSnd != "") then
			client:EmitSound(startSnd, 80, math.random(90, 110), vol)
		end
	end

	local timerID = "ixWallStep"..client:EntIndex()
	timer.Create(timerID, 0.34, 0, function()
		if (!IsValid(client) or !client.ixWallRunning or !client:Alive()) then
			timer.Remove(timerID)
			return
		end

		local slipping = (CurTime() - (client.ixWallRunStart or 0)) > WR_TIME_LIMIT
		local stepSnd, currentMat = GetCustomWallStep(client, SideVector(client, client.ixWallRunSide))

		client:EmitSound(stepSnd, 75, math.random(90, 110), 0.6)

		if (!slipping) then
			client:EmitSound(
				"bo3iii_movements_sounds_package/wall_step_0"..math.random(0, 1)..".wav",
				80,
				math.random(90, 110),
				0.5
			)
		else
			local slipIdx = math.random(0, 1)
			if (currentMat == "glass") then
				slipIdx = math.random(0, 4)
			end

			if (currentMat == "metal") then
				slipIdx = math.random(0, 2)
			end

			if (currentMat == "wood") then
				slipIdx = math.random(0, 2)
			end

			local slipSnd = "bo3iii_movements_sounds_package/"..currentMat.."_slip_0"..slipIdx..".wav"
			if (!file.Exists("sound/"..slipSnd, "GAME")) then
				slipSnd = "bo3iii_movements_sounds_package/glass_slip_0"..math.random(0, 4)..".wav"
			end

			client:EmitSound(slipSnd, 80, math.random(90, 110), 1)
		end
	end)
end

local function StopWallSound(client)
	if (!SERVER) then return end

	timer.Remove("ixWallStep"..client:EntIndex())

	local matName = client.ixWallMaterial or "concrete"
	local endSnd, vol = "", 1

	if (matName == "metal") then
		endSnd = "bo3iii_movements_sounds_package/metal_start_00.wav"
	end

	if (matName == "concrete") then
		vol = 0.5
		endSnd = "bo3iii_movements_sounds_package/wall_end_concrete_0"..math.random(0, 1)..".wav"
	end

	client:EmitSound("bo3iii_movements_sounds_package/wall_end.wav", 80, math.random(90, 110))
	client:EmitSound("bo3iii_movements_sounds_package/wall_end_sci.wav", 80, math.random(90, 110))

	if (endSnd != "") then
		client:EmitSound(endSnd, 80, math.random(90, 110), vol)
	end
end

local function StopWallRun(client, startCooldown)
	client.ixWallRunning = false
	ReleaseLook(client)

	if (!MOVEMENT:PGet(client, "WallRunning", false)) then return end

	MOVEMENT:PSet(client, "WallRunning", false)
	MOVEMENT:PSet(client, "WRJumpReady", false)

	if (startCooldown) then
		client.ixWallRunNext = CurTime() + REATTACH_DELAY
	end

	if (SERVER) then
		client.ixWallRunEndTime = CurTime()
		StopWallSound(client)
	end
end

function MOVEMENT:Move(client, mv)
	local running = self:PGet(client, "WallRunning", false)
	local prevNormal = self:PGet(client, "WallRunNormal")

	if (ix.movement.RunGate("PlayerCanUseWallRun", client) == false) then
		StopWallRun(client, false)
		return
	end

	local vel = mv:GetVelocity()
	local speed = Vector(vel.x, vel.y, 0):Length()

	local facing = mv:GetMoveAngles()
	facing.p = 0
	facing.r = 0
	local forward = facing:Forward()
	local right = facing:Right()

	local altitude = running and 18 or 30
	local altitudeTr = util.TraceLine({
		start = mv:GetOrigin(),
		endpos = mv:GetOrigin() - Vector(0, 0, altitude),
		filter = client,
		mask = MASK_SOLID_BRUSHONLY
	})

	local movingForward = forward:Dot(vel) > 0
	local S = ix.movement.State
	local blocked = client:OnGround() or altitudeTr.Hit or client:GetMoveType() == MOVETYPE_LADDER
		or client:GetMoveType() == MOVETYPE_NOCLIP or client:WaterLevel() >= 1 or speed < MIN_SPEED
		or S(client, "slide", "Sliding", false)
		or S(client, "dodge", "DodgeDir", vector_origin):LengthSqr() > 0
		or S(client, "levitation", "LevSavedVel", vector_origin):LengthSqr() > 0
		or S(client, "mantle", "TraversalKind", 0) != 0
		or S(client, "grapple", "Anchor", vector_origin):LengthSqr() > 0
		or (client.ixWallRunNext and CurTime() < client.ixWallRunNext)
		or (CurTime() < self:PGet(client, "WallJumpNext", 0))
		or (!running and !movingForward)

	if (blocked) then
		StopWallRun(client, running)
		if (client:OnGround()) then
			client.ixWRKeyLock = false
		end
		return
	end

	local pressingForward = mv:KeyDown(IN_FORWARD)
	local pressingLeft = mv:KeyDown(IN_MOVELEFT)
	local pressingRight = mv:KeyDown(IN_MOVERIGHT)

	if (!(pressingForward or pressingLeft or pressingRight)) then
		client.ixWRKeyLock = false
	end

	local trDist = running and ANCHOR_DIST or ATTACH_DIST
	local pos = mv:GetOrigin() + Vector(0, 0, 50)
	local diagR = (forward + right):GetNormalized()
	local diagL = (forward - right):GetNormalized()

	local trL = util.TraceLine({
		start = pos,
		endpos = pos + right * -trDist,
		filter = client,
		mask = MASK_SOLID_BRUSHONLY
	})
	local trR = util.TraceLine({
		start = pos,
		endpos = pos + right * trDist,
		filter = client,
		mask = MASK_SOLID_BRUSHONLY
	})
	local trDiagL = util.TraceLine({
		start = pos,
		endpos = pos + diagL * trDist,
		filter = client,
		mask = MASK_SOLID_BRUSHONLY
	})
	local trDiagR = util.TraceLine({
		start = pos,
		endpos = pos + diagR * trDist,
		filter = client,
		mask = MASK_SOLID_BRUSHONLY
	})

	local wallDetected, traceSide, traceNormal, activeTrace = false, nil, nil, nil

	if (trL.Hit and !trL.HitSky) then
		wallDetected, traceSide, traceNormal, activeTrace = true, "left", trL.HitNormal, trL
	elseif (trDiagL.Hit and !trDiagL.HitSky) then
		wallDetected, traceSide, traceNormal, activeTrace = true, "left", trDiagL.HitNormal, trDiagL
	elseif (trR.Hit and !trR.HitSky) then
		wallDetected, traceSide, traceNormal, activeTrace = true, "right", trR.HitNormal, trR
	elseif (trDiagR.Hit and !trDiagR.HitSky) then
		wallDetected, traceSide, traceNormal, activeTrace = true, "right", trDiagR.HitNormal, trDiagR
	end

	if (wallDetected) then
		local hitDist = activeTrace.Fraction * trDist

		if (!running and hitDist < 15) then
			wallDetected = false
		elseif (running and prevNormal and traceNormal:Dot(prevNormal) < CORNER_DOT) then
			wallDetected = false
		end
	end

	if (wallDetected and !running and activeTrace.Fraction * trDist > ATTACH_DIST) then
		wallDetected = false
	end

	local manualDuck = mv:KeyDown(IN_DUCK)
	local intentToAttach = wallDetected and (pressingForward or pressingRight or pressingLeft)

	local canAttach, detectedSide, wallNormal = false, nil, nil

	if (wallDetected and intentToAttach and !manualDuck
		and (!client.ixWallRunNext or CurTime() > client.ixWallRunNext)) then
		canAttach = true
		client.ixWRRelease = CurTime() + 0.3
		self:PSet(client, "WallRunNormal", traceNormal)
		detectedSide, wallNormal = traceSide, traceNormal
	elseif (running and CurTime() < (client.ixWRRelease or 0)) then
		if (!wallDetected) then
			client.ixWRRelease = 0
		else
			canAttach = true
			detectedSide, wallNormal = traceSide, traceNormal
			self:PSet(client, "WallRunNormal", traceNormal)
		end
	end

	if (running) then
		mv:SetButtons(bit.band(mv:GetButtons(), bit.bnot(IN_DUCK)))
		mv:SetSideSpeed(0)
		mv:SetForwardSpeed(0)
	end

	if (!canAttach or (client.ixWRKeyLock and !running)) then
		StopWallRun(client, running)
		return
	end

	if (!running) then
		local startTime = CurTime()
		self:PSet(client, "WallRunning", true)
		client.ixWallRunning = true
		client.ixWallRunStart = startTime
		client.ixWallRunSide = detectedSide
		self:PSet(client, "SideRight", detectedSide == "right")
		client.ixWRInitialVert = mv:GetVelocity().z

		self:PSet(client, "Variant", math.Round(util.SharedRandom("ixWRVariant", 0, 1, math.Round(startTime))))

		if (SERVER) then
			local _, matName = GetCustomWallStep(client, SideVector(client, detectedSide))
			client.ixWallMaterial = matName

			local sinceEnd = CurTime() - (client.ixWallRunEndTime or 0)

			StartWallSound(client, sinceEnd > REATTACH_DELAY + 0.3)

			for _, slot in ipairs({GESTURE_SLOT_JUMP, GESTURE_SLOT_VCD, GESTURE_SLOT_CUSTOM}) do
				if (client.ixCustomWeights and client.ixCustomWeights[slot]) then
					client:AddGestureWeightTween(0, slot, 0.05, "inOutSine", function() end)
				end
			end
		end
	end

	client.ixWallRunSide = detectedSide
	local timeActive = CurTime() - (client.ixWallRunStart or 0)

	if (timeActive > (WR_TIME_LIMIT + SLIP_DURATION)) then
		client.ixWRKeyLock = true
		StopWallRun(client, true)
		return
	end

	if (!mv:KeyDown(IN_JUMP)) then
		self:PSet(client, "WRJumpReady", true)
	end

	if (self:PGet(client, "WRJumpReady", false) and mv:KeyDown(IN_JUMP)) then
		local aim = mv:GetAngles():Forward()
		local jumpDir

		if (mv:KeyDown(IN_FORWARD)) then
			aim.z = math.max(aim.z, 0.45)
			jumpDir = (aim * 380) + (wallNormal * 280)
		else
			aim.z = math.max(aim.z, 0.60)
			jumpDir = (aim * 300) + (wallNormal * 380)
		end

		local gravityScale = math.max(1, (cvars.Number("sv_gravity", 600) * (client:GetGravity() or 1)) / 600)
		jumpDir.z = math.min(jumpDir.z * math.sqrt(gravityScale), 400)

		local jumpNorm = jumpDir:GetNormalized()
		local designed = jumpDir:Length()
		local launch = math.max(designed, math.min(speed + WALLJUMP_ADD, designed * WALLJUMP_MAX))
		local out = jumpNorm * launch
		out.z = math.min(out.z, 400)

		mv:SetVelocity(out)
		client.ixWallJumpTime = CurTime()

		self:PSet(client, "JumpedForward", mv:KeyDown(IN_FORWARD))

		local jumpCooldown = CurTime() + WALLJUMP_COOLDOWN
		self:PSet(client, "WallJumpNext", jumpCooldown)
		client.ixWallJumpNext = jumpCooldown

		StopWallRun(client, false)
		return
	end

	local holdTrace

	if (detectedSide == "left") then
		holdTrace = (trL.Hit and !trL.HitSky) and trL or trDiagL
	else
		holdTrace = (trR.Hit and !trR.HitSky) and trR or trDiagR
	end

	local hitDist = holdTrace.Hit and math.abs((holdTrace.HitPos - pos):Dot(wallNormal)) or (holdTrace.Fraction * trDist)

	local suction = math.Clamp((19 - hitDist) * 20, -STICK, STICK)

	local wallForward = Vector(wallNormal.y, -wallNormal.x, 0)
	if (detectedSide == "left") then
		wallForward = -wallForward
	end

	local wallSide = LOOK_CONE / LOOK_WALL_RATIO
	local leftLimit = (detectedSide == "left") and wallSide or LOOK_CONE
	local rightLimit = (detectedSide == "left") and LOOK_CONE or wallSide

	client.ixClampCamAng = Angle(0, wallForward:Angle().y, 0)
	client.ixClampCamYawMin = -rightLimit
	client.ixClampCamYawMax = leftLimit
	client.ixClampCamPitch = LOOK_PITCH_CONE
	client.ixClampCamTag = LOOK_TAG

	client.ixCamShoulderSign = (detectedSide == "left") and 1 or -1

	local gravityMult = (timeActive > WR_TIME_LIMIT) and math.min((timeActive - WR_TIME_LIMIT) * 200, 300) or 0

	local vertical = 5

	local bobScale = math.Clamp(((client.ixWRInitialVert or 0) - 80) / 100, 0, 1)
	if (bobScale > 0) then
		local decay = math.exp(-timeActive * 0.8)
		vertical = vertical + math.sin(timeActive * 3) * (110 * decay * bobScale)
	end

	vertical = vertical - gravityMult

	local ft = FrameTime()
	local horizontal = Vector(vel.x, vel.y, 0)
	local alongIn = math.max(horizontal:Dot(wallForward), math.min(horizontal:Length(), RUN_SPEED), 0)

	local along = ix.movement.Damp(alongIn, RUN_SPEED, WR_SPEED_BLEND, ft)
	local vertZ = ix.movement.Damp(vel.z, vertical, WR_VERT_BLEND, ft)

	mv:SetVelocity((wallForward * along) + (wallNormal * suction) + Vector(0, 0, vertZ))
end

function MOVEMENT:OnPlayerHitGround(client)
	client.ixWallRunNext = nil
	self:PSet(client, "WallJumpNext", 0)
	client.ixWallJumpNext = nil
	client.ixWRKeyLock = false
	StopWallRun(client, false)
end

function MOVEMENT:PlayerSpawn(client)
	self:PSet(client, "WallRunning", false)
	client.ixWallRunning = false
	ReleaseLook(client)
	self:PSet(client, "WRJumpReady", false)
	self:PSet(client, "WallJumpNext", 0)
	client.ixWallJumpNext = nil
	client.ixWRKeyLock = false
	client.ixWallRunNext = nil

	if (SERVER) then
		timer.Remove("ixWallStep"..client:EntIndex())
	end
end
