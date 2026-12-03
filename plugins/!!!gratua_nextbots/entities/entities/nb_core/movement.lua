ENT.stuckEscalateWindow = 1.5

ENT.navClampRange = 600

function ENT:NavClamp(pos)
	if (!navmesh.IsLoaded()) then return pos end

	local area = navmesh.GetNearestNavArea(pos, false, self.navClampRange, false, true)

	return IsValid(area) and area:GetClosestPointOnArea(pos) or pos
end

function ENT:HandleStuck()
	if (self.bDebug) then
		print(self, " HandleStuck tier ", self.stuckTier)
	end

	self.loco:ClearStuck()

	if (CurTime() > (self.stuckEscalateUntil or 0)) then
		self.stuckTier = 0
	end
	self.stuckTier = (self.stuckTier or 0) + 1
	self.stuckEscalateUntil = CurTime() + self.stuckEscalateWindow

	if (self.stuckTier <= 2) then
		if (self:TryOpenDoorAhead()) then return end
		if (self:TryJumpObstacle()) then return end

		self:NudgeFree()

		return
	end

	self:TeleportToEmptySpace()
end

function ENT:TeleportToEmptySpace()
	for _, v in ipairs(ix.util.FindEmptySpace(self)) do
		self:SetPos(v)

		local stuck = util.TraceEntity({
			start = self:GetPos(),
			endpos = self:GetPos(),
			filter = self
		}, self).StartSolid

		if (!stuck) then return end
	end
end

function ENT:NudgeFree()
	local side = (math.random(2) == 1) and self:GetRight() or -self:GetRight()
	self.loco:Approach(self:GetPos() + side * 40 + self:GetForward() * 16, 1)
end

function ENT:TryJumpObstacle()
	if (!self.loco:IsOnGround()) then return false end

	local stepH = self.loco:GetStepHeight()
	local start = self:GetPos() + Vector(0, 0, stepH + 2)
	local fwd = self:GetForward()

	local tr = util.TraceHull({
		start = start,
		endpos = start + fwd * 36,
		mins = Vector(-16, -16, 0),
		maxs = Vector(16, 16, 24),
		filter = function(ent) return ent != self and !ent.isGratuaNextbot end,
		mask = self.solidMask
	})

	if (!tr.Hit) then return false end

	self.loco:Jump()
	self.loco:Approach(self:GetPos() + fwd * 80, 1)

	return true
end

function ENT:TryOpenDoorAhead()
	local fwd = self:GetForward()

	for _, ent in ipairs(ents.FindInSphere(self:GetPos(), 90)) do
		local class = ent:GetClass()
		if (class != "func_door" and class != "prop_door_rotating" and class != "func_door_rotating") then continue end
		if ((ent:WorldSpaceCenter() - self:WorldSpaceCenter()):GetNormalized():Dot(fwd) < 0) then continue end

		self:OpenNearbyDoors()

		return true
	end

	return false
end

ENT.pushMul = 800

function ENT:OnCustomContact(ent)
end

ENT.doorScanInterval = 0.3

function ENT:OpenNearbyDoors()
	if ((self.nextDoorScan or 0) > CurTime()) then return end
	self.nextDoorScan = CurTime() + self.doorScanInterval

	for _, ent in ipairs(ents.FindInSphere(self:GetPos(), 100)) do
		local class = ent:GetClass()
		if (class == "func_door" or class == "prop_door_rotating" or class == "func_door_rotating") then
			local delay = 0.025
			ent:Fire("Unlock", "")

			constraint.NoCollide(self, ent)

			if (class == "prop_door_rotating") then
				local target = ents.Create("info_target")
				target:SetName(tostring(target))
				target:SetPos(self:GetPos())
				target:Spawn()
				ent:Fire("OpenAwayFrom", tostring(target), delay)

				timer.Simple(delay + 1, function()
					if (IsValid(target)) then
						target:Remove()
					end
				end)
				continue
			end

			ent:Fire("Open", "", delay)
		end
	end
end

ENT.contactStuckSample = 0.15
ENT.contactStuckWindow = 1
ENT.contactStuckThreshold = 5

function ENT:NoteBotContact()
	if (CurTime() <= (self.nextContactSample or 0)) then return false end
	self.nextContactSample = CurTime() + self.contactStuckSample

	if (CurTime() - (self.lastContactSample or 0) > self.contactStuckWindow) then
		self.contactGrind = 0
	end

	self.lastContactSample = CurTime()
	self.contactGrind = (self.contactGrind or 0) + 1

	if (self.contactGrind >= self.contactStuckThreshold) then
		self.contactGrind = 0

		return true
	end

	return false
