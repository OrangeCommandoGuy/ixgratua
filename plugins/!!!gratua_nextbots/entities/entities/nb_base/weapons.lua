ENT.effectiveRange = 900

function ENT:GetEffectiveRange()
	local weapon = self.equippedWeapon

	return (weapon and weapon.effectiveRange) or self.effectiveRange
end

ENT.ammoKinds = {shield = "ion", armor = "ap", flesh = "standard"}
ENT.ammoKindDefault = "standard"
ENT.canSwitchAmmo = true
ENT.ammoSwitchInterval = 1.5
ENT.ammoSwitchCooldown = 8
ENT.ammoSwitchSafeRange = 350
ENT.ammoSwitchMinSpent = 3
ENT.ammoLayerThreshold = 25

function ENT:TargetShield(target)
	local observation = self:GetCombatObservation(target)

	return observation and observation.visible and observation.shield or nil
end

function ENT:TargetArmor(target)
	local observation = self:GetCombatObservation(target)

	return observation and observation.visible and observation.armor or nil
end

function ENT:PickAmmoKind(target)
	if (!ix.gcammo or !IsValid(target)) then return end

	local kinds = self.ammoKinds
	if (!kinds) then return end

	local observation = self:GetCombatObservation(target)
	if (!observation or !observation.visible) then return end

	local threshold = self.ammoLayerThreshold
	if ((observation.shield or 0) > threshold) then return kinds.shield end
	if ((observation.armor or 0) > threshold) then return kinds.armor end
	if (observation.shield == nil and observation.armor == nil) then return end

	return kinds.flesh
end

function ENT:LoadedAmmoKind(wep)
	wep = wep or self.equippedWeapon

	return (wep and wep.ammoKind) or self.ammoKindDefault
end

function ENT:CanLoadAmmoKind(kind, wep)
	if (!kind) then return false end

	wep = wep or self.equippedWeapon

	local allowed = wep and wep.ammoLoadable
	if (!allowed) then return true end

	for i = 1, #allowed do
		if (allowed[i] == kind) then return true end
	end

	return false
end

function ENT:WantedAmmoKind(target)
	if (!target) then return end

	local observation = self:GetCombatObservation(target)
	if (!observation or !observation.visible) then
		self.wantedAmmo, self.wantedAmmoFor, self.wantedAmmoAt = nil, nil, nil
		return
	end

	if (self.wantedAmmoFor != target or (self.wantedAmmoAt or 0) < CurTime()) then
		self.wantedAmmo = self:PickAmmoKind(target)
		self.wantedAmmoFor = target
		self.wantedAmmoAt = CurTime() + self.ammoSwitchInterval
	end

	return self.wantedAmmo
end

function ENT:GetAmmoKind(target)
	return self:LoadedAmmoKind()
end

function ENT:AmmoColor(def, wep)
	local ammo = ix.gcammo and ix.gcammo.Get(self:LoadedAmmoKind(wep))

	return (ammo and ammo.boltColor) or (def and def.boltColor)
end

function ENT:ApplyAmmoKind(kind, def, target)
	if (!kind or !ix.gcammo) then return def end

	local ammo = ix.gcammo.Get(kind)
	if (!ammo) then return def end

	def.damage = (def.damage or 0) * (ammo.damageMul or 1)
	def.color = ammo.boltColor or def.color
	def.ammoKind = kind

	return def
end

function ENT:OnAmmoSwitched(kind, wep) end

function ENT:ApplyPendingAmmo(wep)
	local kind = self.pendingAmmoKind
	self.pendingAmmoKind = nil

	wep = wep or self.equippedWeapon

	if (!kind or !wep or !self:CanLoadAmmoKind(kind, wep)) then return end
	if (wep.ammoKind == kind) then return end

	wep.ammoKind = kind

	if (self.equippedWeapon2) then
		self.equippedWeapon2.ammoKind = kind
	end

	self:OnAmmoSwitched(kind, wep)

	return kind
