local DRAG_INTERVAL = 0.1
local DRAG_SPEED = 150
local DRAG_OFFSET = 46
local DRAG_APPROACH = 2.5
local DRAG_ARRIVE = 16
local DRAG_LEASH = 240
local DRAG_TETHER = 150
local SCAN_INTERVAL = 0.5
local SWITCH_MARGIN = 1.25

ENT.arriveRange = 64

function ENT:GetOrder()
	return ix.companion.GetOrder(self:GetOrderType())
end

function ENT:GetOrderRadius()
	local order = self:GetOrder()

	return (order and order.radius) or 420
end

function ENT:SetOrder(orderType, target, pos)
	local order = ix.companion.GetOrder(orderType)

	if (!order) then
		return false, "cmpUnknownOrder"
	end

	self:ClearSustain()
	self:SetOrderType(orderType)

	self.lastDistance, self.stuckSince, self.ixOrderArrived = nil, nil, nil

	if (orderType == "follow") then
		self:ResetStation()
	end

	order:Start(self, target, pos)
	self:Chirp("order")

	return true
end

function ENT:ClearOrder()
	self:SetOrder("follow")
end

function ENT:InRangeOf(target, range)
	if (!IsValid(target)) then
		return false
	end

	return self:WorldSpaceCenter():DistToSqr(target:WorldSpaceCenter()) <= range * range
end

