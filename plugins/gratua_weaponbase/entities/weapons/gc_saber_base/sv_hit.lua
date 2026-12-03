local DEFAULT_DAMAGE = 24
local DEFAULT_POSTURE = 16
local DEFAULT_KNOCKBACK = 110
local DEFAULT_REACH = 96
local DEFAULT_RADIUS = 3
local DAMAGE_FORCE_SCALE = 80
local DEFAULT_HIT_START = 0.1
local DEFAULT_HIT_END = 0.9
local SABER_MOVE_SLOT = 0
local SABER_START_SLOT = 2
local SABER_END_SLOT = 3
local ENTITY = FindMetaTable("Entity")
local PLAYER = FindMetaTable("Player")
local NativeIsValid = ENTITY.IsValid
local NativeGetOwner = ENTITY.GetOwner
local NativeGetModel = ENTITY.GetModel
local NativeGetPos = ENTITY.GetPos
local NativeWorldSpaceCenter = ENTITY.WorldSpaceCenter
local NativeGetForward = ENTITY.GetForward
local NativeGetMetatable = getmetatable
local NativeGetDTString = ENTITY.GetDTString
local NativeGetDTFloat = ENTITY.GetDTFloat
local NativeSetDTString = ENTITY.SetDTString
local NativeSetDTFloat = ENTITY.SetDTFloat
local NativeGetActiveWeapon = PLAYER.GetActiveWeapon
local NativeGetAimVector = PLAYER.GetAimVector
local NativeAlive = PLAYER.Alive
local NativeCurTime = CurTime
local AXES = {
	forward = Vector(1, 0, 0),
	right = Vector(0, -1, 0),
	up = Vector(0, 0, 1)
}

local function Finite(value)
	return isnumber(value) and value == value and value > -math.huge and value < math.huge
end

local function FiniteVector(value)
	return isvector(value) and Finite(value.x) and Finite(value.y) and Finite(value.z)
end

local function FiniteAngle(value)
	return isangle(value) and Finite(value.p) and Finite(value.y) and Finite(value.r)
end

local function HasTerminalSaberContact(hitSet)
	return (hitSet.clash or hitSet.resolving or hitSet.worldContact) and true or false
end

function SWEP:GetSaberBladeGeometry()
	local owner = self:GetOwner()
	local element = self.WElements and self.WElements[self.trailElement]
	local axis = AXES[self.trailAxis]
	local length = self.trailLength
	local reach = self.saberReach or DEFAULT_REACH

	if (!IsValid(owner) or !element or !axis or element.type != "Model" or element.hide) then return end
	if (element.rel and element.rel != "") then return end
	if (!FiniteVector(element.pos) or !FiniteAngle(element.angle)) then return end
	if (!Finite(length) or length <= 0 or !Finite(reach) or reach <= 0 or length > reach) then return end

	local bone = owner:LookupBone(element.bone)
	if (!isnumber(bone) or bone < 0 or owner:GetBoneName(bone) != element.bone) then return end

	local matrix = owner:GetBoneMatrix(bone)
	if (!matrix) then return end

	local wrist = matrix:GetTranslation()
	local rotation = matrix:GetAngles()
	local eye = owner:EyePos()
	if (!FiniteVector(wrist) or !FiniteAngle(rotation) or !FiniteVector(eye)) then return end

	local orientation = Angle(rotation.p, rotation.y, rotation.r)
	local base = LocalToWorld(Vector(element.pos.x, -element.pos.y, element.pos.z), angle_zero, wrist, orientation)
	orientation:RotateAroundAxis(orientation:Up(), element.angle.y)
	orientation:RotateAroundAxis(orientation:Right(), element.angle.p)
	orientation:RotateAroundAxis(orientation:Forward(), element.angle.r)

	local tip = LocalToWorld(axis * length, angle_zero, base, orientation)
	if (!FiniteVector(base) or !FiniteVector(tip)) then return end
	if (eye:DistToSqr(wrist) > reach * reach or eye:DistToSqr(base) > reach * reach
		or eye:DistToSqr(tip) > reach * reach) then return end

	return {
		base = base,
		tip = tip,
		wrist = wrist,
		eye = eye,
		owner = owner,
		model = owner:GetModel()
	}
