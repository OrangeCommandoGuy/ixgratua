local PLAYER = FindMetaTable("Player")
local MOVEMENT = MOVEMENT

MOVEMENT:NetworkVar("Float", "SlideEnd")
MOVEMENT:NetworkVar("Vector", "SlideDir")
MOVEMENT:NetworkVar("Bool", "Sliding")
MOVEMENT:NetworkVar("Float", "SlideDelta")
MOVEMENT:NetworkVar("Float", "SlideLastZ")
MOVEMENT:NetworkVar("Float", "SlideSpeed")

MOVEMENT:NetworkVar("Float", "SlideNext")
MOVEMENT:NetworkVar("Int", "SlideLockTick")

MOVEMENT:NetworkVar("Int", "SlideCommitTick")

local SLIDE_BOOST = 900
local SLIDE_ADD = 420
local STAMINA_COST = 22
local START_SPEED = 150
local MIN_SPEED = 130
local LOCKOUT = 0.1
local COMMIT = 1
local COOLDOWN = 1

local STANDUP_WEIGHT = 0.75
local STANDUP_FADE = 1

local SLOPE_EPS = 1
local SLOPE_UP_DRAIN = 0.5
local SLOPE_UP_FALLOFF = 0.5
local SLOPE_DOWN_WINDOW = 0.25
local SLOPE_DOWN_GAIN = 0.66
local SLOPE_DELTA_MAX = 1.025

local function GetCustomSlideSound(client)
	if (client:WaterLevel() >= 1) then
		local waterSnd = "bo3iii_movements_sounds_package/slide_water.wav"
		if (file.Exists("sound/"..waterSnd, "GAME")) then
			return waterSnd
		end
	end

	local tr = util.TraceLine({
		start = client:GetPos() + Vector(0, 0, 10),
		endpos = client:GetPos() - Vector(0, 0, 40),
		filter = client,
		mask = MASK_SOLID_BRUSHONLY
	})

	local matName = util.GetSurfacePropName(tr.SurfaceProps) or "concrete"
	if (matName == "" or matName == "default") then
		matName = "concrete"
	end
	matName = matName:lower()

	local soundPath = "bo3iii_movements_sounds_package/slide_00.wav"

	if (matName:find("wood")) then
		soundPath = "bo3iii_movements_sounds_package/slide_00.wav"
	elseif (matName:find("metal") or matName:find("glass") or matName:find("carpet")) then
		soundPath = "bo3iii_movements_sounds_package/slide_metal_b.wav"
	elseif (matName:find("grass") or matName:find("dirt") or matName:find("foliage")) then
		soundPath = "bo3iii_movements_sounds_package/slide_grass_c.wav"
	elseif (matName:find("mud") or matName:find("slime")) then
		soundPath = "bo3iii_movements_sounds_package/slide_mud_b.wav"
	elseif (matName:find("snow") or matName:find("sand")) then
		soundPath = "bo3iii_movements_sounds_package/slide_snow.wav"
	end

	if (!file.Exists("sound/"..soundPath, "GAME")) then
		soundPath = "bo3iii_movements_sounds_package/slide_00.wav"
	end

	return soundPath
end

function PLAYER:GetSlideDuration()
	return ix.movement.RunGate("PlayerSlideDuration", self) or 1
end

function PLAYER:CanSlideMultipleDirections()
	return ix.movement.RunGate("PlayerCanSlideMultipleDirections", self) or false
end

function PLAYER:GetSlideSpeedMultiplier()
	return ix.movement.RunGate("PlayerSlideSpeed", self) or 1.5
end