end

function ENT:OnContact(ent)
	if (ent:IsWorld()) then return end

	self:OnCustomContact(ent)
	self:OpenNearbyDoors()

	if (!ent.isGratuaNextbot) then return end

	if (self.bDebug) then
		if (ent == self) then return end

		print(">>>>>>>>============= ON CONTACT CALL: "..tostring(self))
		print(ent)
	end

	local away = self:GetPos() - ent:GetPos()
	away.z = 0

	if (away:IsZero()) then
		away = self:GetRight()
	end

	away:Normalize()

	self:SetVelocity(away * self.pushMul)

	if (self:NoteBotContact()) then
		self:HandleStuck()
	end
end

function ENT:PathingTrace(origin, endPos)
	local tr = util.TraceLine{
		start = origin,
		endpos = endPos,
		mask = self.solidMask,
		filter = function(ent)
			return ent == self or ent.isGratuaNextbot
		end
	}

	return tr
end

function ENT:GetCachedPath(pathType)
	pathType = pathType or "Follow"
	self.cachedPaths = self.cachedPaths or {}

	local path = self.cachedPaths[pathType]
	if (path == nil) then
		path = Path(pathType)
		self.cachedPaths[pathType] = path
	end

	return path
end

function ENT:BuildPathTo(vec)
	local path = Path("Follow")
	path:SetMinLookAheadDistance(100)
	path:SetGoalTolerance(100)
	local prevDesiredSpeed = self.loco:GetDesiredSpeed()
	self.loco:SetDesiredSpeed(0)
	path:Compute(self, vec)
	self.loco:SetDesiredSpeed(prevDesiredSpeed)

	return path
end

function ENT:GetNearestLOS(pos)
	local area = navmesh.GetNearestNavArea(self:EyePos(), false, 10000, true)
	return area and area:GetClosestPointOnArea(self:GetPos()) or pos
end

ENT.pathGoalTolerance = 20
ENT.pathGoalToleranceMax = 100

function ENT:ResolvePathGoalTolerance(t)
	return math.Clamp(t or self.pathGoalTolerance, 1, self.pathGoalToleranceMax)
end

ENT.separationInterval = 0.1

function ENT:ApplyMoveSeparation()
	if (!self.GetSeparationOffset) then return end
	if (self.SubsystemOn and !self:SubsystemOn("separation")) then return end
	if ((self.nextSeparation or 0) > CurTime()) then return end
	self.nextSeparation = CurTime() + self.separationInterval

	local pt = ix.nextbotManager.PhaseStart()
	local offset = self:GetSeparationOffset()

	if (offset) then
		local ahead = self:GetVelocity()
		ahead.z = 0

		if (ahead:LengthSqr() < 1) then
			ahead = self:GetForward() * 60
		else
			ahead = ahead:GetNormalized() * 60
		end

		self.loco:Approach(self:GetPos() + ahead + offset, 1)
	end

	ix.nextbotManager.PhaseEnd("move.separation", pt)
end

ENT.separationRadius = 56
ENT.separationPush = 50

local separationScratch = {}

function ENT:GetSeparationOffset()
	if (!ix.nextbotManager) then return end

	local origin = self:GetPos()
	local push = Vector(0, 0, 0)
	local found = false

	local near = ix.nextbotManager.GetBotsInRadius(origin, self.separationRadius, 8, separationScratch)
	for i = 1, #near do
		local other = near[i]
		if (other == self or !IsValid(other)) then continue end

		local away = origin - other:GetPos()
		away.z = 0

		local d = away:Length()
		if (d < 1) then
			away = self:GetRight()
		else
			away = away / d * (1 - d / self.separationRadius)
		end

		push = push + away
		found = true
	end

	if (!found or push:IsZero()) then return end

	return push:GetNormalized() * self.separationPush
end

ENT.openYawOffsets = {0, 60, -60, 120, -120, 180}

function ENT:FaceOpenYaw(bYield)
	local origin = self:WorldSpaceCenter()
	local baseYaw = self:GetAngles().y
	local offsets = self.openYawOffsets
	local bestDir, bestFrac

	for i = 1, #offsets do
		local dir = Angle(0, baseYaw + offsets[i], 0):Forward()
		local tr = util.TraceLine({
			start = origin,
			endpos = origin + dir * 160,
			filter = self,
			mask = MASK_SOLID_BRUSHONLY
		})

		if (!bestFrac or tr.Fraction > bestFrac) then
			bestFrac, bestDir = tr.Fraction, dir
		end

		if (tr.Fraction >= 1) then break end
	end

	if (bestDir and self.FacePos) then
		self:FacePos(origin + bestDir * 200, bYield)
	end
