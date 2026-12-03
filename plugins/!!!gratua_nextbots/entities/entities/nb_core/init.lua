AddCSLuaFile("cl_init.lua")
AddCSLuaFile("footsteps.lua")
AddCSLuaFile("shared.lua")
AddCSLuaFile("faction.lua")
AddCSLuaFile("timers.lua")
AddCSLuaFile("cl_hud.lua")
AddCSLuaFile("control.lua")

include("shared.lua")
include("faction.lua")
include("footsteps.lua")
include("statuses.lua")

ENT.bDebug = false

ENT.solidMask = MASK_NPCSOLID_BRUSHONLY
ENT.nextbotModels = {}
ENT.startHealth = 100

ENT.moveSpeed = 100
ENT.moveSpeedMultiplier = 2
ENT.stepHeight = 24
ENT.locomotionGravity = 1000
ENT.jumpHeight = 58

ENT.moveAcceleration = 600
ENT.moveDeceleration = 600

ENT.arriveSlowRadius = 120
ENT.arriveMinSpeedFrac = 0.15

ENT.bShouldManipulatePP = true
ENT.ppRangeToCache = {
	["head_yaw"] = true,
	["head_pitch"] = false,
	["aim_yaw"] = true,
	["aim_pitch"] = false
}

ENT.bCustomRagdollCreation = false
ENT.bRagdollNoPickup = true
ENT.ragdollLiveTime = 10

ENT.bKillcamAllowed = true

ENT.hullMins = Vector(-16, -16, 0)
ENT.hullMaxs = Vector(16, 16, 72)

include("timers.lua")
include("movement.lua")
include("control.lua")
include("statement.lua")
include("barks.lua")
include("animation.lua")
include("behaviour.lua")
include("dialogue.lua")
include("ragdoll.lua")

function ENT:PreInit() end
function ENT:PostInit() end
function ENT:PreOnKilled() end
function ENT:PostOnKilled() end

function ENT:SetupSubsystems() end

function ENT:ApplyHull()
	self:SetCollisionBounds(self.hullMins, self.hullMaxs)
end

ENT.hullLifts = {0, 8, 16, 32, 48}
ENT.hullNudges = {
	Vector(0, 0, 0),
	Vector(24, 0, 0),
	Vector(-24, 0, 0),
	Vector(0, 24, 0),
	Vector(0, -24, 0)
}
ENT.unstickInterval = 0.5

function ENT:IsHullFree(pos)
	local mins, maxs = self:GetCollisionBounds()

	return !util.TraceHull({
		start = pos,
		endpos = pos,
		mins = mins,
		maxs = maxs,
		filter = self,
		mask = self.solidMask
	}).StartSolid
end

function ENT:FindFreeHullPos(pos)
	for i = 1, #self.hullLifts do
		for j = 1, #self.hullNudges do
			local candidate = pos + self.hullNudges[j] + Vector(0, 0, self.hullLifts[i])

			if (self:IsHullFree(candidate)) then return candidate end
		end
	end

	local area = navmesh.IsLoaded() and navmesh.GetNearestNavArea(pos, false, 400, false, true)

	if (IsValid(area)) then
		local candidate = area:GetCenter() + Vector(0, 0, 8)

		if (self:IsHullFree(candidate)) then return candidate end
	end
end

ENT.fallChecks = 2

