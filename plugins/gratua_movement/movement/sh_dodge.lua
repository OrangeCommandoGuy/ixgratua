local MOVEMENT = MOVEMENT

local PLAYER = FindMetaTable("Player")

local DODGE_KEY = KEY_Z

MOVEMENT:NetworkVar("Vector", "DodgeDir")
MOVEMENT:NetworkVar("Float", "DodgeStart")
MOVEMENT:NetworkVar("Float", "DodgeEnd")
MOVEMENT:NetworkVar("Float", "RollImpulse")
MOVEMENT:NetworkVar("Bool", "LandingRoll")

MOVEMENT:NetworkVar("Float", "DodgeNext")

local staminaCost = 25
local rollImpulse = 2100

local ROLL_BLEND = 11
local ROLL_RETAIN = 0.6
local DODGE_COOLDOWN = 0.9

local ROLL_LOOK_YAW = 25
local ROLL_LOOK_PITCH = 20

local ROLL_AUTO_SPEED = 700

local PRESS_LATCH = 0.15

local IFRAME_DURATION = 0.45

local function MarkDodge(client, dir)
	client.ixDodge = dir
	client.ixDodgeStart = CurTime()
	client.ixGuardImmuneUntil = math.max(client.ixGuardImmuneUntil or 0, CurTime() + IFRAME_DURATION)
end

local ROLL_DURATION = 0.82
local LANDING_ROLL_DURATION = 1

local rollStartSounds = {
	"gratua/bank/warframe/character/TennoRollForwardFoley.wav",
	"gratua/bank/warframe/character/TennoRollForwardFoleyB.wav",
	"gratua/bank/warframe/character/TennoRollForwardFoleyC.wav"
}

local rollLandSounds = {
	"gratua/bank/warframe/character/GenericRollA.wav",
	"gratua/bank/warframe/character/GenericRollB.wav",
	"gratua/bank/warframe/character/GenericRollC.wav"
}

MOVEMENT.rollSpeed = 430

local function CommandKeyDown(client, key)
	local cmd = client.GetCurrentCommand and client:GetCurrentCommand()

	if (cmd and cmd.KeyDown) then
		return cmd:KeyDown(key)
	end

	return client:KeyDown(key)
end

local LOOK_TAG = "roll"

local function ReleaseLook(client)
	if (client.ixClampCamTag != LOOK_TAG) then return end

	client.ixClampCamAng = nil
	client.ixClampCamTag = nil
end

local function RollAngle(dir)
	local ang = dir:Angle()
	ang.p = 0
	ang.r = 0

	return ang
end

MOVEMENT.rollSequence = "evade"

function MOVEMENT:GetSequence(client)
	return client:LookupSequence(self.rollSequence)
end

if (SERVER) then
	function PLAYER:Dodge()
		if (self.ixDodge) then return end

		if (math.random(1, 5) == 5) then
			self:Extinguish()
		end

		local seqID = MOVEMENT:GetSequence(self)
		self:PlayGestureAnimation(seqID)

		self:EmitSound(table.Random(rollStartSounds), 75, math.random(90, 110), 0.5)

		timer.Simple(0.25, function()
			if (!IsValid(self)) then return end

			self:EmitSound(table.Random(rollLandSounds), 75, math.random(90, 110), 0.75)
		end)
	end
end

function MOVEMENT:StartCommand(client, cmd)
	local rolling = self:PGet(client, "DodgeDir", vector_origin):LengthSqr() > 0

	if (rolling and !client:IsAllowedToPowerDodge()) then
		cmd:ClearMovement()
		return true
	end
end