function ENT:Chirp(kind)
	local sounds = self.chirps and self.chirps[kind]

	if (!sounds) then return end

	self:EmitSound(sounds[math.random(#sounds)], 65, math.random(96, 106), 0.6, CHAN_VOICE)
end

function ENT:HasSustain()
	return self.ixSustain != nil
end

function ENT:ClearSustain()
	local sustain = self.ixSustain

	if (sustain) then
		local ability = self:GetAbility(sustain.ability)

		if (ability and ability.OnStop and IsValid(sustain.target)) then
			ability.OnStop(self, sustain.target)
		end
	end

	self.ixSustain = nil

	if (self.SetRoutine) then
		self:SetRoutine("")
	end
end

function ENT:DescribeSubject(ent)
	local subject = {
		ent = ent,
		distance = self:WorldSpaceCenter():Distance(ent:WorldSpaceCenter()),
		health = ent:Health(),
		maxHealth = ent:GetMaxHealth(),
		hostile = self:IsHostile(ent)
	}

	if (ent.GetMaxShield) then
		subject.shield = ent:GetShield()
		subject.maxShield = ent:GetMaxShield()
	end

	local character = ent.GetCharacter and ent:GetCharacter()

	if (character) then
		subject.bleeding = character:GetBleedout() > 0
		subject.downed = ix.medical and ix.medical.IsDowned(ent) or false
	end

	return subject
end

function ENT:GatherSubjects(origin, radius, bFriendly)
	local subjects = {}

	for _, ent in ipairs(ents.FindInSphere(origin, radius)) do
		if (self:IsLiving(ent) and self:IsHostile(ent) != bFriendly) then
			subjects[#subjects + 1] = self:DescribeSubject(ent)
		end
	end

	return subjects
end

function ENT:BeginBestRoutineFor(target)
	if (!IsValid(target)) then
		return false
	end

	local subject = self:DescribeSubject(target)
	local ability = ix.companion.RoutineFor(self, self.autoMode, subject)

	if (!ability) then
		return false
	end

	local item = self:GetItem()

	if (!self:CanUseAbility(item, ability)) then
		return false
	end

	return self:UseAbility(ability, target)
end

function ENT:TryAutoRoutine(origin, radius)
	if (CurTime() < (self.nextScan or 0)) then
		return false
	end

	self.nextScan = CurTime() + SCAN_INTERVAL

	local subjects = self:GatherSubjects(origin, radius, true)
	local best, priority = ix.companion.PickSubject(subjects, self.autoMode)

	if (!best) then
		return false
	end

	local sustain = self.ixSustain

	if (sustain and IsValid(sustain.target)) then
		if (sustain.target == best.ent) then
			return false
		end

		local current = ix.companion.Classify(self.autoMode, self:DescribeSubject(sustain.target))

		if (current and priority <= current * SWITCH_MARGIN) then
			return false
		end
	end

	return self:BeginBestRoutineFor(best.ent)
end

function ENT:TryAutoDefend(origin, radius)
	if (!self.defendAbility) then
		return false
	end

	if (CurTime() < (self.nextDefend or 0)) then
		return false
	end

	self.nextDefend = CurTime() + SCAN_INTERVAL

	local item = self:GetItem()

	if (!self:CanUseAbility(item, self.defendAbility)) then
		return false
	end

	local ability = self:GetAbility(self.defendAbility)
	local subjects = self:GatherSubjects(origin, math.min(radius, ability.range or radius), false)
	local best = ix.companion.PickSubject(subjects, "hostile")

	if (!best) then
		return false
	end

	return self:RunAbility(self.defendAbility, best.ent)
end

function ENT:BeginSustain(abilityID, target)
	local ability = self:GetAbility(abilityID)

	if (!ability) then
		return false, "cmpUnknownAbility"
	end

	self.ixSustain = {
		ability = abilityID,
		target = target,
		nextTick = 0,
		applied = 0
	}

	if (ability.OnStart and IsValid(target)) then
		ability.OnStart(self, target)
	end

	if (self.SetRoutine) then
		self:SetRoutine(abilityID)
	end

	return true
end

function ENT:TickSustain()
	local sustain = self.ixSustain

	if (!sustain) then return end

	local ability = self:GetAbility(sustain.ability)
	local target = sustain.target

	if (!ability or !IsValid(target)) then
		self:ClearSustain()

		return
	end

	if (!self:InRangeOf(target, ability.range or 200)) then
		return
	end

	if (CurTime() < sustain.nextTick) then
		return
	end

	sustain.nextTick = CurTime() + (ability.tick or 1)

	local bDone, reason = self:RunAbility(sustain.ability, target)

	if (bDone) then
		sustain.applied = sustain.applied + 1

		return
	end

	if (sustain.applied == 0) then
		local owner = self:GetCompanionOwner()

		if (IsValid(owner) and reason) then
			owner:NotifyLocalized(reason)
		end

		self:Chirp("deny")
	end

	self:ClearSustain()
end

function ENT:ApplyStatuses(target, ability, inflictor)
	local statuses = ability and ability.statuses

	if (!statuses or !IsValid(target) or !target.ApplyStatusEffect or !self:IsLiving(target)) then
		return
	end

	local source = IsValid(inflictor) and inflictor or self

	for _, status in ipairs(statuses) do
		for _ = 1, (status.stacks or 1) do
			target:ApplyStatusEffect(status.id, source)
		end
	end
end

function ENT:RunAbility(abilityID, target)
	local item = self:GetItem()
	local ability = self:GetAbility(abilityID)

	if (!ability) then
		return false, "cmpUnknownAbility"
	end

	local bAllowed, reason = self:CanUseAbility(item, abilityID)

	if (!bAllowed) then
		return false, reason
	end

	if (ability.range and IsValid(target) and target != self) then
		local body = self:GetTowBody(target) or target

		if (!self:InRangeOf(body, ability.range)) then
			return false, "cmpOutOfRange"
		end
	end

	local method = ability.method and self[ability.method]

	if (!method) then
		return false, "cmpUnknownAbility"
	end

	local bWorked, failure = method(self, target, ability)

	if (!bWorked) then
		return false, failure or "cmpAbilityFailed"
	end

	if (ability.power) then
		self:SpendPower(ability.power)
	end

	return true
end

function ENT:UseAbility(abilityID, target)
	local ability = self:GetAbility(abilityID)

	if (!ability) then
		return false, "cmpUnknownAbility"
	end

	if (ability.sustained) then
		local bBegun, reason = self:BeginSustain(abilityID, target)

		if (bBegun) then
			self:Chirp("ability")
		end

		return bBegun, reason
	end

	local bOk, reason = self:RunAbility(abilityID, target)

	if (bOk) then
		self:Chirp("ability")
	end

	return bOk, reason
end

function ENT:GetTowBody(target)
	if (!IsValid(target)) then
		return nil
	end

	if (IsValid(target.ixRagdoll)) then
		return target.ixRagdoll
	end

	return target
end

function ENT:TowRagdoll(ragdoll, anchor)
	local root = ragdoll:GetPhysicsObjectNum(0)

	if (!IsValid(root)) then
		return
	end

	local delta = anchor - root:GetPos()
	delta.z = 0

	local distance = delta:Length()
	local speed = distance < DRAG_ARRIVE and 0 or math.min(DRAG_SPEED, distance * DRAG_APPROACH)
	local velocity = distance > 0 and (delta / distance) * speed or vector_origin

	for i = 0, ragdoll:GetPhysicsObjectCount() - 1 do
		local phys = ragdoll:GetPhysicsObjectNum(i)

		if (IsValid(phys)) then
			phys:Wake()
			phys:SetVelocity(Vector(velocity.x, velocity.y, phys:GetVelocity().z))
		end
	end
end

function ENT:TickDrag()
	local target = self.ixDragging

	if (!IsValid(target) or !ix.companion.IsCarryable(target)) then
		self:StopDrag()

		return
	end

	local body = self:GetTowBody(target)

	if (!IsValid(body)) then
		self:StopDrag()

		return
	end

	if (self:GetPos():DistToSqr(body:GetPos()) > DRAG_LEASH * DRAG_LEASH) then
		local owner = self:GetCompanionOwner()

		if (IsValid(owner)) then
			owner:NotifyLocalized("cmpDragLost")
		end

		self:Chirp("deny")
		self:StopDrag()

		return
	end

	local anchor = self:GetPos() - self:GetForward() * DRAG_OFFSET
	anchor.z = body:GetPos().z

	if (body != target) then
		self:TowRagdoll(body, anchor)

		return
	end

	if (CurTime() < (self.nextDrag or 0)) then
		return
	end

	self.nextDrag = CurTime() + DRAG_INTERVAL

	local delta = anchor - target:GetPos()
	local distance = delta:Length()

	if (distance < 8) then
		return
	end

	local step = delta:GetNormalized() * math.min(DRAG_SPEED * DRAG_INTERVAL, distance)
	local trace = util.TraceHull({
		start = target:GetPos(),
		endpos = target:GetPos() + step,
		mins = target:OBBMins(),
		maxs = target:OBBMaxs(),
		filter = {target, self},
		mask = MASK_PLAYERSOLID
	})

	if (trace.StartSolid or trace.Fraction < 0.1) then
		return
	end

	target:SetPos(trace.HitPos)
end

function ENT:TetherToTow(target)
	local dragging = self.ixDragging

	if (!IsValid(dragging)) then
		return target
	end

	local body = self:GetTowBody(dragging)

	if (!IsValid(body)) then
		return target
	end

	local anchor = body:WorldSpaceCenter()
	local delta = target - anchor
	local distance = delta:Length()

	if (distance <= DRAG_TETHER) then
		return target
	end

	return anchor + (delta / distance) * DRAG_TETHER
end

function ENT:BroadcastTow(body)
	netstream.Start(nil, "ixCompanionTow", self, IsValid(body) and body or nil)
end

function ENT:StartDrag(target)
	if (!IsValid(target) or !target:IsPlayer()) then
		return false, "cmpNoSubject"
	end

	self.ixDragging = target

	self:BroadcastTow(self:GetTowBody(target))
	self:Chirp("ability")

	return true
end

function ENT:StopDrag()
	if (self.ixDragging) then
		self:BroadcastTow(nil)
	end

	self.ixDragging = nil
	self.nextDrag = nil
end

function ENT:TickOrders()
	local order = self:GetOrder()

	if (!order) then
		self:SetOrder("follow")

		return
	end

	self:TickSustain()
	self:TickDrag()

	if (self.SetHolding) then
		self:SetHolding((order.bHoldsStation or (order.id == "move" and self.ixOrderArrived)) == true)
	end

	order:Tick(self)

	if (order:IsComplete(self)) then
		self:SetOrder("follow")
	end
end