end

function ENT:ArriveSpeed(baseSpeed, rangeSqr)
	local radius = self.arriveSlowRadius

	if (radius <= 0 or baseSpeed <= 0 or rangeSqr >= radius * radius) then
		return baseSpeed
	end

	local frac = math.sqrt(rangeSqr) / radius

	if (frac < self.arriveMinSpeedFrac) then
		frac = self.arriveMinSpeedFrac
	end

	return baseSpeed * frac
end

function ENT:MoveToPos2(pos, bRun, options, pathingFunc)
	options = options or {}
	bRun = bRun and self.runAllowed != false
	local action, orderToken = self.nbAction, self.nbMoveToken
	local function Current()
		return !self.nbLabFrozen and self.nbMoveToken == orderToken and self.nbAction == action
			and (!action or self:IsActionCurrent(action))
	end

	if (!Current()) then return "cancelled" end
	local path = self:GetCachedPath("Follow")
	path:SetMinLookAheadDistance(options.minLookAheadDistance or 20)
	path:SetGoalTolerance(self:ResolvePathGoalTolerance(options.tolerance))

	while (!ix.nextbotManager.CanCompute(self)) do
		if (!Current()) then return "cancelled" end
		coroutine.yield()
	end
	if (!Current()) then return "cancelled" end

	local t = SysTime()
	path:Compute(self, pos)
	ix.nextbotManager.ReportCompute(SysTime() - t)
	if (!Current()) then return "cancelled" end

	self:SetLocoActivity(bRun and "run" or "walk")

	local baseSpeed = (bRun and self.moveSpeed * self.moveSpeedMultiplier or self.moveSpeed) * (options.speedScale or 1)

	if (options.speedScale) then
		self.loco:SetDesiredSpeed(baseSpeed)
	end

	local bArrive = self.arriveSlowRadius > 0 and baseSpeed > 0 and !options.noArrive

	if (!path:IsValid()) then
		return "failed"
	end

	while (path:IsValid()) do
		if (!Current()) then return "cancelled" end
		path:Update(self)
		if (!Current()) then return "cancelled" end
		self:ApplyMoveSeparation()
		if (!Current()) then return "cancelled" end

		if (self.loco:IsStuck()) then
			self:HandleStuck()

			return "stuck"
		end

		local pFunc = pathingFunc and pathingFunc(path) or false
		if (!Current()) then return "cancelled" end
		if (pFunc) then
			return "pFunc stop"
		end

		if (bArrive) then
			self.loco:SetDesiredSpeed(self:ArriveSpeed(baseSpeed, self:GetRangeSquaredTo(pos)))
		end

		if (options.repath and path:GetAge() > options.repath and ix.nextbotManager.CanCompute(self)) then
			local t = SysTime()
			path:Compute(self, pos)
			ix.nextbotManager.ReportCompute(SysTime() - t)
			if (!Current()) then return "cancelled" end
		end

		coroutine.yield()
	end

	return "ok"
end

ENT.walkTolerance = 500
ENT.runTolerance = 750
ENT.chaseRepathInterval = 0.333
ENT.chaseRepathMoveDist = 32

function ENT:UpdateChaseGait(path)
	local want = path:GetLength() > (self.walkTolerance + self.runTolerance) / 2 and "run" or "walk"

	if (self.currentLocoActivity != want) then
		self:SetLocoActivity(want)
	end
end

