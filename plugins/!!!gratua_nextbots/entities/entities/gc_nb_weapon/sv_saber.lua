ENT.saberHitRadius = 6

local BLADE_METHODS = {
	"DoSaberHitFX",
	"DoHitFX",
	"GetSaberBladeGeometry",
	"GetSaberBladeSample",

	"GetSaberHitState",
	"IsSaberHitStateCurrent",
	"RunSaberHitTick",
	"CheckSaberWorldSegment",
	"TraceSaberBladeSegment",
	"ClashSaberBlade",

	"GetSaberClashCandidates",
	"GetSaberClashDirection",
	"GetSaberClashPose",
	"PrepareSaberAttackClash",
	"IsSaberClashCommitCurrent",
	"ResolveSaberBladeClash",
	"IsSaberClashCurrent"
}
local UNIT_CLASS_SLOT = 2
local WEP_OWNER_SLOT = 0
local DEFAULT_HIT_START = 0.1
local DEFAULT_HIT_END = 0.9
local ENTITY = FindMetaTable("Entity")
local NativeIsValid = ENTITY.IsValid
local NativeGetModel = ENTITY.GetModel
local NativeGetClass = ENTITY.GetClass
local NativeGetOwner = ENTITY.GetOwner
local NativeGetDTString = ENTITY.GetDTString
local NativeGetDTEntity = ENTITY.GetDTEntity
local NativeHealth = ENTITY.Health
local NativeIsWorld = ENTITY.IsWorld
local NativeCurTime = CurTime
local NativeTakeDamageInfo = ENTITY.TakeDamageInfo
local DAMAGE = FindMetaTable("CTakeDamageInfo")
local NativeDamageInfo = DamageInfo
local NativeSetAttacker = DAMAGE.SetAttacker
local NativeSetInflictor = DAMAGE.SetInflictor
local NativeSetDamage = DAMAGE.SetDamage
local NativeSetBaseDamage = DAMAGE.SetBaseDamage
local NativeSetMaxDamage = DAMAGE.SetMaxDamage
local NativeSetDamageBonus = DAMAGE.SetDamageBonus
local NativeSetAmmoType = DAMAGE.SetAmmoType
local NativeSetDamageType = DAMAGE.SetDamageType
local NativeSetDamagePosition = DAMAGE.SetDamagePosition
local NativeSetReportedPosition = DAMAGE.SetReportedPosition
local NativeSetDamageForce = DAMAGE.SetDamageForce
local NativeSetDamageCustom = DAMAGE.SetDamageCustom

for _, name in ipairs(BLADE_METHODS) do
	ENT[name] = function(self, ...)
		local stored = weapons.GetStored("gc_saber_base")
		local method = stored and stored[name]
		if (!method) then return end

		return method(self, ...)
	end
end

function ENT:GetSaberGraph()
	local owner = self:GetOwner()

	return IsValid(owner) and owner.GetSaberGraph and owner:GetSaberGraph(self) or nil
end

function ENT:GetSaberStyle()
	local graph = self:GetSaberGraph()
	if (!graph) then return end

	return graph:GetStyle()
end

function ENT:GetSaberMove(moveID)
	local graph = self:GetSaberGraph()
	if (!graph) then return end

	return graph:GetMove(moveID)
end

function ENT:GetSaberDuration(moveID)
	local graph = self:GetSaberGraph()
	if (!graph) then return end

	return graph:GetDuration(moveID)
end

function ENT:GetSaberMoveID()
	local owner = self:GetOwner()
	local operation = IsValid(owner) and owner.nbSaber

	return operation and operation.weapon == self and operation.moveID or "LS_READY"
end

function ENT:GetSaberStart()
	local owner = self:GetOwner()
	local operation = IsValid(owner) and owner.nbSaber

	return operation and operation.weapon == self and operation.start or 0
end

function ENT:GetSaberEnd()
	local owner = self:GetOwner()
	local operation = IsValid(owner) and owner.nbSaber

	return operation and operation.weapon == self and operation.finish or 0
end

function ENT:SupportsSaberMove(moveID)
	local owner = self:GetOwner()

	return IsValid(owner) and owner.SupportsSaberMove and owner:SupportsSaberMove(moveID, self) or false
end

function ENT:CanSaberCombat()
	local owner = self:GetOwner()
	local operation = IsValid(owner) and owner.nbSaber

	return self:GetClass() == "gc_nb_weapon" and operation and owner.CanRunSaberMelee
		and owner:CanRunSaberMelee(self, operation) or false
