ENT.spotSearchRadius = 420
ENT.spotSampleCount = 10
ENT.spotRecomputeInterval = 2.5
ENT.spotEnemyMoveRepick = 300
ENT.spotArriveTolerance = 40
ENT.spotRunDistance = 180

ENT.supportMinSpacing = 110
ENT.supportMaxSpacing = 450
ENT.supportLeadMax = 250

ENT.spotRangeWeight = 2.5
ENT.spotTravelWeight = 0.4
ENT.spotCrowdPenalty = 25
ENT.spotSupportBonus = 20
ENT.spotLeadPenalty = 30
ENT.spotStayBonus = 3

ENT.holdTimeMin = 2.5
ENT.holdTimeMax = 4.5
ENT.holdBlindTime = 1.2
ENT.holdCrouchChance = 0.4
ENT.strafeChance = 0.2
ENT.strafeStepLength = 120
ENT.strafeStepTime = 0.5

ENT.coverSquadRadius = 500
ENT.coverSquadWeight = 1

ENT.engageBounds = true
ENT.boundRoleTime = 6

ENT.whiffMoveMin = 250
ENT.whiffStayPenalty = 12

ENT.chargedShotChance = 0
ENT.chargedShotInterval = 4
ENT.chargedShotRangeMul = 1.6

function ENT:WantsChargedShot(enemy)
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible) then return false end

	local wep = self.equippedWeapon
	if (!wep or !wep.chargedShot or (self.chargedShotChance or 0) <= 0) then return false end
	if ((self.nextChargedShot or 0) > CurTime()) then return false end
	if (!self:IsLineOfSightClear(enemy)) then return false end
	if (self:GetPos():Distance(observation.position) > self:GetPreferredRange() * self.chargedShotRangeMul) then return false end

	return math.random() < self.chargedShotChance
end

