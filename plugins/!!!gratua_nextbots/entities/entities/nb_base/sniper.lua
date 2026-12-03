ENT.isSniper = false
ENT.sniperStandoff = 1400
ENT.sniperPistolRange = 600
ENT.sniperTeamSeparation = 700
ENT.sniperPostSearchRadius = 2200
ENT.sniperPostSamples = 24
ENT.sniperPostArrive = 48
ENT.sniperRelocateAfterMin = 15
ENT.sniperRelocateAfterMax = 30
ENT.sniperBlindTime = 8
ENT.sniperLaserDwell = 1.2
ENT.sniperHoldTime = 6
ENT.sniperScatter = 6

local function ActionCurrent(bot, token)
	return !bot.nbLabFrozen and (!token or bot:IsActionCurrent(token))
end

function ENT:SniperWantsCategory(range)
	if (range <= (self.sniperPistolRange or 600) and self.equipInventory.secondary) then
		return "secondary"
	end

	return "primary"
end

function ENT:SniperEnsureWeapon(enemy)
	if (!IsValid(enemy)) then return false end

	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return false end
	local want = self:SniperWantsCategory(self:GetPos():Distance(observation.position))
	local current = self.equippedWeapon and self.equippedWeapon.category

	if (current == want) then return false end

	self:EquipWeapon(want)

	return true
end

function ENT:HasLaserWeapon()
	local wep = self.equippedWeapon

	return wep != nil and wep.laser == true
end

function ENT:SetLaserTarget(enemy)
	if (IsValid(enemy)) then
		local observation = self:GetCombatObservation(enemy)
		if (!self:HasLaserWeapon() or !observation or !observation.visible) then
			enemy = nil
		end
	end

	self:SetNetVar("nbLaser", IsValid(enemy) and enemy or nil)
end

function ENT:ScoreSniperPost(pos, enemyPos, allies, centroid)
	local reach = pos:Distance(enemyPos)
	local score = math.min(reach, self.sniperStandoff * 1.3) / 100

	if (reach < self.sniperStandoff * 0.7) then
		score = score - 30
	end

	if (centroid) then
		score = score + math.min(pos:Distance(centroid), self.sniperTeamSeparation * 1.5) / 100

		for i = 1, #allies do
			if (allies[i]:GetPos():Distance(pos) < self.sniperTeamSeparation * 0.6) then
				score = score - 15
			end
		end
	end

	return score - self:GetPos():Distance(pos) / 100 * 0.3
end

