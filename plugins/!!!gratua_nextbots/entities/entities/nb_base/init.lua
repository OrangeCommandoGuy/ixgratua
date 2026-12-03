AddCSLuaFile("shared.lua")

include("shared.lua")

ENT.fov = 60
ENT.maxVisionRange = 2500

ENT.maxSquad = 8

include("weapons.lua")
include("melee.lua")
include("guard.lua")
include("combat.lua")
include("combat_tactics.lua")
include("positioning.lua")
include("spatial.lua")
include("mobility.lua")
include("closequarters.lua")
include("saber.lua")
include("saber_locomotion.lua")
include("melee_ai.lua")
include("abilities.lua")
include("sniper.lua")
include("support.lua")
include("hearing.lua")
include("idle.lua")
include("vision.lua")
include("teamwork.lua")

include("unitClasses.lua")

function ENT:Initialize()
	self:InitPerception()
	self:SetupTraceCache()
	self:PreInit()

	self:TimersInit()
	ix.nextbotManager.Register(self)
	self:SetSolidMask(self.solidMask)
	self:SetCollisionGroup(COLLISION_GROUP_PLAYER)
	self:SetMaxHealth(self.startHealth)
	self:SetHealth(self:GetMaxHealth())
	self:AddFlags(FL_OBJECT)
	self:SetModel(self.nextbotModels[math.random(1, #self.nextbotModels)])
	self:ApplyHull()
	self:PrecachePP_Range()

	self.loco:SetStepHeight(self.stepHeight)
	self.loco:SetJumpHeight(self.jumpHeight)
	self.loco:SetGravity(self.locomotionGravity)

	self:SetStatement(1)

	if (self.bShouldManipulatePP) then
		self:TimerCreate("FaceEnemy_PP", 0.08, 0, function(this)
			if (this.nbLabFrozen) then return end
			if (this.observerLOD and !this:IsObserved()) then return end

			local enemy = this:GetEnemy()
			if (!enemy or !IsValid(enemy)) then return end

			local pos = this:CanSee(enemy) and enemy or this:GetEntityLastKnownPosition(enemy)
			if (!pos) then return end

			this:MovePPToTarget(pos)
		end)

		self:TimerCreate("FaceClosestTarget_PP", 0.04, 0, function(this)
			if (this.nbLabFrozen) then return end
			if (this.observerLOD and !this:IsObserved()) then return end
			if (this.currentState != "idle") then return end
			if (this:GetEnemy()) then return end

			local closestTarget = this.closestTarget
			if (!closestTarget or !IsValid(closestTarget)) then
				return
			end

			if (!this:CanSee(closestTarget)) then
				this:MovePPToTarget(this:EyePos() + this:GetForward() * 25 + this:GetUp() * -5)
				return
			end

			this:MovePPToTarget(closestTarget:GetPos())
		end)
	end

	if (!self.overrideVisionTimer) then
		self:TimerCreate("vision", math.Rand(0.9, 1.1), 0, function(this)
			if (this.nbLabFrozen) then return end
			if (!this.BehaveThread or !ix.nextbotManager.CanScan(this)) then return end

			local t0 = SysTime()
			this:RunVisionScan()

			ix.nextbotManager.ReportScan(SysTime() - t0)
		end)
	end

	self.baseProficiency = self.proficiency or ix.config.Get("nbProficiency", 2)
	self:SetProficiency(self.baseProficiency)
	self:PostInit()
end

function ENT:Think()
	if (self.nbLabFrozen) then return end

	return scripted_ents.Get("nb_core").Think(self)
end

function ENT:OnKilled(damageInfo)
	self:CancelAction("killed")
	self:OnBehaviourStopped()
	self:PreOnKilled(damageInfo)

	self:SetNoDraw(true)
	self:DrawShadow(false)

	hook.Call("OnNPCKilled", GAMEMODE, self, damageInfo:GetAttacker(), damageInfo:GetInflictor())

	if (self.equippedWeapon and IsValid(self.equippedWeapon)) then
		self.equippedWeapon:Remove()
	end

	if (self.equippedWeapon2 and IsValid(self.equippedWeapon2)) then
		self.equippedWeapon2:Remove()
	end

	local body = self:CreateRagdoll(damageInfo)
	local attacker = damageInfo:GetAttacker()

	self:AlertAllyDown(attacker)

	self:PostOnKilled(damageInfo)

	if (!self.nbLabRunID and self.bKillcamAllowed and IsValid(body) and IsValid(attacker) and attacker:IsPlayer()
		and attacker:GetPos():DistToSqr(self:GetPos()) > 160000
		and math.random(1, 100) <= ix.config.Get("killCamChance", 15)) then
		timer.Simple(0.01, function()
			if (IsValid(attacker) and IsValid(body)) then
				netstream.Start(attacker, "ixKillcam", body)
			end
		end)
	end

	self:Remove()
end

function ENT:OnRemove()
	self:CancelAction("removed")
	self:OnBehaviourStopped()
	scripted_ents.Get("nb_core").OnRemove(self)
end

function ENT:DrawDebugOverlay()
	local pos = self:GetPos() + Vector(0, 0, 82)
	local enemy = self:GetEnemy()
	local allies = self:GetNearbyAllies()
	local class = tostring((self.GetUnitClass and self:GetUnitClass()) or self:GetClass())

	local tactic = (self.currentState == "combat" and self.currentTactic) and (" / "..self.currentTactic) or ""
	debugoverlay.EntityTextAtPosition(pos, 0, "state: "..tostring(self.currentState)..tactic, 0.15, Color(255, 220, 120))

	debugoverlay.EntityTextAtPosition(
		pos,
		1,
		class.."  hp "..self:Health().."/"..self:GetMaxHealth(),
		0.15,
		Color(200, 200, 200)
	)

	debugoverlay.EntityTextAtPosition(
		pos,
		2,
		"enemy: "..(IsValid(enemy) and tostring(enemy) or "none"),
		0.15,
		Color(255, 150, 150)
	)

	local role = (self.teamRole and (self.teamRoleExpiry or 0) > CurTime()) and self.teamRole or "hold"

	local fm = self.currentFormation
	local fmText = ""
	if (fm and fm.expiry > CurTime()) then
		fmText = "  form: "..fm.shape..(fm.slot > 0 and ("#"..fm.slot) or " (lead)")

		local hold = self.formationHold
		if (hold and IsValid(hold.leader) and hold.leader != self) then
			local up = Vector(0, 0, 40)
			debugoverlay.Line(self:GetPos() + up, hold.leader:GetPos() + up, 0.15, Color(120, 230, 150), true)
		end
	end

	if ((self.formationDeployUntil or 0) > CurTime()) then
		fmText = fmText.." [deployed]"
	end

	debugoverlay.EntityTextAtPosition(pos, 3, "allies: "..#allies.."  role: "..role..fmText, 0.15, Color(150, 200, 255))

	local prof = ({"low", "average", "high"})[self.proficiency or 0] or "?"
	local off = {}

	for name, on in pairs(self.subsystems or {}) do
		if (on == false) then
			off[#off + 1] = name
		end
	end

	debugoverlay.EntityTextAtPosition(
		pos,
		4,
		"skill: "..prof..(#off > 0 and ("   off: "..table.concat(off, ",")) or ""),
		0.15,
		Color(180, 180, 180)
	)

	if (IsValid(enemy)) then
		local los = self:IsLineOfSightClear(enemy)
		local flags = {los and "LOS" or "blind"}

		if (!los) then
			flags[#flags + 1] = self:GetTimeSinceLastSeen(enemy) > self.advanceStaleTime and "stale" or "recent"
		end

		if (self:IsUnderFire()) then
			flags[#flags + 1] = "underFire"
		end

		if (self:IsTargetReloading(enemy)) then
			flags[#flags + 1] = "reloading"
		end

		if (select(2, self:CalculateTargetThreat(enemy, true))) then
			flags[#flags + 1] = "intense"
		end

		debugoverlay.EntityTextAtPosition(
			pos,
			5,
			table.concat(flags, " "),
			0.15,
			los and Color(120, 255, 120) or Color(255, 180, 90)
		)

		debugoverlay.Line(self:EyePos(), enemy:WorldSpaceCenter(), 0.15, Color(255, 60, 60), true)

		if (!los) then
			local lk = self:GetEntityLastKnownPosition(enemy)
			if (lk) then
				debugoverlay.Cross(lk, 18, 0.15, Color(255, 160, 60), true)
				debugoverlay.Line(self:EyePos(), lk, 0.15, Color(255, 160, 60), true)
			end
		end
	end

	for _, ally in ipairs(allies) do
		debugoverlay.Line(pos, ally:GetPos() + Vector(0, 0, 82), 0.15, Color(70, 110, 200), true)
	end
end
