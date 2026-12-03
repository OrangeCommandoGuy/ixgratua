ENT.meleeOnReach = "default"

ENT.subsystems = {
	separation = true,
	suppression = true,
	reposition = true,
	staleAdvance = true,
	targetSwitch = true,
	predictedSearch = true
}

function ENT:IsCombatActionCurrent(token)
	if (self.nbLabFrozen) then return false end
	if (!token) then return self.nbAction == nil end
	return self:IsActionCurrent(token)
end

function ENT:SubsystemOn(name)
	return self.subsystems[name] != false
end

function ENT:HealthFraction()
	return self:Health() / self:GetMaxHealth()
end

ENT.aimTolerance = 0.5
ENT.aimErrorMul = 1

function ENT:IsFacingPos(pos)
	local dir = pos - self:WorldSpaceCenter()
	dir.z = 0
	if (dir:LengthSqr() < 1) then return true end
	dir:Normalize()

	local fwd = self:GetForward()
	fwd.z = 0
	fwd:Normalize()

	return fwd:Dot(dir) >= self.aimTolerance
end

function ENT:CanShootAt(target)
	if (!IsValid(target)) then return false end
	local observation = self:GetCombatObservation(target)
	if (!observation or !observation.visible or !self:IsLineOfSightClear(target)) then return false end
	return self:IsFacingPos(observation.eyePosition or observation.position)
end

ENT.leadFactor = 1
ENT.leadMaxTime = 0.6

function ENT:GetLeadPoint(enemy)
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return end
	local aimPos = observation.eyePosition or observation.position
	if ((self.leadFactor or 0) <= 0 or !observation.velocity) then return aimPos end
	local weapon = self.equippedWeapon
	local speed = weapon and weapon.projSpeed
	if (!speed or speed <= 0) then return aimPos end
	local flight = math.min(self:GetPos():Distance(observation.position) / speed, self.leadMaxTime)
	return aimPos + observation.velocity * flight * self.leadFactor
end

function ENT:FireAtEnemy(enemy)
	if (!self:CanShootAt(enemy)) then return false end
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return false end
	local rand = VectorRand(-1, 1)
	rand.z = 0.001
	local velocity = observation.velocity
	local offset = rand * (velocity and velocity:Length() or 0) * 0.5
		* (self:GetPos():Distance(observation.position) / 500) * self.aimErrorMul

	return self:ShootWithoutBreakingCoroutine(self:GetLeadPoint(enemy) + offset)
end

function ENT:GetFlankPos(enemy)
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return end
	local fromEnemy = self:GetPos() - observation.position
	fromEnemy.z = 0

	local range = math.Clamp(fromEnemy:Length(), 350, 800)
	local ang = fromEnemy:Angle()
	ang.y = ang.y + math.Rand(40, 90) * (math.random() < 0.5 and 1 or -1)

	local pos = observation.position + ang:Forward() * range

	local area = navmesh.GetNearestNavArea(pos)

	return area and area:GetClosestPointOnArea(pos) or pos
end

function ENT:GetRetreatPos(enemy)
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return end
	local away = self:GetPos() - observation.position
	away.z = 0
	away:Normalize()

	local goal = self:GetPos() + away * math.Rand(500, 900)
	local area = navmesh.GetNearestNavArea(goal)

	return area and area:GetClosestPointOnArea(goal) or goal
end

ENT.reachableThreshold = 120
ENT.reachableClimb = 48
ENT.backoffStep = 250
ENT.backoffMaxRange = 1400

function ENT:IsEnemyReachable(enemy)
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return false end
	if (!IsValid(enemy)) then return false end

	if (self.lastReachEnemy == enemy
		and self.lastReachSerial == observation.serial
		and CurTime() < (self.nextReachCheck or 0)) then
		return self.lastReachable
	end

	self.nextReachCheck = CurTime() + 0.25
	self.lastReachEnemy = enemy
	self.lastReachSerial = observation.serial

	local goal = observation.position
	local area = navmesh.GetNearestNavArea(goal)

	if (!IsValid(area)) then
		self.lastReachable = false
	else
		local pt = area:GetClosestPointOnArea(goal)
		self.lastReachable = Vector(goal.x - pt.x, goal.y - pt.y, 0):Length() <= self.reachableThreshold
			and (goal.z - pt.z) <= self.reachableClimb
	end

	return self.lastReachable
end

function ENT:GetBackoffPos(enemy)
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return end
	local away = self:GetPos() - observation.position
	away.z = 0

	if (away:Length() < 1) then
		away = self:GetForward()
	end
	away:Normalize()

	local goal = self:GetPos() + away * self.backoffStep
	local area = navmesh.GetNearestNavArea(goal)

	return area and area:GetClosestPointOnArea(goal) or goal
end

function ENT:GetApproachPos(enemy)
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return end

	return self:NavClamp(observation.position)
end