function MOVEMENT:SetupMove(client, mv, cmd)
	local activeDir = self:PGet(client, "DodgeDir", vector_origin)
	local active = activeDir:LengthSqr() > 0

	if (!active and client.ixDodge) then
		client.ixDodge = false
		client.ixForceCamAng = nil
		ReleaseLook(client)
	end

	if (active and CurTime() > self:PGet(client, "DodgeEnd", 0)) then
		self:PSet(client, "DodgeDir", vector_origin)
		self:PSet(client, "DodgeStart", 0)
		self:PSet(client, "DodgeEnd", 0)
		self:PSet(client, "RollImpulse", 0)
		self:PSet(client, "LandingRoll", false)
		client.ixForceCamAng = nil
		ReleaseLook(client)
		client.ixDodge = false
	end

	if (!mv:KeyDown(IN_GRENADE1)) then return end

	if (ix.movement.RunGate("CanPlayerDodge", client) == false) then return end
	if (self:PGet(client, "DodgeDir", vector_origin):LengthSqr() > 0) then return end
	if (client.ixDodge and client:IsAllowedToPowerDodge()) then return end
	if (!client:IsOnGround() and !client:IsAllowedToPowerDodge()) then return end
	if (CurTime() < self:PGet(client, "DodgeNext", 0)) then return end

	if (client:IsAllowedToPowerDodge()) then

		if (SERVER) then
			client:PowerDodge()
		end

		return
	end

	local dir = Vector(0, 0, 0)
	local mvAngles = mv:GetMoveAngles()
	mvAngles.p = 0

	if (mv:KeyDown(IN_FORWARD)) then
		dir = dir + mvAngles:Forward()
	end

	if (mv:KeyDown(IN_BACK)) then
		dir = dir - mvAngles:Forward()
	end

	if (mv:KeyDown(IN_MOVERIGHT)) then
		dir = dir + mvAngles:Right()
	end

	if (mv:KeyDown(IN_MOVELEFT)) then
		dir = dir - mvAngles:Right()
	end

	if (dir:Length() == 0) then
		dir = -mvAngles:Forward()
	else
		dir:Normalize()
	end

	if (!ix.stamina.Consume(client, staminaCost)) then return end

	if (SERVER) then
		client:Dodge()
	end

	self:PSet(client, "DodgeDir", dir)
	self:PSet(client, "DodgeStart", CurTime())
	self:PSet(client, "DodgeEnd", CurTime() + ROLL_DURATION)
	self:PSet(client, "RollImpulse", rollImpulse)
	self:PSet(client, "LandingRoll", false)
	self:PSet(client, "DodgeNext", CurTime() + DODGE_COOLDOWN)

	MarkDodge(client, dir)
end

function MOVEMENT:Move(client, mv)
	local dodgeDir = self:PGet(client, "DodgeDir", vector_origin)
	if (dodgeDir:LengthSqr() == 0) then return end
	if (client:IsAllowedToPowerDodge()) then
		return
	end

	local impulse = self:PGet(client, "RollImpulse", 0)
	if (impulse > 0 and math.abs(CurTime() - self:PGet(client, "DodgeStart", 0)) < 0.001) then
		mv:SetVelocity(ix.movement.Impulse(mv:GetVelocity(), dodgeDir, 0, impulse, ROLL_RETAIN))
	end

	local curVel = mv:GetVelocity()
	local multiplier = ix.movement.RunGate("RollSpeedMultiplier", client) or 1
	local targetVel = dodgeDir * self.rollSpeed * multiplier
	local projVel = curVel:Dot(dodgeDir) * dodgeDir

	local newVel = ix.movement.DampVector(projVel, targetVel, ROLL_BLEND, FrameTime())
		+ (curVel - projVel)

	mv:SetVelocity(newVel)
end

function MOVEMENT:CreateMove(client, cmd)
	local down = input.IsKeyDown(ix.movement.DodgeKey())
	local pressed = down and !self.dodgeKeyHeld and !ix.gratua.IsInputBlocked()

	self.dodgeKeyHeld = down

	if (pressed) then
		self.dodgePressUntil = CurTime() + PRESS_LATCH
	end

	if (self.dodgePressUntil and CurTime() < self.dodgePressUntil) then
		cmd:SetButtons(bit.bor(cmd:GetButtons(), IN_GRENADE1))
	end
end

hook.Add("CanPlayerMelee", "ix.gratuaMovement.Dodge", function(client)
	if (client.ixDodge) then
		return false
	end
end)

local function SuppressFootstep(client)
	if (client.ixDodge) then
		return true
	end
end

hook.Add("PlayerFootstep", "ix.gratuaMovement.Dodge", SuppressFootstep)
hook.Add("PlayerFootstepSuppress", "ix.gratuaMovement.Dodge", SuppressFootstep)

MOVEMENT.landingRollSequence = "wos_mma_roll"

function MOVEMENT:GetLandingSequence(client)
	return client:LookupSequence(self.landingRollSequence)
end

