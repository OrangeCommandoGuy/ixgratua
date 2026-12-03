ENT.grenadeCount = 0
ENT.grenadeCooldown = 11
ENT.grenadeMinRange = 450
ENT.grenadeMaxRange = 1300
ENT.grenadeArcCheck = 160
ENT.grenadeFriendlyClear = 1.25
ENT.grenadeRadius = 350
ENT.grenadeEntity = "astw2_swbf_thermal_detonator_thrown"
ENT.grenadeSpeed = 900
ENT.grenadeArcHigh = false
ENT.grenadeInheritVel = 0.3
ENT.grenadeSpin = 1000
ENT.grenadeThrowSound = "weapons/star_wars_battlefront/common/wpn_throw02.wav"
ENT.grenadeThrowSoundLevel = 75
ENT.grenadeAimHeight = 12
ENT.grenadeMuzzleForward = 22
ENT.grenadeGesture = ACT_HL2MP_GESTURE_RANGE_ATTACK_GRENADE
ENT.grenadeReleaseFrac = 0.55

ENT.healCharges = 0
ENT.healAmount = 55
ENT.healCooldown = 7
ENT.healReach = 130
ENT.healThreshold = 0.7
ENT.droneClass = nil
ENT.droneChance = 0
ENT.droneSpawnDelay = 1.5
ENT.droneOrder = "guard"

ENT.droneOrderInterval = 1.5
ENT.droneFieldCooldown = 20
ENT.droneFieldAbility = "bubble"

local function ActionCurrent(bot, token)
	return !bot.nbLabFrozen and (!token or bot:IsActionCurrent(token))
end

function ENT:GetDrone()
	return IsValid(self.nbDrone) and self.nbDrone or nil
end

function ENT:DroneOrderFor(drone)
	local enemy = self:GetEnemy()
	local wounded = self.GetWoundedAlly and self:GetWoundedAlly()

	if (drone.autoMode == "medical") then
		local patient = (self.FindHealTarget and self:FindHealTarget()) or wounded

		if (IsValid(patient)) then return "assist", patient end
		if (IsValid(enemy)) then return "guard" end

		return "follow"
	end

	local observation = IsValid(enemy) and self:GetCombatObservation(enemy)
	if (drone.defendAbility and observation and observation.visible and self:CanSee(enemy)) then
		return "assist", enemy
	end

	if (IsValid(wounded)) then return "assist", wounded end
	if (IsValid(enemy)) then return "guard" end

	return "follow"
end

function ENT:DroneFieldCheck(drone)
	local ability = drone.abilities and drone.abilities[self.droneFieldAbility]

	if (!ability or (self.nextDroneField or 0) > CurTime()) then return end
	if (!self:IsUnderFire() or !IsValid(self:GetEnemy())) then return end
	if (drone:GetPower() < (ability.power or 0)) then return end

	self.nextDroneField = CurTime() + self.droneFieldCooldown

	drone:UseAbility(self.droneFieldAbility, self)
end

function ENT:UpdateDroneOrders()
	local drone = self:GetDrone()
	if (!drone) then return end

	if ((self.nextDroneOrder or 0) > CurTime()) then return end

	self.nextDroneOrder = CurTime() + self.droneOrderInterval

	self:DroneFieldCheck(drone)

	local order, target = self:DroneOrderFor(drone)

	if (drone:GetOrderType() == order and drone.ixOrderTarget == target) then return end

	drone:SetOrder(order, target)
end

function ENT:SpawnDrone()
	if (self.nbLabRunID or self.nbLabFrozen) then return end
	if (!self.droneClass or self:GetDrone()) then return end
	if (math.random() > (self.droneChance or 0)) then return end

	local drone = ents.Create(self.droneClass)
	if (!IsValid(drone)) then return end

	drone:SetPos(self:GetPos() + self:GetRight() * 32 + Vector(0, 0, drone.hoverHeight or 52))
	drone:SetAngles(Angle(0, self:GetAngles().y, 0))
	drone:Spawn()
	drone:Activate()
	drone:SetCompanionOwner(self)
	drone:SetPower(drone.maxPower or 100)
	drone:SetOrder(self.droneOrder)

	self.nbDrone = drone

	return drone
end

ENT.healSound = "items/medshot4.wav"
ENT.healSoundLevel = 70

function ENT:GrenadesLeft()
	return self.grenadeCount or 0
end

