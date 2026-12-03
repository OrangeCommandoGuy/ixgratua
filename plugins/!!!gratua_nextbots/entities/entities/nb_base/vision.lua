ENT.memoryTime = 60
ENT.visualObservationTTL = 1.25

local OBSERVATION_SOURCES = {visual = true, intel = true, hearing = true, damage = true, order = true}

local function FiniteObservationNumber(value)
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

local function CopyObservationVector(value)
	if (!isvector(value)) then return end
	if (!FiniteObservationNumber(value.x)
		or !FiniteObservationNumber(value.y)
		or !FiniteObservationNumber(value.z)) then
		return
	end

	return Vector(value.x, value.y, value.z)
end

local function CopyWeaponThreat(value)
	if (type(value) != "table" or !FiniteObservationNumber(value.threat) or value.threat < 0) then return end

	return {threat = value.threat, intenseFocus = value.intenseFocus == true}
end

function ENT:ObserveTarget(entity, observation)
	if (!IsValid(entity) or type(observation) != "table") then return false end
	if (self.nbLabFrozen or (ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(self, entity))) then return false end

	local stamp, source = observation.observedAt, observation.source
	if (!FiniteObservationNumber(stamp) or stamp < 0 or stamp > CurTime() or !OBSERVATION_SOURCES[source]) then return false end

	local position = CopyObservationVector(observation.position)
	if (!position) then return false end

	local record = self:GetKnown(entity, true)
	if (record.lastKnownTime and stamp < record.lastKnownTime) then return false end
	if (record.lastKnownTime == stamp and (record.lastKnownSource == "visual" or source != "visual")) then return false end

	record.lastKnownPos = position
	record.lastKnownTime = stamp
	record.lastKnownSource = source
	record.observationSerial = (record.observationSerial or 0) + 1
	record.visible = source == "visual"
	record.lastKnownVel = source == "visual" and CopyObservationVector(observation.velocity) or nil
	record.lastKnownEye = source == "visual" and CopyObservationVector(observation.eyePosition) or nil

	if (source == "visual") then
		record.lastSeenPos = CopyObservationVector(position)
		record.lastSeenTime = stamp
		record.lastSeenVel = CopyObservationVector(record.lastKnownVel)
		record.lastSeenEye = CopyObservationVector(record.lastKnownEye)
		record.observedWeaponThreat = CopyWeaponThreat(observation.weaponThreat)
		record.observedHealthFraction = FiniteObservationNumber(observation.healthFraction)
			and math.Clamp(observation.healthFraction, 0, 1) or nil
		record.observedReloading = nil

		if (type(observation.reloading) == "boolean") then
			record.observedReloading = observation.reloading
		end
	end

	return true
end

function ENT:GetCombatObservation(entity)
	if (ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(self, entity)) then return end

	local record = self:GetKnown(entity)
	if (!record or !record.lastKnownPos or record.lastKnownTime == nil) then return end

	local visual = record.visible == true and record.lastKnownSource == "visual"
		and CurTime() - record.lastKnownTime <= self.visualObservationTTL
	local snapshot = {
		entity = entity,
		position = CopyObservationVector(record.lastKnownPos),
		eyePosition = CopyObservationVector(record.lastKnownEye),
		velocity = CopyObservationVector(record.lastKnownVel),
		observedAt = record.lastKnownTime,
		source = record.lastKnownSource,
		serial = record.observationSerial,
		visible = visual
	}

	if (visual) then
		snapshot.weaponThreat = CopyWeaponThreat(record.observedWeaponThreat)
		snapshot.healthFraction = record.observedHealthFraction
		snapshot.reloading = record.observedReloading
	end

	return snapshot
end

function ENT:InitPerception()
	self.knownEntities = {}
	self.pendingSightings = {}
end

function ENT:GetKnown(entity, create)
	self.knownEntities = self.knownEntities or {}

	local rec = self.knownEntities[entity]
	if (rec and (rec.labRunID != self.nbLabRunID or rec.labGeneration != self.nbLabGeneration)) then
		self.knownEntities[entity] = nil
		rec = nil
	end

	if (!rec and create) then
		rec = {firstSeen = CurTime(), labRunID = self.nbLabRunID, labGeneration = self.nbLabGeneration}
		self.knownEntities[entity] = rec
	end

	return rec