end

function SWEP:ApplySaberBladeContact(target, trace, state)
	if (!self:IsSaberHitStateCurrent(state) or !IsValid(target)
		or HasTerminalSaberContact(state.hitSet)) then return false end

	local owner = state.owner
	local riposte = self:IsStaggered(target)
	local critical = riposte or self:IsBackstab(owner, target)
	local multiplier = critical and self.riposteMul or 1

	if (owner.GetCharStat) then
		multiplier = multiplier * owner:GetCharStat("meleeDamage", 1)
	end

	local damageForce = (trace.HitPos - owner:EyePos()):GetNormalized()
		* (self.saberKnockback or DEFAULT_KNOCKBACK) * DAMAGE_FORCE_SCALE

	if (!self:IsSaberHitStateCurrent(state) or !IsValid(target)
		or HasTerminalSaberContact(state.hitSet)) then return false end

	local damage = DamageInfo()
	damage:SetAttacker(owner)
	damage:SetInflictor(self)
	damage:SetDamage((self.saberDamage or DEFAULT_DAMAGE) * multiplier)
	damage:SetDamageType(DMG_SLASH)
	damage:SetDamagePosition(trace.HitPos)
	damage:SetDamageForce(damageForce)

	target.ixGuardResult = nil
	state.hitSet.resolving = true
	target:TakeDamageInfo(damage)
	state.hitSet.resolving = nil

	local guard = target.ixGuardResult
	target.ixGuardResult = nil
	if (guard or !IsValid(target) or !self:IsSaberHitStateCurrent(state)) then return false end

	if (riposte) then
		self:ConsumeStagger(target)
	else
		self:AddPosture(target, self.saberPosture or DEFAULT_POSTURE, owner)
	end

	if (!self:IsSaberHitStateCurrent(state)) then return false end

	self:RefundOnHit()
	if (!self:IsSaberHitStateCurrent(state)) then return false end

	self:DoHitFX(trace.HitPos, trace.HitNormal, target, critical)
	if (!self:IsSaberHitStateCurrent(state)) then return false end

	hook.Run("MeleeHit", owner, self, target, critical)

	return self:IsSaberHitStateCurrent(state)
end

local MAX_BLADE_SAMPLES = 32
local MAX_FRAME_SAMPLES = 16
local MAX_SAMPLE_GAP = 0.12
local MAX_ORIGIN_STEP = 48
local MIN_HIT_RADIUS = 1
local MAX_HIT_RADIUS = 8
local MAX_CLASH_REACH = 128
local MAX_CLASH_QUERY = 64
local MAX_CLASH_CANDIDATES = 8
local CLASH_QUERY_RADIUS = MAX_CLASH_REACH
local CLASH_QUERY_BOUNDS = Vector(CLASH_QUERY_RADIUS, CLASH_QUERY_RADIUS, CLASH_QUERY_RADIUS)
local CLASH_STAMINA_COST = 4
local CLASH_EPSILON = 0.000001
local CLASH_FACING_COSINE = 0.5
local CLASH_PATH_RADIUS = 1
local CLASH_PATH_MINS = Vector(-CLASH_PATH_RADIUS, -CLASH_PATH_RADIUS, -CLASH_PATH_RADIUS)
local CLASH_PATH_MAXS = Vector(CLASH_PATH_RADIUS, CLASH_PATH_RADIUS, CLASH_PATH_RADIUS)
local CLASH_DIRECTIONS = {
	LS_A_TL2BR = "Q_TL",
	LS_A_L2R = "Q_L",
	LS_A_BL2TR = "Q_BL",
	LS_A_BR2TL = "Q_BR",
	LS_A_R2L = "Q_R",
	LS_A_TR2BL = "Q_TR",
	LS_A_T2B = "Q_T"
}