end

function ENT:AmmoSwitchCheck()
	local wep = self.equippedWeapon

	if (!wep or !self.canSwitchAmmo or wep.adaptiveAmmo == false) then return false end

	local enemy = self.GetEnemy and self:GetEnemy()
	local want = self:WantedAmmoKind(enemy)

	if (!want or want == self:LoadedAmmoKind(wep) or !self:CanLoadAmmoKind(want, wep)) then
		self.pendingAmmoKind = nil

		return false
	end

	self.pendingAmmoKind = want

	if (self.bReloading or !wep.Reload) then return false end
	if ((self.nextAmmoSwitch or 0) > CurTime()) then return false end

	local ammo = wep.ammo or -1
	local maxAmmo = wep.maxAmmo or -1

	if (maxAmmo > 0 and ammo > 0 and (maxAmmo - ammo) < self.ammoSwitchMinSpent) then return false end
	local observation = self:GetCombatObservation(enemy)
	if (!observation or !observation.visible) then return false end
	if (ammo > 0
		and self:GetPos():DistToSqr(observation.position) < self.ammoSwitchSafeRange * self.ammoSwitchSafeRange) then
		return false
	end

	self.nextAmmoSwitch = CurTime() + self.ammoSwitchCooldown

	wep:Reload(self, wep)

	return true
end

ENT.suppressionTactics = {suppress = true, coverRetreat = true}

function ENT:IsSuppressing()
	return (self.suppressionTactics and self.suppressionTactics[self.currentTactic or ""]) and true or false
end

ENT.whiffMinShots = 10
ENT.whiffHitRate = 0.12
ENT.whiffIdleReset = 4
ENT.repositionWindow = 4

function ENT:MustReposition()
	return CurTime() < (self.mustReposition or 0)
end

function ENT:DemandReposition()
	self.mustReposition = CurTime() + self.repositionWindow
	self.fightSpotAt = 0

	self:ResetShotTally()
end

function ENT:IsShotTarget(ent)
	if (!IsValid(ent) or ent == self or ent:IsWorld()) then return false end
	if (self.IsAlliesWith and self:IsAlliesWith(ent)) then return false end

	return (ent:IsPlayer() or ent:IsNPC() or ent.isGratuaNextbot) and true or false
end

function ENT:ShotTallyThreshold()
	local weapon = self.equippedWeapon

	if (weapon and weapon.whiffShots) then return weapon.whiffShots end

	return math.max(self.whiffMinShots, (weapon and weapon.burstCount) or 0)
end

function ENT:ResetShotTally()
	self.tallyShots, self.tallyHits, self.tallyAt, self.whiffFlagged = 0, 0, CurTime(), nil
end

function ENT:HitRate()
	local shots = self.tallyShots or 0

	if (shots < 1) then return 1 end

	return (self.tallyHits or 0) / shots
end

function ENT:IsWhiffing()
	if (CurTime() - (self.tallyAt or 0) > self.whiffIdleReset) then return false end
	if ((self.tallyShots or 0) < self:ShotTallyThreshold()) then return false end

	return self:HitRate() < self.whiffHitRate
end

function ENT:OnWhiff() end

function ENT:ReportShotFired()
	if (CurTime() - (self.tallyAt or 0) > self.whiffIdleReset) then
		self:ResetShotTally()
	end

	self.tallyShots = (self.tallyShots or 0) + 1
	self.tallyAt = CurTime()

	if (!self.whiffFlagged and self:IsWhiffing()) then
		self.whiffFlagged = true
		self.fightSpotAt = 0
		self:OnWhiff()
	end
end

function ENT:ReportShotLanded(target)
	if (CurTime() - (self.tallyAt or 0) > self.whiffIdleReset) then
		self:ResetShotTally()
	end

	self.tallyHits = (self.tallyHits or 0) + 1
	self.tallyAt = CurTime()
	self.whiffFlagged = nil
end