end

function ENT:PrunePerception()
	if (!self.knownEntities) then return end

	for entity, rec in pairs(self.knownEntities) do
		if (!IsValid(entity)
			or (!rec.isTarget and CurTime() - (rec.lastKnownTime or rec.firstSeen or 0) > self.memoryTime * 2)) then
			self.knownEntities[entity] = nil
		end
	end
end

function ENT:IsOnLineOfSight(pos, endpos, filter, mask)
	local tr = util.TraceLine{
		start = pos,
		endpos = endpos,
		mask = mask or self.solidMask,
		filter = filter or {}
	}

	return !tr.Hit, tr.Entity, tr
end

function ENT:OnVisualOnLostTarget(entity, pos)
end

function ENT:AddEntityLastKnownPosition(entity, pos, observedAt, source)
	return self:ObserveTarget(entity, {
		position = pos,
		observedAt = observedAt or CurTime(),
		source = source or "hearing"
	})
end

function ENT:GetEntityLastKnownPosition(entity)
	local rec = self:GetKnown(entity)

	return rec and CopyObservationVector(rec.lastKnownPos)
end

ENT.predictLeadTime = 1.25

function ENT:GetPredictedPosition(entity)
	local rec = self:GetKnown(entity)
	if (!rec or !rec.lastKnownPos) then return end
	if (!rec.lastKnownVel) then return CopyObservationVector(rec.lastKnownPos) end

	local dt = math.Clamp(CurTime() - rec.lastKnownTime, 0, self.predictLeadTime)

	return rec.lastKnownPos + rec.lastKnownVel * dt
end

function ENT:GetTimeSinceLastSeen(entity)
	local rec = self:GetKnown(entity)
	return (rec and rec.lastSeenTime) and (CurTime() - rec.lastSeenTime) or math.huge
end

function ENT:GetMemoryConfidence(entity)
	local record = self:GetKnown(entity)
	if (!record or record.lastKnownTime == nil) then return 0 end
	local since = CurTime() - record.lastKnownTime

	return math.Clamp(1 - since / self.memoryTime, 0, 1)
end

function ENT:CheckPotentialEnemy(entity)
	if (self.nbLabFrozen or (ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(self, entity))) then return false end
	if (!entity or !IsValid(entity)) then
		return false
	end

	if (entity:IsPlayer() and entity:IsFlagSet(FL_NOTARGET)) then
		return false
	end

	return self:IsEnemyOf(entity)
end

function ENT:OnTargetAdd(target)
end

function ENT:IsTargetAlive(target)
	if (!IsValid(target) or target.nbDead) then return false end
	local observation = self:GetCombatObservation(target)
	if (observation and observation.visible and observation.healthFraction == 0) then return false end
	if (target:IsPlayer()) then
		if (!target:Alive()) then return false end
		local character = target:GetCharacter()
		if (!character or character:GetBleedout() != -1) then return false end
	end

	return true
end

local memoryTimerID = "Memory"
ENT.chainTargetDist = 300

ENT.reactionTime = 0.25

ENT.reactionBurstTime = 1.5

function ENT:RegisterSighting(target)
	if (self:IsAlreadyTarget(target)) then
		self:AddTarget(target)
		return
	end

	self.pendingSightings = self.pendingSightings or {}
	if (self.pendingSightings[target]) then return end
	self.pendingSightings[target] = true

	self:TimerCreate("React"..target:GetCreationID(), self.reactionTime, 1, function(this)
		this.pendingSightings[target] = nil

		if (IsValid(target) and this:CanSee(target)) then
			this:AddTarget(target)
		end
	end)
end