function ENT:DoChargedShot(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end

	self.nextChargedShot = CurTime() + self.chargedShotInterval
	self:SetLocoActivity("idle")
	self:FacePos(observation.eyePosition or observation.position, true)
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end

	local wep = self.equippedWeapon

	if (wep and wep.chargedShot and self:IsTargetAlive(enemy) and self:CanShootAt(enemy)) then
		wep:chargedShot(self, wep, (observation.eyePosition or observation.position))
	end
end

function ENT:ChargedOpener(enemy)
	if (!self:WantsChargedShot(enemy)) then return false end

	self:DoChargedShot(enemy)

	return true
end

ENT.combatTactics.chargedShot = {
	score = function(bot, enemy, ctx)
		if (!bot:WantsChargedShot(enemy)) then return 0 end

		return bot.tacticScores.HIGH + bot.tacticScores.STEP * 3
	end,
	run = function(bot, enemy)
		local action = bot.nbAction
		bot:SnapshotSituation()
		local result = bot:DoChargedShot(enemy)
		if (!bot:IsCombatActionCurrent(action)) then return "cancelled" end
		if (result == "noContact") then return result end

		if (bot:IsTargetAlive(enemy)) then
			return bot:Attack(math.random(2, 4), enemy)
		end

		return result
	end
}

function ENT:GetSquadAnchor(allies)
	allies = allies or self:GetNearbyAllies()

	local sum = self:GetPos()

	for i = 1, #allies do
		sum = sum + allies[i]:GetPos()
	end

	return sum / (#allies + 1)
end

function ENT:SquadBias(pos, anchor)
	if (!anchor) then return 0 end

	return math.max(0, pos:Distance(anchor) - self.coverSquadRadius) / 100 * self.coverSquadWeight
end

function ENT:ScoreFightSpot(pos, enemyPos, allies, anchor, toEnemy, advancing, areaID)
	local score = -math.abs(pos:Distance(enemyPos) - self:GetPreferredRange()) / 100 * self.spotRangeWeight
	score = score - self:GetPos():Distance(pos) / 100 * self.spotTravelWeight

	local supported = false

	for i = 1, #allies do
		local d = allies[i]:GetPos():Distance(pos)

		if (d < self.supportMinSpacing) then
			score = score - self.spotCrowdPenalty
		elseif (d <= self.supportMaxSpacing) then
			supported = true
		end
	end

	if (supported) then
		score = score + self.spotSupportBonus
	end

	if (self:MustReposition()) then
		local moved = self:GetPos():Distance(pos)

		if (moved < self.whiffMoveMin) then
			score = score - self.whiffStayPenalty * (1 - moved / self.whiffMoveMin)
		end
	end

	if (!advancing and #allies > 0) then
		local lead = (pos - anchor):Dot(toEnemy)

		if (lead > self.supportLeadMax) then
			score = score - self.spotLeadPenalty * (lead / self.supportLeadMax)
		end
	end

	return score + (self.GetSpatialBias and self:GetSpatialBias(areaID) or 0)
end

function ENT:FindFightSpot(enemy, advancing, attempts)
	local observation = self:GetCombatObservation(enemy)
	if (!IsValid(enemy) or !observation) then return nil, "noContact" end

	self.fightCandidateTrace = self.nbLabRunID and {} or nil

	local candidates, reason = self:GetFightCandidates()
	if (!candidates) then return nil, reason end

	local pt = ix.nextbotManager.PhaseStart()
	local origin = self:GetPos()
	local allies = self:GetNearbyAllies(self.supportMaxSpacing * 2)
	local anchor = self:GetSquadAnchor(allies)
	local toEnemy = observation.position - anchor
	toEnemy.z = 0
	toEnemy:Normalize()

	advancing = advancing or self:HasRole("advance")

	for i = 1, #candidates do
		local candidate = candidates[i]
		local stay = candidate.position:DistToSqr(origin) <= self.spotArriveTolerance * self.spotArriveTolerance
		candidate.score = self:ScoreFightSpot(
			candidate.position,
			observation.position,
			allies,
			anchor,
			toEnemy,
			advancing,
			candidate.areaID
		) + (stay and self.spotStayBonus or 0)
	end

	table.sort(candidates, function(a, b)
		if (a.score == b.score) then return a.areaID < b.areaID end
		return a.score > b.score
	end)

	local best

	for i = 1, math.min(#candidates, attempts or 2, 2) do
		local candidate = candidates[i]
		local accepted
		accepted, reason = self:ValidateFightCandidate(candidate, observation)

		if (self.fightCandidateTrace) then
			self.fightCandidateTrace[#self.fightCandidateTrace + 1] = {
				areaID = candidate.areaID,
				x = candidate.position.x,
				y = candidate.position.y,
				z = candidate.position.z,
				score = candidate.score,
				status = reason
			}
		end

		if (accepted) then
			best = candidate

			break
		end
		if (reason == "deferred") then break end
	end

	ix.nextbotManager.PhaseEnd("combat.spot", pt)

	if (!best) then return nil, reason or "noCandidates" end

	return best.position, "accepted", best.areaID
end

function ENT:ClearFightSpot(owner)
	if (owner and self.fightSpotOwner != owner) then return false end

	local hadSpot = self.fightSpot != nil
	self.fightSpot, self.fightSpotEnemy, self.fightSpotSerial, self.fightSpotAreaID = nil, nil, nil, nil
	self.fightSpotGeneration, self.fightSpotOwner = nil, nil

	if (hadSpot) then
		self:ReleaseRole(owner)
	end

	return true
end

function ENT:GetFightSpot(enemy, advancing)
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then
		self:ClearFightSpot()

		return nil, "noContact"
	end

	local atlas = ix.nbSpace and ix.nbSpace.Get and ix.nbSpace.Get()
	local generation = atlas and atlas.status == "ready" and atlas.generation or 0
	local mode = advancing or self:HasRole("advance") or false
	local now = CurTime()
	local attempts = 2

	if (self.fightSpot and self.fightSpotEnemy == enemy and self.fightSpotSerial == observation.serial
		and self.fightSpotGeneration == generation and self.fightSpotAdvancing == mode
		and now < (self.fightSpotAt or 0) + self.spotRecomputeInterval) then
		local valid, reason = self:ValidateFightCandidate({
			position = self.fightSpot,
			areaID = self.fightSpotAreaID
		}, observation)
		if (valid) then return self.fightSpot, "accepted", self.fightSpotAreaID end

		self:ClearFightSpot()
		attempts = 1
		if (reason == "deferred") then return nil, reason end
	end

	self:ClearFightSpot()

	local spot, reason, areaID = self:FindFightSpot(enemy, mode, attempts)
	if (!spot) then return nil, reason end

	self.fightSpot, self.fightSpotAt = Vector(spot.x, spot.y, spot.z), now
	self.fightSpotEnemy, self.fightSpotSerial, self.fightSpotAdvancing = enemy, observation.serial, mode
	self.fightSpotGeneration, self.fightSpotAreaID = generation, areaID
	self.fightSpotOwner = self.nbAction

	if (self.nbAction) then
		self:AddActionCleanup(self.nbAction, "fightSpot", function(bot, owner) bot:ClearFightSpot(owner) end)
	end

	return self.fightSpot, "accepted", areaID
end

function ENT:MoveToFightSpot(enemy, spot)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end

	local valid, reason = self:ValidateFightCandidate({
		position = spot,
		areaID = self.fightSpotAreaID
	}, observation)
	if (!valid) then
		self:ClearFightSpot(action)

		return reason
	end

	local dist = self:GetPos():Distance(spot)
	if (dist <= self.spotArriveTolerance) then return "close" end

	return self:MoveToPos2(spot, dist > self.spotRunDistance, {tolerance = self.spotArriveTolerance}, function()
		if (!self:IsCombatActionCurrent(action)) then return true end
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return true end
		if (!self:IsTargetAlive(enemy) or self:ShouldRethink()) then return true end

		if (self:IsLineOfSightClear(enemy)) then
			self.loco:FaceTowards(observation.position)
			self:FireAtEnemy(enemy)
		end

		return false
	end)
end

function ENT:SideStep(enemy)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	local toEnemy = observation.position - self:GetPos()
	toEnemy.z = 0
	toEnemy:Normalize()

	local side = toEnemy:Cross(vector_up) * ((math.random() < 0.5) and 1 or -1)
	local goal = self:NavClamp(self:GetPos() + side * self.strafeStepLength)
	local stepUntil = CurTime() + self.strafeStepTime

	self:SetLocoActivity("walk")

	while (self:IsCombatActionCurrent(action) and CurTime() < stepUntil and self:IsTargetAlive(enemy)) do
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return "noContact" end
		self.loco:Approach(goal, 1)
		self.loco:FaceTowards(observation.position)
		self:FireAtEnemy(enemy)

		coroutine.yield()
	end
end

function ENT:HoldAndFire(enemy, duration)
	local action = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !self:IsCombatActionCurrent(action)) then return "noContact" end
	if (!IsValid(enemy)) then return end

	local crouch = math.random() < self.holdCrouchChance
	local willStep = math.random() < self.strafeChance

	self:SetLocoActivity(crouch and "crouch" or "idle")
	self:FacePos(observation.eyePosition or observation.position, true)
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end

	self:ChargedOpener(enemy)
	if (!self:IsCombatActionCurrent(action)) then return "cancelled" end

	local endTime = CurTime() + (duration or math.Rand(self.holdTimeMin, self.holdTimeMax))
	local blindSince

	while (self:IsCombatActionCurrent(action) and CurTime() < endTime and self:IsTargetAlive(enemy) and !self:ShouldRethink()) do
		observation = self:GetCombatObservation(enemy)
		if (!observation) then return "noContact" end
		if (self:IsLineOfSightClear(enemy)) then
			blindSince = nil
			self.loco:FaceTowards(observation.position)
			self:FireAtEnemy(enemy)

			if (willStep and self:IsUnderFire()) then
				willStep = false
				self:SideStep(enemy)
				if (!self:IsCombatActionCurrent(action)) then return "cancelled" end
				self:SetLocoActivity(crouch and "crouch" or "idle")
			end
		else
			blindSince = blindSince or CurTime()
			if (CurTime() - blindSince > self.holdBlindTime) then break end

			local known = self:GetEntityLastKnownPosition(enemy)
			if (known) then
				self.loco:FaceTowards(known)
			end
		end

		coroutine.yield()
	end
end
