ENT.abilityGesture = "ability_wrist"
ENT.abilityRollInterval = 1.5

local function ActionCurrent(bot, token)
	return !bot.nbLabFrozen and (!token or bot:IsActionCurrent(token))
end

function ENT:AbilityWindowOpen(key, chance)
	if (self.nbLabRunID or self.nbLabFrozen) then return false end
	chance = chance or 0

	if (chance <= 0) then return false end
	if (chance >= 1) then return true end

	self.abilityRollAt = self.abilityRollAt or {}
	self.abilityRollOk = self.abilityRollOk or {}

	if ((self.abilityRollAt[key] or 0) > CurTime()) then return self.abilityRollOk[key] == true end

	self.abilityRollAt[key] = CurTime() + self.abilityRollInterval
	self.abilityRollOk[key] = math.random() < chance

	return self.abilityRollOk[key]
end

ENT.mortarType = "mortar"
ENT.mortarChance = 0
ENT.mortarCooldown = 14
ENT.mortarMinRange = 600
ENT.mortarMaxRange = 2400
ENT.mortarSpeed = 1500
ENT.mortarGravity = 700
ENT.mortarAimTime = 1.4
ENT.mortarAimPitch = -55
ENT.mortarDamage = 8
ENT.mortarSound = "weapons/star_wars_battlefront/common/wpn_throw02.wav"
ENT.mortarTraceStep = 0.1
ENT.mortarLandingTolerance = 40
ENT.mortarGroundMinZ = 0.7
ENT.mortarGroundMaxRise = 8

ENT.flameChance = 0
ENT.flameCooldown = 12
ENT.flameRange = 300
ENT.flameTime = 1.6
ENT.flameInterval = 0.1
ENT.flameDamage = 4
ENT.flameCone = 0.5
ENT.flameStatus = "fire"
ENT.flameParticle = "astw2_swbf_flamethrower_fx"
ENT.flameAttachments = {"anim_attachment_LH", "anim_attachment_RH", "muzzle"}
ENT.flameStartSound = "weapons/star_wars_battlefront/bh/wpn_flamethrower_start.wav"
ENT.flameLoopSound = "weapons/star_wars_battlefront/bh/wpn_flamethrower_loop.wav"
ENT.flameStopSound = "weapons/star_wars_battlefront/bh/wpn_flamethrower_stop.wav"

ENT.shockSpeed = 2600
ENT.shockColor = Color(140, 210, 255)
ENT.shockChance = 0
ENT.shockCooldown = 9
ENT.shockMinRange = 150
ENT.shockMaxRange = 1200
ENT.shockDamage = 16
ENT.shockWindup = 0.4
ENT.shockSound = "ambient/energy/zap7.wav"

ENT.rocketEntity = "ix_rocket_projectile"
ENT.rocketChance = 0
ENT.rocketCooldown = 10
ENT.rocketMinRange = 300
ENT.rocketMaxRange = 1600
ENT.rocketDamage = 8
ENT.rocketRadius = 130
ENT.rocketWindup = 0.45
ENT.rocketSound = "everfall/weapons/npc_weapons/wep_gen_dspdcanfire_01.wav"

function ENT:BallisticLaunch(from, to, speed, gravity, bHigh)
	local delta = to - from
	local dz = delta.z
	delta.z = 0

	local dist = delta:Length()
	if (dist < 1) then return end

	local speedSqr = speed * speed
	local root = speedSqr * speedSqr - gravity * (gravity * dist * dist + 2 * dz * speedSqr)

	if (root < 0) then return end

	local sq = math.sqrt(root)
	local tangent = ((bHigh and (speedSqr + sq) or (speedSqr - sq))) / (gravity * dist)

	return ((delta / dist) + Vector(0, 0, tangent)):GetNormalized()
end