function SWEP:GetSaberClashDirection(state)
	local move = self:GetSaberMove(state.moveID)
	local direction = CLASH_DIRECTIONS[state.moveID]

	return move and move.Family == "attack" and direction == move.StartQuadrant and direction or nil
end

local function NativeSaberFacing(owner)
	return NativeGetMetatable(owner) == PLAYER and NativeGetAimVector(owner) or NativeGetForward(owner)
end

function SWEP:GetSaberClashPose(state)
	local owner = state.owner
	local position = owner:GetPos()
	local center = owner:WorldSpaceCenter()
	local facing = NativeGetMetatable(owner) == PLAYER and owner:GetAimVector() or owner:GetForward()
	if (!FiniteVector(position) or !FiniteVector(center) or !FiniteVector(facing)
		or facing:LengthSqr() <= CLASH_EPSILON) then return end

	return {
		position = Vector(position.x, position.y, position.z),
		center = Vector(center.x, center.y, center.z),
		facing = Vector(facing.x, facing.y, facing.z)
	}
end

local function IsSaberClashPoseCurrent(owner, pose)
	return pose.position:DistToSqr(NativeGetPos(owner)) == 0
		and pose.center:DistToSqr(NativeWorldSpaceCenter(owner)) == 0
		and pose.facing:DistToSqr(NativeSaberFacing(owner)) == 0
end

function SWEP:IsSaberClashEpochCurrent(state)
	local owner = state and state.owner
	if (!owner or !NativeIsValid(self) or !NativeIsValid(owner) or NativeGetMetatable(owner) != PLAYER) then return false end
	if (self.gratuaSaber != true or NativeGetOwner(self) != owner or NativeGetActiveWeapon(owner) != self
		or !NativeAlive(owner) or NativeGetModel(owner) != state.model
		or NativeGetDTString(self, SABER_MOVE_SLOT) != state.moveID
		or NativeGetDTFloat(self, SABER_START_SLOT) != state.start
		or NativeGetDTFloat(self, SABER_END_SLOT) != state.deadline
		or self.saberHitSet != state.hitSet) then return false end

	local now = NativeCurTime()

	return !owner.nbLabFrozen and !owner.ixEventSuspended and !owner.ixStaggered
		and owner.nbLabRunID == state.labRunID and owner.nbLabGeneration == state.labGeneration
		and (owner.dodgeInvulnUntil or 0) <= now
		and now >= state.activeFrom and now < state.activeUntil
end

function SWEP:GetSaberClashState(state)
	local hitSet = state and state.hitSet or self.saberHitSet
	local owner = state and state.owner or self:GetOwner()
	if (!IsValid(owner)) then return end

	local labRunID, labGeneration = owner.nbLabRunID, owner.nbLabGeneration
	state = self:GetSaberHitState(state)
	if (!state or state.owner != owner or state.hitSet != hitSet
		or self.gratuaSaber != true or state.hitSet.worldContact
		or state.hitSet.clash or state.hitSet.resolving) then return end

	local duration = self:GetSaberDuration(state.moveID)
	if (!Finite(duration)) then return end

	state.activeFrom = state.start + duration * (self.saberHitStart or DEFAULT_HIT_START)
	state.activeUntil = math.min(state.deadline, state.start + duration * (self.saberHitEnd or DEFAULT_HIT_END))
	state.labRunID, state.labGeneration = labRunID, labGeneration
	state.direction = self:GetSaberClashDirection(state)
	if (!state.direction) then return end

	return self:IsSaberClashCurrent(state) and state or nil
end

function SWEP:IsSaberClashCurrent(state)
	return state != nil and self:IsSaberClashEpochCurrent(state)
		and self:IsSaberHitStateCurrent(state) and self:IsSaberClashEpochCurrent(state)
end

