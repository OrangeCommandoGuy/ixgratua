local TRAIL = ix.meta.surfaceDamageTrail or {}
TRAIL.__index = TRAIL

function TRAIL:New(position, normal, attachment, options, now)
	local trail = setmetatable({}, self)
	trail.options = options
	trail.born = now
	trail:StartContact(position, normal, attachment, now)

	return trail
end

function TRAIL:StartContact(position, normal, attachment, time)
	self.mark = ix.surfaceDamage.NewMark("saber", position, normal, attachment, self.options, CurTime())
	self.mark:QueueSegment(0, 0, 0, 0, time, time)
	self.x, self.y, self.z = 0, 0, 0
	self.depositTime = time
	self.lastContact = time
	self.lastFrame = FrameNumber()

	return self.mark
end

function TRAIL:DepositSegment(x, y, z, time)
	local mark = self.mark

	if (mark:Contains(x, y) and mark:CanDeposit(CurTime())) then
		mark:QueueSegment(self.x, self.y, x, y, self.depositTime, time)
	else
		local origin, facing, tangent, bitangent = mark:GetFrame()
		local first = origin + tangent * self.x + bitangent * self.y
		local last = origin + tangent * x + bitangent * y
		local delta = last - first
		local parts = math.max(1, math.ceil(delta:Length() / (2 * mark.extent)))
		local startTime = self.depositTime
		local attachment = mark.attachment

		for index = 1, parts do
			local firstFraction, lastFraction = (index - 1) / parts, index / parts
			local a = first + delta * firstFraction
			local b = first + delta * lastFraction
			mark = ix.surfaceDamage.NewMark("saber", (a + b) / 2, facing, attachment, self.options, CurTime())
			local center, _, axisX, axisY = mark:GetFrame()
			local offsetA, offsetB = a - center, b - center
			local ax, ay = offsetA:Dot(axisX), offsetA:Dot(axisY)
			x, y = offsetB:Dot(axisX), offsetB:Dot(axisY)
			mark:QueueSegment(
				ax, ay, x, y,
				startTime + (time - startTime) * firstFraction,
				startTime + (time - startTime) * lastFraction
			)
		end
	end

	self.mark = mark
	self.x, self.y, self.z = x, y, z
	self.depositTime = time
	self.lastFrame = FrameNumber()

	return mark
end

function TRAIL:Extend(position, normal, attachment, time)
	if (self.ended) then return end

	local now = CurTime()

	if (!ix.surfaceDamage.CheckClock(now)) then
		self:Interrupt()

		return
	end

	if (self.ended) then return end

	if (time == nil) then
		time = now
	end

	if (!ix.surfaceDamage.IsFinite(time) or time > now or time < self.lastContact
		or now - time > ix.surfaceDamage.GAP_TIMEOUT) then
		self:Interrupt()

		return
	end

	position, normal, attachment = ix.surfaceDamage.SanitizeContact(position, normal, attachment)

	if (!position) then
		self:Interrupt()

		return
	end

	local mark = self.mark

	if (!mark or time - self.lastContact > ix.surfaceDamage.GAP_TIMEOUT) then
		return self:StartContact(position, normal, attachment, time)
	end

	local x, y, z = mark:ProjectContact(position, normal, attachment, CurTime())

	if (!x) then return self:StartContact(position, normal, attachment, time) end

	local dx, dy, dz = x - self.x, y - self.y, z - self.z
	local step = ix.surfaceDamage.MAX_STEP

	if (dx * dx + dy * dy + dz * dz > step * step + ix.surfaceDamage.GEOMETRY_EPSILON) then
		return self:StartContact(position, normal, attachment, time)
	end

	self.lastContact = time

	if (self.lastFrame == FrameNumber()) then return mark end

	local threshold = ix.surfaceDamage.STATIONARY_DISTANCE

	if (dx * dx + dy * dy <= threshold * threshold) then
		if (time - self.depositTime < ix.surfaceDamage.STATIONARY_INTERVAL) then return mark end

		if (!mark:QueueSegment(x, y, x, y, time, time)) then
			return self:StartContact(position, normal, attachment, time)
		end
	else
		return self:DepositSegment(x, y, z, time)
	end

	self.x, self.y, self.z = x, y, z
	self.depositTime = time
	self.lastFrame = FrameNumber()

	return mark
end

function TRAIL:Interrupt()
	self.mark = nil
	self.x, self.y, self.z = nil, nil, nil
	self.depositTime = nil
end

function TRAIL:Tick(now)
	if (self.ended) then return end

	if (now < self.born or now < self.lastContact or now - self.lastContact > ix.surfaceDamage.GAP_TIMEOUT
		or (self.mark and !self.mark:IsValid(now))) then
		self:End()
	end
end

function TRAIL:End()
	if (self.ended) then return end

	self.ended = true
	self.disposed = true
	self:Interrupt()
	ix.surfaceDamage.UnregisterTrail(self)
end

ix.meta.surfaceDamageTrail = TRAIL
