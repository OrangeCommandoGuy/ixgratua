ENT.commsRange = 1500
ENT.sharesContactsWithAllies = true

ENT.allyScanLimit = 48

local scanScratch = {}

local function CanShare(a, b)
	return !ix.nbLab or !ix.nbLab.CanInteract or ix.nbLab.CanInteract(a, b)
end

function ENT:ScanAllies(radius)
	local pt = ix.nextbotManager.PhaseStart()

	local cap = self.allyScanLimit
	local allies = {}

	for _, ent in ipairs(ix.nextbotManager.GetBotsInRadius(self:GetPos(), radius, cap and cap * 2 or nil, scanScratch)) do
		if (ent == self or !IsValid(ent)) then continue end
		if (!CanShare(self, ent)) then continue end
		if (!ent.isGratuaNextbot or !self:IsAlliesWith(ent)) then continue end
		if (ent:Health() <= 0) then continue end

		allies[#allies + 1] = ent

		if (cap and #allies >= cap) then break end
	end

	ix.nextbotManager.PhaseEnd("teamwork.allies", pt)

	return allies
end

function ENT:GetNearbyAllies(radius)
	radius = radius or self.commsRange

	if (radius > self.commsRange) then
		return self:ScanAllies(radius)
	end

	local tick = engine.TickCount()
	if (self.alliesTick != tick) then
		self.alliesTick = tick
		self.alliesCache = self:ScanAllies(self.commsRange)
	end

	local cache = self.alliesCache
	local out = {}

	if (radius >= self.commsRange) then
		for i = 1, #cache do
			out[i] = cache[i]
		end
	else
		local origin, r2 = self:GetPos(), radius * radius

		for i = 1, #cache do
			local ally = cache[i]
			if (origin:DistToSqr(ally:GetPos()) <= r2) then
				out[#out + 1] = ally
			end
		end
	end

	return out
end

ENT.separationRadius = 56
ENT.separationPush = 50

function ENT:GetSeparationOffset()
	local origin = self:GetPos()
	local push = Vector(0, 0, 0)
	local found = false

	for _, ally in ipairs(self:ScanAllies(self.separationRadius)) do
		local away = origin - ally:GetPos()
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

function ENT:GatherFriendlies(count, radius, filter)
	local pool = self:GetNearbyAllies(radius)

	if (filter) then
		local kept = {}
		for _, ally in ipairs(pool) do
			if (filter(self, ally)) then
				kept[#kept + 1] = ally
			end
		end
		pool = kept
	end

	local origin = self:GetPos()
	table.sort(pool, function(a, b)
		return origin:DistToSqr(a:GetPos()) < origin:DistToSqr(b:GetPos())
	end)

	if (count) then
		while (#pool > count) do
			table.remove(pool)
		end
	end

	return pool
end

ENT.sharedContactStaleness = 0.5

function ENT:ReceiveAlert(enemy, from, pos, observation)
	if (!IsValid(enemy) or !self:CheckPotentialEnemy(enemy)) then return end
	if (self.nbLabFrozen or !CanShare(self, from) or !CanShare(self, enemy)) then return end

	if (pos and observation) then
		self:ObserveTarget(enemy, {
			position = pos,
			observedAt = observation.observedAt,
			source = observation.source == "visual" and "intel" or observation.source
		})
	end

	self.bReceivingAlert = true
	self:AddTarget(enemy)
	self.bReceivingAlert = false
end

function ENT:AlertAllies(enemy, radius)
	if (!IsValid(enemy)) then return end

	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return end

	for _, ally in ipairs(self:GetNearbyAllies(radius)) do
		ally:ReceiveAlert(enemy, self, observation.position, observation)
	end
end

function ENT:BroadcastContact(target)
	if (self.bReceivingAlert or !self.sharesContactsWithAllies) then return end
	if (!IsValid(target)) then return end
	local observation = self:GetCombatObservation(target)
	if (!observation) then return end

	self:AlertAllies(target)

	if (self.nbSquad) then
		self.nbSquad:Broadcast(target, self)
	end

	if (ix.nbIntel and self.GetFaction) then
		ix.nbIntel.Report(self:GetFaction(), target, observation.position, observation, self)
	end
end

function ENT:GetGroupFocusTarget(candidates)
	local focus = self.nbSquad and self.nbSquad:GetFocus()
	if (IsValid(focus)) then
		for _, candidate in ipairs(candidates) do
			if (candidate.entity == focus) then return focus end
		end
	end

	local allies = self:GetNearbyAllies()
	if (#allies == 0) then return end

	local votes = {}
	for _, ally in ipairs(allies) do
		local e = ally:GetEnemy()
		if (IsValid(e)) then
			votes[e] = (votes[e] or 0) + 1
		end
	end

	local best, bestVotes
	for _, candidate in ipairs(candidates) do
		local v = votes[candidate.entity]
		if (v and (!bestVotes or v > bestVotes)) then
			best, bestVotes = candidate.entity, v
		end
	end

	return best
end

function ENT:GetGroupCentroid(radius)
	local allies = self:GetNearbyAllies(radius)
	if (#allies == 0) then return end

	local sum = self:GetPos()
	for _, ally in ipairs(allies) do
		sum = sum + ally:GetPos()
	end

	return sum / (#allies + 1)
end

ENT.regroupRange = 900
ENT.regroupChance = 0.35

function ENT:GetRegroupPos()
	local centroid = self:GetGroupCentroid()
	if (!centroid or self:GetPos():DistToSqr(centroid) < self.regroupRange * self.regroupRange) then
		return
	end

	local area = navmesh.GetNearestNavArea(centroid)
	return area and area:GetClosestPointOnArea(centroid) or centroid
end

function ENT:HasRole(role)
	return self.teamRole == role and (self.teamRoleExpiry or 0) > CurTime()
		and (!self.teamRoleOwner or self:IsActionCurrent(self.teamRoleOwner))
end

function ENT:CountFriendliesWithRole(role, radius)
	local n = 0
	for _, ally in ipairs(self:GetNearbyAllies(radius)) do
		if (ally:HasRole(role)) then
			n = n + 1
		end
	end

	return n
end

function ENT:ClaimRole(role, maxConcurrent, radius, duration)
	local owner = self.nbAction
	if (owner and !self:IsActionCurrent(owner)) then return false end
	if (self:HasRole(role) and self.teamRoleOwner == owner) then
		self.teamRoleExpiry = CurTime() + (duration or 3)
		return true
	end

	if (self:CountFriendliesWithRole(role, radius) >= maxConcurrent) then
		return false
	end

	self.teamRole = role
	self.teamRoleExpiry = CurTime() + (duration or 3)
	self.teamRoleOwner = owner
	if (owner) then
		self:AddActionCleanup(owner, "teamRole", function(bot)
			bot:ReleaseRole(owner)
		end)
	end

	return true
end

function ENT:CanClaimRole(role, maxConcurrent, radius)
	return self:HasRole(role) or self:CountFriendliesWithRole(role, radius) < maxConcurrent
end

function ENT:ReleaseRole(owner)
	owner = owner or self.nbAction
	if (self.teamRoleOwner and self.teamRoleOwner != owner) then return false end
	self.teamRole = nil
	self.teamRoleExpiry = nil
	self.teamRoleOwner = nil

	return true
end

ENT.formationSpacing = 96
ENT.formationSlotTolerance = 48

ENT.formations = {
	column = function(i, s)
		return Vector(-i * s, 0, 0)
	end,
	line = function(i, s)
		local side = (i % 2 == 1) and 1 or -1
		return Vector(0, side * math.ceil(i / 2) * s, 0)
	end,
	wedge = function(i, s)
		local side = (i % 2 == 1) and 1 or -1
		local rank = math.ceil(i / 2)

		return Vector(-rank * s, side * rank * s, 0)
	end,
	vee = function(i, s)
		local side = (i % 2 == 1) and 1 or -1
		local rank = math.ceil(i / 2)

		return Vector(rank * s, side * rank * s, 0)
	end,
	echelonRight = function(i, s)
		return Vector(-i * s, i * s, 0)
	end,
	echelonLeft = function(i, s)
		return Vector(-i * s, -i * s, 0)
	end,
	staggeredColumn = function(i, s)
		local side = (i % 2 == 1) and 1 or -1
		return Vector(-i * s, side * s * 0.5, 0)
	end
}

ENT.formationChance = 0.6
ENT.advanceFormationsChance = 0
ENT.formationDuration = 12
ENT.formationHoldTime = 6
ENT.formationMarchTime = 8
ENT.formationLeaderStep = 0.4
ENT.formationLeaderSpeed = 0.8
ENT.formationCreepFactor = 0.55
ENT.formationBreakRange = 200
ENT.formationDeployTime = 60
ENT.advanceFormations = {"wedge", "line", "vee", "echelonLeft", "echelonRight"}
ENT.patrolFormations = {"column", "staggeredColumn", "wedge", "line"}

ENT.formationCohesion = 0.5
ENT.formationTickInterval = 0.1
ENT.formationSnapRange = 48

function ENT:StepTowardSlot(slot)
	local c = self.formationCohesion
	local pos = self:GetPos()
	local target = Vector(slot.x, slot.y, pos.z)
	local dist = pos:Distance(target)

	if (dist <= Lerp(c, 48, 14)) then
		if (self.currentLocoActivity != "idle") then
			self:SetLocoActivity("idle")
		end
		self.loco:SetDesiredSpeed(0)

		return
	end

	local want = (dist > self.formationSnapRange) and "run" or "walk"
	if (self.currentLocoActivity != want) then
		self:SetLocoActivity(want)
	end

	self.loco:Approach(target, 1)
end

function ENT:GetSquadMembers(radius, role)
	local members = {}

	for _, ally in ipairs(self:GetNearbyAllies(radius)) do
		if (!role or ally:HasRole(role)) then
			members[#members + 1] = ally
		end
	end
	members[#members + 1] = self

	table.sort(members, function(a, b)
		return a:EntIndex() < b:EntIndex()
	end)

	return members
end

function ENT:GetSquadLeader(radius)
	return self:GetSquadMembers(radius)[1]
end

function ENT:FormationSlotWorld(shape, index, facePos)
	local off = (self.formations[shape] or self.formations.wedge)(index, self.formationSpacing)
	local yaw = facePos and (facePos - self:GetPos()):Angle().y or self:GetAngles().y
	local ang = Angle(0, yaw, 0)

	return self:NavClamp(self:GetPos() + ang:Forward() * off.x + ang:Right() * off.y)
end

function ENT:GetFormationSlot(shape, radius, facePos, role, fixedLeader)
	local members = self:GetSquadMembers(radius, role)
	local leader = (IsValid(fixedLeader) and fixedLeader) or members[1]

	if (leader == self) then
		return self:GetPos(), leader, 0
	end

	local index, rank = 1, 0
	for _, m in ipairs(members) do
		if (m != leader) then
			rank = rank + 1

			if (m == self) then
				index = rank

				break
			end
		end
	end

	return leader:FormationSlotWorld(shape, index, facePos), leader, index
end

function ENT:FormationAssembled(shape, radius, facePos, slack)
	local members = self:GetSquadMembers(radius)
	local slack2 = slack * slack
	local rank, lagging, followers = 0, 0, 0

	for _, m in ipairs(members) do
		if (m == self) then continue end

		rank = rank + 1
		followers = followers + 1
		if (IsValid(m) and m:GetPos():DistToSqr(self:FormationSlotWorld(shape, rank, facePos)) > slack2) then
			lagging = lagging + 1
		end
	end

	return followers == 0 or lagging <= math.floor(followers * 0.3)
end

function ENT:GetActiveFormation(shapesKey, radius)
	local leader = self:GetSquadLeader(radius)
	if (!IsValid(leader)) then return end

	local shapes = leader[shapesKey]
	if (!shapes or #shapes == 0) then return end

	local bucket = math.floor(CurTime() / (leader.formationDuration or 8))
	local h = (leader:EntIndex() * 73856093 + bucket * 19349663) % 1000003

	local chance = leader[shapesKey.."Chance"]
	if (chance == nil) then
		chance = leader.formationChance or 0
	end

	if ((h % 1000) / 1000 >= chance) then return nil end

	return shapes[(math.floor(h / 1000) % #shapes) + 1]
end

function ENT:NoteFormation(shape, slot)
	self.currentFormation = shape and {shape = shape, slot = slot, expiry = CurTime() + 1} or nil
end

function ENT:ResolveFormation(shapesKey, role, facePos)
	local hold = self.formationHold

	if (hold and hold.key == shapesKey and hold.role == role and hold.expiry > CurTime() and IsValid(hold.leader)) then
		local slot, leader, index = self:GetFormationSlot(hold.shape, self.commsRange, facePos, role, hold.leader)
		if (leader != self) then return hold.shape, slot, leader, index end
	end

	local shape = self:GetActiveFormation(shapesKey)
	if (!shape) then
		self.formationHold = nil
		return
	end

	local slot, leader, index = self:GetFormationSlot(shape, self.commsRange, facePos, role)

	if (leader != self) then
		self.formationHold = {
			shape = shape,
			leader = leader,
			role = role,
			key = shapesKey,
			expiry = CurTime() + self.formationHoldTime
		}
	else
		self.formationHold = nil
	end

	return shape, slot, leader, index
end

function ENT:DesignateDeploy()
	self.formationDeployUntil = CurTime() + self.formationDeployTime
end

function ENT:FormationDeployed(leader)
	leader = leader or self
	return IsValid(leader) and (leader.formationDeployUntil or 0) > CurTime()
end

function ENT:MoveInFormation(shape, radius, opts)
	local slot, leader = self:GetFormationSlot(shape, radius)
	if (leader == self) then return "leader" end

	return self:PathTo(slot, opts)
end

ENT.boundingMoverFraction = 0.5

function ENT:ClaimBoundingMove(radius, duration)
	local members = self:GetSquadMembers(radius)
	local maxMovers = math.max(1, math.floor(#members * self.boundingMoverFraction))

	return self:ClaimRole("bound_move", maxMovers, radius, duration or 1.5)
end

ENT.callForHelpRange = 3000
ENT.callForHelpCooldown = 12
ENT.helpResponderCap = 4

function ENT:CallForHelp(enemy)
	if ((self.nextHelpCall or 0) > CurTime()) then return false end

	enemy = enemy or self:GetEnemy()
	if (!IsValid(enemy)) then return false end

	local allies = self:GetNearbyAllies(self.callForHelpRange)
	if (#allies == 0) then return false end

	self.nextHelpCall = CurTime() + self.callForHelpCooldown
	self:Bark("contact")

	local origin = self:GetPos()
	table.sort(allies, function(a, b)
		return origin:DistToSqr(a:GetPos()) < origin:DistToSqr(b:GetPos())
	end)

	local rallied = 0
	for _, ally in ipairs(allies) do
		if (rallied >= self.helpResponderCap) then break end
		if (IsValid(ally:GetEnemy())) then continue end

		if (ally.RespondToHelp) then
			ally:RespondToHelp(self, enemy)
			rallied = rallied + 1
		end
	end

	return rallied > 0
end

function ENT:RespondToHelp(caller, enemy)
	if (!IsValid(caller)) then return end
	if (!CanShare(self, caller)) then return end

	self.idleHomePos = caller:GetPos()

	if (IsValid(enemy)) then
		local observation = caller:GetCombatObservation(enemy)
		self:ReceiveAlert(enemy, caller, observation and observation.position, observation)
	end
end

ENT.rescueHealthGap = 0.6
ENT.rescueHealthCap = 0.45
ENT.rescueMaxHelpers = 2
ENT.rescueTime = 8
ENT.rescueSafeDist = 900
ENT.rescueGuardOffset = 200

function ENT:GetSquadHealthFraction()
	local total, count = self:HealthFraction(), 1

	for _, ally in ipairs(self:GetNearbyAllies(self.coverAllyRange)) do
		if (IsValid(ally) and ally.HealthFraction) then
			total = total + ally:HealthFraction()
			count = count + 1
		end
	end

	return total / count
end

function ENT:FindRescueTarget()
	local squad = self:GetSquadHealthFraction()
	local best, bestFrac

	for _, ally in ipairs(self:GetNearbyAllies(self.coverAllyRange)) do
		if (!IsValid(ally) or ally:Health() <= 0 or !ally.HealthFraction) then continue end

		local frac = ally:HealthFraction()

		if (frac > self.rescueHealthCap) then continue end
		if (frac > squad * self.rescueHealthGap) then continue end
		if (!bestFrac or frac < bestFrac) then
			best, bestFrac = ally, frac
		end
	end

	return best
end

function ENT:IsBeingRescued()
	return CurTime() < (self.rescuedUntil or 0)
end

function ENT:MarkRescued(duration)
	self.rescuedUntil = CurTime() + (duration or self.rescueTime)
end

function ENT:RescueTargetSafe(ally, enemy)
	if (!IsValid(ally) or ally:Health() <= 0) then return true end
	if (!IsValid(enemy)) then return true end
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return false end
	if (ally:GetPos():Distance(observation.position) > self.rescueSafeDist) then return true end
	if (!ally.IsLineOfSightClear) then return false end

	return !ally:IsLineOfSightClear(observation.eyePosition or observation.position)
end

ENT.coverAllyThreshold = 0.4
ENT.coverAllyRange = 1200

function ENT:GetWoundedAlly(radius)
	local best, bestFrac

	for _, ally in ipairs(self:GetNearbyAllies(radius or self.coverAllyRange)) do
		local frac = ally:Health() / ally:GetMaxHealth()

		if (frac < self.coverAllyThreshold and (!bestFrac or frac < bestFrac)) then
			best, bestFrac = ally, frac
		end
	end

	return best
end

ENT.allyDownAlertRange = 2000
ENT.allyDownReactTime = 5

function ENT:AlertAllyDown(attacker)
	local deadPos = self:GetPos()

	for _, ally in ipairs(self:GetNearbyAllies(self.allyDownAlertRange)) do
		if (ally.ReceiveAllyDown) then
			ally:ReceiveAllyDown(deadPos, attacker, self)
		end
	end
end

function ENT:ReceiveAllyDown(deadPos, attacker, from)
	if (self.nbLabFrozen or !CanShare(self, from)) then return end
	if (IsValid(attacker) and !CanShare(self, attacker)) then return end
	self.lastAllyDownTime = CurTime()
	self.lastAllyDownPos = Vector(deadPos.x, deadPos.y, deadPos.z)

	self:ReleaseRole()

	if (IsValid(attacker) and self:CheckPotentialEnemy(attacker)) then
		self:NoteAttacker(attacker)
		self:AddTarget(attacker)
	end

	self:OnAllyDown(deadPos, attacker)
end

function ENT:OnAllyDown(deadPos, attacker)
end