function ENT:MortarArcClear(from, landing, dir, enemy)
	local horizontalSpeed = math.sqrt(dir.x * dir.x + dir.y * dir.y) * self.mortarSpeed
	if (horizontalSpeed <= 0) then return false end

	local delta = landing - from
	delta.z = 0
	local flightTime = (delta:Length() + self.mortarLandingTolerance) / horizontalSpeed
	local steps = math.max(1, math.ceil(flightTime / self.mortarTraceStep))
	local previous = from

	local projectile = ix.projectile
	local filter = function(ent)
		return ent != self and (!projectile or !projectile.AreAllies or !projectile.AreAllies(self, ent))
	end

	for step = 1, steps do
		local time = flightTime * step / steps
		local nextPos = from + dir * (self.mortarSpeed * time) - Vector(0, 0, self.mortarGravity * time * time * 0.5)
		local tr = util.TraceLine({start = previous, endpos = nextPos, filter = filter, mask = MASK_SHOT})
		if (!tr or tr.StartSolid or tr.HitSky) then return false end

		if (tr.Hit) then
			if (tr.Entity == enemy) then return true end

			return tr.HitPos:DistToSqr(landing) <= self.mortarLandingTolerance * self.mortarLandingTolerance
				and tr.HitNormal.z >= self.mortarGroundMinZ
				and tr.HitPos.z <= landing.z + self.mortarGroundMaxRise
		end

		previous = nextPos
	end

	return false
end

function ENT:MortarSolution(from, landing, enemy)
	local high = self:BallisticLaunch(from, landing, self.mortarSpeed, self.mortarGravity, true)
	if (high and self:MortarArcClear(from, landing, high, enemy)) then return high end

	local low = self:BallisticLaunch(from, landing, self.mortarSpeed, self.mortarGravity, false)
	if (low and self:MortarArcClear(from, landing, low, enemy)) then return low end
end

function ENT:AbilityMuzzle()
	local weapon = self.equippedWeapon

	if (IsValid(weapon) and self.GetMuzzleOf) then return self:GetMuzzleOf(weapon) end

	return self:GetHeadPos() + self:GetForward() * 20
end

function ENT:PlayAbilityGesture(sequence)
	sequence = sequence or self.abilityGesture

	if (!sequence or self:LookupSequence(sequence) <= 0) then return false end

	self:DoGestureAndWait(sequence, true)

	return true
end

function ENT:CanMortar(enemy)
	if (!IsValid(enemy) or !self:AbilityWindowOpen("mortar", self.mortarChance)) then return false end
	if ((self.nextMortar or 0) > CurTime()) then return false end

	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return false end

	local range = self:GetPos():Distance(observation.position)

	if (range < self.mortarMinRange or range > self.mortarMaxRange) then return false end
	if (observation.visible and !self:IsWhiffing()) then return false end

	local known = observation.position

	return self:MortarSolution(self:AbilityMuzzle(), known, enemy) != nil
end

function ENT:DoMortar(enemy)
	if (self.nbLabRunID) then return "unsupported" end
	if (!IsValid(enemy)) then return end
	local token = self.nbAction
	if (!ActionCurrent(self, token)) then return "cancelled" end
	local observation = self:GetCombatObservation(enemy)
	if (!observation) then return "noContact" end

	self:SnapshotSituation()
	self.nextMortar = CurTime() + self.mortarCooldown

	local landing = observation.position

	self:Bark("grenade", true)
	self:SetLocoActivity("idle")
	self:FacePos(landing, true)

	local until_ = CurTime() + self.mortarAimTime
	if (token) then
		self:AddActionCleanup(token, "mortarPose", function(bot)
			bot:SetPoseParameter("aim_pitch", 0)
		end)
	end

	while (CurTime() < until_) do
		if (!IsValid(self) or !ActionCurrent(self, token)) then return "cancelled" end

		self:SetPoseParameter("aim_pitch", self.mortarAimPitch)

		coroutine.yield()
	end

	if (!ActionCurrent(self, token)) then return "cancelled" end
	local srcPos = self:AbilityMuzzle()
	local dir = self:MortarSolution(srcPos, landing, enemy)

	self:SetPoseParameter("aim_pitch", 0)

	if (!dir) then return end

	self:EmitSound(self.mortarSound, 90, math.random(88, 96), 1, CHAN_WEAPON)

	ix.nbProjectile.Fire(self, srcPos, dir, {
		type = self.mortarType,
		damage = self.mortarDamage,
		spawnForward = 0
	})
end

function ENT:CanFlame(enemy)
	if (!IsValid(enemy) or !self:AbilityWindowOpen("flame", self.flameChance)) then return false end
	if ((self.nextFlame or 0) > CurTime()) then return false end
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible) then return false end
	if (self:GetPos():Distance(observation.position) > self.flameRange * 0.9) then return false end

	return self:IsLineOfSightClear(enemy)
end

function ENT:FlameAttachment()
	local names = self.flameAttachments

	for i = 1, #names do
		local id = self:LookupAttachment(names[i])

		if (id and id > 0) then return id end
	end

	return 0