function SWEP:GetSaberClashStamina(state)
	if (!ix.config.Get("staminaEnabled", true)) then return math.huge end

	local stamina = ix.stamina.Get(state.owner)

	return Finite(stamina) and stamina or 0
end

local function IsSaberPairCurrent(weapon, state, other, opposing)
	if (ix.projectile.AreAllies(state.owner, opposing.owner)
		or ix.projectile.AreAllies(opposing.owner, state.owner)) then return false end
	if (ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(state.owner, opposing.owner)) then return false end

	return weapon:IsSaberClashCurrent(state) and other:IsSaberClashCurrent(opposing)
		and weapon:IsSaberClashEpochCurrent(state) and other:IsSaberClashEpochCurrent(opposing)
end

local function SameSaberBladeEpoch(first, second)
	return first and second and first.owner == second.owner and first.model == second.model
		and first.moveID == second.moveID and first.start == second.start
		and first.deadline == second.deadline and first.hitSet == second.hitSet
end

function SWEP:GetSaberBladeSample(state)
	local cached = self.saberBladeSample
	local now = NativeCurTime()

	if (self.gratuaSaber and cached and cached.sampledAt == now
		and SameSaberBladeEpoch(cached.state, state)
		and cached.length == self.trailLength and cached.axis == self.trailAxis) then return cached.blade end

	local acquisition = {state = state, sampledAt = now, length = self.trailLength, axis = self.trailAxis}

	if (self.gratuaSaber) then
		self.saberBladeSample = acquisition
	end

	local blade = self:GetSaberBladeGeometry()
	if (!blade or blade.owner != state.owner or blade.model != state.model
		or !self:IsSaberHitStateCurrent(state)) then return end

	blade.origin = blade.owner:GetPos()
	if (!FiniteVector(blade.origin) or !self:IsSaberHitStateCurrent(state)
		or !FiniteVector(blade.eye) or !FiniteVector(blade.wrist)
		or !FiniteVector(blade.base) or !FiniteVector(blade.tip)) then return end

	local reach = self.saberReach or DEFAULT_REACH
	if (!Finite(reach) or reach <= 0 or blade.eye:DistToSqr(blade.wrist) > reach * reach
		or blade.eye:DistToSqr(blade.base) > reach * reach
		or blade.eye:DistToSqr(blade.tip) > reach * reach) then return end

	blade.state, blade.sampledAt = state, now
	blade.length, blade.axis = self.trailLength, self.trailAxis

	if (self.saberBladeSample == acquisition) then
		acquisition.blade = blade
	end

	return blade
end

function SWEP:PrepareSaberAttackClash(state, weapon, opposing)
	if (!IsSaberPairCurrent(self, state, weapon, opposing)) then return end

	local direction = self:GetSaberClashDirection(state)
	if (!direction or direction != state.direction or direction != opposing.direction
		or weapon:GetSaberClashDirection(opposing) != direction) then return end

	local firstReach, secondReach = self.saberReach or DEFAULT_REACH, weapon.saberReach or DEFAULT_REACH
	if (!Finite(firstReach) or !Finite(secondReach) or firstReach <= 0 or secondReach <= 0
		or firstReach > MAX_CLASH_REACH or secondReach > MAX_CLASH_REACH) then return end

	local reach = math.min(firstReach, secondReach)
	local first = self:GetSaberClashPose(state)
	local second = weapon:GetSaberClashPose(opposing)
	if (!first or !second) then return end

	local delta = second.center - first.center
	local distance = delta:LengthSqr()
	if (!Finite(distance) or distance <= CLASH_EPSILON or distance > reach * reach
		or first.position:DistToSqr(second.position) > reach * reach) then return end

	local normal = delta:GetNormalized()
	if (first.facing:GetNormalized():Dot(normal) < CLASH_FACING_COSINE
		or second.facing:GetNormalized():Dot(-normal) < CLASH_FACING_COSINE) then return end

	local trace = util.TraceHull({
		start = first.center,
		endpos = second.center,
		mins = CLASH_PATH_MINS,
		maxs = CLASH_PATH_MAXS,
		mask = MASK_SHOT_HULL,
		ignoreworld = false,
		whitelist = false,
		filter = {state.owner, opposing.owner, self, weapon}
	})
	if (trace.Hit or trace.HitWorld or trace.StartSolid or trace.AllSolid) then return end

	if (!IsSaberPairCurrent(self, state, weapon, opposing)
		or self:GetSaberClashDirection(state) != direction
		or weapon:GetSaberClashDirection(opposing) != direction) then return end

	if (!self:IsSaberClashEpochCurrent(state) or !weapon:IsSaberClashEpochCurrent(opposing)
		or (self.saberReach or DEFAULT_REACH) != firstReach
		or (weapon.saberReach or DEFAULT_REACH) != secondReach
		or !IsSaberClashPoseCurrent(state.owner, first)
		or !IsSaberClashPoseCurrent(opposing.owner, second)) then return end

	return {
		position = (first.center + second.center) * 0.5,
		normal = -normal,
		distance = first.position:DistToSqr(second.position)
	}