function ENT:FindSniperPost(enemy)
	if (!IsValid(enemy)) then return end
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return end

	local pt = ix.nextbotManager.PhaseStart()
	local eye = observation.eyePosition or observation.position
	local enemyPos = observation.position
	local allies = self:GetNearbyAllies()
	local centroid

	if (#allies > 0) then
		centroid = Vector(0, 0, 0)

		for i = 1, #allies do
			centroid = centroid + allies[i]:GetPos()
		end

		centroid = centroid / #allies
	end

	local best = self:SampleNavStances(self.sniperPostSearchRadius, self.sniperPostSamples, function(standPos)
		return !util.TraceLine({start = standPos, endpos = eye, mask = MASK_SOLID_BRUSHONLY}).Hit
	end, function(groundPos)
		return self:ScoreSniperPost(groundPos, enemyPos, allies, centroid)
	end)

	ix.nextbotManager.PhaseEnd("combat.sniperPost", pt)

	return best
end

function ENT:SniperNeedsPost()
	local post = self.sniperPost
	if (!post) then return true end

	if (CurTime() - (self.sniperLastSeen or 0) > post.relocateAfter) then return true end
	if (self:IsWhiffing()) then return true end
	if (post.blindSince and CurTime() - post.blindSince > self.sniperBlindTime) then return true end

	return false
end

function ENT:SniperTakePost(enemy)
	local spot = self:FindSniperPost(enemy)
	if (!spot) then return false end

	self.sniperPost = {pos = spot, relocateAfter = math.Rand(self.sniperRelocateAfterMin, self.sniperRelocateAfterMax)}
	self.sniperLastSeen = CurTime()

	return true
end

function ENT:SniperBreakContact(enemy)
	local token = self.nbAction
	local spot = self:FindCoverPos(enemy) or self:GetRetreatPos(enemy)
	if (!spot) then return end

	self:SetLocoActivity("run")
	self:MoveToPos2(spot, true, {tolerance = 64}, function()
		return !ActionCurrent(self, token) or !self.bReloading or !self:IsTargetAlive(enemy) or self:ShouldRethink()
	end)
end

function ENT:DoSniperPost(enemy)
	if (!IsValid(enemy)) then return end
	local token = self.nbAction
	if (!ActionCurrent(self, token)) then return "cancelled" end
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return "noContact" end
	self.sniperLaserOwner = token
	if (token) then
		self:AddActionCleanup(token, "sniperLaser", function(bot)
			if (bot.sniperLaserOwner == token) then
				bot:SetLaserTarget(nil)
				bot.sniperLaserOwner = nil
			end
		end)
	end

	self:SniperEnsureWeapon(enemy)
	self:SnapshotSituation()

	if (self.bReloading) then
		self:SetLaserTarget(nil)
		self:SniperBreakContact(enemy)

		return
	end

	if (self:GetPos():Distance(observation.position) < self.sniperPistolRange) then
		self:SetLaserTarget(nil)
		self.sniperPost = nil
		self:HoldAndFire(enemy, math.Rand(1.5, 2.5))

		return
	end

	if (self:SniperNeedsPost()) then
		self:SetLaserTarget(nil)
		self:SniperTakePost(enemy)
	end

	local post = self.sniperPost

	if (post and self:GetPos():Distance(post.pos) > self.sniperPostArrive) then
		self:SetLaserTarget(nil)
		self:MoveToPos2(post.pos, true, {tolerance = self.sniperPostArrive}, function()
			return !ActionCurrent(self, token) or self.bReloading or !self:IsTargetAlive(enemy) or self:ShouldRethink()
		end)

		if (!ActionCurrent(self, token) or !self:IsTargetAlive(enemy) or self:ShouldRethink()) then return end
		self:SniperEnsureWeapon(enemy)
	end

	self:SetLocoActivity("crouch")
	self:FacePos(observation.position, true)
	if (!ActionCurrent(self, token)) then return "cancelled" end
	self:SnapshotSituation()

	local endTime = CurTime() + self.sniperHoldTime
	local markedAt = CurTime()

	while (CurTime() < endTime and self:IsTargetAlive(enemy) and !self:ShouldRethink()) do
		if (!ActionCurrent(self, token)) then return "cancelled" end
		if (self.bReloading) then break end

		local visible = self:CanSee(enemy)
		observation = self:GetCombatObservation(enemy)
		if (!observation) then break end

		if (visible and observation.visible and self:IsLineOfSightClear(enemy)) then
			self.sniperLastSeen = CurTime()
			if (post) then
				post.blindSince = nil
			end

			self:SetLaserTarget(enemy)

			local aimPos = observation.eyePosition or observation.position
			self.loco:FaceTowards(aimPos)

			if (self:IsFacingPos(aimPos) and CurTime() - markedAt >= self.sniperLaserDwell) then
				self:ShootWithoutBreakingCoroutine(aimPos + VectorRand(-1, 1) * self.sniperScatter * self.aimErrorMul)
				markedAt = CurTime()
			end
		else
			self:SetLaserTarget(nil)

			if (post) then
				post.blindSince = post.blindSince or CurTime()
			end

			self.loco:FaceTowards(observation.position)
		end

		coroutine.yield()
	end

	if (!ActionCurrent(self, token)) then return "cancelled" end
	if (self.sniperLaserOwner == token) then
		self:SetLaserTarget(nil)
		self.sniperLaserOwner = nil
	end
end

ENT.combatTactics.sniperPost = {
	score = function(bot, enemy, ctx)
		if (!bot.isSniper) then return 0 end

		return bot.tacticScores.HIGH
	end,
	run = function(bot, enemy)
		bot:ReleaseRole()
		bot:DoSniperPost(enemy)
	end
}