end

function ENT:StartFlameFX()
	ParticleEffectAttach(self.flameParticle, PATTACH_POINT_FOLLOW, self, self:FlameAttachment())

	self:EmitSound(self.flameStartSound, 95, 100, 1, CHAN_WEAPON)

	self.flameLoop = CreateSound(self, self.flameLoopSound)
	self.flameLoop:Play()
end

function ENT:StopFlameFX()
	self:StopParticles()

	if (self.flameLoop) then
		self.flameLoop:Stop()
		self.flameLoop = nil
	end

	self:EmitSound(self.flameStopSound, 95, 100, 1, CHAN_WEAPON)
end

function ENT:FlameScorch()
	if (self.nbLabRunID or self.nbLabFrozen) then return end
	local origin = self:GetPos()
	local forward = self:GetForward()

	for _, target in ipairs(ents.FindInCone(origin, forward, self.flameRange, self.flameCone)) do
		if (target == self or !self:IsEnemyOf(target)) then continue end
		if (!self:CheckPotentialEnemy(target) or !self:CanSee(target)) then continue end
		if (!self:IsTargetAlive(target)) then continue end

		local dmg = DamageInfo()
		dmg:SetAttacker(self)
		dmg:SetInflictor(self:GetCurrentWeapon() or self)
		dmg:SetDamage(self.flameDamage)
		dmg:SetDamageType(DMG_BURN)
		dmg:SetDamagePosition(target:WorldSpaceCenter())

		target:TakeDamageInfo(dmg)

		if (self.flameStatus and target.ApplyStatusEffect) then
			target:ApplyStatusEffect(self.flameStatus, self)
		end
	end
end

function ENT:DoFlame(enemy)
	if (self.nbLabRunID) then return "unsupported" end
	if (!IsValid(enemy)) then return end

	local token = self.nbAction
	if (!ActionCurrent(self, token)) then return "cancelled" end

	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible or !self:CanSee(enemy)) then return "noContact" end

	self:SnapshotSituation()
	self.nextFlame = CurTime() + self.flameCooldown

	self:SetLocoActivity("idle")
	self:FacePos(observation.position, true)
	if (!ActionCurrent(self, token)) then return "cancelled" end
	self:BeginBusy(self.flameTime + 0.2, token)

	self:AddToBehaviourUpdate(function()
		if (IsValid(self) and ActionCurrent(self, token)) then
			self:DoGesture(self.abilityGesture, true)
		end
	end)

	self:StartFlameFX()
	self.flameOwner = token
	if (token) then
		self:AddActionCleanup(token, "flame", function(bot)
			if (bot.flameOwner == token) then
				bot:StopFlameFX()
				bot.flameOwner = nil
			end
		end)
	end

	local until_ = CurTime() + self.flameTime
	local nextPuff = 0

	while (CurTime() < until_ and self:IsTargetAlive(enemy)) do
		if (!ActionCurrent(self, token)) then return "cancelled" end
		if (!self:CanSee(enemy)) then break end

		observation = self:GetCombatObservation(enemy)
		if (!observation or !observation.visible) then break end

		if (CurTime() >= nextPuff) then
			nextPuff = CurTime() + self.flameInterval

			self:FlameScorch()
		end

		self.loco:FaceTowards(observation.position)

		coroutine.yield()
	end

	if (!ActionCurrent(self, token)) then return "cancelled" end
	if (self.flameOwner == token) then
		self:StopFlameFX()
		self.flameOwner = nil
	end

	self:EndBusy(token)
end

function ENT:CanShock(enemy)
	if (!IsValid(enemy) or !self:AbilityWindowOpen("shock", self.shockChance)) then return false end
	if ((self.nextShock or 0) > CurTime()) then return false end

	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible) then return false end
	local range = self:GetPos():Distance(observation.position)

	if (range < self.shockMinRange or range > self.shockMaxRange) then return false end

	return self:IsLineOfSightClear(enemy)
end

