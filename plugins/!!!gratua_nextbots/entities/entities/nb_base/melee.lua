ENT.meleeGestureBlendIn = 0.5
ENT.meleeGestureBlendOut = 0.5
ENT.meleeSwingSounds = nil
ENT.meleeHitSounds = nil
ENT.meleeGestureRateMin = 0.5
ENT.meleeGestureRateMax = 1.8
ENT.meleeGestureClearTime = 0.5
ENT.meleeGestureClearStep = 0.05
ENT.meleeGestureRecovery = 0.2
ENT.meleeLungeStep = 0.015
ENT.meleeLungeTime = 0.14
ENT.meleeTraceHeight = 40
ENT.meleeArcSamples = 5
ENT.meleeKnockback = 220

ENT.meleeAttacks = ENT.meleeAttacks or {
	default = {hit = "trace"}
}

function ENT:AddMeleeAttack(name, def)
	self.meleeAttacks = self.meleeAttacks or {}
	self.meleeAttacks[name] = def

	return def
end

function ENT:GetMeleeAttack(name)
	return self.meleeAttacks[name or "default"] or self.meleeAttacks.default
end

function ENT:IsValidMeleeVictim(v)
	if (!IsValid(v) or v == self or v == self:GetCurrentWeapon() or v:IsWorld()) then return false end
	if (ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(self, v)) then return false end
	if (self:IsAlliesWith(v)) then return false end

	return true
end

function ENT:CancelMelee(operation)
	if (self.nbSaberGuard and !operation) then
		self:CancelSaberGuard()
	end

	if (self.nbSaber and (!operation or operation == self.nbSaber)) then
		return self:CancelSaberMelee(self.nbSaber)
	end

	if (operation and self.nbMelee != operation) then return false end
	operation = operation or self.nbMelee
	self.nbMelee = nil
	self.meleeCancelToken = (self.meleeCancelToken or 0) + 1
	self.meleeQueued = nil
	self.DoingMelee = false

	self:TimerRemove("MeleeBusy")
	self:TimerRemove("MeleeLunge")

	if (self.meleeLungeRestore and self.loco) then
		self.loco:SetDesiredSpeed(self.meleeLungeRestore)
		self.loco:SetDeceleration(self.moveDeceleration)

		self.meleeLungeRestore = nil
	end

	if (operation) then
		self:EndBusy(operation)
	end

	return true
end

function ENT:IsMeleeCurrent(operation)
	if (!operation or self.nbMelee != operation) then return false end
	if (self.nbLabFrozen or (operation.action and !self:IsActionCurrent(operation.action))) then
		self:CancelMelee(operation)
		return false
	end

	return true
end

function ENT:CanMelee(target, name)
	if (self.nbLabFrozen) then return false end
	if (self.IsDodging and self:IsDodging()) then return false end
	if (self.DoingMelee or self.meleeQueued or (self.meleeCooldownUntil or 0) > CurTime()) then return false end

	target = target or self:GetEnemy()
	if (!IsValid(target)) then return false end

	local observation = self:GetCombatObservation(target)
	if (!observation or !observation.visible or !observation.position) then return false end

	local def = self:GetMeleeAttack(name)
	local range = (def and def.range) or self.MeleeRange
	if (self:GetPos():DistToSqr(observation.position) > range * range) then return false end

	return self:IsLineOfSightClear(target)
end

local HULL_MINS, HULL_MAXS = Vector(-6, -6, -6), Vector(6, 6, 6)

