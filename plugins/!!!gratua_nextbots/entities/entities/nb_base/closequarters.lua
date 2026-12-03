ENT.meleeEngageRange = 200
ENT.meleeReach = 100
ENT.meleeChance = 1
ENT.meleeTacticCooldown = 3
ENT.meleeRollInterval = 1.5
ENT.meleeCloseTime = 1.5
ENT.meleePressureTime = 3
ENT.meleePressureBurstMul = 0.4
ENT.leapChance = 0
ENT.leapCooldown = 8
ENT.leapMinRange = 200
ENT.leapMaxRange = 1200
ENT.leapChargeSequence = "leap"
ENT.leapChargeTime = 0.45
ENT.leapSpeed = 2400
ENT.leapTimeMin = 0.32
ENT.leapTimeMax = 0.5
ENT.leapRiseMin = 90
ENT.leapRiseMax = 420
ENT.leapAirTime = 2
ENT.leapAttack = "default"
ENT.meleeComboHeavyChance = 0.35
ENT.meleeComboMin = 2
ENT.meleeComboMax = 4
ENT.meleeComboGap = 0.1
ENT.meleeStalkTime = 4
ENT.keepDistanceTime = 2.5
ENT.keepDistanceFrac = 0.8
ENT.keepDistanceStep = 200

local function ActionCurrent(bot, token)
	return !bot.nbLabFrozen and (!token or bot:IsActionCurrent(token))
end

local function RestorePressure(bot, owner)
	if (!owner or bot.meleePressureOwner != owner) then return end

	if (IsValid(owner.weapon)) then
		owner.weapon.burstPauseMin = owner.burstPauseMin
		owner.weapon.burstPauseMax = owner.burstPauseMax
	end

	bot.meleePressureOwner = nil
end

function ENT:MeleeWindowOpen()
	if ((self.meleeRollAt or 0) > CurTime()) then return self.meleeRollOk == true end

	self.meleeRollAt = CurTime() + self.meleeRollInterval
	self.meleeRollOk = math.random() < (self.meleeChance or 0)

	return self.meleeRollOk
end

function ENT:MeleeTacticReady(enemy, ctx)
	if ((self.meleeChance or 0) <= 0) then return false end
	if ((self.nextMeleeTactic or 0) > CurTime()) then return false end
	if (self.DoingMelee) then return false end
	if (!ctx.los or ctx.range > self.meleeEngageRange) then return false end

	return self:MeleeWindowOpen()
end

function ENT:LeapWindowOpen()
	if ((self.leapRollAt or 0) > CurTime()) then return self.leapRollOk == true end

	self.leapRollAt = CurTime() + self.meleeRollInterval
	self.leapRollOk = math.random() < (self.leapChance or 0)

	return self.leapRollOk
end

function ENT:CanLeap(enemy)
	if (self.nbLabFrozen) then return false end
	if ((self.leapChance or 0) <= 0) then return false end
	if (!IsValid(enemy) or self.DoingMelee) then return false end
	if ((self.nextLeap or 0) > CurTime()) then return false end
	if (!self.loco or !self.loco:IsOnGround()) then return false end
	if (!self:LeapWindowOpen()) then return false end

	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible) then return false end
	local range = self:GetPos():Distance(observation.position)

	if (range < self.leapMinRange or range > self.leapMaxRange) then return false end

	return self:IsLineOfSightClear(enemy)
end

function ENT:LeapCharge(enemy)
	local token = self.nbAction
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible) then return false end
	self:SetLocoActivity("idle")
	self:FacePos(observation.position, true)
	if (!ActionCurrent(self, token)) then return false end

	local sequence = self.leapChargeSequence

	if (sequence and self:LookupSequence(sequence) > 0) then
		local layer = self:DoGesture(sequence, true, 1, 0, 1)

		if (self.ShapeMeleeLayer) then
			self:ShapeMeleeLayer(layer, self.leapChargeTime, {})
		end
	end

	coroutine.wait(self.leapChargeTime)

	return ActionCurrent(self, token)
end