function ENT:TallyShot()
	if (!self.GetEnemy or !self.IsLineOfSightClear) then return end
	if (self:IsSuppressing()) then return end

	local enemy = self:GetEnemy()
	if (!IsValid(enemy) or !self:IsLineOfSightClear(enemy)) then return end

	self:ReportShotFired()
end

ENT.drawGestures = {
	pistol = "draw_pistol",
	ar2 = "draw_rifle",
	smg1 = "draw_rifle",
	shotgun = "draw_rifle",
	rpg = "draw_rpg",
	physgun = "draw_physgun",
	melee = "draw_melee",
	melee2 = "draw_melee2",
	knife = "draw_melee",
	duel = "draw_dual",
	normal = "draw_rifle"
}

function ENT:DrawGestureFor(weapon)
	local gestures = self.drawGestures
	if (!gestures) then return end

	local name = gestures[weapon and weapon.holdType or "normal"] or gestures.normal
	if (!name or self:LookupSequence(name) <= 0) then return end

	return name
end

function ENT:PlayDrawGesture(weapon)
	if (self.nbLabFrozen) then return false end

	local action = self.nbAction
	local gesture = self:DrawGestureFor(weapon)
	if (!gesture) then return false end

	local thread, bMain = coroutine.running()

	if (!thread or bMain) then
		self:AddToBehaviourUpdate(function()
			if (IsValid(self)) then
				self:DoGesture(gesture, true)
			end
		end)

		return true
	end

	local owner = {}
	self:BeginBusy(self:SequenceDuration(self:LookupSequence(gesture)) + 0.1, owner)
	if (action) then
		self:AddActionCleanup(action, owner, function(bot) bot:EndBusy(owner) end)
	end

	self:DoGestureAndWait(gesture, true)
	self:EndBusy(owner)
	if (self.nbLabFrozen or self.equippedWeapon != weapon or (action and !self:IsActionCurrent(action))) then return false end

	return true
end

ENT.reloadStartSound = "everfall/weapons/handling/023d-00000d8b.mp3"
ENT.reloadEndSound = "everfall/weapons/handling/023d-00000d8a.mp3"
ENT.reloadSoundLevel = 100
ENT.reloadMinTime = 0.4
ENT.reloadSafetyPad = 0.25