end

function ENT:ReactSaberAttack(family, state)
	local owner = self:GetOwner()

	return IsValid(owner) and owner.ReactSaberAttack and owner:ReactSaberAttack(family, state) or false
end

function ENT:GetSaberTraceData(radius, state, worldOnly)
	local stored = weapons.GetStored("gc_saber_base")
	if (!stored or !stored.GetSaberTraceData) then return end

	local data = stored.GetSaberTraceData(self, radius, state, worldOnly)
	if (worldOnly or state.nbTraceFilter == data.filter) then return data end

	local owner = state.owner
	local original = data.filter
	local filter = function(target)
		if (!IsValid(target) or target == owner or target == self or state.hitSet[target]) then return false end
		if (ix.nbLab and ix.nbLab.CanInteract and !ix.nbLab.CanInteract(owner, target)) then return false end
		if (!owner:IsValidMeleeVictim(target)) then return false end

		return target.isGratuaNextbot == true or original(target)
	end
	state.nbTraceFilter = filter
	data.filter = filter

	return data
end

local function OwnsSaberContact(weapon, state, operation)
	local owner = state.owner

	return operation and owner.nbSaber == operation and operation.weapon == weapon
		and operation.moveID == state.moveID and operation.start == state.start
		and operation.finish == state.deadline and operation.hitSet == state.hitSet
		and weapon.saberHitSet == state.hitSet and operation.model == state.model
		and operation.action == owner.nbAction and operation.labRunID == owner.nbLabRunID
		and operation.labGeneration == owner.nbLabGeneration
end

local function HasSaberNativeEligibility(weapon, state, operation)
	local owner = state.owner
	if (!OwnsSaberContact(weapon, state, operation) or !NativeIsValid(weapon)
		or !NativeIsValid(owner) or NativeHealth(owner) <= 0
		or owner.nbLabFrozen or owner.nbStunned != nil or owner.ixEventSuspended
		or !owner.BehaveThread or coroutine.status(owner.BehaveThread) == "dead") then return false end

	if (NativeGetModel(owner) != state.model or NativeGetDTString(owner, UNIT_CLASS_SLOT) != operation.class
		or NativeGetClass(weapon) != "gc_nb_weapon" or weapon.gratuaSaber != true
		or owner.equippedWeapon != weapon or NativeGetOwner(weapon) != owner
		or NativeGetDTEntity(weapon, WEP_OWNER_SLOT) != owner) then return false end

	local now = NativeCurTime()
	local duration = operation.duration
	local activeStart = weapon.saberHitStart or DEFAULT_HIT_START
	local activeEnd = weapon.saberHitEnd or DEFAULT_HIT_END
	if (!isnumber(duration) or duration <= 0 or !isnumber(activeStart) or !isnumber(activeEnd)
		or activeStart < 0 or activeEnd > 1 or activeEnd <= activeStart) then return false end

	if (now < state.start + duration * activeStart
		or now >= math.min(state.deadline, state.start + duration * activeEnd)
		or (owner.dodgeInvulnUntil or 0) > now) then return false end

	if (operation.action and (operation.action.finished
		or (operation.action.deadline and now >= operation.action.deadline))) then return false end

	return true
end

local function HasSaberBodyContactEligibility(weapon, state, operation)
	return HasSaberNativeEligibility(weapon, state, operation)
		and !state.hitSet.clash and !state.hitSet.worldContact
end

function ENT:IsSaberContactCurrent(state, operation)
	if (!state or !IsValid(state.owner) or !OwnsSaberContact(self, state, operation)
		or !self:IsSaberHitStateCurrent(state)) then return false end

	return HasSaberBodyContactEligibility(self, state, operation)
end

function ENT:IsSaberClashEpochCurrent(state)
	return state != nil and HasSaberNativeEligibility(self, state, state.operation)
end

function ENT:GetSaberClashState(state)
	local owner = self:GetOwner()
	local operation = IsValid(owner) and owner.nbSaber
	local stored = weapons.GetStored("gc_saber_base")
	if (!operation or !stored) then return end

	state = state or self:GetSaberHitState()
	if (!state) then return end

	state.operation = operation

	return stored.GetSaberClashState(self, state)
end

function ENT:GetSaberClashStamina(state)
	local stamina = state.owner:GuardStamina()

	return isnumber(stamina) and stamina == stamina and stamina >= 0 and stamina < math.huge and stamina or 0
end