function PLAYER:SetSliding(endTime, forced, originZ, bLeaped)
	if (endTime and !forced and MOVEMENT:PGet(self, "SlideNext", 0) > CurTime()) then
		return
	end

	local wasSliding = self.ixSliding
	self.ixSliding = endTime
	MOVEMENT:PSet(self, "SlideEnd", endTime or 0)
	MOVEMENT:PSet(self, "Sliding", endTime and true or false)
	MOVEMENT:PSet(self, "SlideDelta", 0)
	MOVEMENT:PSet(self, "SlideLastZ", endTime and (originZ or self:GetPos().z) or 0)

	MOVEMENT:PSet(self, "SlideNext", (endTime or CurTime()) + COOLDOWN)

	if (!endTime) then
		MOVEMENT:PSet(self, "SlideDir", vector_origin)
		MOVEMENT:PSet(self, "SlideSpeed", 0)
		MOVEMENT:PSet(self, "SlideLockTick", 0)
	end

	if (!SERVER) then return end

	if (endTime and !wasSliding) then
		self:EmitSound(GetCustomSlideSound(self), 80, math.random(90, 110), 1)
		self:EmitSound("bo3iii_movements_sounds_package/jetpack_slide.wav", 80, 100, 1, CHAN_BODY)
		self:EmitSound("bo3iii_movements_sounds_package/djump_boost_first.wav", 80, 100, 1, CHAN_AUTO)

		netstream.Start(self:GetPos(), "ixMovementSlideEffect", self)
	elseif (!endTime and wasSliding) then
		netstream.Start(nil, "ixMovementSlideStop", self)

		if (bLeaped) then
			self:PlayGestureAnimationEx("gmod_jump_delta", true, GESTURE_SLOT_JUMP, 1)

			return
		end

		if (!self:OnGround()) then return end

		self:PlayGestureAnimationEx("laststand_standup", true, GESTURE_SLOT_CUSTOM, STANDUP_WEIGHT)
		self:AddGestureWeightTween(0, GESTURE_SLOT_CUSTOM, STANDUP_FADE, "inOutSine", function() end)
	end
end

local function ExitSlide(client, mv)
	client:SetSliding(false)

	local vel = mv:GetVelocity()
	local horizontal = Vector(vel.x, vel.y, 0)
	local speed = horizontal:Length()
	local cap = client:GetRunSpeed()

	if (speed > cap) then
		horizontal = horizontal * (cap / speed)

		mv:SetVelocity(Vector(horizontal.x, horizontal.y, vel.z))
	end
end

function MOVEMENT:StartCommand(client, cmd)
	if (self:PGet(client, "SlideEnd", 0) <= 0) then return end

	cmd:RemoveKey(IN_SPEED)
	cmd:ClearMovement()
end

hook.Add("CanPlayerDodge", "ix.gratuaMovement.CanDodgeSlide", function(client)
	if (ix.movement.State(client, "slide", "Sliding", false)) then
		return false
	end
end)