function ENT:EngageUnreachable(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	if (!IsValid(enemy)) then return "failed" end

	if (self:IsLineOfSightClear(enemy)) then
		self:Bark("suppress")
		self:FacePos(observation.eyePosition or observation.position, true)
		if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
		self:FireAtEnemy(enemy)
		coroutine.wait(math.Rand(0.3, 0.7))

		return "ok"
	end

	local spot = self:FindFiringPosition(enemy)
	if (!spot and self:GetPos():Distance(observation.position) < self.backoffMaxRange) then
		spot = self:GetBackoffPos(enemy)
	end

	if (!spot and self:GetPos():Distance(observation.position) > self:GetPreferredRange()) then
		self:SnapshotSituation()

		return self:MoveToPos2(self:GetApproachPos(enemy), true, {tolerance = self:GetPreferredRange()}, function()
			if (!self:IsCombatActionCurrent(action)) then return true end
			observation = self:GetCombatObservation(enemy)
			if (!observation) then return true end
			if (!self:IsTargetAlive(enemy) or self:ShouldRethink()) then return true end
			if (self:IsLineOfSightClear(enemy)) then
				self.loco:FaceTowards(observation.position)
				self:FireAtEnemy(enemy)

				return true
			end

			return self:IsEnemyReachable(enemy)
		end)
	end

	if (!spot) then
		coroutine.wait(0.3)

		return "failed"
	end

	self:SnapshotSituation()

	return self:MoveToPos2(spot, true, {tolerance = 56}, function()
		if (!self:IsCombatActionCurrent(action)) then return true end
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return true end
		if (!self:IsTargetAlive(enemy)) then return true end
		if (self:IsLineOfSightClear(enemy)) then
			self.loco:FaceTowards(observation.position)
			self:FireAtEnemy(enemy)
		end

		return self:IsLineOfSightClear(enemy) or self:IsEnemyReachable(enemy)
	end)
end

ENT.preferredRange = 500
ENT.preferredRangeSlack = 1.35

function ENT:GetPreferredRange()
	local weapon = self.equippedWeapon

	return (weapon and weapon.preferredRange) or self.preferredRange
end

function ENT:IsFarOut(enemy)
	local observation = self:GetCombatObservation(enemy)
	return observation != nil
		and self:GetPos():Distance(observation.position) > self:GetPreferredRange() * self.preferredRangeSlack
end

ENT.strafeFlipMin = 0.9
ENT.strafeFlipMax = 1.8
ENT.underFireTime = 1.5

function ENT:IsUnderFire()
	return CurTime() - (self.lastUnderFire or -10) < self.underFireTime
end

ENT.flankReactTime = 3
ENT.flankDotThreshold = 0.2

function ENT:IsFlanked()
	return CurTime() - (self.lastFlankedTime or -10) < self.flankReactTime
end

ENT.flinchGestures = {}

function ENT:OnAttacked(dmginfo, observation)
	local attacker = dmginfo:GetAttacker()
	if (self.nbLabFrozen or (ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(self, attacker))) then return end
	if (!IsValid(attacker) or !self:CheckPotentialEnemy(attacker)) then return end

	self.lastAttackDamageInfo = dmginfo
	self.lastUnderFire = CurTime()
	self:NoteAttacker(attacker)

	if (!self.meleeOnly and self.MobilityReact) then
		self:MobilityReact(attacker)
	end

	if (type(observation) == "table") then
		self:ObserveTarget(attacker, {
			position = observation.position,
			observedAt = observation.observedAt,
			source = "damage"
		})
	end

	local known = self:GetCombatObservation(attacker)
	local fresh = known and CurTime() - known.observedAt <= self.underFireTime
	if (fresh and known.visible) then
		self:AddTarget(attacker)
	elseif (!self:GetEnemy() and !self:HaveTargets() and self.currentState == "idle" and self.states and self.states.search) then
		self:Transition("search", true, fresh and known.position or self:GetPos(), fresh and attacker or nil)
	end

	if (fresh and attacker != self:GetEnemy()) then
		local toAttacker = known.position - self:GetPos()
		toAttacker.z = 0

		if (toAttacker:LengthSqr() > 1) then
			local fwd = self:GetForward()
			fwd.z = 0

			if (fwd:GetNormalized():Dot(toAttacker:GetNormalized()) < self.flankDotThreshold) then
				self.lastFlankedTime = CurTime()
			end
		end
	end
end

function ENT:OnInjured(dmginfo, observation)
	local attacker = dmginfo:GetAttacker()
	if (self.nbLabFrozen or (ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(self, attacker))) then return end

	if (!self.meleeOnly and #self.flinchGestures > 0) then
		self:AddToBehaviourUpdate(function()
			local flinchGesture = self.flinchGestures[math.random(1, #self.flinchGestures)]
			self:DoGesture(flinchGesture, true)
		end)
	end

	if (self.lastAttackDamageInfo != dmginfo or observation) then
		self:OnAttacked(dmginfo, observation)
	end
end

ENT.minCommit = 0.2
ENT.rethinkInterval = 2

function ENT:SnapshotSituation()
	self.sitHurt = self:HealthFraction() < 0.35
	self.sitFire = self:IsUnderFire()
	self.sitFlank = self:IsFlanked()
	self.tacticUntil = CurTime() + self.minCommit
	self.rethinkBy = CurTime() + self.rethinkInterval
end

function ENT:ShouldRethink()
	if (ix.nbDangers.GetNearest(self:GetPos(), self.dangerSenseRange, self)) then return true end

	if (CurTime() < (self.tacticUntil or 0)) then return false end
	if (CurTime() > (self.rethinkBy or 0)) then return true end

	return (self:HealthFraction() < 0.35 and !self.sitHurt) or (self:IsUnderFire() and !self.sitFire)
		or (self:IsFlanked() and !self.sitFlank) or self:IsWhiffing()
end

ENT.strafeStallFlip = 0.3

function ENT:StrafeFire(enemy, duration)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	if (!IsValid(enemy)) then return end

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:SetLocoActivity("run")
	self:SnapshotSituation()

	local endTime = CurTime() + (duration or math.Rand(1.5, 2.5))
	local dir = (math.random() < 0.5) and 1 or -1
	local nextFlip = 0

	local stalledSince

	while (self:IsCombatActionCurrent(action) and CurTime() < endTime and self:IsTargetAlive(enemy) and !self:ShouldRethink()) do
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return "noContact" end
		local stalled = self:GetVelocity():Length2D() < self.locoStillSpeed

		if (stalled) then
			stalledSince = stalledSince or CurTime()
		else
			stalledSince = nil
		end

		if (stalledSince and CurTime() - stalledSince > self.strafeStallFlip) then
			dir = -dir
			nextFlip = CurTime() + math.Rand(0.6, 1.2)
			stalledSince = nil
		end

		if (CurTime() > nextFlip or self.loco:IsStuck()) then
			if (self.loco:IsStuck()) then
				self.loco:ClearStuck()
				self:HandleStuck()
				if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
			end

			dir = -dir
			nextFlip = CurTime() + math.Rand(self.strafeFlipMin, self.strafeFlipMax)
		end

		local toEnemy = observation.position - self:GetPos()
		toEnemy.z = 0
		local range = toEnemy:Length()
		toEnemy:Normalize()

		local hold = self:GetPreferredRange()
		local radial = 0
		if (range > hold + 150) then
			radial = 0.7
		elseif (range < hold - 150) then
			radial = -0.7
		end

		local moveDir = (toEnemy:Cross(vector_up) * dir + toEnemy * radial):GetNormalized()

		self.loco:Approach(self:NavClamp(self:GetPos() + moveDir * 140), 1)
		self.loco:FaceTowards(observation.position)

		self:FireAtEnemy(enemy)

		coroutine.yield()
	end

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:SetLocoActivity("idle")
end

ENT.engageStyle = "hold"

function ENT:DoEngage(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!IsValid(enemy) or !observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	self:SnapshotSituation()
	if (self.ChargedOpener) then
		self:ChargedOpener(enemy)
	end
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	local advancing = self.engageBounds and self:IsFarOut(enemy)
		and self:ClaimRole("advance", self:GetMaxAdvancers(), self.commsRange, self.boundRoleTime) or false
	local spot, reason = self:GetFightSpot(enemy, advancing)
	if (reason == "deferred" or reason == "rejectedHull" or reason == "rejectedPath" or reason == "rejectedLOS") then return reason end
	local outcome

	if (spot) then
		outcome = self:MoveToFightSpot(enemy, spot)
	elseif (!observation.visible and !self:IsUnderFire()) then
		outcome = self:MoveToPos2(observation.position, true, {tolerance = self:GetPreferredRange(), lookahead = 200}, function()
			if (!self:IsCombatActionCurrent(action) or !self:IsTargetAlive(enemy)) then return true end
			local current = self:GetCombatObservation(enemy)
			if (!current) then return true end
			self:FireAtEnemy(enemy)

			return current.visible or self:IsUnderFire() or self:ShouldRethink()
		end)
	end
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	if (outcome == "failed" or outcome == "deferred" or outcome == "stuck" or outcome == "timeout") then return outcome end
	if (!self:IsTargetAlive(enemy) or self:ShouldRethink()) then return "interrupted" end
	if (self.engageStyle == "strafe" or !self.HoldAndFire) then
		self:StrafeFire(enemy)
	else
		self:HoldAndFire(enemy)
	end
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	if (advancing) then
		self:ReleaseRole()
	end

	return outcome
end

function ENT:DoPush(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!IsValid(enemy) or !observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	self:SnapshotSituation()
	if (self.ChargedOpener) then
		self:ChargedOpener(enemy)
	end
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	local outcome = self:MoveToPos2(observation.position, true, {tolerance = 10, lookahead = 200}, function()
		if (!self:IsCombatActionCurrent(action) or !self:IsTargetAlive(enemy) or self:HealthFraction() < 0.35) then return true end
		local current = self:GetCombatObservation(enemy)
		if (!current) then return true end
		self.loco:FaceTowards(current.position)
		self:FireAtEnemy(enemy)
		return self:ShouldRethink()
	end)
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	observation = self:GetCombatObservation(enemy)
	if (outcome == "ok" and observation and observation.visible and self:IsLineOfSightClear(enemy)
		and self:IsTargetAlive(enemy) and self:CanMelee(enemy, self.meleeOnReach)) then
		self:MeleeAttack(self.meleeOnReach or "default")
		if (self:IsCombatActionCurrent(action)) then
			self:Attack(math.random(4, 8), enemy)
		end
	end

	return outcome
end

function ENT:DoFlank(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	if (!IsValid(enemy)) then return end

	self:Bark("flank")
	self:SnapshotSituation()
	if (self.ChargedOpener) then
		self:ChargedOpener(enemy)
	end
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	local outcome = self:MoveToPos2(self:GetFlankPos(enemy), true, {tolerance = 60}, function()
		if (!self:IsCombatActionCurrent(action)) then return true end
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return true end
		if (!self:IsTargetAlive(enemy) or self:ShouldRethink()) then return true end
		if (self:IsLineOfSightClear(enemy)) then
			self.loco:FaceTowards(observation.position)
		end
		self:FireAtEnemy(enemy)
	end)
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end

	return outcome
end

function ENT:FormationContact(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return false end
	if (self:IsUnderFire()) then return true end

	return self:IsLineOfSightClear(enemy) and self:GetPos():Distance(observation.position) < self:GetEffectiveRange()
end

function ENT:RunFormationAdvance(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return false end
	if (!IsValid(enemy)) then return false end

	if (self:HealthFraction() < 0.35) then return false end
	if (ix.nbDangers.GetNearest(self:GetPos(), self.dangerSenseRange, self)) then return false end
	if (self:FormationContact(enemy)) then return false end

	local shape, _, leader = self:ResolveFormation("advanceFormations", nil, observation.position)
	if (!shape or !IsValid(leader)) then return false end
	if (self:FormationDeployed(leader)) then return false end

	self:SnapshotSituation()

	if (leader == self) then
		self:LeadFormationAdvance(enemy)
	else
		self:HoldFormationSlot(enemy)
	end

	return true
end

function ENT:LeadFormationAdvance(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	local slack = self.formationSlotTolerance * 3
	local marchUntil = CurTime() + self.formationMarchTime

	while (self:IsCombatActionCurrent(action)) do
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return "noContact" end
		local shape, _, leader = self:ResolveFormation("advanceFormations", nil, observation.position)
		if (!shape or leader != self) then break end
		if (!self:IsTargetAlive(enemy) or self:HealthFraction() < 0.35) then break end
		if (ix.nbDangers.GetNearest(self:GetPos(), self.dangerSenseRange, self)) then break end
		if (CurTime() > marchUntil) then
			self:DesignateDeploy()

			break
		end

		if (self:FormationContact(enemy)) then
			self:DesignateDeploy()
			break
		end

		self:NoteFormation(shape, 0)

		local assembled = self:FormationAssembled(shape, self.commsRange, observation.position, slack)
		local stepUntil = CurTime() + self.formationLeaderStep
		if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
		self:MoveToPos2(observation.position, true, {
			tolerance = self.formationBreakRange,
			speedScale = self.formationLeaderSpeed * (assembled and 1 or self.formationCreepFactor)
		}, function()
			if (!self:IsCombatActionCurrent(action)) then return true end
			observation = self:GetCombatObservation(enemy)
			if (!observation) then return true end
			if (!self:IsTargetAlive(enemy)) then return true end
			if (self:IsLineOfSightClear(enemy)) then
				self.loco:FaceTowards(observation.position)
				self:FireAtEnemy(enemy)
			end

			return CurTime() > stepUntil
		end)

		coroutine.wait(0.05)
	end

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:NoteFormation(nil)
end

function ENT:HoldFormationSlot(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	local marchUntil = CurTime() + self.formationMarchTime

	while (self:IsCombatActionCurrent(action)) do
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return "noContact" end
		local shape, slot, leader, index = self:ResolveFormation(
			"advanceFormations",
			nil,
			IsValid(enemy) and observation.position or nil
		)
		if (!shape or !IsValid(leader) or leader == self) then break end
		if (self:FormationDeployed(leader)) then break end
		if (!self:IsTargetAlive(enemy) or self:HealthFraction() < 0.35) then break end
		if (ix.nbDangers.GetNearest(self:GetPos(), self.dangerSenseRange, self)) then break end
		if (CurTime() > marchUntil or self:FormationContact(enemy)) then break end

		self:NoteFormation(shape, index)
		self:StepTowardSlot(slot)

		if (self:IsLineOfSightClear(enemy)) then
			self.loco:FaceTowards(observation.position)
			self:FireAtEnemy(enemy)
		end

		coroutine.wait(self.formationTickInterval)
	end

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:NoteFormation(nil)
end

function ENT:DoSuppress(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	if (!IsValid(enemy)) then return end

	if (self:IsUnderFire()) then
		if (self.engageStyle == "strafe" or !self.HoldAndFire) then
			self:StrafeFire(enemy, math.Rand(1, 2))
		else
			self:HoldAndFire(enemy, math.Rand(1, 2))
		end

		return
	end

	if (self.ChargedOpener) then
		self:ChargedOpener(enemy)
	end
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:Bark("suppress")

	if (self:SubsystemOn("reposition") and math.random() < self.suppressRepositionChance) then
		local spot, reason = self:GetFightSpot(enemy)
		if (reason == "deferred" or reason == "rejectedHull" or reason == "rejectedPath" or reason == "rejectedLOS") then return reason end
		if (!spot) then
			spot = self:FindFiringPosition(enemy)
		end
		if (spot) then
			self:SnapshotSituation()
			if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
			local outcome = self:MoveToFightSpot(enemy, spot)
			if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
			if (outcome != "ok" and outcome != "close") then return outcome end
			if (!self:IsTargetAlive(enemy) or self:ShouldRethink()) then return end
		end
	end

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:SetLocoActivity(self:GetPos():Distance(observation.position) < 300 and "idle" or "crouch")
	self:FacePos(observation.eyePosition or observation.position, true)
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:SnapshotSituation()

	local endTime = CurTime() + math.Rand(1.5, 3)
	while (self:IsCombatActionCurrent(action) and CurTime() < endTime and self:IsTargetAlive(enemy)) do
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return "noContact" end
		if (self:GetPos():Distance(observation.position) < 200 or self:ShouldRethink()) then break end

		local los = self:IsLineOfSightClear(enemy)
		local aimPos = los and (observation.eyePosition or observation.position) or self:GetEntityLastKnownPosition(enemy)
		if (aimPos) then
			self.loco:FaceTowards(aimPos)

			if (self:IsFacingPos(aimPos)) then
				local scatter = (los and 25 or 25 + (1 - self:GetMemoryConfidence(enemy)) * 120) * self.aimErrorMul
				self:ShootWithoutBreakingCoroutine(aimPos + VectorRand(-1, 1) * scatter)
			end
		end

		coroutine.yield()
	end

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:SetLocoActivity("idle")
end

ENT.coverSearchRadius = 900
ENT.coverSampleCount = 14
ENT.peekSearchRadius = 160
ENT.peekSampleCount = 12

function ENT:SampleNavStances(radius, sampleCount, accept, score)
	if (!navmesh.IsLoaded()) then return end

	local origin = self:GetPos()
	local areas = navmesh.Find(origin, radius, self.loco:GetStepHeight(), self.loco:GetDeathDropHeight())
	if (!areas or #areas == 0) then return end

	local best, bestScore

	for i = 1, math.min(sampleCount, #areas) do
		local area = areas[math.random(#areas)]
		if (!IsValid(area)) then continue end

		local groundPos = area:GetRandomPoint()
		if (!accept(groundPos + Vector(0, 0, 50))) then continue end

		local s = score and score(groundPos) or -origin:DistToSqr(groundPos)
		if (!bestScore or s > bestScore) then
			best, bestScore = groundPos, s
		end
	end

	return best
end

function ENT:FindCoverPos(enemy)
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return end
	if (!IsValid(enemy)) then return end

	local enemyEye = observation.eyePosition or observation.position
	local bsp = NikNaks and NikNaks.CurrentMap
	local origin = self:GetPos()
	local anchor = self.GetSquadAnchor and self:GetSquadAnchor() or nil

	return self:SampleNavStances(self.coverSearchRadius, self.coverSampleCount, function(standPos)
		if (bsp and bsp:PVSCheck(enemyEye, standPos) == false) then return true end

		return util.TraceLine({start = enemyEye, endpos = standPos, mask = MASK_SOLID_BRUSHONLY}).Hit
	end, function(groundPos)
		return -origin:Distance(groundPos) / 100 - (self.SquadBias and self:SquadBias(groundPos, anchor) or 0)
	end)
end

function ENT:FindPeekPos(enemy)
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return end
	if (!IsValid(enemy)) then return end

	local enemyEye = observation.eyePosition or observation.position

	return self:SampleNavStances(self.peekSearchRadius, self.peekSampleCount, function(standPos)
		return !util.TraceLine({start = standPos, endpos = enemyEye, mask = MASK_SOLID_BRUSHONLY}).Hit
	end)
end

ENT.suppressRepositionChance = 0.25
ENT.repositionSearchRadius = 320
ENT.repositionSampleCount = 10
ENT.repositionMinDist = 120

function ENT:FindFiringPosition(enemy)
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return end
	if (!IsValid(enemy)) then return end

	local enemyEye = observation.eyePosition or observation.position
	local origin = self:GetPos()

	return self:SampleNavStances(self.repositionSearchRadius, self.repositionSampleCount, function(standPos)
		if (util.TraceLine({start = standPos, endpos = enemyEye, mask = MASK_SOLID_BRUSHONLY}).Hit) then return false end

		return standPos:DistToSqr(origin) > self.repositionMinDist * self.repositionMinDist
	end)
end

function ENT:DoTakeCover(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	if (!IsValid(enemy)) then return end

	local cover = self:FindCoverPos(enemy)
	if (!cover) then
		self:DoRetreat(enemy)
		return
	end

	self:Bark("cover")
	self:SnapshotSituation()

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:MoveToPos2(cover, true, {tolerance = 40}, function()
		if (!self:IsCombatActionCurrent(action)) then return true end
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return true end
		if (!self:IsTargetAlive(enemy) or self:ShouldRethink()) then return true end
		if (self:IsLineOfSightClear(enemy)) then
			self.loco:FaceTowards(observation.position)
			self:FireAtEnemy(enemy)
		end
	end)

	if (!self:IsTargetAlive(enemy)) then return end

	local cycles = math.random(self.peekCyclesMin, self.peekCyclesMax)
	for _ = 1, cycles do
		if (!self:IsTargetAlive(enemy) or self:ShouldRethink()) then break end

		if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
		self:SetLocoActivity("crouch")
		self:FacePos(observation.eyePosition or observation.position, true)
		if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
		local duckUntil = CurTime() + math.Rand(self.peekDuckMin, self.peekDuckMax)
		while (self:IsCombatActionCurrent(action)
			and CurTime() < duckUntil
			and self:IsTargetAlive(enemy)
			and !self:ShouldRethink()) do
			observation = self:GetCombatObservation(enemy)
			if (!observation) then return "noContact" end
			if (self:CanShootAt(enemy)) then
				self:FireAtEnemy(enemy)
			end

			coroutine.yield()
		end

		if (!self:IsTargetAlive(enemy) or self:ShouldRethink()) then break end

		if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
		self:DoPeek(enemy, cover)
	end

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:SetLocoActivity("idle")
end

ENT.peekCyclesMin = 1
ENT.peekCyclesMax = 3
ENT.peekDuckMin = 0.6
ENT.peekDuckMax = 1.3
ENT.peekFireTime = 1.2

function ENT:DoPeek(enemy, coverPos)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	if (!IsValid(enemy)) then return end

	local peekPos = self:FindPeekPos(enemy)
	if (peekPos) then
		if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
		self:SetLocoActivity("run")
		if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
		self:MoveToPos2(peekPos, true, {tolerance = 24}, function()
			if (!self:IsCombatActionCurrent(action)) then return true end
			observation = self:GetCombatObservation(enemy)
			if (!observation) then return true end
			if (!self:IsTargetAlive(enemy) or self:ShouldRethink()) then return true end
			if (self:IsLineOfSightClear(enemy)) then
				self.loco:FaceTowards(observation.position)
				self:FireAtEnemy(enemy)
			end
		end)
	end

	if (!self:IsTargetAlive(enemy) or self:ShouldRethink()) then return end

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:SetLocoActivity("idle")
	self:FacePos(observation.eyePosition or observation.position, true)
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	local fireUntil = CurTime() + self.peekFireTime
	while (self:IsCombatActionCurrent(action)
		and CurTime() < fireUntil
		and self:IsTargetAlive(enemy)
		and !self:ShouldRethink()) do
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return "noContact" end
		if (self:CanShootAt(enemy)) then
			self:FireAtEnemy(enemy)
		end

		coroutine.yield()
	end

	if (coverPos and self:IsTargetAlive(enemy) and !self:ShouldRethink()) then
		if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
		self:SetLocoActivity("run")
		if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
		self:MoveToPos2(coverPos, true, {tolerance = 32}, function()
			if (!self:IsCombatActionCurrent(action)) then return true end
			observation = self:GetCombatObservation(enemy)
			if (!observation) then return true end
			return !self:IsTargetAlive(enemy) or self:ShouldRethink()
		end)
	end
end

ENT.dangerSenseRange = 520

function ENT:DoEvade(enemy)
	local action = self.nbAction
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	local danger = ix.nbDangers.GetNearest(self:GetPos(), self.dangerSenseRange, self)
	if (!danger) then return end

	self:Bark("grenade", true)

	local away = self:GetPos() - danger:GetPos()
	away.z = 0
	away:Normalize()

	local fleePos = self:GetPos() + away * 600
	local area = navmesh.GetNearestNavArea(fleePos)
	fleePos = (IsValid(area) and area:GetClosestPointOnArea(fleePos)) or fleePos

	self:MoveToPos2(fleePos, true, {tolerance = 48}, function()
		if (!self:IsCombatActionCurrent(action)) then return true end
		return !ix.nbDangers.GetNearest(self:GetPos(), self.dangerSenseRange + 150, self)
	end)
end

ENT.retreatBackpedalTime = 2

function ENT:DoRetreat(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	if (!IsValid(enemy)) then return end

	self:SnapshotSituation()
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:SetLocoActivity("run")

	local until_ = CurTime() + self.retreatBackpedalTime
	local backpedalling = true

	while (self:IsCombatActionCurrent(action)
		and backpedalling
		and CurTime() < until_
		and self:IsTargetAlive(enemy)
		and !self:ShouldRethink()) do
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return "noContact" end
		local away = self:GetPos() - observation.position
		away.z = 0
		away:Normalize()

		self.loco:Approach(self:NavClamp(self:GetPos() + away * 200), 1)
		self.loco:FaceTowards(observation.position)

		if (self.loco:IsStuck()) then
			self.loco:ClearStuck()
			backpedalling = false
		end

		self:FireAtEnemy(enemy)
		coroutine.yield()
	end

	if (self:IsTargetAlive(enemy) and !self:ShouldRethink()) then
		if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
		self:MoveToPos2(self:GetRetreatPos(enemy), true, {tolerance = 60}, function()
			if (!self:IsCombatActionCurrent(action)) then return true end
			observation = self:GetCombatObservation(enemy)
			if (!observation) then return true end
			return !self:IsTargetAlive(enemy) or self:ShouldRethink()
		end)
	end

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:SetLocoActivity("idle")
end

ENT.fakeRetreatCooldown = 30

function ENT:DoFakeRetreat(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	if (!IsValid(enemy)) then return end

	self.nextBait = CurTime() + self.fakeRetreatCooldown
	self:SnapshotSituation()

	local baitUntil = CurTime() + math.Rand(1, 2)
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:MoveToPos2(self:GetRetreatPos(enemy), true, {tolerance = 60}, function()
		if (!self:IsCombatActionCurrent(action)) then return true end
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return true end
		if (self:IsLineOfSightClear(enemy)) then
			self.loco:FaceTowards(observation.position)
		end

		return CurTime() > baitUntil or !self:IsTargetAlive(enemy)
	end)

	if (!self:IsTargetAlive(enemy)) then return end

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:SetLocoActivity("idle")
	self:FacePos(observation.eyePosition or observation.position, true)
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end

	if (self.equippedWeapon and self.equippedWeapon.chargedShot and self:CanShootAt(enemy)) then
		self.equippedWeapon:chargedShot(self, self.equippedWeapon, (observation.eyePosition or observation.position))
		if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
		self:DoGesture("range_crossbow", true)
	end

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:Attack(math.random(4, 8), enemy)
end

ENT.coverAllyChance = 0.35

function ENT:DoCoverRetreat(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	local ally = self:FindRescueTarget()
	if (!IsValid(ally) or !IsValid(enemy)) then return end

	self:Bark("cover")
	self:SnapshotSituation()
	ally:MarkRescued(self.rescueTime)

	local toEnemy = observation.position - ally:GetPos()
	toEnemy.z = 0

	local guardPos = self:NavClamp(ally:GetPos() + toEnemy:GetNormalized() * self.rescueGuardOffset)
	local endTime = CurTime() + self.rescueTime

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:SetLocoActivity("run")
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:MoveToPos2(guardPos, true, {tolerance = 72}, function()
		if (!self:IsCombatActionCurrent(action)) then return true end
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return true end
		if (CurTime() > endTime or !self:IsTargetAlive(enemy)) then return true end
		if (self:HealthFraction() < 0.3) then return true end
		if (self:RescueTargetSafe(ally, enemy)) then return true end

		ally:MarkRescued(2)
		self:FireAtEnemy(enemy)

		return false
	end)

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:SetLocoActivity("idle")

	while (self:IsCombatActionCurrent(action) and CurTime() < endTime and self:IsTargetAlive(enemy)) do
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return "noContact" end
		if (self:HealthFraction() < 0.3 or self:ShouldRethink()) then break end
		if (self:RescueTargetSafe(ally, enemy)) then break end

		ally:MarkRescued(2)
		self.loco:FaceTowards(observation.position)
		self:FireAtEnemy(enemy)

		coroutine.yield()
	end
end

function ENT:DoCoverAlly(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	local ally = self:GetWoundedAlly()
	if (!IsValid(ally) or !IsValid(enemy)) then return end

	self:Bark("cover")
	self:SnapshotSituation()

	local guardPos = self:NavClamp(ally:GetPos() + (observation.position - ally:GetPos()):GetNormalized() * 160)

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:MoveToPos2(guardPos, true, {tolerance = 64}, function()
		if (!self:IsCombatActionCurrent(action)) then return true end
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return true end
		if (!self:IsTargetAlive(enemy) or self:HealthFraction() < 0.35 or self:ShouldRethink()) then return true end
		if (!IsValid(ally) or ally:Health() <= 0 or ally:Health() / ally:GetMaxHealth() > self.coverAllyThreshold) then return true end

		if (self:IsLineOfSightClear(enemy)) then
			self.loco:FaceTowards(observation.position)
			self:FireAtEnemy(enemy)
		end

		return false
	end)
end

function ENT:DoAmbush(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	if (!IsValid(enemy)) then return end

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:SetLocoActivity("crouch")
	self:SnapshotSituation()

	local holdUntil = CurTime() + math.Rand(2, 4)
	while (self:IsCombatActionCurrent(action)
		and CurTime() < holdUntil
		and self:IsTargetAlive(enemy)
		and !self:ShouldRethink()) do
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return "noContact" end
		if (self:CanSee(enemy) and self:GetPos():Distance(observation.position) < 600) then
			break
		end

		coroutine.yield()
	end

	if (!self:IsTargetAlive(enemy)) then return end

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:SetLocoActivity("idle")
	self:FacePos(observation.eyePosition or observation.position, true)
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end

	if (self.equippedWeapon and self.equippedWeapon.chargedShot and self:CanShootAt(enemy)) then
		self.equippedWeapon:chargedShot(self, self.equippedWeapon, (observation.eyePosition or observation.position))
	end

	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:Attack(math.random(6, 12), enemy)
end

ENT.advanceChance = 0.65
ENT.tacticCommitBonus = 12
ENT.tacticMinRun = 0.3
ENT.tacticRetryDelay = 2
ENT.tacticScoreJitter = 8

ENT.tacticWeights = {}

function ENT:ComposeTacticWeights(classWeights)
	self.archetypeTacticWeights = self.archetypeTacticWeights or self.tacticWeights or {}

	local merged = {}
	for name, w in pairs(self.archetypeTacticWeights) do
		merged[name] = w
	end

	for name, w in pairs(classWeights or {}) do
		merged[name] = (merged[name] or 1) * w
	end

	self.tacticWeights = merged
	self.nbTacticPresetBase, self.nbTacticPreset = nil, nil

	return merged
end

ENT.advanceStaleTime = 4
ENT.advancerFraction = 3

function ENT:GetMaxAdvancers(squadSize)
	squadSize = squadSize or (#self:GetNearbyAllies() + 1)

	return math.max(1, math.floor(squadSize / self.advancerFraction))
end

function ENT:BuildCombatContext(enemy)
	local observation = self:GetCombatObservation(enemy)
	local squadSize = #self:GetNearbyAllies() + 1

	local enemyThreat, enemyIntense = 0, false
	if (observation) then
		enemyThreat, enemyIntense = self:CalculateTargetThreat(enemy, true)
	end

	local los = observation and observation.visible == true or false
	local sinceSeen = self:GetTimeSinceLastSeen(enemy)

	local range = observation and self:GetPos():Distance(observation.position) or math.huge

	return {
		hasContact = observation != nil,
		observedAt = observation and observation.observedAt,
		observationSource = observation and observation.source,
		observationSerial = observation and observation.serial,
		range = range,
		beyondReach = range > self:GetEffectiveRange(),
		farOut = range > self:GetPreferredRange() * self.preferredRangeSlack,
		allyAdvancing = self:CountFriendliesWithRole("advance", self.commsRange) > 0,
		baitReady = CurTime() >= (self.nextBait or 0),
		health = self:HealthFraction(),
		underFire = self:IsUnderFire(),
		flanked = self:IsFlanked(),
		whiffing = self:IsWhiffing(),
		los = los,
		danger = ix.nbDangers.GetNearest(self:GetPos(), self.dangerSenseRange, self) and true or false,
		woundedAlly = IsValid(self:GetWoundedAlly()),
		rescueAlly = IsValid(self:FindRescueTarget()),
		beingRescued = self:IsBeingRescued(),
		squadSize = squadSize,
		maxAdvancers = self:GetMaxAdvancers(squadSize),
		wantsAdvance = math.random() < self.advanceChance,
		wantsCoverAlly = math.random() < self.coverAllyChance,
		enemyThreat = enemyThreat,
		enemyIntense = enemyIntense,
		enemyReloading = observation and observation.reloading == true or false,
		allyJustDied = CurTime() - (self.lastAllyDownTime or -100) < self.allyDownReactTime,
		staleContact = self:SubsystemOn("staleAdvance") and sinceSeen > self.advanceStaleTime or false,
		recentContact = (self:SubsystemOn("suppression")
			and observation != nil
			and !los
			and CurTime() - observation.observedAt <= self.advanceStaleTime) or false
	}
end

function ENT:GetTacticOrder()
	if (self.tacticOrder and self.tacticOrderFor == self.combatTactics) then
		return self.tacticOrder
	end

	local order = {}

	for name in pairs(self.combatTactics) do
		order[#order + 1] = name
	end

	table.sort(order)

	self.tacticOrder, self.tacticOrderFor = order, self.combatTactics

	return order
end

local MAX_DECISION_CANDIDATES = 128
local MAX_DECISION_STRING = 64
local DECISION_CONTEXT_KEYS = {
	"hasContact", "observedAt", "observationSource", "observationSerial", "range", "beyondReach", "farOut",
	"allyAdvancing", "baitReady", "health", "underFire", "flanked", "whiffing", "los", "danger",
	"woundedAlly", "rescueAlly", "beingRescued", "squadSize", "maxAdvancers", "wantsAdvance",
	"wantsCoverAlly", "enemyThreat", "enemyIntense", "enemyReloading", "allyJustDied", "staleContact", "recentContact"
}

local function DecisionScalar(value)
	local kind = type(value)

	if (kind == "boolean") then return value end
	if (kind == "number" and value == value and value > -math.huge and value < math.huge) then return value end
	if (kind == "string") then return string.sub(value, 1, MAX_DECISION_STRING) end
end

function ENT:ScoreTactics(enemy, ctx, ignoreRetry, trace)
	local ownsTrace = trace == nil
	local lab = ix.nbLab

	if (ownsTrace) then
		self.nbDecisionID, self.nbDecisionObservedAt = nil, nil
		if (self.nbLabRunID and lab and lab.RecordDecision) then
			self.nbDecisionSerial = (self.nbDecisionSerial or 0) + 1
			trace = {
				decisionID = self.nbDecisionSerial,
				decidedAt = CurTime(),
				observedAt = ctx.observedAt,
				context = {},
				candidates = {}
			}

			for i = 1, #DECISION_CONTEXT_KEYS do
				local key = DECISION_CONTEXT_KEYS[i]
				trace.context[key] = DecisionScalar(ctx[key])
			end
			self.nbDecisionID, self.nbDecisionObservedAt = trace.decisionID, ctx.observedAt
		end
	end

	local order = self:GetTacticOrder()
	local best, bestScore

	for i = 1, #order do
		local name = order[i]
		local tac = self.combatTactics[name]
		local weight = self.tacticWeights and self.tacticWeights[name]

		if (weight == nil) then
			weight = 1
		end

		local item

		if (trace and #trace.candidates < MAX_DECISION_CANDIDATES) then
			item = {
				tactic = string.sub(name, 1, MAX_DECISION_STRING),
				weight = DecisionScalar(weight),
				attempt = ignoreRetry and 2 or 1,
				retryBypass = ignoreRetry == true
			}
			trace.candidates[#trace.candidates + 1] = item
		end

		if (type(weight) != "number" or weight != weight or weight <= 0 or weight == math.huge) then
			if (item) then
				item.rejection = "weight"
			end

			continue
		end

		if (ctx.hasContact == false and name != "evade") then
			if (item) then
				item.rejection = "noContact"
			end

			continue
		end

		local s = tac.score and tac.score(self, enemy, ctx) or 0

		if (item) then
			item.rawScore = DecisionScalar(s)
		end

		if (s <= 0) then
			if (item) then
				item.rejection = "score"
			end

			continue
		end

		if (!ignoreRetry and s < self.tacticScores.REFLEX
			and self.tacticRetry and (self.tacticRetry[name] or 0) > CurTime()) then
			if (item) then
				item.rejection = "retry"
			end

			continue
		end

		local jitter = math.Rand(0, self.tacticScoreJitter)
		s = s * weight + jitter

		local whiffMultiplier, commitBonus = 1, 0

		if (ctx.whiffing) then
			whiffMultiplier = (self.whiffTacticScale and self.whiffTacticScale[name]) or 1
			s = s * whiffMultiplier
		elseif (name == self.currentTactic) then
			commitBonus = self.tacticCommitBonus
			s = s + commitBonus
		end

		if (item) then
			item.jitter, item.whiffMultiplier, item.commitBonus, item.finalScore = jitter, whiffMultiplier, commitBonus, s
		end

		if (!bestScore or s > bestScore) then
			best, bestScore = name, s
		end
	end

	if (!best and !ignoreRetry and self.tacticRetry) then
		best = self:ScoreTactics(enemy, ctx, true, trace)
	end

	if (trace and ownsTrace) then
		trace.winner = best and string.sub(best, 1, MAX_DECISION_STRING) or nil
		lab.RecordDecision(self, trace)
	end

	return best
end

function ENT:SelectTactic(enemy)
	if (!self.combatTactics) then return end

	local pt = ix.nextbotManager.PhaseStart()
	local name = self:ScoreTactics(enemy, self:BuildCombatContext(enemy))
	ix.nextbotManager.PhaseEnd("combat.decide", pt)

	if (name and self:IsWhiffing()) then
		self:DemandReposition()
	end

	return name
end

ENT.searchDuration = 8
ENT.searchSweepRadius = 700
ENT.loseContactTime = 20
ENT.targetSwitchMargin = 1.6

function ENT:SquadStillEngaging(enemy)
	for _, ally in ipairs(self:GetNearbyAllies()) do
		if (ally:GetEnemy() == enemy and ally:GetTimeSinceLastSeen(enemy) < self.loseContactTime) then
			return true
		end
	end

	return false
end

function ENT:GetMoreUrgentTarget(currentEnemy)
	if (!self:SubsystemOn("targetSwitch")) then return end

	local targets = self:GetTargets()
	if (!targets) then return end

	local list = self:GetPriorityTargets(targets, true)
	if (!list or #list == 0) then return end

	local top = list[1]
	if (!top.visible or top.entity == currentEnemy) then return end

	local curThreat, curVisible
	for _, t in ipairs(list) do
		if (t.entity == currentEnemy) then
			curThreat, curVisible = t.threatLevel, t.visible

			break
		end
	end

	if (!curThreat or !curVisible or top.threatLevel > curThreat * self.targetSwitchMargin) then
		return top.entity
	end
end

function ENT:RunCombat()
	if (self.nbLabFrozen) then return "frozen" end
	local enemy = self:GetEnemy()
	local lostEnemy, lostObservation

	local forced = self.nbForcedTarget

	if (forced != nil and (!IsValid(forced) or !self:IsTargetAlive(forced))) then
		self.nbForcedTarget = nil
		forced = nil
	end

	if (IsValid(forced) and enemy != forced) then
		enemy = forced
		self:SetEnemy(forced)
		self.currentTactic = nil
	end

	if (IsValid(enemy)) then
		if (self:GetTimeSinceLastSeen(enemy) > self.loseContactTime and !self:SquadStillEngaging(enemy)) then
			lostEnemy, lostObservation = enemy, self:GetCombatObservation(enemy)
			self:RemoveTarget(enemy, true)
			self:SetEnemy(false)
			enemy = nil
		elseif (self.targetSwitchMargin and !IsValid(self.nbForcedTarget)) then
			local urgent = self:GetMoreUrgentTarget(enemy)
			if (IsValid(urgent) and urgent != enemy) then
				enemy = urgent
				self.currentTactic = nil
			end
		end
	end

	if (!IsValid(enemy) or !self:IsTargetAlive(enemy)) then
		local killed = IsValid(enemy) and !self:IsTargetAlive(enemy)
		if (IsValid(enemy)) then
			lostEnemy, lostObservation = enemy, self:GetCombatObservation(enemy)
			self:RemoveTarget(enemy, true)
		end

		local targets = self:GetPriorityTargets(self:GetTargets(), true)
		if (!targets or #targets == 0) then
			self:ReleaseRole()
			self.currentTactic = nil

			local pending = self.PendingOrder and self:PendingOrder()

			if (pending) then
				self:Transition("idle", true)
				self:ApplyOrder(pending)

				return
			end

			if (!killed and lostObservation) then
				local p = (self:SubsystemOn("predictedSearch") and self:GetPredictedPosition(lostEnemy)) or lostObservation.position
				self:Transition("search", true, p, lostEnemy)
			else
				self:Transition("idle", true)
			end

			return
		end

		enemy = self:GetGroupFocusTarget(targets) or targets[1].entity
	end

	self:SetEnemy(enemy)

	if (self.meleeOnly or (self.UsesSaberMelee and self:UsesSaberMelee())) then
		return self:ChaseMeleeEnemy(enemy)
	end

	if (self.nbSquad) then
		self.nbSquad:SetFocus(enemy)
	end

	if (self:SubsystemOn("formations") and self:RunFormationAdvance(enemy)) then
		return
	end

	local name = self:SelectTactic(enemy)
	if (!name) then
		coroutine.wait(0.2)
		return
	end

	self.currentTactic = name

	local started = CurTime()
	local tactic = self.combatTactics[name]
	local action = self:BeginAction(name, tactic.timeout)
	action.decisionID = self.nbDecisionID
	action.observedAt = self.nbDecisionObservedAt
	local outcome = tactic.run(self, enemy)
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	self:FinishAction(action, outcome == nil and "unknown" or outcome)

	if (CurTime() - started < self.tacticMinRun) then
		self.tacticRetry = self.tacticRetry or {}
		self.tacticRetry[name] = CurTime() + self.tacticRetryDelay
	end
end

function ENT:GetSearchSweepPos()
	local center = self.searchPos or self:GetPos()

	local conf = (self.searchEnt and self:GetMemoryConfidence(self.searchEnt)) or 0
	local radius = self.searchSweepRadius * (1 + (1 - conf) * 0.75)

	local areas = navmesh.Find(center, radius, self.loco:GetStepHeight(), self.loco:GetDeathDropHeight())
	if (!areas or #areas == 0) then return end

	local area = areas[math.random(#areas)]
	return IsValid(area) and area:GetClosestPointOnArea(area:GetRandomPoint()) or nil
end

ENT.dangerReflexTime = 2
ENT.dangerFleeDist = 520

function ENT:OnDangerReflex(danger, pos)
	if (self.meleeOnly or self.nbInDialogue or self.ixEventSuspended) then return end
	if ((self.nbReflexUntil or 0) > CurTime()) then return end

	self.nbReflexUntil = CurTime() + self.dangerReflexTime
	self:SetStatement(math.max(self:GetStatement() or 1, 2))

	if (self.bShouldManipulatePP) then
		self:MovePPToTarget(pos)
	end

	self:Bark("danger")

	self:AddToCoroutine(function()
		if (IsValid(self)) then
			self:ReflexEvade(danger, pos)
		end
	end, true)
end

function ENT:ReflexEvade(danger, pos)
	local action = self.nbAction
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
	local origin = self:GetPos()
	local from = IsValid(danger) and danger:GetPos() or pos
	local away = origin - from
	away.z = 0

	if (away:LengthSqr() < 1) then
		away = VectorRand()
		away.z = 0
	end

	local deadline = CurTime() + 1.2

	self:MoveToPos2(self:NavClamp(origin + away:GetNormalized() * self.dangerFleeDist), true, {tolerance = 30}, function()
		if (!self:IsCombatActionCurrent(action)) then return true end
		return CurTime() > deadline
	end)
end

local PRESET_KEYS = {
	flank = true,
	push = true,
	suppress = true,
	takeCover = true
}
local PRESET_MIN = 0.5
local PRESET_MAX = 1.5
local PRESET_STEP = 0.25

function ENT:ApplyTacticPreset(multipliers)
	if (type(multipliers) != "table") then return false, "type" end
	local normalized = {}

	for key, value in pairs(multipliers) do
		if (!PRESET_KEYS[key]) then return false, "key" end
		if (type(value) != "number" or value != value or value < PRESET_MIN or value > PRESET_MAX) then return false, "bounds" end
		if (value % PRESET_STEP != 0) then return false, "step" end
		normalized[key] = value
	end

	if (!self.nbTacticPresetBase) then
		self.nbTacticPresetBase = table.Copy(self.tacticWeights or {})
	end

	local resolved = table.Copy(self.nbTacticPresetBase)

	for key in pairs(PRESET_KEYS) do
		local base = self.nbTacticPresetBase[key]
		if (base == nil) then
			base = 1
		end
		resolved[key] = base * (normalized[key] or 1)
	end

	self.tacticWeights, self.nbTacticPreset = resolved, normalized

	return true
end

function ENT:ClearTacticPreset()
	if (!self.nbTacticPresetBase) then return false end
	self.tacticWeights = table.Copy(self.nbTacticPresetBase)
	self.nbTacticPreset = nil
	return true
end
