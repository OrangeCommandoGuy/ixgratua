ENT.hearReactCooldown = 0.6
ENT.hearSearchRetargetDistance = 128

function ENT:OnHeardSound(pos, loudness, emitter, observedAt)
	observedAt = observedAt or CurTime()

	if (type(observedAt) != "number" or observedAt != observedAt or observedAt < 0 or observedAt > CurTime()) then return end
	if (self.lastHeardTime and observedAt < self.lastHeardTime) then return end
	if (!isvector(pos)) then return end
	if (pos.x != pos.x or pos.y != pos.y or pos.z != pos.z) then return end
	if (math.abs(pos.x) == math.huge or math.abs(pos.y) == math.huge or math.abs(pos.z) == math.huge) then return end
	if (IsValid(emitter) and (!self.CheckPotentialEnemy or !self:CheckPotentialEnemy(emitter))) then return end

	self.lastHeardPos = Vector(pos.x, pos.y, pos.z)
	self.lastHeardTime = observedAt

	if (IsValid(emitter) and self.ObserveTarget) then
		self:ObserveTarget(emitter, {
			position = self.lastHeardPos,
			observedAt = observedAt,
			source = "hearing"
		})
	end

	if (self:GetEnemy() or self:HaveTargets()) then return end
	if ((self.nextHearReact or 0) > CurTime()) then return end

	if (self.bShouldManipulatePP) then
		self:MovePPToTarget(pos)
	end

	if (!self.states or !self.states.search) then return end

	if (self.currentState == "idle"
		or (self.currentState == "search" and self.searchPos
			and self.searchPos:DistToSqr(pos) > self.hearSearchRetargetDistance * self.hearSearchRetargetDistance)) then
		self.nextHearReact = CurTime() + self.hearReactCooldown
		self:Transition("search", true, self.lastHeardPos, IsValid(emitter) and emitter or nil)
	end
end