function ENT:ChaseEntity(ent, options, followerFunc)
	options = options or {tolerance = self:IsLineOfSightClear(ent) and 35 or 20, lookahead = 300}
	local action, orderToken = self.nbAction, self.nbMoveToken
	local function Current()
		return !self.nbLabFrozen and self.nbMoveToken == orderToken and self.nbAction == action
			and (!action or self:IsActionCurrent(action))
	end
	if (!Current()) then return "cancelled" end

	local initialTolerance = self:ResolvePathGoalTolerance(options.tolerance)
	options.tolerance = self:IsLineOfSightClear(ent) and initialTolerance or 20

	if (self:GetRangeTo(ent) <= options.tolerance and self:IsLineOfSightClear(ent)) then return "close" end

	if (self.EngageUnreachable and (!self.SubsystemOn or self:SubsystemOn("reachFallback")) and !self:IsEnemyReachable(ent)) then
		return self:EngageUnreachable(ent)
	end

	local path = self:GetCachedPath("Chase")
	path:SetMinLookAheadDistance(options.lookahead or 300)
	path:SetGoalTolerance(options.tolerance)

	while (!ix.nextbotManager.CanCompute(self)) do
		if (!Current()) then return "cancelled" end
		coroutine.yield()
	end
	if (!Current()) then return "cancelled" end

	local t = SysTime()
	path:Chase(self, ent)
	path:Compute(self, ent:GetPos())
	ix.nextbotManager.ReportCompute(SysTime() - t)
	if (!Current()) then return "cancelled" end
	self.lastChaseGoal = ent:GetPos()

	if (!path:IsValid()) then return "failed" end

	self:UpdateChaseGait(path)

	while (path:IsValid() and self:IsTargetAlive(ent)) do
		if (!Current()) then return "cancelled" end
		local goalPos = ent:GetPos()
		local moved = (!self.lastChaseGoal) or
			goalPos:DistToSqr(self.lastChaseGoal) > self.chaseRepathMoveDist * self.chaseRepathMoveDist

		if (path:GetAge() > self.chaseRepathInterval and moved and ix.nextbotManager.CanCompute(self)) then
			local rt = SysTime()
			path:Compute(self, goalPos)
			ix.nextbotManager.ReportCompute(SysTime() - rt)
			if (!Current()) then return "cancelled" end
			self.lastChaseGoal = goalPos

			options.tolerance = self:IsLineOfSightClear(ent) and initialTolerance or 20
			path:SetGoalTolerance(options.tolerance)
			self:UpdateChaseGait(path)
		end

		if (followerFunc) then
			local fFunc = followerFunc(self, ent, path)
			if (!Current()) then return "cancelled" end
			if (fFunc) then return "followerFunc stop" end
		end

		path:Update(self)
		if (!Current()) then return "cancelled" end
		self:ApplyMoveSeparation()
		if (!Current()) then return "cancelled" end

		if (options.draw) then
			path:Draw()
		end

		if (self.loco:IsStuck()) then
			self:HandleStuck()

			return "stuck"
		end

		coroutine.yield()
	end
end

function ENT:PathTo(pos, opts)
	opts = opts or {}

	return self:MoveToPos2(pos, opts.run, opts, opts.follower)
end

function ENT:Pursue(ent, opts, followerFunc)
	return self:ChaseEntity(ent, opts, followerFunc)
end

function ENT:SuperFaceTowards(goal)
	for i = 1, 30 do
		self.loco:FaceTowards(goal)
	end
end

ENT.turnGesturesAngs = {
	[1] = {
		min = 45,
		max = 90,
		gestureAng = "45"
	},
	[2] = {
		min = 90,
		max = 160,
		gestureAng = "90"
	}
}

ENT.turnFactor = 5 * (66.666668156783 / (1 / engine.TickInterval()))
ENT.turnCoroutineFactor = 15 * (66.666668156783 / (1 / engine.TickInterval()))
ENT.ppChangeFactor = 15 * (66.666668156783 / (1 / engine.TickInterval()))
ENT.ppChangeLimit = 45
ENT.turningAround = false
ENT.turnLeftGesture = "gesture_turn_left_"
ENT.turnRightGesture = "gesture_turn_right_"

function ENT:PrecachePP_Range()
	self.ppRangeCache = {}

	for i = 0, self:GetNumPoseParameters() - 1 do
		local name = self:GetPoseParameterName(i)

		if (self.ppRangeToCache and self.ppRangeToCache[name] != nil) then
			local min, max = self:GetPoseParameterRange(i)
			self.ppRangeCache[name] = {
				min = min,
				max = max
			}
		end
	end
end

