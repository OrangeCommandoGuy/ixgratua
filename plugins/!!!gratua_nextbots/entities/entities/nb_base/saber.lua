local MAX_PLAN_MOVES = 32
local MAX_OVERLAY_LAYERS = 15
local NATIVE_EPSILON = 0.0001
local DEFAULT_SABER_STAMINA = 14
local PARRY_DELAY_FRACTION = 0.5
local ATTACK_RECOVERY_TIME = 0.4
local DEFAULT_HIT_START = 0.1
local DEFAULT_HIT_END = 0.9
local ENTITY = FindMetaTable("Entity")
local NativeGetModel = ENTITY.GetModel
local NativeIsValidLayer = ENTITY.IsValidLayer
local NativeGetLayerWeight = ENTITY.GetLayerWeight
local NativeGetLayerSequence = ENTITY.GetLayerSequence
local NativeGetLayerPlaybackRate = ENTITY.GetLayerPlaybackRate
local NativeGetLayerCycle = ENTITY.GetLayerCycle
local NativeGetOwner = ENTITY.GetOwner
local NativeGetDTEntity = ENTITY.GetDTEntity
local NativeGetDTString = ENTITY.GetDTString
local NativeIsValid = ENTITY.IsValid
local NativeHealth = ENTITY.Health
local NativeGetClass = ENTITY.GetClass
local NativeCurTime = CurTime
local UNIT_CLASS_SLOT = 2
local WEP_OWNER_SLOT = 0

function ENT:UsesSaberMelee(weapon)
	weapon = weapon or self:GetCurrentWeapon()

	return IsValid(weapon) and weapon.gratuaSaber == true
end

function ENT:GetSaberGraph(weapon)
	weapon = weapon or self:GetCurrentWeapon()
	local owner = ix.meta.saberGraph
	if (!self:UsesSaberMelee(weapon) or !owner) then return end

	if (!self.nbSaberGraph or self.nbSaberGraph.styleID != weapon.saberStyle
		or getmetatable(self.nbSaberGraph) != owner) then
		self.nbSaberGraph = owner:New(weapon.saberStyle)
	end

	return self.nbSaberGraph
end

function ENT:HasSaberVisual(target)
	if (!IsValid(target)) then return false end
	if (ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(self, target)) then return false end

	local observation = self:GetCombatObservation(target)
	if (!observation or !observation.visible or observation.source != "visual"
		or !isvector(observation.position) or !isnumber(observation.observedAt)) then return false end

	local age = CurTime() - observation.observedAt
	if (age < 0 or age > self.visualObservationTTL) then return false end

	return self:CanSee(target) and self:IsLineOfSightClear(target)
end

function ENT:CanRunSaberMelee(weapon, operation)
	if (!IsValid(self) or self:Health() <= 0 or self.nbLabFrozen or self.nbStunned
		or self.ixEventSuspended or !self.BehaveThread
		or coroutine.status(self.BehaveThread) == "dead") then return false end
	if (!self:UsesSaberMelee(weapon) or weapon:GetClass() != "gc_nb_weapon"
		or self:GetCurrentWeapon() != weapon
		or weapon:GetOwner() != self or weapon:GetWepOwner() != self) then return false end
	if (self.IsStunned and self:IsStunned()) then return false end
	if (self.IsDodging and self:IsDodging()) then return false end

	if (operation) then
		if (self.nbSaber != operation or operation.weapon != weapon
			or operation.model != self:GetModel() or operation.class != self:GetUnitClass()
			or operation.action != self.nbAction or operation.labRunID != self.nbLabRunID
			or operation.labGeneration != self.nbLabGeneration) then return false end
		if (operation.action and !self:IsActionCurrent(operation.action)) then return false end
		if (operation.target and !self:HasSaberVisual(operation.target)) then return false end
	end

	return true
end

function ENT:SupportsSaberMove(moveID, weapon)
	local graph = self:GetSaberGraph(weapon)
	local move, binding

	if (graph) then
		move, binding = graph:GetMove(moveID)
	end

	if (!move or !binding or !isstring(binding.Sequence)) then return false end
	if (moveID == "LS_READY") then return true end
	if (binding.Mask != "upper_body") then return false end

	local sequence = self:LookupSequence(binding.Sequence)

	return isnumber(sequence) and sequence >= 0 and self:SequenceDuration(sequence) > 0
end