function MOVEMENT:SetupMove(client, mv, cmd)
	local slideEnd = self:PGet(client, "SlideEnd", 0)
	local sliding = slideEnd > 0
	local mirrored = client.ixSliding and true or false

	if (sliding != mirrored) then
		client.ixSliding = sliding and slideEnd or nil

		if (!sliding) then
			self:PSet(client, "SlideLockTick", 0)
		end
	end

	if (ix.movement.RunGate("PlayerCanUseSlide", client) == false) then
		if (sliding) then
			client:SetSliding(false)
		end

		return
	end

	if (ix.movement.State(client, "mantle", "TraversalKind", 0) != 0) then return end
	if (ix.movement.State(client, "grapple", "Anchor", vector_origin):LengthSqr() > 0) then return end

	local onGround = client:OnGround()
	local duration = client:GetSlideDuration()

	if (sliding and cmd:KeyDown(IN_JUMP) and ix.movement.Tick() > self:PGet(client, "SlideLockTick", 0)) then
		local dir = self:PGet(client, "SlideDir", vector_origin)

		if (dir:LengthSqr() == 0) then
			dir = Angle(0, mv:GetAngles().y, 0):Forward()
		end

		dir.z = 0
		dir:Normalize()

		local vel = mv:GetVelocity()
		local speed = math.max(Vector(vel.x, vel.y, 0):Length() * 1.5, client:GetRunSpeed() * 2.25)

		local leapVel = Vector(
			dir.x * speed,
			dir.y * speed,
			math.max(vel.z, client:GetJumpPower() * 1.5)
		)
		mv:SetVelocity(leapVel)

		client:SetSliding(false, false, nil, true)
		ix.movement.MarkJump(client)

		if (SERVER) then
			client:EmitSound("bo3iii_movements_sounds_package/djump_boost_first.wav", 80, 100, 1, CHAN_AUTO)
		end

		return
	end

	if (!sliding and onGround and cmd:KeyDown(IN_DUCK) and mv:KeyDown(IN_SPEED)
		and self:PGet(client, "SlideNext", 0) <= CurTime()) then
		local vel = mv:GetVelocity()
		local horizontal = Vector(vel.x, vel.y, 0)

		if (horizontal:Length() > START_SPEED and ix.stamina.Consume(client, STAMINA_COST)) then
			local slideDir = horizontal:GetNormalized()
			self:PSet(client, "SlideDir", slideDir)
			self:PSet(client, "SlideLockTick", ix.movement.Tick() + ix.movement.TickAt(LOCKOUT))
			self:PSet(client, "SlideCommitTick", ix.movement.Tick() + ix.movement.TickAt(COMMIT))
			client:SetSliding(CurTime() + duration, false, mv:GetOrigin().z)

			local entry = ix.movement.Impulse(horizontal, slideDir, SLIDE_ADD, SLIDE_BOOST, 0)
			self:PSet(client, "SlideSpeed", entry:Length())

			slideEnd = self:PGet(client, "SlideEnd", 0)
			sliding = slideEnd > 0
		end
	end

	if (sliding) then
		mv:SetButtons(bit.bor(mv:GetButtons(), IN_DUCK))

		local committed = ix.movement.Tick() < self:PGet(client, "SlideCommitTick", 0)

		if (!onGround) then
			client:SetSliding(false)
			return
		end

		if (!cmd:KeyDown(IN_DUCK) and !committed) then
			ExitSlide(client, mv)
			return
		end

		local measured = Vector(mv:GetVelocity().x, mv:GetVelocity().y, 0):Length()
		local pastLockout = ix.movement.Tick() > self:PGet(client, "SlideLockTick", 0)

		local dir = self:PGet(client, "SlideDir", vector_origin)

		if (dir:LengthSqr() == 0) then
			dir = Angle(0, mv:GetAngles().y, 0):Forward()
		end

		local z = mv:GetOrigin().z
		local lastZ = self:PGet(client, "SlideLastZ", z)
		local delta = self:PGet(client, "SlideDelta", 0)
		local ft = FrameTime()
		local timeLeft = math.Clamp((slideEnd - CurTime()) / duration, 0, 1)

		if (z < lastZ - SLOPE_EPS) then
			slideEnd = math.max(slideEnd, CurTime() + duration * SLOPE_DOWN_WINDOW)
			delta = (delta > 0) and delta * (1 + SLOPE_DOWN_GAIN * ft) or timeLeft

			self:PSet(client, "SlideEnd", slideEnd)
			self:PSet(client, "SlideDelta", math.min(delta, SLOPE_DELTA_MAX))
		elseif (z > lastZ + SLOPE_EPS) then
			slideEnd = slideEnd - SLOPE_UP_DRAIN * ft

			self:PSet(client, "SlideEnd", slideEnd)

			if (delta > 0) then
				delta = delta * (1 - SLOPE_UP_FALLOFF * ft)
				self:PSet(client, "SlideDelta", math.max(delta, 0))
			end
		end

		self:PSet(client, "SlideLastZ", z)

		if (CurTime() >= slideEnd or (pastLockout and !committed and measured < MIN_SPEED)) then
			ExitSlide(client, mv)
			return
		end

		local factor = (delta > 0) and math.min(delta, SLOPE_DELTA_MAX) or timeLeft
		local peak = self:PGet(client, "SlideSpeed", SLIDE_BOOST)
		local target = math.max(peak * math.sqrt(factor), client:GetRunSpeed())

		local currentVel = mv:GetVelocity()
		local speed = ix.movement.Damp(
			Vector(currentVel.x, currentVel.y, 0):Dot(dir),
			target,
			ix.movement.BLEND,
			ft
		)

		mv:SetVelocity(Vector(dir.x * speed, dir.y * speed, currentVel.z))
	end
end

function MOVEMENT:PlayerSpawn(client)
	client.ixSliding = nil
	self:PSet(client, "SlideEnd", 0)
	self:PSet(client, "SlideDir", vector_origin)
	self:PSet(client, "Sliding", false)
	self:PSet(client, "SlideDelta", 0)
	self:PSet(client, "SlideLastZ", 0)
	self:PSet(client, "SlideSpeed", 0)
	self:PSet(client, "SlideNext", 0)
	self:PSet(client, "SlideLockTick", 0)
	self:PSet(client, "SlideCommitTick", 0)
end