function ENT:UnstickCheck()
	if ((self.nextUnstick or 0) > CurTime()) then return end
	self.nextUnstick = CurTime() + self.unstickInterval

	local pos = self:GetPos()

	if (self.loco:IsOnGround()) then
		self.stuckChecks = 0
		self.airChecks = 0

		if (self:IsHullFree(pos)) then
			self.lastGroundPos = pos
		end

		return
	end

	self.airChecks = (self.airChecks or 0) + 1

	if (self:IsHullFree(pos)) then
		self.stuckChecks = 0

		if ((self.noFallRecoverUntil or 0) > CurTime()) then
			self.airChecks = 0

			return
		end

		if (self.airChecks >= self.fallChecks and self.lastGroundPos) then
			self:SetPos(self.lastGroundPos)
			self.loco:SetVelocity(vector_origin)
			self.airChecks = 0
		end

		return
	end

	self.stuckChecks = (self.stuckChecks or 0) + 1

	if (self.stuckChecks < 2) then return end

	local free = self:FindFreeHullPos(pos) or self.lastGroundPos
	if (!free) then return end

	self:SetPos(free)
	self.loco:SetVelocity(vector_origin)
	self.stuckChecks = 0
	self.airChecks = 0
end

function ENT:InitDefenceLayers()
	if (ix.nbArmor) then
		ix.nbArmor.Set(self, self.startArmor or 0)
	end

	if (!self.SetMaxShield) then return end

	self.ixShieldNoRegen = self.shieldRegen == false

	if ((self.startShield or 0) > 0) then
		self:SetMaxShield(self.startShield)
		self:RestoreShield(true)
	end
end

function ENT:Initialize()
	self:PreInit()

	self:TimersInit()
	ix.nextbotManager.Register(self)
	self:SetSolidMask(self.solidMask)
	self:SetCollisionGroup(COLLISION_GROUP_PLAYER)
	self:SetMaxHealth(self.startHealth)
	self:SetHealth(self:GetMaxHealth())
	self:InitDefenceLayers()
	self:AddFlags(FL_OBJECT)
	if (self.nextbotModels[1]) then
		self:SetModel(self.nextbotModels[math.random(#self.nextbotModels)])
	end

	self:ApplyHull()
	self:PrecachePP_Range()

	self.loco:SetStepHeight(self.stepHeight)
	self.loco:SetJumpHeight(self.jumpHeight)
	self.loco:SetGravity(self.locomotionGravity)

	self:SetStatement(1)

	self:SetupSubsystems()
	self:PostInit()
end

function ENT:OnKilled(damageInfo)
	self:PreOnKilled(damageInfo)

	self:SetNoDraw(true)
	self:DrawShadow(false)

	hook.Call("OnNPCKilled", GAMEMODE, self, damageInfo:GetAttacker(), damageInfo:GetInflictor())

	self:CreateRagdoll(damageInfo)

	self:PostOnKilled(damageInfo)

	self:Remove()
end

function ENT:OnHint(kind, pos, emitter, observedAt)
	if (!self.OnHeardSound) then return end

	self:OnHeardSound(pos, kind == "explosion" and 140 or 100, emitter, observedAt)
end

function ENT:OnRemove()
	self:TimersCleanup()
	self:ReleaseHeldSpot()
	ix.nextbotManager.Unregister(self)

	if (self.nbSquad) then
		self.nbSquad:RemoveMember(self)
	end
end

function ENT:BodyUpdate()
	if (self.observerLOD and !self:IsObserved()) then return end

	local t = ix.nextbotManager.PhaseStart()

	if (!self.UpdateSaberLocomotion or !self:UpdateSaberLocomotion()) then
		self:BodyMoveXY()
	end

	ix.nextbotManager.PhaseEnd("body", t)
end

function ENT:Think()
	if (self.possessed) then return end

	if (self:GetPos().z < -16384) then
		ErrorNoHalt("[gratua_nextbots] "..tostring(self).." fell out of the world - removing\n")
		self:Remove()
		return
	end

	self:UnstickCheck()
	self:StatusStunCheck()

	if (self.UpdateDroneOrders) then
		self:UpdateDroneOrders()
	end

	if (!self.nbStunned and !(self.InMobilitySequence and self:InMobilitySequence())) then
		self:ReconcileLocoActivity()
		self:StrideFootsteps()
	end

	self:BehavePVSCheck()
	self:OnThink()
end

function ENT:OnThink() end