function ENT:MeleeHitEntities(def, target)
	local range = def.range or self.MeleeRange
	local coneDeg = def.cone or self.MeleeConeAngle

	if (def.hit == "target") then
		if (self:IsValidMeleeVictim(target) and self:IsLineOfSightClear(target) and self:GetRangeTo(target) <= range) then
			return {target}
		end

		return {}
	end

	if (def.hit == "cone") then
		local hits = {}
		for _, v in ipairs(ents.FindInCone(self:GetPos(), self:GetForward(), range, math.cos(math.rad(coneDeg)))) do
			if (self:IsValidMeleeVictim(v)) then
				hits[#hits + 1] = v
			end
		end

		return hits
	end

	local origin = self:GetPos() + Vector(0, 0, self.meleeTraceHeight)
	local baseYaw = self:GetForward():Angle().y
	local samples = math.max(0, def.sample or self.meleeArcSamples)

	local filter = function(e)
		return e != self and !self:IsAlliesWith(e)
			and (e:IsWorld() or !ix.nbLab or !ix.nbLab.CanInteract or ix.nbLab.CanInteract(self, e))
	end

	local hits, seen = {}, {}
	for i = 0, samples do
		local frac = (samples == 0) and 0.5 or (i / samples)
		local ang = Angle(0, baseYaw + Lerp(frac, -coneDeg, coneDeg), 0)

		local tr = util.TraceHull({
			start = origin,
			endpos = origin + ang:Forward() * range,
			mins = HULL_MINS,
			maxs = HULL_MAXS,
			filter = filter,
			mask = MASK_SHOT
		})

		local e = tr.Entity
		if (IsValid(e) and !seen[e] and self:IsValidMeleeVictim(e)) then
			seen[e] = true
			hits[#hits + 1] = e
		end
	end

	return hits
end

function ENT:ShapeMeleeLayer(layer, duration, def)
	if (!layer or layer < 0 or !duration or duration <= 0) then return end

	if (self.SetLayerDuration) then
		self:SetLayerDuration(layer, duration)
	end

	local blendIn = def.fadeIn or self.meleeGestureBlendIn
	local blendOut = def.fadeOut or self.meleeGestureBlendOut

	if (self.SetLayerBlendIn) then
		self:SetLayerBlendIn(layer, math.Clamp(blendIn / duration, 0, 0.4))
	end

	if (self.SetLayerBlendOut) then
		self:SetLayerBlendOut(layer, math.Clamp(blendOut / duration, 0, 0.4))
	end
end

function ENT:WaitForMeleeGestures(token, operation)
	local active = false
	for layer = 0, 15 do
		if (self:IsValidLayer(layer)) then
			active = true
			break
		end
	end
	if (!active) then return true end

	self:RemoveAllGestures()
	local deadline = CurTime() + self.meleeGestureClearTime
	repeat
		coroutine.wait(self.meleeGestureClearStep)
		if (!IsValid(self) or self.meleeCancelToken != token or !self:IsMeleeCurrent(operation)) then return false end

		active = false
		for layer = 0, 15 do
			if (self:IsValidLayer(layer)) then
				active = true
				break
			end
		end
	until (!active or CurTime() >= deadline)

	return !active
end

function ENT:MeleeFXAllowed(def)
	if (!ix.nbMeleeFX or !def.trailColor) then return false end

	local weapon = self.equippedWeapon

	return IsValid(weapon) and weapon.melee == true
end

function ENT:PlayMeleeSound(sound)
	if (istable(sound)) then
		if (#sound == 0) then return end

		sound = sound[math.random(#sound)]
	end

	if (!sound) then return end

	self:EmitSound(sound, 75, math.random(95, 105), 1, CHAN_WEAPON)
end

function ENT:ApplyMeleeDamage(target, def)
	local force = def.force or self.MeleeForce
	local dir = target:WorldSpaceCenter() - self:WorldSpaceCenter()
	dir.z = 0
	dir:Normalize()

	local dmg = DamageInfo()
	dmg:SetAttacker(self)
	dmg:SetInflictor(self:GetCurrentWeapon() or self)
	dmg:SetDamage(def.damage or self.MeleeDamage)
	dmg:SetDamageType(def.damageType or DMG_CLUB)
	dmg:SetDamagePosition(target:WorldSpaceCenter())
	dmg:SetDamageForce(dir * force)
	target:TakeDamageInfo(dmg)

	if (self:MeleeFXAllowed(def)) then
		local contact = target:WorldSpaceCenter()
		local towards = (self:WorldSpaceCenter() - contact):GetNormalized()

		ix.nbMeleeFX.Hit(self, contact + towards * 12, towards, def, def.heavy == true)
	end

	if (def.statuses and target.ApplyStatusEffect) then
		for i = 1, #def.statuses do
			target:ApplyStatusEffect(def.statuses[i], self)
		end
	end

	local victimSound = def.victimSound or def.hitSounds or self.meleeHitSounds
	if (istable(victimSound)) then
		victimSound = victimSound[math.random(#victimSound)]
	end

	if (victimSound) then
		target:EmitSound(victimSound, 75, 100, 1)
	end

	if (target:IsPlayer() and target:Alive()) then
		local punch = def.viewpunch or self.ViewPunchPlayers
		if (punch) then
			target:ViewPunch(punch)
		end
	end

	if (def.knockback != false) then
		local kbDir = Vector(dir.x, dir.y, 0.25)
		kbDir:Normalize()

		if (target:IsPlayer()) then
			if (target:Alive()) then
				target:SetVelocity(kbDir * (def.knockbackVel or self.meleeKnockback))
			end
		else
			local phys = target:GetPhysicsObject()
			if (IsValid(phys)) then
				phys:ApplyForceCenter(kbDir * force)
			end
		end
	end

	self:PostMeleeCustom(target)

	if (def.onHit) then
		def.onHit(self, target)
	end
end

function ENT:MeleeLunge(def, target)
	local lunge = def.lunge

	if (!lunge or lunge <= 0 or !IsValid(target) or !self.loco or !self.TimerCreate) then return end

	local operation = self.nbMelee
	if (!self:IsMeleeCurrent(operation)) then return end
	local observation = self:GetCombatObservation(target)
	if (!observation or !observation.visible or !self:IsLineOfSightClear(target)) then return end

	local dir = observation.position - self:GetPos()
	dir.z = 0

	if (dir:LengthSqr() < 1) then return end

	dir:Normalize()

	local restoreSpeed = self.loco:GetDesiredSpeed()
	local time = def.lungeTime or self.meleeLungeTime
	local steps = math.max(2, math.ceil(time / self.meleeLungeStep))
	local step = 0

	self.loco:SetDesiredSpeed(lunge)
	self.loco:SetDeceleration(0)

	self.meleeLungeRestore = restoreSpeed

	self:TimerCreate("MeleeLunge", time / steps, steps, function(this)
		step = step + 1

		if (!IsValid(this) or !this:IsMeleeCurrent(operation)) then return end

		this.loco:Approach(this:GetPos() + dir * 100, 1)

		if (step >= steps) then
			this.loco:SetDesiredSpeed(restoreSpeed)
			this.loco:SetDeceleration(this.moveDeceleration)

			this.meleeLungeRestore = nil
		end
	end)
end

function ENT:MeleeAttack(name, target, operation)
	if (self.nbLabFrozen) then return false end
	target = target or self:GetEnemy()
	local observation = IsValid(target) and self:GetCombatObservation(target)
	if (IsValid(target) and (!observation or !observation.visible or !self:IsLineOfSightClear(target))) then return false end
	local def = self:GetMeleeAttack(name)
	if (!def or self.DoingMelee) then return false end
	if (def.saberMove) then return self:PlaySaberAttack(def, target) end

	local gesture = def.gesture or def.anim
	if (istable(gesture)) then
		if (#gesture == 0) then return false end
		gesture = gesture[math.random(#gesture)]
	end

	if (gesture) then
		if (!isstring(gesture)) then return false end
		local seq = self:LookupSequence(gesture)
		if (!seq or seq < 0 or self:SequenceDuration(seq) <= 0) then return false end
	end

	if (operation and self.nbMelee != operation) then return false end

	if (!operation) then
		if (self.meleeQueued) then return false end
		operation = {action = self.nbAction}
		self.nbMelee = operation
		if (operation.action) then
			self:AddActionCleanup(operation.action, operation, function(bot)
				bot:CancelMelee(operation)
			end)
		end
	end

	local thread, isMain = coroutine.running()
	if (!thread or isMain) then
		if (self.meleeQueued) then return false end
		local queuedToken = self.meleeCancelToken or 0
		self.meleeQueued = queuedToken
		self:AddToCoroutine(function()
			if (self.meleeQueued != queuedToken) then return end
			self.meleeQueued = nil
			if (IsValid(self) and self.nbMelee == operation) then
				self:MeleeAttack(name, target, operation)
			end
		end)

		return true
	end

	local token = self.meleeCancelToken

	target = target or self:GetEnemy()

	self.DoingMelee = true
	self:BeginBusy(self.meleeGestureClearTime, operation)
	if (gesture and !self:WaitForMeleeGestures(token, operation)) then
		self:CancelMelee(operation)
		return false
	end

	local duration = def.duration
	local layer, layerWeight

	if (gesture) then
		local rate = def.speed
		if (!rate and duration and duration > 0) then
			local seq = self:LookupSequence(gesture)
			local animDuration = self:SequenceDuration(seq)

			rate = math.Clamp(animDuration / duration, self.meleeGestureRateMin, self.meleeGestureRateMax)
		end

		layerWeight = def.weight or 1
		self.meleeGesturePlaying = true
		layer = self:DoGesture(gesture, true, rate, def.cycle, layerWeight)
		self.meleeGesturePlaying = nil
		if (!layer or layer < 0) then
			self:CancelMelee(operation)
			return false
		end
		duration = duration or self:GetLayerDuration(layer)
		self:ShapeMeleeLayer(layer, duration, def)
	end
	duration = duration or 0.6
	local recovery = gesture and self.meleeGestureRecovery or 0
	self:BeginBusy(duration + recovery, operation)
	self.meleeCooldownUntil = CurTime() + (def.cooldown or self.MeleeCheckDelay)

	if (IsValid(target)) then
		self.loco:FaceTowards(observation.position)
	end

	hook.Run("ixMeleeWindup", self, def.windup or self.TimeBeforeMeleeDamage, self:GetCurrentWeapon())

	self:PlayMeleeSound(def.prewindupSound or def.sound or self.meleeSwingSounds)

	if (self:MeleeFXAllowed(def)) then
		ix.nbMeleeFX.Swing(self, def, duration)
	end

	self:MeleeLunge(def, target)

	self:TimerCreate("MeleeBusy", duration + recovery + self.meleeGestureClearStep, 1, function(this)
		this:CancelMelee(operation)
	end)

	local windup = def.windup or (def.windupFrac and duration * def.windupFrac) or self.TimeBeforeMeleeDamage

	if (windup > 0) then
		coroutine.wait(windup)
	end
	if (!IsValid(self) or self.meleeCancelToken != token or !self:IsMeleeCurrent(operation)) then return false end

	if (IsValid(target)) then
		local current = self:GetCombatObservation(target)
		if (!current or !current.visible or !self:IsLineOfSightClear(target)) then
			self:CancelMelee(operation)
			return false
		end
	end

	self:PlayMeleeSound(def.postwindupSound)

	for _, v in ipairs(self:MeleeHitEntities(def, target)) do
		self:ApplyMeleeDamage(v, def)
	end

	coroutine.wait(math.max(0, duration - windup) + recovery)
	if (!IsValid(self) or self.meleeCancelToken != token or !self:IsMeleeCurrent(operation)) then return false end
	self:PlayMeleeSound(def.recoverySound)
	self:CancelMelee(operation)

	return true
end