function ENT:LeapLaunch(enemy)
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible or !self:CanSee(enemy)) then return false end

	local dir = observation.position - self:GetPos()
	local rise = dir.z
	dir.z = 0

	if (dir:LengthSqr() < 1) then return false end

	local gap = dir:Length()
	dir:Normalize()

	local gravity = self.loco:GetGravity()
	if (!gravity or gravity <= 0) then
		gravity = math.abs(physenv.GetGravity().z)
	end

	local time = math.Clamp(gap / self.leapSpeed, self.leapTimeMin, self.leapTimeMax)
	local horizontal = math.min(gap / time, self.leapSpeed)
	local vertical = math.Clamp(rise / time + 0.5 * gravity * time, self.leapRiseMin, self.leapRiseMax)

	self.noFallRecoverUntil = CurTime() + self.leapAirTime + 0.5
	self.leapRestoreSpeed = self.loco:GetDesiredSpeed()

	self.loco:SetDesiredSpeed(horizontal)
	self.loco:SetAcceleration(horizontal * 4)
	self.loco:SetDeceleration(0)
	self.loco:Jump()
	self.loco:SetVelocity(dir * horizontal + Vector(0, 0, vertical))

	return true
end

function ENT:LeapRecover()
	self.noFallRecoverUntil = nil

	if (!self.loco) then return end

	if (self.leapRestoreSpeed) then
		self.loco:SetDesiredSpeed(self.leapRestoreSpeed)
		self.leapRestoreSpeed = nil
	end

	self.loco:SetAcceleration(self.moveAcceleration)
	self.loco:SetDeceleration(self.moveDeceleration)
end

function ENT:DoLeap(enemy)
	if (!IsValid(enemy)) then return end
	local token = self.nbAction
	if (!ActionCurrent(self, token)) then return "cancelled" end
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible) then return "noContact" end

	self:SnapshotSituation()
	self.nextLeap = CurTime() + self.leapCooldown

	self:BeginBusy(self.leapChargeTime + self.leapAirTime, token)
	if (token) then
		self:AddActionCleanup(token, "leap", function(bot)
			bot:LeapRecover()
		end)
	end
	self:Bark("melee")
	self:LeapCharge(enemy)

	if (!IsValid(self) or !ActionCurrent(self, token) or !self:IsTargetAlive(enemy) or !self:LeapLaunch(enemy)) then
		self:EndBusy(token)

		return
	end

	self.DoingMelee = false
	self.meleeCooldownUntil = 0

	self:MeleeAttack(self.leapAttack, enemy)

	if (!ActionCurrent(self, token)) then return "cancelled" end
	self:LeapRecover()
	self:EndBusy(token)
end