function ENT:CanGrenade(enemy)
	if (self.nbLabRunID or self.nbLabFrozen) then return false end
	if (self:GrenadesLeft() <= 0) then return false end
	if ((self.nextGrenade or 0) > CurTime()) then return false end
	if (!IsValid(enemy)) then return false end

	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible) then return false end
	local range = self:GetPos():Distance(observation.position)

	if (range < self.grenadeMinRange or range > self.grenadeMaxRange) then return false end
	if (!self:IsLineOfSightClear(enemy)) then return false end

	return self:GrenadeSafe(enemy)
end

function ENT:GrenadeLaunchVelocity(from, to)
	local delta = to - from
	local dz = delta.z
	delta.z = 0

	local dist = delta:Length()
	if (dist < 1) then return end

	local gravity = math.abs(physenv.GetGravity().z)
	local speed = self.grenadeSpeed
	local speedSqr = speed * speed
	local root = speedSqr * speedSqr - gravity * (gravity * dist * dist + 2 * dz * speedSqr)

	if (root < 0) then return end

	local sq = math.sqrt(root)
	local tangent = ((self.grenadeArcHigh and (speedSqr + sq) or (speedSqr - sq))) / (gravity * dist)

	return ((delta / dist) + Vector(0, 0, tangent)):GetNormalized() * speed
end

function ENT:GrenadeThrowVector(enemy)
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return end
	local srcPos = self:GetHeadPos() + self:GetForward() * self.grenadeMuzzleForward
	local landing = observation.position + Vector(0, 0, self.grenadeAimHeight)
	local velocity = self:GrenadeLaunchVelocity(srcPos, landing)

	return srcPos, velocity and velocity:Angle() or (landing - srcPos):Angle(), velocity
end

function ENT:GrenadeSafe(enemy)
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return false end
	local srcPos, ang, velocity = self:GrenadeThrowVector(enemy)

	if (!velocity) then return false end

	if (util.TraceLine({
		start = srcPos,
		endpos = srcPos + ang:Forward() * self.grenadeArcCheck,
		filter = self,
		mask = MASK_SOLID_BRUSHONLY
	}).Hit) then
		return false
	end

	local clear = self.grenadeRadius * self.grenadeFriendlyClear
	local target = observation.position

	for _, ally in ipairs(self:GetNearbyAllies()) do
		if (ally:GetPos():Distance(target) < clear) then return false end
	end

	return self:GetPos():Distance(target) >= clear
end

function ENT:ThrowGrenade(enemy)
	if (self.nbLabRunID or self.nbLabFrozen) then return end
	if (!IsValid(enemy)) then return end
	if (!self:CanSee(enemy)) then return end
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible) then return end

	local srcPos, ang, velocity = self:GrenadeThrowVector(enemy)
	if (!velocity) then return end

	local nade = ents.Create(self.grenadeEntity)
	if (!IsValid(nade)) then return end

	nade:SetPos(srcPos)
	nade:SetAngles(ang)
	nade:SetOwner(self)
	nade.Owner = self
	nade:SetNWEntity("Owner", self)
	nade:Spawn()

	local phys = nade:GetPhysicsObject()

	if (IsValid(phys)) then
		phys:SetVelocity(velocity + self:GetVelocity() * self.grenadeInheritVel)
		phys:AddAngleVelocity(VectorRand() * self.grenadeSpin)
	end

	self:EmitSound(self.grenadeThrowSound, self.grenadeThrowSoundLevel, 100, 1, CHAN_WEAPON)

	if (ix.nbDangers) then
		ix.nbDangers.Add(nade)
	end

	self.grenadeCount = self:GrenadesLeft() - 1
	self.nextGrenade = CurTime() + self.grenadeCooldown

	return nade
end

function ENT:GrenadeGestureSequence()
	local gesture = self.grenadeGesture
	if (!gesture) then return end

	if (isstring(gesture)) then
		return self:LookupSequence(gesture) > 0 and gesture or nil
	end

	local id = self:SelectWeightedSequence(gesture)

	return id > 0 and self:GetSequenceName(id) or nil
end