function ENT:AddTarget(target, excludedTargets)
	if (!self:CheckPotentialEnemy(target)) then
		return
	end

	if (!self:IsTargetAlive(target)) then
		if (self:IsAlreadyTarget(target)) then
			self:RemoveTarget(target, true)
		end

		return
	end

	excludedTargets = excludedTargets or {[target] = true}

	local memoryID = memoryTimerID..target:GetCreationID()
	local isNew = !self:IsAlreadyTarget(target)
	local hadTargets = self:HaveTargets()

	if (isNew) then
		self:GetKnown(target, true).isTarget = true

		self:TimerCreate(memoryID, self.memoryTime, 1, function(this)
			if (!self:CanSee(target)) then
				this:RemoveTarget(target)
			end
		end)
	elseif (self:TimerExists(memoryID)) then
		self:TimerAdjust(memoryID, self.memoryTime, 1, function(this)
			this:RemoveTarget(target)
		end)
	end

	self:SetStatement(3)

	if (isNew) then
		self:Bark("contact")

		if (!hadTargets) then
			self.nbReactUntil = CurTime() + self.reactionBurstTime
		end

		self:OnTargetAdd(target)

		local bFromAlert = self.bReceivingAlert

		local function FanOut(this)
			if (!IsValid(this) or !IsValid(target)) then return end

			this:ChainTargetsAround(target, excludedTargets)

			if (!bFromAlert) then
				this:BroadcastContact(target)
			end
		end

		if (self.AddToCoroutine) then
			self:AddToCoroutine(function() FanOut(self) end)
		else
			FanOut(self)
		end
	end
end

function ENT:ChainTargetsAround(target, excludedTargets)
	if (!target:IsPlayer()) then return end
	local observation = self:GetCombatObservation(target)
	if (!observation) then return end

	local governor = ix.nextbotGovernor

	if (governor and governor.ChainTargetingAllowed and !governor.ChainTargetingAllowed()) then return end

	local chainTargets = self:FindPlayersInDistance(observation.position, self.chainTargetDist, excludedTargets)

	for _, t in ipairs(chainTargets) do
		excludedTargets[t] = true
		if (self:CanSee(t)) then
			self:AddTarget(t, excludedTargets)
		end
	end
end

function ENT:IsAlreadyTarget(target)
	local rec = self:GetKnown(target)
	return rec and rec.isTarget or false
end

function ENT:OnTargetRemove(entity)
end

local function DropTargetFlag(self, target)
	local rec = self:GetKnown(target)
	if (rec) then
		rec.isTarget = false
	end
end

function ENT:RemoveTarget(target, manually)
	if (manually) then
		DropTargetFlag(self, target)
		self:OnTargetRemove(target)

		return
	end

	if (self:CanSee(target)) then
		if (self:TimerExists(memoryTimerID..target:GetCreationID())) then
			self:TimerAdjust(memoryTimerID..target:GetCreationID(), self.memoryTime, 1, function(this)
				this:RemoveTarget(target)
			end)
		else
			self:TimerCreate(memoryTimerID..target:GetCreationID(), self.memoryTime, 1, function(this)
				this:RemoveTarget(target)
			end)
		end

		return
	end

	DropTargetFlag(self, target)
	self:OnTargetRemove(target)
end

function ENT:ClearTargets()
	if (!self.knownEntities) then return end

	for _, rec in pairs(self.knownEntities) do
		rec.isTarget = false
	end
end

function ENT:GetVisionOrigin()
	if (self.GetHeadPos) then
		return self:GetHeadPos()
	end

	return self:GetPos()
end