function ENT:SpendSaberClashStamina(state, amount)
	if (!self:IsSaberClashCurrent(state)) then return false end

	local owner = state.owner
	local stamina = self:GetSaberClashStamina(state)
	if (stamina < amount or !self:IsSaberClashCommitCurrent(state)
		or !HasSaberNativeEligibility(self, state, state.operation)) then return false end

	local now = NativeCurTime()
	owner.guardStaminaCurrent = math.max(0, stamina - amount)
	owner.guardStaminaAt = now
	owner.guardStaminaRegenAt = now + owner.guardStaminaRegenDelay

	return true
end

function ENT:ReactSaberBladeClash(state)
	local owner, operation = state.owner, state.operation
	local graph = owner:GetSaberGraph(self)
	local moveID = graph and graph:GetReactionMove(state.moveID, "bounce")
	if (!moveID) then return false end

	local plan = owner:BuildSaberReactionPlan(moveID, self, operation.def)
	local duration = graph:GetDuration(moveID)
	if (!plan or !isnumber(duration) or !(duration > 0 and duration < math.huge)
		or !self:IsSaberClashCurrent(state)) then return false end

	owner:RetireSaberLayer(operation)
	if (!self:IsSaberClashCurrent(state)) then return false end

	operation.kind, operation.plan, operation.index = "reaction", plan, 1
	operation.moveID = moveID
	operation.start = NativeCurTime()
	operation.duration = duration
	operation.finish = operation.start + duration
	operation.hitSet = nil
	self.saberHitSet = nil
	self.saberPreviousBlade = nil
	self:SetNetVar("saberEffectsActive", nil)

	return true
end

ENT.RecordSaberContactDamage = nil
ENT.TakeSaberContactDamage = nil

local function CommitSaberContactDamage(target, payload)
	local damage = NativeDamageInfo()
	NativeSetAttacker(damage, payload.owner)
	NativeSetInflictor(damage, payload.weapon)
	NativeSetDamage(damage, payload.amount)
	NativeSetBaseDamage(damage, payload.amount)
	NativeSetMaxDamage(damage, payload.amount)
	NativeSetDamageBonus(damage, 0)
	NativeSetAmmoType(damage, -1)
	NativeSetDamageType(damage, DMG_SLASH)
	NativeSetDamagePosition(damage, payload.position)
	NativeSetReportedPosition(damage, payload.position)
	NativeSetDamageForce(damage, payload.force)
	NativeSetDamageCustom(damage, 0)
	NativeTakeDamageInfo(target, damage)
end

local function DispatchSaberContactDamage(weapon, target, payload, state, operation)
	if (!weapon:IsSaberContactCurrent(state, operation) or !IsValid(target)
		or !state.owner:IsValidMeleeVictim(target)
		or !NativeIsValid(target) or NativeIsWorld(target)
		or !HasSaberBodyContactEligibility(weapon, state, operation)) then return false end

	local resolving = state.hitSet.resolving
	local previousGuard = target.ixGuardResult
	target.ixGuardResult = nil
	state.hitSet.resolving = true

	local ok, reason = pcall(CommitSaberContactDamage, target, payload)

	state.hitSet.resolving = resolving

	local guard = target.ixGuardResult
	target.ixGuardResult = previousGuard

	if (!ok) then
		error(reason, 0)
	end

	return !guard
end

function ENT:ApplySaberBladeContact(target, trace, state)
	if (!state or !IsValid(state.owner)) then return false end

	local owner = state.owner
	local operation = owner.nbSaber
	if (!self:IsSaberContactCurrent(state, operation) or !IsValid(target)) then return false end

	local def = operation.def
	if (!owner:IsValidMeleeVictim(target) or !self:IsSaberContactCurrent(state, operation)
		or !IsValid(target)) then return false end

	local amount = def.damage or owner.MeleeDamage
	local force = def.force or owner.MeleeForce
	local position = Vector(trace.HitPos.x, trace.HitPos.y, trace.HitPos.z)
	local direction = (target:WorldSpaceCenter() - owner:WorldSpaceCenter()):GetNormalized()
	local payload = {
		owner = owner,
		weapon = self,
		amount = amount,
		position = position,
		force = direction * force
	}

	if (!DispatchSaberContactDamage(self, target, payload, state, operation)) then return false end

	return IsValid(target) and owner:IsValidMeleeVictim(target)
		and self:IsSaberContactCurrent(state, operation)
		and NativeIsValid(target) and !NativeIsWorld(target)
		and HasSaberBodyContactEligibility(self, state, operation)
end