function ENT:DoGrenade(enemy)
	if (self.nbLabRunID) then return "unsupported" end
	if (!IsValid(enemy)) then return end

	local token = self.nbAction
	if (!ActionCurrent(self, token)) then return "cancelled" end

	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible or !self:CanSee(enemy)) then return "noContact" end

	self:Bark("grenade", true)
	self:SnapshotSituation()
	self:SetLocoActivity("idle")
	self:FacePos(observation.position, true)
	if (!ActionCurrent(self, token)) then return "cancelled" end

	local sequence = self:GrenadeGestureSequence()
	local duration = sequence and self:SequenceDuration(self:LookupSequence(sequence)) or 0

	if (duration > 0) then
		self:BeginBusy(duration + 0.2, token)
		self:AddToBehaviourUpdate(function()
			if (IsValid(self) and ActionCurrent(self, token)) then
				self:DoGesture(sequence, true)
			end
		end)

		coroutine.wait(duration * self.grenadeReleaseFrac)
	end

	if (!ActionCurrent(self, token)) then return "cancelled" end
	if (self:IsTargetAlive(enemy) and self:CanSee(enemy) and self:GrenadeSafe(enemy)) then
		self:ThrowGrenade(enemy)
	end

	if (duration > 0) then
		coroutine.wait(duration * (1 - self.grenadeReleaseFrac))
	end

	self:EndBusy(token)
	if (!ActionCurrent(self, token)) then return "cancelled" end

	if (self:IsTargetAlive(enemy)) then
		self:Attack(math.random(3, 6), enemy)
	end
end

function ENT:FindHealTarget()
	if ((self.nextHeal or 0) > CurTime()) then return end
	if ((self.healCharges or 0) <= 0) then return end

	local best, bestFrac

	for _, ally in ipairs(self:GetNearbyAllies()) do
		if (!IsValid(ally) or ally:Health() <= 0 or !ally.GetMaxHealth) then continue end

		local frac = ally:Health() / math.max(1, ally:GetMaxHealth())

		if (frac >= self.healThreshold) then continue end

		if (!bestFrac or frac < bestFrac) then
			best, bestFrac = ally, frac
		end
	end

	return best
end

function ENT:ApplyHeal(ally)
	if (!IsValid(ally)) then return false end

	local healed = math.min(ally:GetMaxHealth(), ally:Health() + self.healAmount)

	ally:SetHealth(healed)

	self.healCharges = (self.healCharges or 0) - 1
	self.nextHeal = CurTime() + self.healCooldown

	self:EmitSound(self.healSound, self.healSoundLevel, math.random(95, 105), 0.85, CHAN_ITEM)

	if (netstream) then
		netstream.Start(nil, "ix.gratuaNB.Heal", ally, self)
	end

	hook.Run("GratuaNextbotHealed", self, ally, self.healAmount)

	return true
end

function ENT:DoHealAlly(enemy)
	local token = self.nbAction
	if (!ActionCurrent(self, token)) then return "cancelled" end
	local ally = self:FindHealTarget()
	if (!IsValid(ally)) then return end

	self:Bark("cover")
	self:SnapshotSituation()
	self:SetLocoActivity("run")

	self:MoveToPos2(ally:GetPos(), true, {tolerance = self.healReach}, function()
		if (!ActionCurrent(self, token)) then return true end
		if (!IsValid(ally) or ally:Health() <= 0) then return true end
		if (self:HealthFraction() < 0.3 or self:ShouldRethink()) then return true end

		return false
	end)

	if (!ActionCurrent(self, token)) then return "cancelled" end
	if (!IsValid(ally) or self:GetPos():Distance(ally:GetPos()) > self.healReach * 1.6) then return end

	self:SetLocoActivity("idle")
	self:FacePos(ally, true)
	if (!ActionCurrent(self, token)) then return "cancelled" end

	if (self.healGesture and self.DoGestureAndWait) then
		self:BeginBusy(math.max(0, self:SequenceDuration(self:LookupSequence(self.healGesture)) or 0) + 0.2, token)
		self:DoGestureAndWait(self.healGesture, true)
		self:EndBusy(token)
	end

	if (!ActionCurrent(self, token)) then return "cancelled" end
	self:ApplyHeal(ally)
end

ENT.combatTactics.grenade = {
	score = function(bot, enemy, ctx)
		if (!bot:CanGrenade(enemy)) then return 0 end

		return bot.tacticScores.CRITICAL
	end,
	run = function(bot, enemy)
		bot:ReleaseRole()
		bot:DoGrenade(enemy)
	end
}

ENT.combatTactics.healAlly = {
	score = function(bot, enemy, ctx)
		if (!IsValid(bot:FindHealTarget())) then return 0 end

		return bot.tacticScores.URGENT
	end,
	run = function(bot, enemy)
		bot:ReleaseRole()
		bot:DoHealAlly(enemy)
	end
}
