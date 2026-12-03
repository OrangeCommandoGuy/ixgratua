ENT.idleRoutineChance = 0.4
ENT.idleSpotSearchRadius = 1500
ENT.idleSpotHoldMin = 6
ENT.idleSpotHoldMax = 16
ENT.idleSpotUseRange = 40

ENT.idleSpotAnims = {
}

function ENT:CanDoIdleRoutine()
	return self:GetStatement() == 1 and !IsValid(self:GetEnemy())
end

function ENT:DoIdleRoutine()
	if (!self:CanDoIdleRoutine() or !ix.nbIdleSpot) then return false end

	local home = self.idleHomePos or self:GetPos()
	local radius = math.min(self.idleSpotSearchRadius, self.idleWanderRadius or self.idleSpotSearchRadius)

	local spot = ix.nbIdleSpot.FindFree(home, radius)
	if (!IsValid(spot)) then return false end

	spot:Claim(self)
	self.heldSpot = spot

	self:MoveToPos2(spot:GetPos(), false, {tolerance = self.idleSpotUseRange}, function()
		return !self:CanDoIdleRoutine() or !IsValid(spot)
	end)

	if (!self:CanDoIdleRoutine() or !IsValid(spot)) then
		self:ReleaseHeldSpot()

		return true
	end

	self:SetAngles(Angle(0, spot:GetAngles().y, 0))

	local anims = self.idleSpotAnims[spot:GetSpotTag()]
	local holdUntil = CurTime() + math.Rand(self.idleSpotHoldMin, self.idleSpotHoldMax)

	while (CurTime() < holdUntil and self:CanDoIdleRoutine() and IsValid(spot)) do
		if (anims and #anims > 0) then
			self:PlaySequenceAndPWait(anims[math.random(#anims)], 1, self:GetPos())
		elseif (self.PlayIdleGesture) then
			self:PlayIdleGesture()
		else
			coroutine.wait(1)
		end
	end

	self:ReleaseHeldSpot()

	return true
end

ENT.patrolWaypointTolerance = 64
ENT.patrolPauseMin = 0.5
ENT.patrolPauseMax = 1.5

function ENT:SetPatrol(points)
	if (!points or #points < 1) then return false end

	self.patrolRoute = points
	self.patrolIndex = 1
	self.idleWanderChance = 0

	return true
end

function ENT:ClearPatrol()
	self.patrolRoute = nil
	self.patrolIndex = nil
end

function ENT:DoPatrolStep()
	local route = self.patrolRoute
	if (!route or #route == 0) then return false end

	self.patrolIndex = self.patrolIndex or 1
	if (self.patrolIndex > #route) then
		self.patrolIndex = 1
	end

	self:MoveToPos2(route[self.patrolIndex], false, {tolerance = self.patrolWaypointTolerance}, function()
		return self:GetStatement() != 1
	end)

	if (self:GetStatement() == 1) then
		self.patrolIndex = self.patrolIndex + 1
		coroutine.wait(math.Rand(self.patrolPauseMin, self.patrolPauseMax))
	end

	return true
end

function ENT:HoldFormationIdle()
	while (self.currentState == "idle") do
		local shape, slot, leader, index = self:ResolveFormation("patrolFormations", nil, nil)
		if (!shape or !IsValid(leader) or leader == self) then break end

		self:NoteFormation(shape, index)
		self:StepTowardSlot(slot)

		coroutine.wait(self.formationTickInterval)
	end

	self:NoteFormation(nil)
end

ENT.idleWanderRadius = 1200
ENT.idleWanderChance = 0.6
ENT.idleGlanceChance = 0.55

ENT.randomIdleAnimations = {}

ENT.idleWanderMinAreaSize = 48

function ENT:GetIdleWanderPos()
	self.idleHomePos = self.idleHomePos or self:GetPos()

	local areas = navmesh.Find(
		self.idleHomePos,
		self.idleWanderRadius,
		self.loco:GetStepHeight(),
		self.loco:GetDeathDropHeight()
	)
	if (!areas or #areas == 0) then return end

	local origin = self:GetPos()
	local minSize = self.idleWanderMinAreaSize
	local fallback

	for _ = 1, 6 do
		local area = areas[math.random(#areas)]
		if (!IsValid(area)) then continue end

		local point = LerpVector(0.25, area:GetRandomPoint(), area:GetCenter())
		if (bit.band(util.PointContents(point), CONTENTS_WATER) == CONTENTS_WATER) then continue end
		if (point:DistToSqr(origin) < 16384) then continue end

		if (area:GetSizeX() >= minSize and area:GetSizeY() >= minSize) then
			return point
		end

		fallback = fallback or point
	end

	return fallback
end

function ENT:PlayIdleGesture()
	if (#self.randomIdleAnimations == 0) then
		coroutine.wait(1)

		return
	end

	local anim = self.randomIdleAnimations[math.random(#self.randomIdleAnimations)]
	local id = self:LookupSequence(anim)
	local duration = 2

	if (id and id >= 0) then
		local d = self:SequenceDuration(id)
		if (d and d > 0) then
			duration = d
		end
	end

	local startTime = CurTime()

	self.randAnimLayerID = self:DoGesture(anim, true, 1, 0, 0)

	while (CurTime() - startTime < duration and self.currentState == "idle") do
		if (!self.randAnimLayerID or self.randAnimLayerID < 0 or self:GesturesLocked()) then break end

		local elapsed = CurTime() - startTime
		if (elapsed > duration * 0.75) then
			self:SetLayerWeight(self.randAnimLayerID, 0.75 * (1 - ((elapsed - duration * 0.75) / (duration * 0.25))))
		else
			self:SetLayerWeight(self.randAnimLayerID, 0.75 * (elapsed / (duration * 0.1)))
		end

		coroutine.wait(0.01)
	end
end

function ENT:IdleGlance()
	for i = 1, math.random(1, 2) do
		if (self.currentState != "idle") then return end

		local lookAng = Angle(0, self:GetAngles().y + math.Rand(-130, 130), 0)
		self:FacePos(self:GetPos() + lookAng:Forward() * 200, true)

		coroutine.wait(math.Rand(0.4, 1.1))
	end
end

function ENT:IdleBehaviour()
	if (self.lastHeardPos and CurTime() - (self.lastHeardTime or 0) < 4) then
		self:FacePos(self.lastHeardPos, true)
		self.lastHeardPos = nil
		coroutine.wait(math.Rand(0.6, 1.2))

		return
	end

	if (!self.nbOrderAnchored and self.SubsystemOn and self:SubsystemOn("formations")) then
		local shape, _, leader = self:ResolveFormation("patrolFormations", nil, nil)

		if (shape and IsValid(leader) and leader != self) then
			self:HoldFormationIdle()

			return
		end
	end

	if (self.patrolRoute and self:DoPatrolStep()) then
		return
	end

	if ((self.idleWanderChance or 0) > 0 and math.random() < self.idleRoutineChance and self:DoIdleRoutine()) then
		return
	end

	local regroupPos = (math.random() < self.regroupChance) and self:GetRegroupPos() or nil

	if (regroupPos) then
		self:MoveToPos2(regroupPos, false, {tolerance = 80}, function()
			return self.currentState != "idle"
		end)

		if (self.currentState == "idle") then
			self:SetLocoActivity("idle")
			self:FaceOpenYaw(true)
		end
	elseif (math.random() < self.idleWanderChance) then
		local wanderPos = self:GetIdleWanderPos()

		if (wanderPos) then
			self:MoveToPos2(wanderPos, false, {tolerance = 40}, function()
				return self.currentState != "idle"
			end)

			if (self.currentState == "idle") then
				self:SetLocoActivity("idle")
				self:FaceOpenYaw(true)
			end
		end
	end

	if (self.currentState != "idle") then return end

	if (math.random() < self.idleGlanceChance) then
		self:IdleGlance()
	end

	if (self.currentState == "idle") then
		self:PlayIdleGesture()
	end

	coroutine.wait(math.Rand(1.5, 4))
end