local function PickSound(value)
	if (istable(value)) then return value[math.random(#value)] end

	return value
end

function ENT:OnReloadFinished(wep) end

function ENT:CancelReload(operation)
	operation = operation or self.nbReload
	if (!operation or self.nbReload != operation) then return false end

	self.nbReload = nil
	self.bReloading = nil
	self.pendingAmmoKind = nil
	self:TimerRemove("nbReload")
	self:EndBusy(operation)

	return true
end

function ENT:FinishReload(wep, operation)
	operation = operation or self.nbReload
	if (!operation or self.nbReload != operation or !self.bReloading) then return false end
	if (operation.action and !self:IsActionCurrent(operation.action)) then return false end

	wep = wep or operation.weapon
	if (wep != operation.weapon) then return false end
	if (!IsValid(wep) or self.equippedWeapon != wep or self.nbLabFrozen) then
		self:CancelReload(operation)
		return false
	end

	self.nbReload = nil
	self.bReloading = nil
	self:TimerRemove("nbReload")
	self:EndBusy(operation)

	local sound = PickSound(wep.reloadEndSound or self.reloadEndSound)
	if (sound) then
		self:EmitSound(sound, self.reloadSoundLevel, math.random(90, 110), 1, CHAN_WEAPON)
	end

	self:ApplyPendingAmmo(wep)

	if ((wep.maxAmmo or -1) > 0) then
		wep.ammo = wep.maxAmmo
	end

	self:OnReloadFinished(wep)

	return true
end

function ENT:PlayReload(wep, gesture, def)
	if (self.nbLabFrozen or self.bReloading or !IsValid(wep) or self.equippedWeapon != wep) then return false end

	def = def or wep

	if (!gesture or self:LookupSequence(gesture) <= 0) then
		gesture = "reload_"..(def.holdType or "smg1")
	end

	local id = self:LookupSequence(gesture)
	local playtime = (id > 0) and self:SequenceDuration(id) or 0
	local duration = math.max(self.reloadMinTime, playtime)

	local operation = {weapon = wep, action = self.nbAction}
	self.nbReload = operation
	self.bReloading = true

	if (operation.action) then
		self:AddActionCleanup(operation.action, operation, function(bot)
			bot:CancelReload(operation)
		end)
	end

	self:Bark("reload")
	self:BeginBusy(duration, operation)

	local sound = PickSound(def.reloadStartSound or self.reloadStartSound)
	if (sound) then
		self:EmitSound(sound, self.reloadSoundLevel, math.random(90, 110), 1, CHAN_WEAPON)
	end

	self:TimerCreate("nbReload", duration + self.reloadSafetyPad, 1, function(bot)
		bot:FinishReload(wep, operation)
	end)

	local thread, bMain = coroutine.running()

	if (!thread or bMain) then
		if (id > 0) then
			self:AddToBehaviourUpdate(function()
				if (IsValid(self) and self.nbReload == operation) then
					self:DoGesture(gesture, true)
				end
			end)
		end

		return true
	end

	if (id > 0) then
		self:DoGestureAndWait(gesture, true)
	end

	if (duration > playtime) then
		coroutine.wait(duration - playtime)
	end

	if (!IsValid(self)) then return true end

	self:FinishReload(wep, operation)

	return true
end

ENT.equipInventory = {
	primary = false,
	secondary = false,
	melee = false
}

function ENT:GetCurrentWeapon()
	return self.equippedWeapon
end

function ENT:UnequipWeapon()
	if (self.CancelSaberGuard) then
		self:CancelSaberGuard()
	end

	if (self.CancelSaberMelee) then
		self:CancelSaberMelee()
	end

	self:CancelReload()
	if (self.equippedWeapon) then
		if (IsValid(self.equippedWeapon)) then
			self.equippedWeapon:Remove()

			if (self.equippedWeapon.onUnequip) then
				self.equippedWeapon:onUnequip(self)
			end
		end
		self.equippedWeapon = nil
		self:SetNetVar("nbWeapon", nil)

		return true
	end
end

function ENT:EquipWeapon(category)
	if (!self.equipInventory[category]) then
		return
	end

	if (self.equippedWeapon and self.equippedWeapon.category == category) then
		return
	end

	self:UnequipWeapon()

	local eWep = self.equipInventory[category]
	if (isstring(eWep)) then
		local stored = NEXTBOT_STORED_WEAPONS[eWep]
		if (!stored) then
			ErrorNoHalt("[nbots] "..tostring(self).." can't equip unknown weapon id '"..eWep.."'\n")
			return
		end

		self.equipInventory[category] = table.Copy(stored)
		eWep = self.equipInventory[category]
	end

	self.equippedWeapon = ents.Create("gc_nb_weapon")
	if (!IsValid(self.equippedWeapon)) then
		self.equippedWeapon = nil

		return
	end

	if (self.nbLabRunID and (!ix.nbLab or !ix.nbLab.TrackAuxiliary or !ix.nbLab.TrackAuxiliary(self, self.equippedWeapon))) then
		self.equippedWeapon:Remove()
		self.equippedWeapon = nil
		return
	end

	for k, v in pairs(eWep) do
		self.equippedWeapon[k] = v
	end

	self.equippedWeapon:SetModel(eWep.model)

	self.equippedWeapon:Spawn()
	self.equippedWeapon:Activate()
	self.equippedWeapon:SetWepOwner(self)
	self.equippedWeapon.ammo = self.equippedWeapon.maxAmmo or -1
	self.equippedWeapon.ammoKind = eWep.ammoKind or self.ammoKindDefault
	self.pendingAmmoKind = nil
	self:SetNetVar("nbWeapon", self.equippedWeapon:EntIndex())

	if (self.SetLaserTarget) then
		self:SetLaserTarget(nil)
	end

	if (self.equippedWeapon.onEquip) then
		self.equippedWeapon:onEquip(self)
	end

	self:PlayDrawGesture(self.equippedWeapon)

	return self.equippedWeapon
end

function ENT:GiveWeapon(category, model, holdType, shootDelayCalc, shootFunc)
	self.equipInventory[category] = {
		model = model,
		holdType = holdType,
		shootDelayCalc = shootDelayCalc,
		shootFunc = shootFunc
	}
end

function ENT:GetFireTargetPosition(target)
	if (!isentity(target)) then return target end
	if (!IsValid(target)) then return end

	local observation = self:GetCombatObservation(target)
	if (!observation or (!observation.visible and !self:IsSuppressing())) then return end

	return observation.eyePosition or observation.position
end

function ENT:Shoot(target, bNoGest, bNextShotIgnore)
	local action = self.nbAction
	if (self.nbLabFrozen or (action and !self:IsActionCurrent(action))) then return end
	local weapon = self.equippedWeapon
	if (!weapon) then
		return
	end

	if (self:AmmoSwitchCheck()) then
		return
	end

	if (self.bReloading) then
		return
	end

	if (weapon.canShoot and !weapon:canShoot(self, weapon)) then
		return
	end

	if (self.nbLabFrozen or self.equippedWeapon != weapon or (action and !self:IsActionCurrent(action))) then return end

	if (weapon.nextShot and weapon.nextShot > CurTime() and !bNextShotIgnore) then
		return
	end

	if (self.turningAround or self.nbStunned) then
		return
	end

	local position = self:GetFireTargetPosition(target)
	if (!position) then return end
	if (isentity(target) and !self:IsLineOfSightClear(self:IsSuppressing() and position or target)) then return end
	target = position

	weapon:shootFunc(self, weapon, target)

	if ((weapon.ammo or -1) > 0) then
		weapon.ammo = weapon.ammo - 1
	end

	self:TallyShot()

	if (ix.nbHints) then
		ix.nbHints.Emit("gunshot", self:GetPos(), self)
	end

	if (!bNoGest) then
		local holdType = weapon.holdType
		local gesture = self.shootGestures[holdType] or self.shootGestures["normal"]
		self:AddToBehaviourUpdate(function()
			self:DoGesture(gesture, true)
		end)
	end

	weapon.nextShot = CurTime() + weapon:shootDelayCalc(self, weapon)

	return true
end

ENT.preshootDelay = false

function ENT:ShootWithoutBreakingCoroutine(target, bNoGest)
	local bSuccess = self:Shoot(target, bNoGest)

	return bSuccess
end

function ENT:AttemptToShoot(target, bLocoFace, bNextShotIgnore)
	local action = self.nbAction
	if (self.nbLabFrozen or (action and !self:IsActionCurrent(action))) then return "cancelled" end

	local position = self:GetFireTargetPosition(target)
	if (!position or !self:IsLineOfSightClear(self:IsSuppressing() and position or target)) then return "lost" end

	local posAngle = (position - self:GetPos()):Angle()

	if (math.abs(math.AngleDifference(self:GetAngles().y, posAngle.y)) > (self.fov * 0.38)) then
		if (self.bDebug) then
			print("========== ANGLE DIFFERENCE. TRYING TO FACE OUR ENEMY <>")
		end

		if (bLocoFace) then
			self.loco:FaceTowards(position)
		else
			if (self.bDebug) then
				print("Facing target")
			end

			self:FacePos(position, true)

			coroutine.yield()
		end
	end

	if (self.preshootDelay) then
		coroutine.wait(self.preshootDelay)
	end

	if (self.nbLabFrozen or (action and !self:IsActionCurrent(action))) then return "cancelled" end
	position = self:GetFireTargetPosition(target)
	if (!position or !self:IsLineOfSightClear(self:IsSuppressing() and position or target)) then return "lost" end

	local bSuccess = self:Shoot(target, nil, bNextShotIgnore)

	return bSuccess
end

function ENT:Attack(times, target)
	local action = self.nbAction
	local deadline = CurTime() + self.defaultActionTimeout
	if (self.nbLabFrozen) then return "cancelled" end

	if (self:GetEnemy() != target) then
		self:SetEnemy(target)
	end

	local count = times

	if (self.preshootDelay) then
		coroutine.wait(self.preshootDelay)
	end

	while (count > 0) do
		if (self.nbLabFrozen or (action and !self:IsActionCurrent(action))) then return "cancelled" end
		if (CurTime() >= deadline) then return "timeout" end
		if (!IsValid(target)) then return "lost" end

		local result = self:AttemptToShoot(target)
		if (result == "lost" or result == "cancelled") then return result end
		if (result == true) then
			count = count - 1
		end
		if (count > 0) then
			coroutine.yield()
		end
	end

	return "success"
end

local IMPACT_SOUNDS = {
	"weapons/star_wars_battlefront/common/imp_laser_metal_02.wav",
	"weapons/star_wars_battlefront/common/imp_laser_metal_03.wav",
	"weapons/star_wars_battlefront/common/imp_laser_metal_05.wav",
	"weapons/star_wars_battlefront/common/imp_laser_metal_06.wav",
	"weapons/star_wars_battlefront/common/imp_laser_metal_07.wav",
	"weapons/star_wars_battlefront/common/imp_laser_metal_08.wav",
	"weapons/star_wars_battlefront/common/imp_laser_metal_09.wav",
	"weapons/star_wars_battlefront/common/imp_laser_metal_16.wav",
	"weapons/star_wars_battlefront/common/imp_laser_metal_18.wav",
	"weapons/star_wars_battlefront/common/imp_laser_metal_21.wav",
	"weapons/star_wars_battlefront/common/imp_laser_stone_03.wav",
	"weapons/star_wars_battlefront/common/imp_laser_stone_04.wav",
	"weapons/star_wars_battlefront/common/imp_laser_stone_05.wav",
	"weapons/star_wars_battlefront/common/imp_ricco_02.wav",
	"weapons/star_wars_battlefront/common/imp_ricco_03.wav",
	"weapons/star_wars_battlefront/common/imp_ricco_04.wav",
	"weapons/star_wars_battlefront/common/imp_ricco_06.wav",
	"weapons/star_wars_battlefront/common/imp_ricco_08.wav",
	"weapons/star_wars_battlefront/common/imp_ricco_12.wav"
}

function ENT:DoWepImpactEffect(tr, dmgtype)
	if (tr.HitSky) then return true end

	util.Decal("fadingscorch", tr.HitPos + tr.HitNormal, tr.HitPos - tr.HitNormal)

	local effect = EffectData()
	effect:SetOrigin(tr.HitPos)
	effect:SetNormal(tr.HitNormal)

	ParticleEffect("astw2_swbf_blaster_bolt_impact", tr.HitPos, self:GetAngles())
	sound.Play(IMPACT_SOUNDS[math.random(#IMPACT_SOUNDS)], tr.HitPos, 75, 100, 1)

	effect = EffectData()
	effect:SetOrigin(tr.HitPos)
	effect:SetStart(tr.StartPos)
	effect:SetDamageType(dmgtype)

	util.Effect("RagdollImpact", effect)

	return true
end

ENT.accuracyMul = 1
ENT.muzzleAttachmentName = "muzzle_flash"
ENT.hitscanForceDiv = 3
ENT.hitscanRangeMul = 1.5

function ENT:PickTracer(def)
	local variants = def.tracerVariants

	if (variants) then
		local roll, acc = math.random(), 0

		for i = 1, #variants do
			acc = acc + (variants[i][2] or 0)
			if (roll <= acc) then return variants[i][1] end
		end
	end

	return def.tracer
end

function ENT:HitscanShot(wep, def, srcPos, dir, damage, kind)
	local range = def.effectiveRange or 2400
	local damageType = def.damageType or DMG_ENERGYBEAM

	self:FireBullets({
		Attacker = self,
		Damage = damage,
		Force = damage / self.hitscanForceDiv,
		Num = 1,
		Tracer = 1,
		TracerName = self:PickTracer(def),
		HullSize = def.hullSize or 1,
		Distance = range * self.hitscanRangeMul,
		Src = srcPos,
		Dir = dir,
		Spread = vector_origin,
		IgnoreEntity = wep,
		Callback = function(attacker, tr, dmgInfo)
			dmgInfo:SetDamageType(damageType)
			if (IsValid(wep)) then
				dmgInfo:SetInflictor(wep)
			end
			if (!IsValid(self)) then return end

			self:DoWepImpactEffect(tr, damageType)

			local ent = tr.Entity
			if (!IsValid(ent)) then return end

			if (self:IsShotTarget(ent)) then
				self:ReportShotLanded(ent)
			end

			if (kind and ix.gcammo) then
				ix.gcammo.Mark(ent, kind)
			end

			if (def.status and ent.ApplyStatusEffect and math.random() <= (def.status.chance or 1)) then
				ent:ApplyStatusEffect(def.status.id, self)
			end
		end
	})

	if (ix.suppress and ix.suppress.ProjectilePass) then
		ix.suppress.ProjectilePass({}, srcPos, srcPos + dir * range, self)
	end
end

function ENT:CancelCharge(operation)
	operation = operation or self.nbChargeOperation
	if (!operation or operation != self.nbChargeOperation) then return false end

	self.nbChargeOperation = nil
	self:SetNetVar("nbCharge", nil)
	self:EndBusy(operation)

	return true
end

function ENT:ChargeBeat(wep, charge)
	if (self.nbLabFrozen) then return false end
	self:CancelCharge()
	local operation = {action = self.nbAction, weapon = wep}
	self.nbChargeOperation = operation

	if (operation.action) then
		self:AddActionCleanup(operation.action, operation, function(bot)
			bot:CancelCharge(operation)
		end)
	end

	local duration = charge.time or 0.8
	local color = charge.color or (wep and wep.boltColor)

	self:BeginBusy(duration + 0.1, operation)
	self:SetNetVar("nbCharge", {
		start = CurTime(),
		time = duration,
		sound = charge.sound,
		r = color and (color.r or color.x) or 255,
		g = color and (color.g or color.y) or 70,
		b = color and (color.b or color.z) or 40
	})

	coroutine.wait(duration)

	if (!IsValid(self) or self.nbChargeOperation != operation) then return false end
	if (self.nbLabFrozen or self.equippedWeapon != wep or (operation.action and !self:IsActionCurrent(operation.action))) then
		self:CancelCharge(operation)
		return false
	end

	self:CancelCharge(operation)

	return true
end

function ENT:GetMuzzleOf(wep)
	if (!IsValid(wep)) then return self:WorldSpaceCenter() + self:GetForward() * 24, self:GetForward() end

	if (!wep.muzzleAttID) then
		local id = wep:LookupAttachment(self.muzzleAttachmentName)
		wep.muzzleAttID = (id and id > 0) and id or 1
	end

	local att = wep:GetAttachment(wep.muzzleAttID)
	if (att) then return att.Pos, att.Ang:Forward() end

	return self:WorldSpaceCenter() + self:GetForward() * 24, self:GetForward()
end

function ENT:GetMuzzle()
	return self:GetMuzzleOf(self.equippedWeapon)
end

function ENT:ApplyAimSpread(dir, degrees)
	dir = dir:GetNormalized()
	degrees = (degrees or 0) * (self.accuracyMul or 1)
	if (degrees <= 0) then return dir end

	local ang = dir:Angle()
	ang:RotateAroundAxis(ang:Right(), math.Rand(-degrees, degrees))
	ang:RotateAroundAxis(ang:Up(), math.Rand(-degrees, degrees))

	return ang:Forward()
end

ENT.shotJitter = 0.05
ENT.burstLengthSpread = 0.6

function ENT:ShotInterval(wep)
	local base = wep.shotTime or ((wep.shotMin or 0.1) + (wep.shotMax or 0.16)) * 0.5
	local jitter = wep.shotJitter or self.shotJitter

	return base * math.Rand(1 - jitter, 1 + jitter)
end

function ENT:BurstLength(wep)
	local count = math.max(1, wep.burstCount or 4)
	local low = math.max(1, wep.burstMin or math.Round(count * self.burstLengthSpread))
	local high = math.max(low, wep.burstMax or count)

	return math.random(low, high)
end

function ENT:BurstPause(wep)
	local low = wep.burstPauseMin or 0.7
	local high = wep.burstPauseMax or 1.2

	return low + (high - low) * (math.random() + math.random()) * 0.5
end

function ENT:BurstDelay(wep)
	local now = CurTime()

	if (now - (wep.shootStartTime or 0) > (wep.burstReset or 1.2)) then
		wep.shotsFired = 0
		wep.burstLength = nil
	end

	wep.shootStartTime = now
	wep.burstLength = wep.burstLength or self:BurstLength(wep)
	wep.shotsFired = (wep.shotsFired or 0) + 1

	if (wep.shotsFired >= wep.burstLength) then
		wep.shotsFired = 0
		wep.burstLength = nil

		return math.max(self:BurstPause(wep), self:ShotInterval(wep))
	end

	return self:ShotInterval(wep)
end

local vecZero = Vector(0, 0, 0)

local function WeaponCallback(attacker, trace, dmgInfo)
	dmgInfo:SetDamageForce(vecZero)

	local entity = trace.Entity

	if (IsValid(entity) and attacker:IsAlliesWith(entity)) then
		dmgInfo:SetDamage(0)
		return false
	end
end

NEXTBOT_STORED_WEAPONS["nb_wep_e11"] = {
	category = "primary",
	model = "models/weapons/star_wars_battlefront/imp_rifle.mdl",
	holdType = "ar2",
	damage = 18,
	burstCount = 4,
	burstReset = 1.2,
	spread = 2.2,
	projSpeed = 2400,
	shootDelayCalc = function(this, nbot, wep)
		return nbot:BurstDelay(wep)
	end,
	shootFunc = function(this, nbot, wep, target)
		local srcPos = (wep.GetAttachment and wep:GetAttachment(1) and wep:GetAttachment(1).Pos) or wep:GetPos()
		local dir = nbot:ApplyAimSpread(target - srcPos, this.spread)

		ix.projectile.MuzzleFlash(wep, srcPos + wep:GetForward() * 2,
			wep:GetAngles():Forward(), this.boltColor)

		nbot:EmitSound("nbots/weapons/e-11/fire_e11.wav", 100, math.random(90, 110), 0.75, CHAN_WEAPON)

		ix.nbProjectile.Fire(nbot, srcPos, dir, {
			damage = this.damage,
			speed = this.projSpeed,
			color = this.boltColor,
			onImpact = function(proj, tr)
				if (IsValid(nbot)) then
					nbot:DoWepImpactEffect(tr, DMG_ENERGYBEAM)
				end
			end
		})
	end
}

ENT.MeleeRange = 160
ENT.MeleeDamage = 15
ENT.TimeBeforeMeleeDamage = 0.25
ENT.MeleeConeAngle = 80
ENT.MeleeForce = 9999
ENT.MeleeCheckDelay = 0.5
ENT.DoingMelee = false
ENT.ViewPunchPlayers = Angle(2, 2, 2)

function ENT:PostMeleeCustom(target)
end