function ENT:CanSee_Debug(ent, duration)
	duration = duration or 0.15

	if (!IsValid(ent)) then return end

	local origin = self:GetVisionOrigin()
	local forward = self:GetForward()
	if (!forward or forward == vector_origin) then
		forward = (self:EyeAngles() and self:EyeAngles():Forward()) or forward
	end
	forward = forward:GetNormalized()

	local targetPos = ((ent.GetShootPos and ent:GetShootPos(ent)) or ent:GetPos()) or ent:GetPos()
	local toEnt = targetPos - origin
	local dist2 = toEnt:Dot(toEnt)
	local toEntNorm = (dist2 == 0) and Vector(0, 0, 1) or toEnt / math.sqrt(dist2)

	local cosFOV = math.cos(self.visionFOV)
	local dot = forward:Dot(toEntNorm)
	local insideFOV = (dot >= cosFOV)
	local hasLOS = self:IsLineOfSightClear(ent)

	if (debugoverlay and debugoverlay.Line) then
		debugoverlay.Line(origin, origin + forward * 200, duration, Color(0, 255, 0), true)
	end

	local right = forward:Angle():Right()
	local halfAng = self.visionFOV
	local leftEdge  = (forward * math.cos(halfAng) - right * math.sin(halfAng)):GetNormalized()
	local rightEdge = (forward * math.cos(halfAng) + right * math.sin(halfAng)):GetNormalized()

	if (debugoverlay and debugoverlay.Line) then
		debugoverlay.Line(origin, origin + leftEdge * 200, duration, Color(0, 150, 255), true)
		debugoverlay.Line(origin, origin + rightEdge * 200, duration, Color(0, 150, 255), true)
		debugoverlay.Sphere(origin, 6, duration, Color(255, 255, 255), true)
	end

	local col = Color(255, 0, 0)
	if (insideFOV and hasLOS) then
		col = Color(0, 255, 0)
	elseif (insideFOV and !hasLOS) then
		col = Color(255, 200, 0)
	end

	if (debugoverlay and debugoverlay.Line) then
		debugoverlay.Line(origin, targetPos, duration, col, true)
		debugoverlay.Sphere(targetPos, 6, duration, col, true)
	end

	if (engine.TickCount() % 9999 == 0) then
		print(self:GetClass().." CanSee debug: dot="..tostring(dot).." cosFOV="..tostring(cosFOV).." inside="..tostring(insideFOV).." los="..tostring(hasLOS))
	end
end

ENT.visionFOV = math.rad(60)
function ENT:ObserveVisualTarget(entity, eyePosition)
	local weapon = entity.GetActiveWeapon and entity:GetActiveWeapon()
	local maxHealth = entity.GetMaxHealth and entity:GetMaxHealth()
	local health = maxHealth and maxHealth > 0 and entity:Health() / maxHealth or nil

	return self:ObserveTarget(entity, {
		position = entity:GetPos(),
		eyePosition = eyePosition or self:GetAimPoint(entity),
		velocity = entity.GetVelocity and entity:GetVelocity() or nil,
		observedAt = CurTime(),
		source = "visual",
		weaponThreat = self:GetWeaponThreat(weapon),
		healthFraction = health,
		reloading = IsValid(weapon) and weapon.GetReloadEnd and weapon:GetReloadEnd() > CurTime() or false
	})
end

function ENT:PerformCanSee(ent)
	if (!IsValid(ent)) then return false end
	if (self.nbLabFrozen or (ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(self, ent))) then return false end

	if (self.bDebug) then
		if (isentity(ent)) then
		end
	end

	if (ent:GetNoDraw()) then
		local record = self:GetKnown(ent)
		if (record) then
			record.visible = false
		end
		return false
	end

	local origin = self:GetVisionOrigin()
	local forward = self:GetForward()
	if (!forward or forward == vector_origin) then
		forward = (self:EyeAngles() and self:EyeAngles():Forward()) or forward
	end
	forward = forward:GetNormalized()

	local targetPos = isvector(ent) and ent or ((ent.GetShootPos and ent:GetShootPos(ent)) or ent:GetPos()) or ent:GetPos()
	local entVector = targetPos - origin
	local entLen = entVector:Length()

	if (entLen == 0) then
		entVector = Vector(0, 0, 1)
		entLen = 1
	end

	local entDir = entVector / entLen
	local directionAngCos = math.cos(self.visionFOV)

	local angCos = forward:Dot(entDir)

	local insideFOV = (angCos >= directionAngCos)

	if (insideFOV) then
		if (!self:IsLineOfSightClear(targetPos)) then
			local record = self:GetKnown(ent)
			if (record) then
				record.visible = false
			end
			return false
		end

		if (isentity(ent)) then
			self:ObserveVisualTarget(ent, targetPos)
		end
	else
		local record = self:GetKnown(ent)
		if (record) then
			record.visible = false
		end
		if (isentity(ent) and self:IsAlreadyTarget(ent)) then
			if (self.OnVisualOnLostTarget) then
				self:OnVisualOnLostTarget(ent, self:GetEntityLastKnownPosition(ent))
			end
		end
	end

	if (self.bDebug and engine.TickCount() % 9999 == 0) then
		print(self:GetClass().." NEXTBOT: CanSee check for "..tostring(ent)..": "..tostring(insideFOV))
	end

	return insideFOV
end