function ENT:DoShock(enemy)
	if (self.nbLabRunID) then return "unsupported" end
	if (!IsValid(enemy)) then return end
	local token = self.nbAction
	if (!ActionCurrent(self, token)) then return "cancelled" end
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible or !self:CanSee(enemy)) then return "noContact" end

	self:SnapshotSituation()
	self.nextShock = CurTime() + self.shockCooldown

	self:SetLocoActivity("idle")
	self:FacePos(observation.position, true)
	if (!ActionCurrent(self, token)) then return "cancelled" end
	self:BeginBusy(self.shockWindup + 0.3, token)

	if (!self:PlayAbilityGesture()) then
		coroutine.wait(self.shockWindup)
	end

	self:EndBusy(token)
	if (!ActionCurrent(self, token)) then return "cancelled" end
	if (!self:IsTargetAlive(enemy) or !self:CanSee(enemy)) then return "noContact" end
	observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible) then return "noContact" end

	local srcPos = self:AbilityMuzzle()
	local dir = ((observation.eyePosition or observation.position) - srcPos):GetNormalized()

	self:EmitSound(self.shockSound, 85, math.random(96, 108), 1, CHAN_WEAPON)

	ix.nbProjectile.Fire(self, srcPos, dir, {
		damage = self.shockDamage,
		speed = self.shockSpeed,
		color = self.shockColor,
		fxStyle = "arc",
		status = {id = "electricity", chance = 1}
	})
end

function ENT:CanRocket(enemy)
	if (!IsValid(enemy) or !self:AbilityWindowOpen("rocket", self.rocketChance)) then return false end
	if ((self.nextRocket or 0) > CurTime()) then return false end

	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible) then return false end
	local range = self:GetPos():Distance(observation.position)

	if (range < self.rocketMinRange or range > self.rocketMaxRange) then return false end

	return self:IsLineOfSightClear(enemy)
end

function ENT:DoRocket(enemy)
	if (self.nbLabRunID) then return "unsupported" end
	if (!IsValid(enemy)) then return end
	local token = self.nbAction
	if (!ActionCurrent(self, token)) then return "cancelled" end
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible or !self:CanSee(enemy)) then return "noContact" end

	self:SnapshotSituation()
	self.nextRocket = CurTime() + self.rocketCooldown

	self:SetLocoActivity("idle")
	self:FacePos(observation.position, true)
	if (!ActionCurrent(self, token)) then return "cancelled" end
	self:BeginBusy(self.rocketWindup + 0.3, token)

	if (!self:PlayAbilityGesture()) then
		coroutine.wait(self.rocketWindup)
	end

	self:EndBusy(token)
	if (!ActionCurrent(self, token)) then return "cancelled" end
	if (!self:IsTargetAlive(enemy) or !self:CanSee(enemy)) then return "noContact" end
	observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible) then return "noContact" end

	local srcPos = self:AbilityMuzzle()
	local dir = ((observation.eyePosition or observation.position) - srcPos):GetNormalized()

	self:EmitSound(self.rocketSound, 110, math.random(94, 106), 1, CHAN_WEAPON)

	local rocket = ents.Create(self.rocketEntity)
	if (!IsValid(rocket)) then return end

	rocket:SetPos(srcPos)
	rocket:SetAngles(dir:Angle())
	rocket:SetOwner(self)
	rocket._dmg = self.rocketDamage
	rocket._radius = self.rocketRadius
	rocket:Spawn()
	rocket:Activate()

	if (rocket.SetAttacker) then
		rocket:SetAttacker(self)
	end
	if (rocket.Enable) then
		rocket:Enable()
	end
end

ENT.combatTactics.mortar = {
	score = function(bot, enemy, ctx)
		if (!bot:CanMortar(enemy)) then return 0 end

		return bot.tacticScores.HIGH + bot.tacticScores.STEP * 2
	end,
	run = function(bot, enemy)
		bot:ReleaseRole()
		bot:DoMortar(enemy)
	end
}

ENT.combatTactics.flamethrower = {
	score = function(bot, enemy, ctx)
		if (!bot:CanFlame(enemy)) then return 0 end

		return bot.tacticScores.URGENT
	end,
	run = function(bot, enemy) bot:DoFlame(enemy) end
}

ENT.combatTactics.shock = {
	score = function(bot, enemy, ctx)
		if (!bot:CanShock(enemy)) then return 0 end

		return bot.tacticScores.HIGH
	end,
	run = function(bot, enemy) bot:DoShock(enemy) end
}

ENT.combatTactics.wristRocket = {
	score = function(bot, enemy, ctx)
		if (!bot:CanRocket(enemy)) then return 0 end

		return bot.tacticScores.HIGH
	end,
	run = function(bot, enemy) bot:DoRocket(enemy) end
}