function ENT:MeleeComboChain()
	local lights = self.meleeComboLights
	if (!lights or #lights == 0) then return end

	local heavy = self.meleeComboHeavy

	if (heavy and math.random() < self.meleeComboHeavyChance) then
		return {istable(heavy) and heavy[math.random(#heavy)] or heavy}
	end

	local chain = {}
	local count = math.random(self.meleeComboMin, math.min(self.meleeComboMax, #lights))

	for i = 1, count do
		chain[i] = lights[i]
	end

	return chain
end

function ENT:MeleeCombo(enemy)
	local token = self.nbAction
	local chain = self:MeleeComboChain()
	if (!chain) then return false end

	for i = 1, #chain do
		if (!ActionCurrent(self, token) or !self:IsTargetAlive(enemy) or !self:CanSee(enemy)) then break end
		local observation = self:GetCombatObservation(enemy)
		if (!observation or !observation.visible) then break end
		if (!self:CanMelee(enemy, chain[i])) then break end

		self:MeleeAttack(chain[i], enemy)

		if (self.meleeComboGap > 0) then
			coroutine.wait(self.meleeComboGap)
		end
	end

	return true
end

function ENT:MeleeStalk(enemy)
	local token = self.nbAction
	local endTime = CurTime() + self.meleeStalkTime

	self:SetLocoActivity("run")

	while (CurTime() < endTime and self:IsTargetAlive(enemy) and !self:ShouldRethink()) do
		if (!ActionCurrent(self, token)) then return "cancelled" end
		local observation = self:GetCombatObservation(enemy)
		if (!observation) then return "noContact" end
		local pos = observation.position
		local visible = observation.visible and self:CanSee(enemy)
		if (visible and self:GetPos():Distance(pos) <= self.meleeReach) then
			self:MeleeCombo(enemy)
		elseif ((self.mobilityHoldUntil or 0) > CurTime()) then
			self.loco:FaceTowards(pos)
		elseif (visible and self.CanSlide and self:CanSlide(enemy)) then
			self:DoSlide(enemy)
		elseif (visible and self.CanHop and self:CanHop(enemy)) then
			self:DoHop(enemy)
		else
			self.loco:Approach(self:NavClamp(pos), 1)
		end

		if (!ActionCurrent(self, token)) then return "cancelled" end
		self.loco:FaceTowards(pos)

		coroutine.yield()
	end
end

function ENT:DoMelee(enemy)
	if (!IsValid(enemy)) then return end
	local token = self.nbAction
	if (!ActionCurrent(self, token)) then return "cancelled" end
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return "noContact" end

	self:SnapshotSituation()
	self.nextMeleeTactic = CurTime() + self.meleeTacticCooldown
	self:Bark("melee")

	local deadline = CurTime() + self.meleeCloseTime

	self:MoveToPos2(observation.position, true, {tolerance = self.meleeReach, lookahead = 100}, function()
		return !ActionCurrent(self, token) or CurTime() > deadline or !self:IsTargetAlive(enemy)
	end)

	if (!ActionCurrent(self, token)) then return "cancelled" end
	if (!self:IsTargetAlive(enemy) or !self:CanSee(enemy)) then return "noContact" end
	observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible) then return "noContact" end

	if (self.meleeComboLights) then
		self:MeleeCombo(enemy)
	elseif (self:CanMelee(enemy, self.meleeOnReach)) then
		self:MeleeAttack(self.meleeOnReach or "default", enemy)
	end

	if (!ActionCurrent(self, token) or !self:IsTargetAlive(enemy)) then return end

	if (self.meleeOnly) then
		self:MeleeStalk(enemy)
	elseif (self:HasRole("advance")) then
		self:MeleePressure(enemy)
	else
		self:KeepDistance(enemy)
	end
end

function ENT:MeleePressure(enemy)
	local token = self.nbAction
	if (!ActionCurrent(self, token)) then return "cancelled" end
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return "noContact" end
	local wep = self.equippedWeapon
	local owner

	if (wep) then
		owner = {
			weapon = wep,
			burstPauseMin = wep.burstPauseMin,
			burstPauseMax = wep.burstPauseMax
		}
		self.meleePressureOwner = owner
		if (token) then
			self:AddActionCleanup(token, owner, function(bot)
				RestorePressure(bot, owner)
			end)
		end
		wep.burstPauseMin = (owner.burstPauseMin or 0.7) * self.meleePressureBurstMul
		wep.burstPauseMax = (owner.burstPauseMax or 1.2) * self.meleePressureBurstMul
	end

	self:SetLocoActivity("idle")
	self:FacePos(observation.position, true)

	local endTime = CurTime() + self.meleePressureTime

	while (CurTime() < endTime and self:IsTargetAlive(enemy) and !self:ShouldRethink()) do
		if (!ActionCurrent(self, token)) then break end
		observation = self:GetCombatObservation(enemy)
		if (!observation) then break end
		self.loco:FaceTowards(observation.position)
		if (observation.visible and self:CanSee(enemy)) then
			self:FireAtEnemy(enemy)
		end

		coroutine.yield()
	end

	RestorePressure(self, owner)
end

function ENT:KeepDistance(enemy)
	local token = self.nbAction
	local hold = self:GetPreferredRange() * self.keepDistanceFrac
	local endTime = CurTime() + self.keepDistanceTime

	self:SetLocoActivity("run")

	while (CurTime() < endTime and self:IsTargetAlive(enemy) and !self:ShouldRethink()) do
		if (!ActionCurrent(self, token)) then return "cancelled" end
		local observation = self:GetCombatObservation(enemy)
		if (!observation) then return "noContact" end
		if (self:GetPos():Distance(observation.position) >= hold) then break end

		local away = self:GetPos() - observation.position
		away.z = 0
		away:Normalize()

		self.loco:Approach(self:NavClamp(self:GetPos() + away * self.keepDistanceStep), 1)
		self.loco:FaceTowards(observation.position)
		if (observation.visible and self:CanSee(enemy)) then
			self:FireAtEnemy(enemy)
		end

		coroutine.yield()
	end
end

ENT.combatTactics.leap = {
	score = function(bot, enemy, ctx)
		if (!bot:CanLeap(enemy)) then return 0 end

		return bot.tacticScores.LUNGE
	end,
	run = function(bot, enemy) bot:DoLeap(enemy) end
}

ENT.combatTactics.melee = {
	score = function(bot, enemy, ctx)
		if (!bot:MeleeTacticReady(enemy, ctx)) then return 0 end
		if (ctx.range < bot.meleeReach) then return bot.tacticScores.POINTBLANK end

		return bot.tacticScores.CRITICAL
	end,
	run = function(bot, enemy) bot:DoMelee(enemy) end
}