function ENT:CanSee(ent)
	if (!isentity(ent)) then
		return self:PerformCanSee(ent)
	end

	local tick = engine.TickCount()
	if (self.canSeeCacheTick != tick) then
		self.canSeeCacheTick = tick
		self.canSeeCache = {}
	end

	local cached = self.canSeeCache[ent]
	if (cached == nil) then
		cached = self:PerformCanSee(ent)
		self.canSeeCache[ent] = cached
	end

	return cached
end

function ENT:SetupTraceCache()
	if (self.traceCacheInstalled) then return end
	self.traceCacheInstalled = true

	local rawLOS = self.IsLineOfSightClear
	if (!isfunction(rawLOS)) then return end

	self.IsLineOfSightClear = function(s, target)
		if (!isentity(target)) then
			return rawLOS(s, target)
		end

		local tick = engine.TickCount()
		if (s.losCacheTick != tick) then
			s.losCacheTick = tick
			s.losCache = {}
		end

		local cached = s.losCache[target]
		if (cached == nil) then
			cached = rawLOS(s, target)
			s.losCache[target] = cached
		end

		return cached
	end
end

function ENT:FindPlayersInDistance(origin, distance, excludedPlayers)
	local distSqr = distance * distance
	local clients = {}
	excludedPlayers = excludedPlayers or {}

	for _, client in player.Iterator() do
		if (excludedPlayers[client]) then continue end

		if (client:GetPos():DistToSqr(origin) <= distSqr) then
			clients[#clients + 1] = client
		end
	end

	return clients
end

ENT.targetsNPCs = false

local gatherScratch = {}

function ENT:FindEnemiesInDistance(origin, distance, maxBots)
	local distSqr = distance * distance
	local found = {}

	for _, client in player.Iterator() do
		if (origin:DistToSqr(client:GetPos()) <= distSqr and self:CheckPotentialEnemy(client)) then
			found[#found + 1] = client
		end
	end

	for _, bot in ipairs(ix.nextbotManager.GetBotsInRadius(origin, distance, maxBots, gatherScratch)) do
		if (bot != self and self:CheckPotentialEnemy(bot)) then
			found[#found + 1] = bot
		end
	end

	if (self.targetsNPCs) then
		for _, npc in ipairs(ents.FindInSphere(origin, distance)) do
			if (npc:IsNPC() and self:CheckPotentialEnemy(npc)) then
				found[#found + 1] = npc
			end
		end
	end

	return found
end

ENT.visionMaxCandidates = 48

ENT.intelAccessRange = 2000
ENT.intelReactCooldown = 8

function ENT:RunVisionScan()
	local origin = self:GetPos()
	local distTargets = self:FindEnemiesInDistance(origin, self.maxVisionRange, self.visionMaxCandidates)

	local closestTarget, closestDistSqr = nil, math.huge

	for i = 1, #distTargets do
		local t = distTargets[i]
		if (self:CanSee(t)) then
			self:RegisterSighting(t)

			local distSqr = origin:DistToSqr(t:GetPos())
			if (distSqr < closestDistSqr) then
				closestDistSqr = distSqr
				closestTarget = t
			end
		end
	end

	if (closestTarget and !self:GetEnemy()) then
		self.closestTarget = closestTarget
	end

	if (!closestTarget and !self:GetEnemy() and !self:HaveTargets() and self.currentState == "idle") then
		self:ConsiderSharedIntel(origin)
	end

	self:PrunePerception()
end

function ENT:ConsiderSharedIntel(origin)
	if (!ix.nbIntel or !self.GetFaction) then return end
	if ((self.nextIntelReact or 0) > CurTime()) then return end

	local enemy, pos, observation = ix.nbIntel.Query(self:GetFaction(), origin or self:GetPos(), self.intelAccessRange, self)
	if (!pos or !observation or !IsValid(enemy) or !self:CheckPotentialEnemy(enemy)) then return end
	local source = observation.source == "visual" and "intel" or observation.source
	if (!self:ObserveTarget(enemy, {
		position = pos,
		observedAt = observation.observedAt,
		source = source or "intel"
	})) then
		return
	end

	self.nextIntelReact = CurTime() + self.intelReactCooldown

	self.lastHeardPos = CopyObservationVector(pos)
	self.lastHeardTime = observation.observedAt

	if (self.bShouldManipulatePP) then
		self:MovePPToTarget(pos)
	end

	if (self.states and self.states.search) then
		self:Transition("search", true, pos)
	end
end

function ENT:GetAimPoint(target)
	if (isvector(target)) then return target end
	if (target.isGratuaNextbot and target.GetHeadPos) then return target:GetHeadPos() end
	if (target.GetShootPos) then return target:GetShootPos() end

	return target:WorldSpaceCenter()
end

function ENT:GetTargets()
	local set

	if (self.knownEntities) then
		for entity, rec in pairs(self.knownEntities) do
			if (rec.isTarget) then
				set = set or {}
				set[entity] = true
			end
		end
	end

	return set or false
end

function ENT:HaveTargets()
	if (!self.knownEntities) then return false end

	for _, rec in pairs(self.knownEntities) do
		if (rec.isTarget) then return true end
	end

	return false
end

function ENT:SetEnemy(entity)
	if (entity and ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(self, entity)) then return false end
	if (self.bDebug) then
		print(entity and self:GetClass().." NEXTBOT: Set enemy: "..tostring(entity) or self:GetClass().." NEXTBOT: Reset enemy")
	end

	self.enemy = entity
end

function ENT:GetEnemy()
	return self.enemy or false
end

function ENT:OnCustomSight(entity)
end

function ENT:OnCustomLostSight(entity)
end

function ENT:OnEntitySight(entity)
	if (!self:CheckPotentialEnemy(entity)) then
		return
	end

	if (!self:CanSee(entity) or !self:IsTargetAlive(entity)) then
		return
	end

	if (!IsValid(self)) then return end

	self:AddTarget(entity)
	self:OnCustomSight(entity)
end

function ENT:OnEntitySightLost(entity)
	if (!self:CheckPotentialEnemy(entity)) then
		return
	end
	if (!IsValid(self)) then return end
	local record = self:GetKnown(entity)
	if (record) then
		record.visible = false
	end

	self:OnCustomLostSight(entity)
end

ENT.targetForceFocusThreat = 100
ENT.targetForceFocusDist = 200 ^ 2
ENT.targetHoldTypeThreat = {
	["grenade"] = {
		threat = 10,
		intenseFocus = true
	},
	["rpg"] = {
		threat = 9,
		intenseFocus = true
	},
	["crossbow"] = {
		threat = 8,
		intenseFocus = true
	},
	["ar2"] = {
		threat = 7,
		intenseFocus = false
	},
	["shotgun"] = {
		threat = 6,
		intenseFocus = false
	},
	["revolver"] = {
		threat = 5,
		intenseFocus = false
	},
	["smg"] = {
		threat = 4,
		intenseFocus = false
	},
	["pistol"] = {
		threat = 3,
		intenseFocus = false
	},
	["duel"] = {
		threat = 3,
		intenseFocus = false
	},
	["melee"] = {
		threat = 2,
		intenseFocus = false
	},
	["melee2"] = {
		threat = 2,
		intenseFocus = false
	},
	["knife"] = {
		threat = 2,
		intenseFocus = false
	},
	["slam"] = {
		threat = 2,
		intenseFocus = false
	},
	["normal"] = {
		threat = 1,
		intenseFocus = false
	},
	["passive"] = {
		threat = 1,
		intenseFocus = false
	},
	["camera"] = {
		threat = 1,
		intenseFocus = false
	},
	["magic"] = {
		threat = 1,
		intenseFocus = false
	},
	["physgun"] = {
		threat = 1,
		intenseFocus = false
	},
	["fist"] = {
		threat = 1,
		intenseFocus = false
	}
}

ENT.aggressionMemory = 4
ENT.aggressionThreatMult = 1.6
ENT.woundedThreatBonus = 1.0
ENT.focusSpreadPenalty = 0.35

function ENT:NoteAttacker(attacker)
	if (!IsValid(attacker)) then return end

	self:GetKnown(attacker, true).attackedUs = CurTime()
end

function ENT:ApplyThreatModifiers(threat, target)
	local rec = self:GetKnown(target)
	if (rec and rec.attackedUs and (CurTime() - rec.attackedUs) < self.aggressionMemory) then
		threat = threat * self.aggressionThreatMult
	end

	local observation = self:GetCombatObservation(target)
	if (observation and observation.healthFraction != nil) then
		local frac = observation.healthFraction
		threat = threat * (1 + (1 - frac) * self.woundedThreatBonus)
	end

	return threat
end

function ENT:GetThreatLevel(wepThreat, distance)
	if (distance < self.targetForceFocusDist) then
		return self.targetForceFocusThreat
	end

	return wepThreat / math.log(distance + 2)
end

ENT.nonPlayerWepThreat = 3
function ENT:GetWeaponThreat(wep)
	if (!IsValid(wep)) then return {threat = 1, intenseFocus = false} end

	if (wep.gratuaBase) then
		if (wep.gcThreatCache) then return wep.gcThreatCache end

		local prim = wep.Primary or {}
		local dps = (prim.Damage or 10) * (prim.Num or 1) * math.max(1, prim.RPM or 100) / 60
		local threat = math.Clamp(dps / 75, 1, 8)
		local intense = false

		if (wep.beam) then
			threat = threat + 2
		end

		if (wep.charge) then
			threat = threat + 1.5
		end

		if (wep.scope) then
			threat = threat + 1.5
			intense = true
		end

		local proj = wep.projectile or wep.Projectile
		if (proj and ix.projectile) then
			local ok, def = pcall(ix.projectile.Resolve, proj)
			if (ok and istable(def)) then
				if (def.aoe or def.aoeOnExpire) then
					threat = threat + 3
					intense = true
				end

				if (def.homing) then
					threat = threat + 1
				end
			end
		end

		wep.gcThreatCache = {threat = math.min(threat, 12), intenseFocus = intense}

		return wep.gcThreatCache
	end

	return (wep.GetHoldType and self.targetHoldTypeThreat[wep:GetHoldType()]) or {threat = 1, intenseFocus = false}
end

function ENT:IsTargetReloading(target)
	local observation = self:GetCombatObservation(target)

	return observation != nil and observation.reloading == true
end

function ENT:CalculateTargetThreat(target, noDist)
	local observation = self:GetCombatObservation(target)
	if (!observation) then return 0, false end
	local dist = noDist and 1 or self:GetPos():DistToSqr(observation.position)
	local wepThreat = observation.weaponThreat
	local bIntenseFocus = wepThreat and wepThreat.intenseFocus or false
	local wepIntThreat = wepThreat and wepThreat.threat or self.nonPlayerWepThreat
	if (bIntenseFocus) then
		wepIntThreat = wepIntThreat * 100
	end

	local threatLevel = noDist and wepIntThreat or self:GetThreatLevel(wepIntThreat, dist)

	threatLevel = self:ApplyThreatModifiers(threatLevel, target)

	if (self.bDebug) then
		print(tostring(target).."'s threat is: "..threatLevel)
	end

	return threatLevel, bIntenseFocus
end

function ENT:GetPriorityTargets(targets, sortByVision, bLOS)
	if (!targets) then
		return
	end

	local focus = {}
	for _, ally in ipairs(self:GetNearbyAllies()) do
		local e = ally:GetEnemy()
		if (IsValid(e)) then
			focus[e] = (focus[e] or 0) + 1
		end
	end

	local sequentialTargets = {}

	for target, _ in pairs(targets) do
		if (!self:IsTargetAlive(target)) then
			self:RemoveTarget(target, true)
			targets[target] = nil
			continue
		end

		local observation = self:GetCombatObservation(target)
		if (!observation) then continue end
		local threatLevel, threatIntenseFocus = self:CalculateTargetThreat(target)
		threatLevel = threatLevel / (1 + self.focusSpreadPenalty * (focus[target] or 0))

		sequentialTargets[#sequentialTargets + 1] = {
			entity = target,
			threatLevel = threatLevel,
			intenseFocus = threatIntenseFocus,
			visible = observation.visible
		}
	end

	table.sort(sequentialTargets, function(a, b)
		if (sortByVision) then
			if (a.visible != b.visible) then
				return a.visible and !b.visible
			end
		end

		local aThreat = a.threatLevel
		local bThreat = b.threatLevel

		return aThreat > bThreat
	end)

	return sequentialTargets
end