function MOVEMENT:StartLandingRoll(client)
	if (self:PGet(client, "DodgeDir", vector_origin):LengthSqr() > 0) then return end

	local cmd = client.GetCurrentCommand and client:GetCurrentCommand()
	local ang = (cmd and cmd.GetViewAngles) and cmd:GetViewAngles() or client:EyeAngles()

	local dir = Angle(0, ang.y, 0):Forward()
	dir:Normalize()

	self:PSet(client, "DodgeDir", dir)
	self:PSet(client, "DodgeStart", CurTime())
	self:PSet(client, "DodgeEnd", CurTime() + LANDING_ROLL_DURATION)
	self:PSet(client, "RollImpulse", 0)
	self:PSet(client, "LandingRoll", true)

	client.ixClampCamAng = RollAngle(dir)
	client.ixClampCamYawMin = -ROLL_LOOK_YAW
	client.ixClampCamYawMax = ROLL_LOOK_YAW
	client.ixClampCamPitch = ROLL_LOOK_PITCH
	client.ixClampCamTag = LOOK_TAG
	MarkDodge(client, dir)
end

local DUST_RANGE = 3000
local DUST_RANGE_SQR = DUST_RANGE * DUST_RANGE

local function BroadcastLandingDust(client)
	local origin = client:GetPos()
	local receivers = {}

	for _, target in ipairs(player.GetAll()) do
		if (target:GetPos():DistToSqr(origin) < DUST_RANGE_SQR) then
			receivers[#receivers + 1] = target
		end
	end

	if (#receivers == 0) then return end

	netstream.Start(receivers, "ixMoveLandDust", origin)
end

if (CLIENT) then
	netstream.Hook("ixMoveLandDust", function(origin)
		ParticleEffect("gael_dirt_land", origin, Angle(0, 0, 0))
	end)
end

function MOVEMENT:OnPlayerHitGround(client, inWater, onFloater, speed)
	local carried = math.max(speed, client:GetVelocity():Length2D())
	local rolling = ((speed > 450 and CommandKeyDown(client, IN_FORWARD)) or carried > ROLL_AUTO_SPEED)
		and !self:PGetEx(client, "SlamUsed", "slam", false)
		and !client:IsAllowedToPowerDodge()
	local hardLanding = (client:IsAllowedToPowerDodge()
		or (ix.movement.RunGate("CanEdgyLand", client, inWater, onFloater, speed) == true)) and speed > 500

	if (rolling) then
		client.ixLandRoll = CurTime()
		self:StartLandingRoll(client)
	end

	if (SERVER) then
		if (rolling) then
			client:PlayGestureAnimationEx(self.landingRollSequence, true, GESTURE_SLOT_CUSTOM, 1)
			client:AddGestureWeightTween(0, GESTURE_SLOT_CUSTOM, 2, "inOutSine", function() end)
			client:EmitSound(table.Random(rollLandSounds), 70, math.random(95, 110), 0.6)
		elseif (hardLanding) then
			client:EmitSound(
				"val/eldenring/malenia/land_heavy"..math.random(1, 4)..".mp3",
				100,
				math.random(90, 110),
				1,
				CHAN_BODY
			)
			client:PlayGestureAnimationEx("wos_mma_hardlanding", true, GESTURE_SLOT_CUSTOM, 1)
			client:AddGestureWeightTween(0, GESTURE_SLOT_CUSTOM, 1.75, "inOutSine", function() end)
		else
			client:PlayGestureAnimationEx("jump_land", true, GESTURE_SLOT_CUSTOM, 1)
		end
	end

	if (SERVER and hardLanding) then
		BroadcastLandingDust(client)
	end
end

function MOVEMENT:PlayerSpawn(client)
	self:PSet(client, "DodgeDir", vector_origin)
	self:PSet(client, "DodgeStart", 0)
	self:PSet(client, "DodgeEnd", 0)
	self:PSet(client, "RollImpulse", 0)
	self:PSet(client, "LandingRoll", false)
	self:PSet(client, "DodgeNext", 0)

	client.ixDodge = false
	client.ixDodgeStart = nil
	client.ixForceCamAng = nil
	ReleaseLook(client)
	client.ixLandRoll = nil
end

function MOVEMENT:EntityTakeDamage(client, dmginfo)
	if (client.ixLandRoll and (CurTime() - client.ixLandRoll) <= 0.3 and dmginfo:IsFallDamage()) then
		dmginfo:ScaleDamage(0)
	end
end