function ENT:BuildSaberPlan(chain, weapon)
	local graph = self:GetSaberGraph(weapon)
	if (!graph or !graph:GetStyle() or !graph.GetNextMove) then return end

	local currentID, index, plan = "LS_READY", 1, {}

	for _ = 1, MAX_PLAN_MOVES do
		local nextID = graph:GetNextMove(currentID, chain[index] and chain[index].saberMove, !chain[index])
		if (nextID == "LS_READY") then return plan end
		if (!nextID or !self:SupportsSaberMove(nextID, weapon)) then return end

		local move = graph:GetMove(nextID)
		local duration = graph:GetDuration(nextID)
		if (!duration or duration <= 0) then return end

		plan[#plan + 1] = {moveID = nextID, def = chain[index] or chain[index - 1]}

		if (move.Family == "attack") then
			if (nextID != chain[index].saberMove) then return end

			index = index + 1
		end

		currentID = nextID
	end
end

function ENT:BuildSaberReactionPlan(moveID, weapon, def)
	local graph = self:GetSaberGraph(weapon)
	if (!graph) then return end

	local plan, seen = {}, {}

	for index = 1, MAX_PLAN_MOVES do
		if (moveID == "LS_READY") then return plan end
		if (seen[moveID] or !self:SupportsSaberMove(moveID, weapon)) then return end

		local move = graph:GetMove(moveID)
		local duration = graph:GetDuration(moveID)
		if (!move or !duration or duration <= 0 or (index > 1 and move.Family != "return")) then return end

		seen[moveID] = true
		plan[index] = {moveID = moveID, def = def}
		moveID = graph:GetNextMove(moveID, nil, true)
	end
end

local function MatchesSaberOperationEpoch(operation, epoch)
	return !epoch or (operation.moveID == epoch.moveID and operation.start == epoch.start
		and operation.finish == epoch.finish and operation.duration == epoch.duration
		and operation.weapon == epoch.weapon and operation.model == epoch.model
		and operation.class == epoch.class and operation.action == epoch.action
		and operation.labRunID == epoch.labRunID and operation.labGeneration == epoch.labGeneration)
end

local function HasSaberLayerLease(bot, layer, operation, epoch)
	return !layer.released and (!operation or (bot.nbSaber == operation and operation.layer == layer
		and MatchesSaberOperationEpoch(operation, epoch) and bot.equippedWeapon == operation.weapon
		and bot.nbAction == operation.action and bot.nbLabRunID == operation.labRunID
		and bot.nbLabGeneration == operation.labGeneration and !bot.nbLabFrozen
		and bot.nbStunned == nil and !bot.ixEventSuspended))
end

local function HasSaberLayerNativeEligibility(bot, operation)
	if (!operation) then return true end

	return NativeIsValid(operation.weapon) and NativeGetOwner(operation.weapon) == bot
		and NativeGetDTEntity(operation.weapon, WEP_OWNER_SLOT) == bot
		and NativeGetDTString(bot, UNIT_CLASS_SLOT) == operation.class and NativeHealth(bot) > 0
		and bot.BehaveThread and coroutine.status(bot.BehaveThread) != "dead"
end

local function MatchesSaberLayerValue(value, expected, pending)
	return math.abs(value - expected) <= NATIVE_EPSILON
		or (pending != nil and math.abs(value - pending) <= NATIVE_EPSILON)
end

function ENT:GetSaberLayerOwnership(layer, operation, epoch)
	if (!layer or !HasSaberLayerLease(self, layer, operation, epoch)
		or !HasSaberLayerNativeEligibility(self, operation)) then return false end

	local model = NativeGetModel(self)
	if (!HasSaberLayerLease(self, layer, operation, epoch) or model != layer.model) then return false end

	local valid = NativeIsValidLayer(self, layer.id)
	if (!HasSaberLayerLease(self, layer, operation, epoch) or valid == false) then return false end
	if (valid == nil) then return end

	local weight = NativeGetLayerWeight(self, layer.id)
	if (!HasSaberLayerLease(self, layer, operation, epoch)) then return false end

	local sequence = NativeGetLayerSequence(self, layer.id)
	if (!HasSaberLayerLease(self, layer, operation, epoch)) then return false end
	if (sequence == nil) then return end
	if (sequence != layer.sequence) then return false end

	local rate = NativeGetLayerPlaybackRate(self, layer.id)
	if (!HasSaberLayerLease(self, layer, operation, epoch)) then return false end

	local cycle = NativeGetLayerCycle(self, layer.id)
	if (!HasSaberLayerLease(self, layer, operation, epoch)) then return false end
	if (!isnumber(cycle) or !isnumber(rate) or !isnumber(weight)) then return end

	layer.cycle = layer.cycle or cycle
	layer.rate = layer.rate or rate
	layer.weight = layer.weight or weight

	return MatchesSaberLayerValue(cycle, layer.cycle, layer.nextCycle)
		and MatchesSaberLayerValue(rate, layer.rate, layer.nextRate)
		and MatchesSaberLayerValue(weight, layer.weight)
end

function ENT:IsSaberLayerOwned(operation, layer, epoch)
	return self:GetSaberLayerOwnership(layer, operation, epoch) == true
end

function ENT:RetireSaberLayer(operation)
	local layer = operation and operation.layer
	if (!layer) then return end

	local owned = self:GetSaberLayerOwnership(layer)
	if (operation.layer != layer) then return end

	operation.layer = nil

	if (owned == nil) then
		self.nbSaberRetiredLayers = self.nbSaberRetiredLayers or {}
		self.nbSaberRetiredLayers[layer.id] = layer

		return
	end

	if (owned) then
		layer.released = true
		self:RemoveLayer(layer.id)
	end
end

function ENT:UpdateSaberRetiredLayers()
	local retired = self.nbSaberRetiredLayers
	if (!retired) then return end

	for id, layer in pairs(retired) do
		local owned = self:GetSaberLayerOwnership(layer)

		if (self.nbSaberRetiredLayers == retired and retired[id] == layer and owned != nil) then
			retired[id] = nil

			if (owned) then
				layer.released = true
				self:RemoveLayer(id)
			end
		end
	end
end

local function CaptureSaberMove(operation)
	return {
		moveID = operation.moveID,
		start = operation.start,
		finish = operation.finish,
		duration = operation.duration,
		hitSet = operation.hitSet,
		weaponHitSet = operation.weapon.saberHitSet,
		weapon = operation.weapon,
		model = operation.model,
		class = operation.class,
		action = operation.action,
		labRunID = operation.labRunID,
		labGeneration = operation.labGeneration,
		kind = operation.kind,
		plan = operation.plan,
		index = operation.index,
		def = operation.def
	}
end

function ENT:CancelSaberMelee(operation)
	operation = operation or self.nbSaber
	if (!operation or self.nbSaber != operation) then return false end

	local weapon = operation.weapon
	local hitSet = operation.hitSet
	local effectsEpoch = CaptureSaberMove(operation)
	local previousBlade = IsValid(weapon) and weapon.saberPreviousBlade

	self:RetireSaberLayer(operation)

	if (self.nbSaber == operation) then
		self.nbSaber = nil

		if (IsValid(weapon)) then
			if (weapon.saberHitSet == hitSet) then
				weapon.saberHitSet = nil
			end

			if (weapon.saberPreviousBlade == previousBlade) then
				weapon.saberPreviousBlade = nil
			end
		end

		if (operation.kind == "guard") then
			self:CancelSaberGuard()
		end
	end

	if (self.nbMelee == operation) then
		self.nbMelee = nil
		self.DoingMelee = false
	end

	self:EndBusy(operation)

	if (MatchesSaberOperationEpoch(operation, effectsEpoch)
		and operation.hitSet == effectsEpoch.hitSet and operation.kind == effectsEpoch.kind
		and operation.plan == effectsEpoch.plan and operation.index == effectsEpoch.index
		and operation.def == effectsEpoch.def and !self.nbSaber
		and NativeIsValid(weapon) and NativeGetOwner(weapon) == self) then
		weapon:SetNetVar("saberEffectsActive", nil)
	end

	return true
end

function ENT:PublishSaberSwing(operation, hitSet)
	local weapon = operation.weapon
	local def = operation.def
	local duration = operation.duration
	if (!self:CanRunSaberMelee(weapon, operation) or self.nbSaber != operation
		or operation.hitSet != hitSet or !hitSet or operation.finish <= CurTime()) then return false end
	if (operation.swingHitSet == hitSet) then return true end

	operation.swingHitSet = hitSet
	self:PlayMeleeSound(def.prewindupSound or def.sound or self.meleeSwingSounds)
	local publishTrail = self:MeleeFXAllowed(def)

	if (!self:CanRunSaberMelee(weapon, operation) or self.nbSaber != operation
		or operation.weapon != weapon or operation.hitSet != hitSet or operation.def != def
		or operation.duration != duration or operation.finish <= CurTime()) then return false end

	if (publishTrail) then
		ix.nbMeleeFX.Swing(self, def, duration)
	end

	return self.nbSaber == operation and operation.hitSet == hitSet
end

local function IsSaberMoveCurrent(bot, operation, epoch)
	local weapon = epoch.weapon
	local action = epoch.action
	local now = NativeCurTime()
	if (bot.nbSaber != operation or !MatchesSaberOperationEpoch(operation, epoch)
		or operation.hitSet != epoch.hitSet or weapon.saberHitSet != epoch.weaponHitSet
		or operation.kind != epoch.kind or operation.plan != epoch.plan
		or operation.index != epoch.index or operation.def != epoch.def
		or bot.nbAction != action or bot.nbLabRunID != epoch.labRunID
		or bot.nbLabGeneration != epoch.labGeneration or bot.nbLabFrozen
		or bot.nbStunned != nil or bot.ixEventSuspended
		or (bot.dodgeInvulnUntil or 0) > now
		or !bot.BehaveThread or coroutine.status(bot.BehaveThread) == "dead") then return false end
	if (action and (action.finished or (action.deadline and now >= action.deadline))) then return false end

	return NativeIsValid(bot) and NativeIsValid(weapon) and NativeHealth(bot) > 0
		and NativeGetModel(bot) == epoch.model and NativeGetDTString(bot, UNIT_CLASS_SLOT) == epoch.class
		and bot.equippedWeapon == weapon and weapon.gratuaSaber == true
		and NativeGetClass(weapon) == "gc_nb_weapon" and NativeGetOwner(weapon) == bot
		and NativeGetDTEntity(weapon, WEP_OWNER_SLOT) == bot
end

local function IsSaberGuardContactCurrent(bot, guard)
	return bot:IsSaberGuardCurrent(guard.receipt)
		and guard.source.weapon:IsSaberHitStateCurrent(guard.state)
end

local function IsSaberGuardContactEpochCurrent(bot, guard)
	local receipt, source, state = guard.receipt, guard.source, guard.state
	local epoch = guard.sourceEpoch
	local now = NativeCurTime()
	if (bot.nbSaberGuard != receipt or !receipt.committed or receipt.source != guard.receiptSource
		or receipt.direction != guard.direction or receipt.attackStart != guard.attackStart
		or receipt.attackDeadline != guard.attackDeadline or receipt.attackHitSet != guard.attackHitSet
		or bot.guardUntil != guard.guardUntil or bot.parryEndAt != guard.parryEndAt
		or bot.guardBreakEnd != guard.guardBreakEnd or !bot.guard
		or bot.guardStaminaCurrent != guard.staminaCurrent or bot.guardStaminaAt != guard.staminaAt
		or bot.guardStaminaRegenAt != guard.staminaRegenAt
		or now < guard.activeFrom or now >= guard.activeUntil
		or epoch.moveID != state.moveID or epoch.start != state.start
		or (epoch.finish or epoch.deadline) != state.deadline or epoch.hitSet != state.hitSet
		or epoch.model != state.model or source.attacker.nbSaber != source.operation) then return false end

	if (source.operation) then
		return IsSaberMoveCurrent(source.attacker, source.operation, epoch)
	end

	return guard.sourceCurrent(source.weapon, epoch)
end

local function CommitSaberGuardContact(bot, guard, now)
	bot.nbSaberGuard = nil
	bot.guardUntil = nil
	bot.parryEndAt = nil
	bot.gestureLockUntil = nil
	bot.guardSpeedRestore = nil
	bot.guardStaminaAt = now
	bot.guardStaminaCurrent = guard.parried and math.min(bot.guardStaminaMax, guard.stamina + bot.parryRestore)
		or math.max(0, guard.stamina - guard.cost)
	bot.guardStaminaRegenAt = guard.parried and 0 or now + bot.guardStaminaRegenDelay

	if (guard.broken) then
		bot.guardBreakEnd = now + bot.guardBreakTime
		bot.meleeCooldownUntil = bot.guardBreakEnd
	else
		bot.ixGuardResult = guard.parried and "parry" or "block"
		bot.ixGuardImmuneUntil = now + bot.guardImmunity

		if (guard.parried) then
			bot.nextGuardAt = now + bot.parryCooldown
		end
	end

	guard.committed = true
end

function ENT:SetSaberMove(operation, moveID, held, transaction)
	local epoch = transaction and transaction.epoch or CaptureSaberMove(operation)
	if (!self:CanRunSaberMelee(epoch.weapon, operation)
		or !self:SupportsSaberMove(moveID, epoch.weapon)) then return false end

	local graph = self:GetSaberGraph(epoch.weapon)
	local move, binding = graph:GetMove(moveID)
	local duration = graph:GetDuration(moveID)
	if (!move or !binding or !isnumber(duration) or !(duration > 0 and duration < math.huge)) then return false end

	local cost, stamina
	if (move.Family == "attack") then
		cost = epoch.weapon.saberStamina or DEFAULT_SABER_STAMINA
		stamina = self:GuardStamina()
		if (stamina < cost) then return false end
	end

	if (!operation.layer or operation.layer.sequence != self:LookupSequence(binding.Sequence)) then
		self:RetireSaberLayer(operation)
	elseif (!self:IsSaberLayerOwned(operation, operation.layer, epoch)) then
		return false
	end

	local guard = transaction and transaction.guard
	if (!self:CanRunSaberMelee(epoch.weapon, operation)
		or (guard and !IsSaberGuardContactCurrent(self, guard))
		or !IsSaberMoveCurrent(self, operation, epoch)
		or (guard and !IsSaberGuardContactEpochCurrent(self, guard))) then return false end

	local now = NativeCurTime()
	if (cost) then
		self.guardStaminaCurrent = math.max(0, stamina - cost)
		self.guardStaminaAt = now
		self.guardStaminaRegenAt = now + self.guardStaminaRegenDelay
	end

	if (transaction and transaction.plan) then
		operation.kind, operation.plan, operation.index = "reaction", transaction.plan, 1
	end

	operation.moveID = moveID
	operation.start = now
	operation.finish = held and 0 or now + duration
	operation.duration = duration
	operation.hitSet = move.Family == "attack" and {} or nil
	epoch.weapon.saberHitSet = operation.hitSet
	epoch.weapon.saberPreviousBlade = nil
	local hitSet = operation.hitSet
	local effectsEpoch = CaptureSaberMove(operation)

	if (guard) then
		CommitSaberGuardContact(self, guard, now)
		guard.reactionEpoch = CaptureSaberMove(operation)
	end

	if (operation.kind == "attack") then
		self:BeginBusy(duration, operation)
	end

	local accepted

	if (move.Family == "start" or move.Family == "transition") then
		hook.Run("ixMeleeWindup", self, duration, epoch.weapon)
	elseif (move.Family == "attack") then
		accepted = self:PublishSaberSwing(operation, hitSet)
	end

	if (move.Family != "attack") then
		accepted = self.nbSaber == operation
	end

	if (IsSaberMoveCurrent(self, operation, effectsEpoch)) then
		local activity

		if (move.Family == "attack") then
			activity = {
				start = effectsEpoch.start + duration * (epoch.weapon.saberHitStart or DEFAULT_HIT_START),
				finish = math.min(
					effectsEpoch.finish,
					effectsEpoch.start + duration * (epoch.weapon.saberHitEnd or DEFAULT_HIT_END)
				)
			}
		end

		epoch.weapon:SetNetVar("saberEffectsActive", activity)
	end

	return accepted
end

local REQUIRED_SABER_FAMILIES = {
	start = true,
	attack = true,
	transition = true,
	["return"] = true,
	bounce = true,
	deflect = true,
	parry = true,
	knockaway = true,
	broken_parry = true
}

function ENT:HasSaberAssets(weapon)
	local graph = self:GetSaberGraph(weapon)
	local style = graph and graph:GetStyle()
	if (!style) then return false end

	for moveID, move in pairs(style.Moves) do
		local _, binding = graph:GetMove(moveID)
		if (REQUIRED_SABER_FAMILIES[move.Family] and binding and binding.Mask == "upper_body"
			and !self:SupportsSaberMove(moveID, weapon)) then return false end
	end

	return weapon.GetSaberBladeGeometry and weapon:GetSaberBladeGeometry() != nil
end

function ENT:StartSaberAttack(def, target, chain)
	local weapon = self:GetCurrentWeapon()
	if (!self:CanRunSaberMelee(weapon) or self.nbSaber or self.nbSaberGuard or self.DoingMelee or self.meleeQueued
		or (self.meleeCooldownUntil or 0) > CurTime() or !self:HasSaberVisual(target)) then return false end

	chain = chain or {def}
	local plan = self:BuildSaberPlan(chain, weapon)
	if (!plan or #plan == 0 or !self:HasSaberAssets(weapon)) then return false end
	if (self:GuardStamina() < (weapon.saberStamina or DEFAULT_SABER_STAMINA)) then return false end

	local operation = {
		kind = "attack",
		weapon = weapon,
		action = self.nbAction,
		model = self:GetModel(),
		class = self:GetUnitClass(),
		labRunID = self.nbLabRunID,
		labGeneration = self.nbLabGeneration,
		target = target,
		plan = plan,
		index = 1,
		def = plan[1].def
	}

	self.nbSaber = operation
	self.nbMelee = operation
	self.DoingMelee = true

	if (operation.action) then
		self:AddActionCleanup(operation.action, operation, function(bot)
			bot:CancelSaberMelee(operation)
		end)
	end

	if (!self:SetSaberMove(operation, plan[1].moveID)) then
		self:CancelSaberMelee(operation)

		return false
	end

	return true
end

function ENT:PlaySaberAttack(def, target, chain)
	if (!self:StartSaberAttack(def, target, chain)) then return false end

	local operation = self.nbSaber
	local thread, main = coroutine.running()
	if (!thread or main) then return true end

	while (self.nbSaber == operation) do
		if (!self:CanRunSaberMelee(operation.weapon, operation)) then
			self:CancelSaberMelee(operation)

			return false
		end

		coroutine.yield()
	end

	return operation.completed == true
end

function ENT:UpdateSaberLayer(operation)
	local epoch = {
		moveID = operation.moveID,
		start = operation.start,
		finish = operation.finish,
		duration = operation.duration,
		weapon = operation.weapon,
		model = operation.model,
		class = operation.class,
		action = operation.action,
		labRunID = operation.labRunID,
		labGeneration = operation.labGeneration
	}

	local graph = self:GetSaberGraph(operation.weapon)
	local _, binding = graph:GetMove(operation.moveID)
	if (!binding or binding.Mask != "upper_body") then return false end

	local layer = operation.layer

	if (layer and !self:IsSaberLayerOwned(operation, layer, epoch)) then return false end

	if (!layer) then
		local sequence = self:LookupSequence(binding.Sequence)
		local occupied = {}

		for id = 0, MAX_OVERLAY_LAYERS do
			occupied[id] = NativeIsValidLayer(self, id)
			if (self.nbSaber != operation) then return false end
		end

		local id = self:AddGestureSequence(sequence, false)
		if (!isnumber(id) or id < 0 or occupied[id]) then return false end

		layer = {
			id = id,
			sequence = sequence,
			model = operation.model
		}
		operation.layer = layer

		if (self.nbSaber != operation) then
			self:RetireSaberLayer(operation)

			return false
		end

		if (!self:IsSaberLayerOwned(operation, layer, epoch)) then return false end
		self:SetLayerBlendIn(id, 0)
		if (!self:IsSaberLayerOwned(operation, layer, epoch)) then return false end
		self:SetLayerBlendOut(id, 0)
		if (!self:IsSaberLayerOwned(operation, layer, epoch)) then return false end

		layer.nextRate = 0
		self:SetLayerPlaybackRate(id, 0)
		if (!HasSaberLayerLease(self, layer, operation, epoch)) then return false end

		layer.rate = 0
		layer.nextRate = nil
		if (!self:IsSaberLayerOwned(operation, layer, epoch)) then return false end
	end

	local cycle = graph:GetCycle(operation.moveID, CurTime() - operation.start, operation.duration)
	if (!isnumber(cycle) or cycle != cycle or !self:IsSaberLayerOwned(operation, layer, epoch)) then return false end

	layer.nextCycle = cycle
	self:SetLayerCycle(layer.id, cycle)
	if (!HasSaberLayerLease(self, layer, operation, epoch)) then return false end

	layer.cycle = cycle
	layer.nextCycle = nil

	return self:IsSaberLayerOwned(operation, layer, epoch)
end

function ENT:UpdateSaberMelee()
	self:UpdateSaberRetiredLayers()
	self:UpdateSaberGuard()

	local operation = self.nbSaber
	if (!operation) then return end

	if (!self:CanRunSaberMelee(operation.weapon, operation)) then
		self:CancelSaberMelee(operation)

		return
	end

	if (operation.kind == "guard" and operation.finish > 0 and CurTime() >= operation.finish) then
		local receipt = self.nbSaberGuard
		local graph = self:GetSaberGraph(operation.weapon)
		if (!receipt or !self:SetSaberMove(operation, graph:GetDefenceMove(receipt.direction, "parry"), true)) then
			self:CancelSaberMelee(operation)

			return
		end
	end

	if (operation.kind != "guard" and operation.finish > 0 and CurTime() >= operation.finish) then
		operation.index = operation.index + 1
		local nextMove = operation.plan[operation.index]

		if (!nextMove) then
			local graph = self:GetSaberGraph(operation.weapon)
			local nextID = graph:GetNextMove(operation.moveID, nil, true)
			if (nextID != "LS_READY" or !self:SetSaberMove(operation, nextID, true)) then
				self:CancelSaberMelee(operation)

				return
			end

			operation.completed = true
			self.meleeCooldownUntil = math.max(
				self.meleeCooldownUntil or 0,
				CurTime() + math.max(operation.def.cooldown or 0, ATTACK_RECOVERY_TIME)
			)
			self:CancelSaberMelee(operation)

			return
		end

		local graph = self:GetSaberGraph(operation.weapon)
		local nextDefinition = graph:GetMove(nextMove.moveID)
		local returning = nextDefinition and nextDefinition.Family == "return"
		local expectedID = graph:GetNextMove(operation.moveID, !returning and nextMove.def.saberMove or nil, returning)
		if (expectedID != nextMove.moveID) then
			self:CancelSaberMelee(operation)

			return
		end

		operation.def = nextMove.def

		if (!self:SetSaberMove(operation, nextMove.moveID)) then
			self:CancelSaberMelee(operation)

			return
		end
	end

	if (!self:UpdateSaberLayer(operation)) then
		self:CancelSaberMelee(operation)

		return
	end

	operation.weapon:RunSaberHitTick()
end

local QUADRANT_OFFSETS = {
	Q_T = {0, 16},
	Q_TL = {-16, 16},
	Q_L = {-16, 16},
	Q_BL = {-16, -16},
	Q_BR = {16, -16},
	Q_R = {16, 16},
	Q_TR = {16, 16}
}
local ATTACK_EPOCH_TOLERANCE = 0.12

function ENT:GetObservedSaberThreat(attacker, weapon, captured)
	if (!self:HasSaberVisual(attacker)) then return end
	if (!self:GuardCovers(attacker) or !self:IsEnemyOf(attacker)) then return end

	local active = attacker.GetCurrentWeapon and attacker:GetCurrentWeapon()
		or attacker.GetActiveWeapon and attacker:GetActiveWeapon()
	if (!IsValid(weapon) or active != weapon or weapon:GetOwner() != attacker
		or !weapon.gratuaSaber or !weapon.GetSaberMoveID or !weapon.CanSaberCombat
		or !weapon:CanSaberCombat()) then return end

	local moveID = weapon:GetSaberMoveID()
	local move = weapon:GetSaberMove(moveID)
	if (!move) then return end

	local attackID = moveID
	if (move.Family == "start" or move.Family == "transition") then
		attackID = move.ChainAttack
	elseif (move.Family != "attack") then
		return
	end

	local attack = weapon:GetSaberMove(attackID)
	local offset = attack and attack.Family == "attack" and QUADRANT_OFFSETS[attack.StartQuadrant]
	if (!offset) then return end

	local start, deadline = weapon:GetSaberStart(), weapon:GetSaberEnd()
	if (!isnumber(start) or !isnumber(deadline) or start > CurTime() or deadline <= start) then return end

	local waiting = deadline <= CurTime()
	if (waiting and (!captured or (move.Family != "start" and move.Family != "transition")
		or moveID != captured.moveID or start != captured.start or deadline != captured.deadline
		or CurTime() >= deadline + ATTACK_EPOCH_TOLERANCE)) then return end

	local side = attacker:GetRight():Dot(self:GetRight()) * offset[1]
	local graph = self:GetSaberGraph()
	if (!graph) then return end

	return {
		attacker = attacker,
		weapon = weapon,
		operation = attacker.nbSaber,
		model = attacker:GetModel(),
		action = attacker.nbAction,
		labRunID = attacker.nbLabRunID,
		labGeneration = attacker.nbLabGeneration,
		moveID = moveID,
		start = start,
		deadline = deadline,
		attackID = attackID,
		hitSet = weapon.saberHitSet,
		waiting = waiting,
		direction = graph:SelectDefenceDirection(side, offset[2])
	}
end

function ENT:IsSaberGuardCurrent(receipt)
	if (!self.guard or !receipt or self.nbSaberGuard != receipt or !self:CanRunSaberMelee(receipt.weapon)
		or receipt.action != self.nbAction or receipt.class != self:GetUnitClass()
		or receipt.model != self:GetModel() or receipt.labRunID != self.nbLabRunID
		or receipt.labGeneration != self.nbLabGeneration or self:IsGuardBroken()) then return false end
	if (receipt.action and !self:IsActionCurrent(receipt.action)) then return false end

	local captured = receipt.source
	local source = self:GetObservedSaberThreat(captured.attacker, captured.weapon, !receipt.attackStart and captured or nil)
	if (self.nbSaberGuard != receipt or !source
		or source.operation != captured.operation or source.attackID != captured.attackID
		or source.model != captured.model or source.action != captured.action
		or source.labRunID != captured.labRunID or source.labGeneration != captured.labGeneration
		or source.direction != receipt.direction) then return false end

	if (source.moveID == captured.moveID and source.start == captured.start) then
		return source.deadline == captured.deadline and source.hitSet == captured.hitSet, source
	end
	if (source.moveID != captured.attackID) then return false end

	if (receipt.attackStart) then
		return source.start == receipt.attackStart and source.deadline == receipt.attackDeadline
			and source.hitSet == receipt.attackHitSet, source
	end
	if (source.start < captured.deadline
		or source.start > captured.deadline + ATTACK_EPOCH_TOLERANCE) then return false end

	receipt.attackStart = source.start
	receipt.attackDeadline = source.deadline
	receipt.attackHitSet = source.hitSet

	return true, source
end

function ENT:CancelSaberGuard()
	self.nbSaberGuard = nil
	self.guardUntil = nil
	self.parryEndAt = nil
	self.gestureLockUntil = nil
	self:TimerRemove("GuardDrain")
	self:TimerRemove("GuardParryOpen")
	self:TimerRemove("GuardParryClose")
	self:TimerRemove("GuardParryRecover")

	if (self.guardSpeedRestore and self.loco) then
		self.loco:SetDesiredSpeed(self.guardSpeedRestore)
		self.guardSpeedRestore = nil
	end

	if (self.nbSaber and self.nbSaber.kind == "guard") then
		self:CancelSaberMelee(self.nbSaber)
	end
end

function ENT:ReactToSaberWindup(attacker, windup, weapon)
	if (!self.guard or (self.guardChance or 0) <= 0 or self.nbSaberGuard
		or !self:CanRunSaberMelee(self:GetCurrentWeapon()) or self.nbSaber or !self:CanGuard()
		or (self.nextGuardAt or 0) > CurTime()) then return false end

	local source = self:GetObservedSaberThreat(attacker, weapon)
	if (!source or math.random() >= self.guardChance) then return false end

	local graph = self:GetSaberGraph()
	for _, family in ipairs({"parry", "knockaway", "broken_parry"}) do
		if (!self:SupportsSaberMove(graph:GetDefenceMove(source.direction, family))) then return false end
	end

	if (!self:HasSaberAssets(self:GetCurrentWeapon())) then return false end
	if (self:GuardStamina() <= 0) then return false end

	local parry = math.random() < (self.parryChance or 0)
	local delay = math.max(
		self.reactionTime,
		parry and (windup or 0) - self.parryWindow * PARRY_DELAY_FRACTION or 0
	)

	local receipt = {
		source = source,
		direction = source.direction,
		weapon = self:GetCurrentWeapon(),
		action = self.nbAction,
		class = self:GetUnitClass(),
		model = self:GetModel(),
		labRunID = self.nbLabRunID,
		labGeneration = self.nbLabGeneration,
		commitAt = CurTime() + delay,
		parry = parry,
		attackStart = source.moveID == source.attackID and source.start or nil,
		attackDeadline = source.moveID == source.attackID and source.deadline or nil,
		attackHitSet = source.moveID == source.attackID and source.hitSet or nil
	}

	self.nbSaberGuard = receipt
	self.nextGuardAt = CurTime() + self.guardCooldown

	if (receipt.action) then
		self:AddActionCleanup(receipt.action, receipt, function(bot)
			if (bot.nbSaberGuard == receipt) then
				bot:CancelSaberGuard()
			end
		end)
	end

	return true
end

function ENT:CommitSaberGuard(parry)
	local receipt = self.nbSaberGuard
	if (!self:IsSaberGuardCurrent(receipt) or self.nbSaber or !self:CanGuard()) then return false end

	local stamina = self:GuardStamina()
	if (stamina <= 0 or (parry and stamina < self.parryStamina)) then return false end

	local operation = {
		kind = "guard",
		weapon = receipt.weapon,
		action = receipt.action,
		model = receipt.model,
		class = receipt.class,
		labRunID = receipt.labRunID,
		labGeneration = receipt.labGeneration,
		def = {}
	}

	self.nbSaber = operation

	local graph = self:GetSaberGraph()
	if (!self:SetSaberMove(operation, graph:GetDefenceMove(receipt.direction, "parry"), true)) then
		self:CancelSaberMelee(operation)

		return false
	end

	receipt.committed = true
	receipt.drainAt = CurTime()

	if (parry) then
		self:ConsumeGuardStamina(self.parryStamina)
		self.parryEndAt = CurTime() + self.parryWindow
	else
		self.guardUntil = CurTime() + self.guardHoldTime

		if (!self.guardSpeedRestore and self.loco) then
			self.guardSpeedRestore = self.loco:GetDesiredSpeed()
			self.loco:SetDesiredSpeed(self.guardSpeedRestore * self.guardMoveScale)
		end
	end

	self:GuardSound(self.guardRaiseSounds)

	return true
end

function ENT:UpdateSaberGuard()
	local receipt = self.nbSaberGuard
	if (!receipt) then return end

	local current, source = self:IsSaberGuardCurrent(receipt)
	if (self.nbSaberGuard != receipt) then return end
	if (!current) then return self:CancelSaberGuard() end

	if (!receipt.committed) then
		if (CurTime() >= receipt.commitAt) then
			local committed = self:CommitSaberGuard(receipt.parry)
			if (self.nbSaberGuard == receipt and !committed) then
				self:CancelSaberGuard()
			end
		end

		return
	end

	if (!receipt.parry) then
		local deadline = source.deadline + (source.waiting and ATTACK_EPOCH_TOLERANCE or 0)
		self.guardUntil = math.max(self.guardUntil or 0, deadline)
	end

	if (self:IsGuarding()) then
		self:ConsumeGuardStamina(self.guardDrain * math.max(0, CurTime() - receipt.drainAt))
		receipt.drainAt = CurTime()
	end

	if (self:GuardStamina() <= 0 or (!self:IsGuarding() and !self:IsParryOpen())) then
		self:CancelSaberGuard()
	end
end

local function MatchesSaberReactionState(bot, operation, expected)
	return !expected or (expected.owner == bot and operation.model == expected.model
		and operation.moveID == expected.moveID and operation.start == expected.start
		and operation.finish == expected.deadline and operation.hitSet == expected.hitSet
		and operation.weapon.saberHitSet == expected.hitSet)
end

function ENT:ReactSaberAttack(family, expected, expectedOperation)
	local operation = self.nbSaber
	if (!operation or (expectedOperation and operation != expectedOperation)) then return false end

	local transaction = {epoch = CaptureSaberMove(operation)}
	if (!self:CanRunSaberMelee(transaction.epoch.weapon, operation)
		or !MatchesSaberReactionState(self, operation, expected)) then return false end

	local graph = self:GetSaberGraph()
	local moveID = graph:GetReactionMove(transaction.epoch.moveID, family)
	if (!moveID or !self:SupportsSaberMove(moveID)) then return false end

	transaction.plan = self:BuildSaberReactionPlan(moveID, transaction.epoch.weapon, operation.def)
	if (!transaction.plan or !MatchesSaberReactionState(self, operation, expected)) then return false end

	return self:SetSaberMove(operation, moveID, false, transaction)
end

function ENT:ResolveSaberGuard(damageInfo)
	local receipt, operation = self.nbSaberGuard, self.nbSaber
	if (!receipt or !receipt.committed or !operation or operation.kind != "guard") then return false end

	local transaction = {epoch = CaptureSaberMove(operation)}
	local captured = receipt.source
	local guard = {
		receipt = receipt,
		receiptSource = captured,
		direction = receipt.direction,
		guardUntil = self.guardUntil,
		parryEndAt = self.parryEndAt,
		guardBreakEnd = self.guardBreakEnd,
		staminaCurrent = self.guardStaminaCurrent,
		staminaAt = self.guardStaminaAt,
		staminaRegenAt = self.guardStaminaRegenAt,
		restoreSpeed = self.guardSpeedRestore,
		sourceEpoch = captured.operation and CaptureSaberMove(captured.operation)
	}
	local stored = weapons.GetStored("gc_saber_base")
	if (!guard.sourceEpoch) then
		if (!stored or !stored.CaptureSaberCombatMove or !stored.IsSaberCombatMoveCurrent) then return false end

		guard.sourceEpoch = stored.CaptureSaberCombatMove(captured.weapon)
		guard.sourceCurrent = stored.IsSaberCombatMoveCurrent
	end

	local current, source = self:IsSaberGuardCurrent(receipt)
	if (!current or !source or !guard.sourceEpoch
		or source.waiting or source.moveID != captured.attackID
		or (!self:IsGuarding() and !self:IsParryOpen()) or damageInfo:GetDamage() <= 0
		or damageInfo:IsFallDamage()
		or (!damageInfo:IsDamageType(DMG_SLASH) and !damageInfo:IsDamageType(DMG_CLUB))) then return false end

	guard.attackStart = receipt.attackStart
	guard.attackDeadline = receipt.attackDeadline
	guard.attackHitSet = receipt.attackHitSet

	if (ix.statusEffect and ix.statusEffect.IsStatusDamage(self)) then return false end
	if (damageInfo:GetAttacker() != captured.attacker or damageInfo:GetInflictor() != captured.weapon) then return false end

	local state = source.weapon:GetSaberHitState()
	if (!state or state.owner != source.attacker or state.moveID != source.moveID
		or state.start != source.start or state.deadline != source.deadline
		or state.hitSet != source.hitSet or !source.weapon:IsSaberHitStateCurrent(state)) then return false end

	local duration = source.weapon:GetSaberDuration(state.moveID)
	if (!isnumber(duration) or !(duration > 0 and duration < math.huge)) then return false end

	guard.source, guard.state = source, state
	guard.activeFrom = state.start + duration * (source.weapon.saberHitStart or DEFAULT_HIT_START)
	guard.activeUntil = math.min(state.deadline, state.start + duration * (source.weapon.saberHitEnd or DEFAULT_HIT_END))
	guard.parried = self:IsParryOpen()
	guard.stamina = self:GuardStamina()
	guard.cost = damageInfo:GetDamage() * self.guardStaminaMul
	guard.broken = !guard.parried and guard.stamina < guard.cost
	if (guard.broken) then guard.cost = guard.stamina end

	local graph = self:GetSaberGraph()
	local family = guard.broken and "broken_parry" or (guard.parried and "knockaway" or "parry")
	local moveID = graph:GetDefenceMove(guard.direction, family)
	transaction.guard = guard
	transaction.plan = self:BuildSaberReactionPlan(moveID, transaction.epoch.weapon, operation.def)
	if (!transaction.plan or !self:SetSaberMove(operation, moveID, false, transaction)
		or !guard.committed) then return false end

	for _, name in ipairs({"GuardDrain", "GuardParryOpen", "GuardParryClose", "GuardParryRecover"}) do
		if (self.nbSaberGuard or !IsSaberMoveCurrent(self, operation, guard.reactionEpoch)) then break end

		self:TimerRemove(name)
	end

	if (guard.restoreSpeed and self.loco and !self.nbSaberGuard
		and IsSaberMoveCurrent(self, operation, guard.reactionEpoch)) then
		self.loco:SetDesiredSpeed(guard.restoreSpeed)
	end

	if (guard.broken) then
		damageInfo:ScaleDamage(self.guardBreakDamageMul)
		hook.Run("MeleeGuardBreak", self, source.attacker)

		return false
	end

	if (stored and stored.ClashSaberAttacker) then
		stored.ClashSaberAttacker(receipt.weapon, source.attacker, guard.parried, source.weapon, state, source.operation)
	end

	local position = self:GuardClashPos(damageInfo)
	local normal = (self:WorldSpaceCenter() - position):GetNormalized()

	if (IsSaberMoveCurrent(self, operation, guard.reactionEpoch)) then
		receipt.weapon:DoHitFX(position, normal, nil, guard.parried, self)
	end

	if (guard.parried) then
		hook.Run("MeleeParry", self, source.attacker, receipt.weapon, true)
	else
		hook.Run("MeleeBlocked", self, source.attacker, damageInfo:GetDamage(), true)
	end

	return true
end

function ENT:BehaveUpdate(...)
	local core = scripted_ents.GetStored("nb_core")
	if (!core or !core.t) then return end

	core.t.BehaveUpdate(self, ...)
	self:UpdateSaberMelee()
end

local LegacyMeleeCombo = ENT.MeleeCombo

function ENT:MeleeCombo(enemy)
	if (!self:UsesSaberMelee()) then return LegacyMeleeCombo(self, enemy) end

	local names = self:MeleeComboChain()
	if (!names) then return false end

	local chain = {}

	for i = 1, #names do
		local def = self:GetMeleeAttack(names[i])
		if (!def or !def.saberMove) then return false end

		chain[i] = def
	end

	return self:PlaySaberAttack(chain[1], enemy, chain)
end
