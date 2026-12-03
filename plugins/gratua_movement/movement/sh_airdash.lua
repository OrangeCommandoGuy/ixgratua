local PLAYER = FindMetaTable("Player")

local DASH_SPEED = 520
local DASH_ADD = 380
local DASH_RETAIN = 0.35
local STAMINA_COST = 20
local COOLDOWN = 1.2
local GESTURE_RATE = 2

local LAND_FADE = 0.25

MOVEMENT:NetworkVar("Float", "AirDashNext")

function MOVEMENT:SetupMove(client, mv, cmd)
	if (!mv:KeyDown(IN_GRENADE1)) then return end
	if (client:OnGround()) then return end
	if (CurTime() < self:PGet(client, "AirDashNext", 0)) then return end
	if (client:IsAllowedToPowerDodge()) then return end
	if (ix.movement.State(client, "wallrun", "WallRunning", false)) then return end
	if (ix.movement.State(client, "grapple", "Anchor", vector_origin):LengthSqr() > 0) then return end
	if (ix.movement.RunGate("CanPlayerAirDash", client) == false) then return end

	local ang = mv:GetMoveAngles()
	local aFwd, aRight = ang:Forward(), ang:Right()
	local dir = Vector(0, 0, 0)
	if (mv:KeyDown(IN_FORWARD)) then
		dir = dir + aFwd
	end

	if (mv:KeyDown(IN_BACK)) then
		dir = dir - aFwd
	end

	if (mv:KeyDown(IN_MOVERIGHT)) then
		dir = dir + aRight
	end

	if (mv:KeyDown(IN_MOVELEFT)) then
		dir = dir - aRight
	end

	if (dir:Length() < 0.1) then
		dir = aFwd
	end

	dir.z = math.Clamp(dir.z, -0.2, 0.35)
	dir:Normalize()

	if (!ix.stamina.Consume(client, STAMINA_COST)) then return end

	mv:SetVelocity(ix.movement.Impulse(mv:GetVelocity(), dir, DASH_ADD, DASH_SPEED, DASH_RETAIN))
	self:PSet(client, "AirDashNext", CurTime() + COOLDOWN)

	if (SERVER) then
		client:EmitSound("val/eldenring/malenia/dash.mp3", 80, math.random(95, 110), 0.5, CHAN_AUTO)
		client:PlayGestureAnimationEx("jet_evade", true, GESTURE_SLOT_JUMP, 1, 0, GESTURE_RATE)
	end

	hook.Run("OnPlayerAirDash", client, dir)
end

function MOVEMENT:OnPlayerHitGround(client)
	self:PSet(client, "AirDashNext", 0)

	if (SERVER) then
		client:AddGestureWeightTween(0, GESTURE_SLOT_JUMP, LAND_FADE, "inOutSine", function() end)
	end
end