end

function SWEP:GetSaberClashCandidates(state)
	local cached = self.saberClashQuery
	local now = NativeCurTime()
	local origin = state.owner:GetPos()
	if (!FiniteVector(origin) or !self:IsSaberClashCurrent(state)) then return {} end

	local nearby = cached and cached.sampledAt == now and SameSaberBladeEpoch(cached.state, state)
		and cached.origin:DistToSqr(origin) == 0 and cached.nearby
	if (!nearby) then
		nearby = ents.FindInBox(origin - CLASH_QUERY_BOUNDS, origin + CLASH_QUERY_BOUNDS)

		if (self:IsSaberClashEpochCurrent(state)) then
			self.saberClashQuery = {sampledAt = now, state = state, origin = origin, nearby = nearby}
		end
	end

	if (#nearby > MAX_CLASH_QUERY) then return {} end

	local nearest = {}

	for index = 1, #nearby do
		local actor = nearby[index]
		if (!IsValid(actor) or actor == state.owner) then continue end

		local weapon = actor:IsPlayer() and actor:GetActiveWeapon()
			or actor.isGratuaNextbot and actor:GetCurrentWeapon()
		if (!IsValid(weapon) or weapon == self or weapon.gratuaSaber != true) then continue end

		local opposing = weapon:GetSaberClashState()
		if (!opposing or opposing.direction != state.direction) then continue end

		if (self:GetSaberClashStamina(state) < CLASH_STAMINA_COST
			or weapon:GetSaberClashStamina(opposing) < CLASH_STAMINA_COST) then continue end

		local contact = self:PrepareSaberAttackClash(state, weapon, opposing)
		if (!contact) then continue end

		local distance = contact.distance
		local insert = #nearest + 1
		if (insert > MAX_CLASH_CANDIDATES and distance >= nearest[MAX_CLASH_CANDIDATES].distance) then continue end

		insert = math.min(insert, MAX_CLASH_CANDIDATES)

		while (insert > 1 and distance < nearest[insert - 1].distance) do
			nearest[insert] = nearest[insert - 1]
			insert = insert - 1
		end

		nearest[insert] = {weapon = weapon, state = opposing, distance = distance}
	end

	return nearest
end

function SWEP:IsSaberClashCommitCurrent(state)
	if (!self:IsSaberClashEpochCurrent(state)) then return false end

	local pair = state.hitSet.clash
	if (!pair or pair.state.hitSet.clash != pair or pair.opposingState.hitSet.clash != pair) then return false end

	return pair.weapon:PrepareSaberAttackClash(pair.state, pair.opposingWeapon, pair.opposingState) != nil
end

local IsSaberClashCommitCurrent = SWEP.IsSaberClashCommitCurrent

function SWEP:SpendSaberClashStamina(state, amount)
	if (!self:IsSaberClashCommitCurrent(state)) then return false end

	return ix.stamina.Consume(state.owner, amount, IsSaberClashCommitCurrent, self, state)
end

function SWEP:ReactSaberBladeClash(state)
	local graph = self:GetSaberGraph()
	local moveID = graph and graph:GetReactionMove(state.moveID, "bounce")
	if (!moveID or !self:SupportsSaberMove(moveID)) then return false end

	local duration = self:GetSaberDuration(moveID)
	if (!Finite(duration) or duration <= 0 or !self:IsSaberClashCurrent(state)) then return false end

	local now = NativeCurTime()
	NativeSetDTString(self, SABER_MOVE_SLOT, moveID)
	NativeSetDTFloat(self, SABER_START_SLOT, now)
	NativeSetDTFloat(self, SABER_END_SLOT, now + duration)
	self.saberHitSet = nil
	self.saberPreviousBlade = nil
	self.saberQueuedAttack = nil

	return true
end

local function CanReserveSaberPair(state, opposing)
	return !HasTerminalSaberContact(state.hitSet) and !HasTerminalSaberContact(opposing.hitSet)
		and !state.hitSet[opposing.owner] and !opposing.hitSet[state.owner]
end

function SWEP:ResolveSaberBladeClash(candidate, _, _, state)
	local weapon, opposing = candidate.weapon, candidate.state
	if (!CanReserveSaberPair(state, opposing)) then return HasTerminalSaberContact(state.hitSet) end
	if (!IsSaberPairCurrent(self, state, weapon, opposing)
		or self:GetSaberClashStamina(state) < CLASH_STAMINA_COST
		or weapon:GetSaberClashStamina(opposing) < CLASH_STAMINA_COST
		or !IsSaberPairCurrent(self, state, weapon, opposing)) then return false end
	local contact = self:PrepareSaberAttackClash(state, weapon, opposing)
	if (!contact) then return false end

	if (!CanReserveSaberPair(state, opposing)) then return HasTerminalSaberContact(state.hitSet) end

	local pair = {weapon = self, state = state, opposingWeapon = weapon, opposingState = opposing}
	state.hitSet.clash, opposing.hitSet.clash = pair, pair

	if (!self:SpendSaberClashStamina(state, CLASH_STAMINA_COST) or !self:IsSaberClashCommitCurrent(state)
		or !weapon:SpendSaberClashStamina(opposing, CLASH_STAMINA_COST) or !self:IsSaberClashCommitCurrent(state)) then
		return true
	end

	contact = self:PrepareSaberAttackClash(state, weapon, opposing)
	if (!contact) then return true end

	self:DoHitFX(contact.position, contact.normal, nil, false, opposing.owner)

	if (self:IsSaberClashCurrent(state)) then
		self:ReactSaberBladeClash(state)
	end

	if (weapon:IsSaberClashCurrent(opposing)) then
		weapon:ReactSaberBladeClash(opposing)
	end

	return true
end

local function IgnoreEntities()
	return false
end

function SWEP:ClashSaberBlade(trace, state, blade, radius)
	if (!self:IsSaberHitStateCurrent(state) or HasTerminalSaberContact(state.hitSet)) then return end

	state.hitSet.worldContact = true
	self.saberPreviousBlade = nil

	if (self:IsSaberHitStateCurrent(state)) then
		self:ReactSaberAttack("bounce")
	end
end

function SWEP:GetSaberTraceData(radius, state, worldOnly)
	if (state.traceRadius != radius) then
		local mins = Vector(-radius, -radius, -radius)
		local maxs = Vector(radius, radius, radius)
		local owner, hitSet = state.owner, state.hitSet

		state.traceRadius = radius
		state.worldTrace = {
			mins = mins,
			maxs = maxs,
			mask = MASK_SHOT_HULL,
			filter = IgnoreEntities
		}
		state.entityTrace = {
			mins = mins,
			maxs = maxs,
			mask = MASK_SHOT_HULL,
			filter = function(target)
				return target != owner and target != self and !hitSet[target]
					and ix.projectile.CanDamage(target) and !ix.projectile.AreAllies(owner, target)
			end
		}
	end

	return worldOnly and state.worldTrace or state.entityTrace
end

function SWEP:CheckSaberWorldSegment(first, last, radius, state, blade)
	local data = self:GetSaberTraceData(radius, state, true)
	data.start, data.endpos = first, last

	local trace = util.TraceHull(data)
	if (trace.HitWorld or trace.StartSolid or trace.AllSolid) then
		self:ClashSaberBlade(trace, state, blade, radius)

		return false
	end

	return self:IsSaberHitStateCurrent(state) and !HasTerminalSaberContact(state.hitSet)
end

function SWEP:TraceSaberBladeSegment(first, last, blade, radius, state)
	if (!self:IsSaberHitStateCurrent(state) or HasTerminalSaberContact(state.hitSet)) then return false end

	local hitSet = state.hitSet
	local data = self:GetSaberTraceData(radius, state, false)
	data.start, data.endpos = first, last

	local trace = util.TraceHull(data)

	if (!self:IsSaberHitStateCurrent(state) or HasTerminalSaberContact(hitSet)) then return false end

	local target = trace.Entity

	if (trace.HitWorld) then
		self:ClashSaberBlade(trace, state, blade, radius)

		return false
	end

	if (!self:IsSaberHitStateCurrent(state) or HasTerminalSaberContact(hitSet)) then return false end

	if (IsValid(target) and !trace.HitWorld and !hitSet[target]) then
		hitSet[target] = true

		local operation = state.owner.nbSaber
		local continued = self:ApplySaberBladeContact(target, trace, state)

		if (continued and self.IsSaberContactCurrent
			and self:IsSaberContactCurrent(state, operation) and IsValid(target)) then
			self:DoHitFX(trace.HitPos, trace.HitNormal, target, false)
		end

		return continued and self:IsSaberHitStateCurrent(state) and !HasTerminalSaberContact(hitSet)
	end

	return self:IsSaberHitStateCurrent(state) and !HasTerminalSaberContact(hitSet)
end

function SWEP:GetSaberHitState(expected)
	if (!IsValid(self) or !self:CanSaberCombat() or !istable(self.saberHitSet)) then return end

	local moveID = self:GetSaberMoveID()
	local move = self:GetSaberMove(moveID)
	if (!move or move.Family != "attack" or !self:SupportsSaberMove(moveID)) then return end

	local start = self:GetSaberStart()
	local deadline = self:GetSaberEnd()
	local duration = self:GetSaberDuration(moveID)
	local activeStart = self.saberHitStart or DEFAULT_HIT_START
	local activeEnd = self.saberHitEnd or DEFAULT_HIT_END
	local now = CurTime()
	if (!Finite(start) or !Finite(deadline) or !Finite(duration) or duration <= 0) then return end
	if (!Finite(activeStart) or !Finite(activeEnd) or activeStart < 0 or activeEnd > 1
		or activeEnd <= activeStart) then return end
	if (now < start + duration * activeStart or now >= math.min(deadline, start + duration * activeEnd)) then
		return
	end

	local model = self:GetOwner():GetModel()
	local owner = self:GetOwner()

	if (expected and (expected.moveID != moveID or expected.start != start
		or expected.deadline != deadline or expected.hitSet != self.saberHitSet
		or expected.owner != owner or expected.model != model)) then return end

	if (expected) then return expected end

	return {
		moveID = moveID,
		start = start,
		deadline = deadline,
		hitSet = self.saberHitSet,
		model = model,
		owner = owner
	}
end

function SWEP:IsSaberHitStateCurrent(state)
	if (!state) then return false end

	return self:GetSaberHitState(state) != nil
end

function SWEP:RunSaberHitTick()
	local initialHitSet = self.saberHitSet
	local state = self:GetSaberHitState()
	if (!state or state.hitSet.worldContact or state.hitSet.clash or state.hitSet.resolving) then
		if (self.saberHitSet == initialHitSet) then
			self.saberPreviousBlade = nil
		end

		return
	end

	local clashState = self.gratuaSaber and self:GetSaberClashState(state)
	if (clashState) then
		local candidates = self:GetSaberClashCandidates(clashState)

		for _, candidate in ipairs(candidates) do
			if (self:ResolveSaberBladeClash(candidate, nil, nil, clashState)) then return end
		end
	end

	if (!self:IsSaberHitStateCurrent(state) or HasTerminalSaberContact(state.hitSet)) then return end

	local blade = self:GetSaberBladeSample(state)
	if (!blade) then
		if (self.saberHitSet == state.hitSet) then
			self.saberPreviousBlade = nil
		end

		return
	end

	local radius = self.saberHitRadius or DEFAULT_RADIUS
	if (!Finite(radius) or radius < MIN_HIT_RADIUS or radius > MAX_HIT_RADIUS) then
		self.saberPreviousBlade = nil

		return
	end

	local previous = self.saberPreviousBlade
	if (!previous or previous.owner != blade.owner or previous.model != blade.model
		or previous.length != blade.length or previous.axis != blade.axis
		or !self:IsSaberHitStateCurrent(previous.state)
		or blade.sampledAt - previous.sampledAt > MAX_SAMPLE_GAP
		or blade.sampledAt < previous.sampledAt
		or blade.origin:DistToSqr(previous.origin) > MAX_ORIGIN_STEP * MAX_ORIGIN_STEP) then
		previous = blade
	end

	local spacing = radius * 2
	local samples = math.ceil(self.trailLength / spacing)
	if (samples > MAX_BLADE_SAMPLES) then return end

	local travel = math.sqrt(math.max(previous.base:DistToSqr(blade.base), previous.tip:DistToSqr(blade.tip)))
	local frames = math.max(1, math.ceil(travel / spacing))
	if (frames > MAX_FRAME_SAMPLES) then
		previous = blade
		frames = 1
	end

	if (!self:IsSaberHitStateCurrent(state) or self.saberHitSet != state.hitSet
		or HasTerminalSaberContact(state.hitSet)) then return end

	self.saberPreviousBlade = blade

	if (!self:IsSaberHitStateCurrent(state) or HasTerminalSaberContact(state.hitSet)) then return end

	local sampleStarts, sampleEnds = {}, {}

	for frame = 1, frames do
		local firstBase = LerpVector((frame - 1) / frames, previous.base, blade.base)
		local firstTip = LerpVector((frame - 1) / frames, previous.tip, blade.tip)
		local lastBase = LerpVector(frame / frames, previous.base, blade.base)
		local lastTip = LerpVector(frame / frames, previous.tip, blade.tip)
		local wrist = LerpVector(frame / frames, previous.wrist, blade.wrist)
		local eye = LerpVector(frame / frames, previous.eye, blade.eye)
		if (!self:CheckSaberWorldSegment(eye, wrist, radius, state)
			or !self:CheckSaberWorldSegment(wrist, lastBase, radius, state)
			or !self:CheckSaberWorldSegment(lastBase, lastTip, radius, state, blade)) then return end

		for sample = 0, samples do
			local first = LerpVector(sample / samples, firstBase, firstTip)
			local last = LerpVector(sample / samples, lastBase, lastTip)
			sampleStarts[sample + 1], sampleEnds[sample + 1] = first, last

			if (!self:CheckSaberWorldSegment(first, last, radius, state, blade)) then return end
		end

		if (!self:TraceSaberBladeSegment(lastBase, lastTip, blade, radius, state)) then return end

		for sample = 0, samples do
			if (!self:TraceSaberBladeSegment(
				sampleStarts[sample + 1],
				sampleEnds[sample + 1],
				blade,
				radius,
				state
			)) then return end
		end
	end
end