function ENT:PP_SingularTurnToAngle(fraction, targetAngle, ppStartValues)
	for k, v in pairs(self.ppRangeCache) do
		local lastPP_Char = string.sub(k, #k)
		local anglePart = (lastPP_Char == "h" and targetAngle.pitch)
			or (lastPP_Char == "w" and targetAngle.yaw)
			or (lastPP_Char == "l" and targetAngle.roll)
		local targetPP = math.Clamp(anglePart, v.min, v.max)

		self:AddToBehaviourUpdate(function()
			self:SetPoseParameter(k, Lerp(fraction, ppStartValues[k], targetPP))
		end)
	end
end

function ENT:TurnPP_ToAngle(targetAngle, bYield)
	local fraction = 0
	local ppStartValues = {}

	for k, v in pairs(self.ppRangeCache) do
		ppStartValues[k] = self:GetPoseParameter(k)
	end

	if (bYield) then
		self:TimerRemove("Look")

		while (fraction < 1) do
			fraction = fraction + FrameTime() * self.ppChangeFactor

			self:PP_SingularTurnToAngle(fraction, targetAngle, ppStartValues)

			coroutine.yield()
		end
	else
		self:TimerCreate("Look", 0, 0, function(this)
			if (fraction >= 1) then
				this:TimerRemove("Look")

				return true
			end

			fraction = fraction + FrameTime() * this.ppChangeFactor

			this:PP_SingularTurnToAngle(fraction, targetAngle, ppStartValues)
		end)
	end
end

function ENT:TurnToAngle(gesture, oldAngle, newYaw, bYield)
	if (gesture) then
		self:AddToBehaviourUpdate(function()
			self:DoGesture(gesture)
		end)
	end

	self.turningAround = true

	local newAngle = Angle(0, newYaw, 0)
	local fraction = 0
	local lerpedAngle

	if (self.bShouldManipulatePP) then
		local ppStartValues = {}

		for k, v in pairs(self.ppRangeCache) do
			ppStartValues[k] = self:GetPoseParameter(k)
		end

		if (bYield) then
			self:TimerRemove("Turn")
			self:TimerRemove("Look")

			while (fraction < 1) do
				fraction = fraction + FrameTime() * self.turnCoroutineFactor
				lerpedAngle = LerpAngle(fraction, oldAngle, newAngle)

				self:SetAngles(lerpedAngle)
				self:PP_SingularTurnToAngle(fraction, angle_zero, ppStartValues)

				coroutine.yield()
			end

			self.turningAround = false
		else
			self:TimerRemove("Look")
			self:TimerCreate("Turn", 0, 0, function(this)
				if (fraction >= 1) then
					this:TimerRemove("Turn")
					this.turningAround = false

					return true
				end

				fraction = fraction + FrameTime() * this.turnFactor
				lerpedAngle = LerpAngle(fraction, oldAngle, newAngle)

				this:SetAngles(lerpedAngle)
				this:PP_SingularTurnToAngle(fraction, angle_zero, ppStartValues)
			end)
		end
	elseif (bYield) then
		self:TimerRemove("Turn")
		self:TimerRemove("Look")

		while (fraction < 1) do
			fraction = fraction + FrameTime() * self.turnCoroutineFactor
			lerpedAngle = LerpAngle(fraction, oldAngle, newAngle)

			self:SetAngles(lerpedAngle)

			coroutine.yield()
		end

		self.turningAround = false
	else
		self:TimerRemove("Look")
		self:TimerCreate("Turn", 0, 0, function(this)
			if (fraction >= 1) then
				this:TimerRemove("Turn")
				this.turningAround = false

				return true
			end

			fraction = fraction + FrameTime() * this.turnFactor
			lerpedAngle = LerpAngle(fraction, oldAngle, newAngle)

			this:SetAngles(lerpedAngle)
		end)
	end
end

function ENT:FacePos(pos, bYield)
	if (IsEntity(pos)) then
		pos = pos:GetPos()
	end

	local newAngle = (pos - self:GetPos()):Angle()
	newAngle.y = math.ceil(newAngle.y)

	local oldAngle = self:GetAngles()
	oldAngle.y = math.ceil(oldAngle.y)

	local difference = math.AngleDifference(oldAngle.y, newAngle.y)
	local differenceA = math.abs(difference)

	if (!self.bShouldManipulatePP or differenceA > self.ppChangeLimit) then
		local gesture = difference >= 0 and self.turnLeftGesture or self.turnRightGesture

		for _, v in ipairs(self.turnGesturesAngs) do
			if (differenceA > v.min and differenceA < v.max) then
				gesture = gesture..v.gestureAng

				break
			end
		end

		self:TurnToAngle(gesture, oldAngle, newAngle.y, bYield)
	elseif (self.bShouldManipulatePP) then
		local targetAngle = newAngle - oldAngle
		targetAngle:Normalize()

		self:TurnPP_ToAngle(targetAngle, bYield)
	end
end

ENT.aimDeadband = 2

function ENT:MovePPToTarget(target)
	target = isvector(target) and target or target:GetPos()
	local ang = self:WorldToLocalAngles((target - self:GetPos()):Angle())

	if (self.lastAimYaw
		and math.abs(math.AngleDifference(ang.y, self.lastAimYaw)) < self.aimDeadband
		and math.abs(math.AngleDifference(ang.p, self.lastAimPitch or 0)) < self.aimDeadband) then
		return
	end
	self.lastAimYaw, self.lastAimPitch = ang.y, ang.p

	self:TurnPP_ToAngle(ang)
end
