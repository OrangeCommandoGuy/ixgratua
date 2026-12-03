if (!SERVER) then return end

local ORDER_TYPES = {
	move = true,
	attackmove = true,
	attack = true,
	hold = true,
	stop = true,
	defendarea = true,
	guard = true,
	patrol = true,
	retreat = true,
	free = true
}

function ENT:HasOrder()
	return self.nbOrder != nil
end

function ENT:PendingOrder()
	local order = self.nbOrder
	if (!order) then return end

	local otype = order.type

	if (otype == "move" or otype == "attackmove" or otype == "retreat") then
		return order
	end
end

function ENT:OrderWake()
	if (self.nbDeepAsleep and self.ExitDeepSleep) then
		self:ExitDeepSleep()
	end

	if (!self.BehaveThread and self.BehaveStart) then
		self:BehaveStart()
		self:SetBehaviourDisabled(false)
		self:ResumeCosmeticTimers()
	end

	self.nextDeactivation = CurTime() + (self.timeBeforeDeactivation or 30)
end

function ENT:OrderDisengage()
	if (self.SetEnemy) then
		self:SetEnemy(false)
	end

	if (self.GetTargets and self.RemoveTarget) then
		local targets = self:GetTargets()

		if (istable(targets)) then
			for ent in pairs(targets) do
				if (IsValid(ent)) then
					self:RemoveTarget(ent, true)
				end
			end
		end
	end

	if (self.states and self.currentState and self.currentState != "idle" and self.states.idle) then
		self:Transition("idle", true)
	end
end

function ENT:SetOrder(data)
	if (!istable(data) or !ORDER_TYPES[data.type]) then return end

	self:ApplyOrder(data)
end

function ENT:ClearOrder(release)
	self.nbOrder = nil
	self.nbOrderAnchored = nil
	self.nbForcedTarget = nil
	self.nbRetreating = nil
	self.nbMoveToken = (self.nbMoveToken or 0) + 1

	self:TimerRemove("nbGuardTrack")
	self.nbGuard = nil

	if (self.ClearPatrol) then
		self:ClearPatrol()
	end

	if (release) then
		self.idleWanderChance = self.defaultWanderChance or self.idleWanderChance
		self.idleWanderRadius = self.defaultWanderRadius or self.idleWanderRadius
		self.regroupChance = self.defaultRegroupChance or self.regroupChance
	end
end

function ENT:ApplyOrder(order)
	self:OrderWake()

	self.defaultWanderChance = self.defaultWanderChance or self.idleWanderChance
	self.defaultWanderRadius = self.defaultWanderRadius or self.idleWanderRadius
	self.defaultRegroupChance = self.defaultRegroupChance or self.regroupChance

	self:TimerRemove("nbGuardTrack")
	self.nbGuard = nil
	self.nbRetreating = nil
	self.nbOrderAnchored = nil
	self.nbOrder = order

	local otype = order.type

	if (otype != "patrol" and self.ClearPatrol) then
		self:ClearPatrol()
	end

	if (otype != "free") then
		self.regroupChance = 0
	end

	if (otype != "attack") then
		self.nbForcedTarget = nil
	end

	if (otype == "hold" or otype == "stop") then
		self.nbMoveToken = (self.nbMoveToken or 0) + 1
		self.idleHomePos = self:GetPos()
		self.idleWanderChance = 0
		self:OrderCompleted(order)
	elseif (otype == "defendarea") then
		self.idleHomePos = order.pos or self:GetPos()
		self.idleWanderRadius = order.radius or 600
		self.idleWanderChance = self.defaultWanderChance or 0.6
	elseif (otype == "guard") then
		if (!IsValid(order.target)) then return self:OrderCompleted(order) end

		self.nbGuard = order.target
		self.idleWanderRadius = order.radius or 400
		self.idleWanderChance = self.defaultWanderChance or 0.6
		self.idleHomePos = order.target:GetPos()

		self:TimerCreate("nbGuardTrack", 0.5, 0, function(this)
			if (!IsValid(this.nbGuard)) then
				this:TimerRemove("nbGuardTrack")
				return
			end

			this.idleHomePos = this.nbGuard:GetPos()
		end)
	elseif (otype == "move" or otype == "attackmove") then
		self:OrderMoveTo(order)
	elseif (otype == "retreat") then
		self.nbRetreating = true
		self:OrderDisengage()
		self:OrderMoveTo(order)
	elseif (otype == "attack") then
		if (!IsValid(order.target)) then return self:OrderCompleted(order) end

		self.nbForcedTarget = order.target
		if (istable(order.observation) and self.ObserveTarget) then
			self:ObserveTarget(order.target, {
				position = order.observation.position,
				observedAt = order.observation.observedAt,
				source = "order"
			})
		end

		if (self.nbSquad) then
			self.nbSquad:SetFocus(order.target)
		end

		if (self.AddTarget) then
			self:AddTarget(order.target)
		end

		if (self.states and (self.currentState == "idle" or self.currentState == "search") and IsValid(self.nbForcedTarget)) then
			self:Transition("encounter", true, order.target)
		end
	elseif (otype == "patrol") then
		local route = ix.nbPatrol and (ix.nbPatrol.GetNearestRoute(self:GetPos()) or ix.nbPatrol.GetFallbackRoute(self:GetPos()))
		if (route and self.SetPatrol) then
			self:SetPatrol(route)
		end
	elseif (otype == "free") then
		self:ClearOrder(true)
	end
end

function ENT:OrderMoveTo(order)
	if (!isvector(order.pos) or !self.AddToCoroutine) then
		return self:OrderCompleted(order)
	end

	local pos = order.pos

	self.idleHomePos = pos
	self.idleWanderChance = 0
	self.nbMoveToken = (self.nbMoveToken or 0) + 1

	local token = self.nbMoveToken

	self:AddToCoroutine(function()
		if (self.PathTo) then
			self:PathTo(pos, {
				run = order.run != false,
				tolerance = order.tolerance or 48,
				repath = 2,
				follower = function() return self.nbMoveToken != token end
			})
		end

		if (token == self.nbMoveToken) then
			self.idleHomePos = self:GetPos()
			self:OrderCompleted(order)
		end
	end, true)
end

function ENT:OrderCompleted(order)
	if (self.nbOrder != order) then return end

	if (order.type == "retreat") then
		self.nbRetreating = nil
	end

	local otype = order.type

	if (otype == "move" or otype == "attackmove" or otype == "retreat" or otype == "hold" or otype == "stop") then
		self.nbOrderAnchored = true
	end

	self.nbOrder = nil

	if (self.HaveTargets and self:HaveTargets() and self.currentState == "idle" and self.states) then
		local targets = self:GetPriorityTargets(self:GetTargets(), true)

		if (targets and targets[1]) then
			self:Transition("encounter", true, targets[1].entity)
		end
	end
end
