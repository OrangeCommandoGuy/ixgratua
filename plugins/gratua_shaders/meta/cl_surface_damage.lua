local MARK = ix.meta.surfaceDamage or {}
MARK.__index = MARK

function MARK:New(id, kind, position, normal, attachment, options, now)
	local mark = setmetatable({}, self)
	options = ix.surfaceDamage.SanitizeOptions(options, id)
	mark.id = id
	mark.kind = kind
	mark.options = options
	mark.radius = kind == "impact" and options.radius or options.width / 2
	mark.padding = mark.radius * (1 + options.irregularity + options.scorchSpread) + ix.surfaceDamage.PATCH_MARGIN
	mark.size = kind == "impact" and 2 * mark.padding or options.tileSize
	mark.extent = mark.size / 2 - mark.padding
	mark.born = now
	mark.lastDeposit = now
	mark.expires = now + options.cooling + options.retention
	mark.seed = options.seed
	mark.origin = Vector(position.x, position.y, position.z)
	mark.normal = Vector(normal.x, normal.y, normal.z)
	local reference = math.abs(mark.normal.z) > ix.surfaceDamage.FRAME_REFERENCE_THRESHOLD
		and Vector(1, 0, 0) or Vector(0, 0, 1)
	mark.tangent = mark.normal:Cross(reference):GetNormalized()
	mark.bitangent = mark.normal:Cross(mark.tangent)
	mark.pending = {}
	mark.depositCount = 0
	mark.attachment = attachment

	if (attachment) then
		mark.localOrigin = attachment:WorldToLocal(mark.origin)
		mark.localNormal = attachment:WorldToLocal(mark.origin + mark.normal)
		mark.localTangent = attachment:WorldToLocal(mark.origin + mark.tangent)
		mark.localBitangent = attachment:WorldToLocal(mark.origin + mark.bitangent)
	end

	return mark
end

function MARK:GetFrame()
	if (self.disposed or !ix.surfaceDamage.IsSupportedAttachment(self.attachment)) then return end

	local attachment = self.attachment

	if (attachment) then
		self.origin:Set(attachment:LocalToWorld(self.localOrigin))
		self.normal:Set(attachment:LocalToWorld(self.localNormal))
		self.normal:Sub(self.origin)
		self.tangent:Set(attachment:LocalToWorld(self.localTangent))
		self.tangent:Sub(self.origin)
		self.bitangent:Set(attachment:LocalToWorld(self.localBitangent))
		self.bitangent:Sub(self.origin)
	end

	return self.origin, self.normal, self.tangent, self.bitangent
end

function MARK:ProjectContact(position, normal, attachment, now)
	if (self.attachment != attachment or !self:IsValid(now)) then return end

	local origin, facing, tangent, bitangent = self:GetFrame()
	if (!origin) then return end

	local epsilon = ix.surfaceDamage.GEOMETRY_EPSILON
	if (facing:Dot(normal) + epsilon < ix.surfaceDamage.MIN_NORMAL_DOT) then return end

	local offset = position - origin
	local z = offset:Dot(facing)
	if (math.abs(z) > ix.surfaceDamage.PLANE_TOLERANCE + epsilon) then return end

	return offset:Dot(tangent), offset:Dot(bitangent), z
end

function MARK:Contains(x, y)
	local limit = self.extent + ix.surfaceDamage.GEOMETRY_EPSILON

	return ix.surfaceDamage.IsFinite(x) and ix.surfaceDamage.IsFinite(y)
		and math.abs(x) <= limit and math.abs(y) <= limit
end

function MARK:CanDeposit(now)
	now = now or CurTime()

	return self:IsValid(now) and now - self.born <= ix.surfaceDamage.MAX_DEPOSITION_SECONDS
		and #self.pending < ix.surfaceDamage.MAX_PENDING_SEGMENTS
end

function MARK:QueueSegment(ax, ay, bx, by, startTime, endTime)
	local now = CurTime()

	if (!self:CanDeposit(now) or !self:Contains(ax, ay) or !self:Contains(bx, by)) then
		return false
	end

	if (!ix.surfaceDamage.IsFinite(startTime) or !ix.surfaceDamage.IsFinite(endTime)
		or startTime > endTime or endTime > now
		or startTime < self.born - ix.surfaceDamage.MAX_PREBIRTH_SECONDS
		or (self.depositCount > 0 and endTime < self.lastDeposit)) then
		return false
	end

	self.pending[#self.pending + 1] = {
		ax = ax,
		ay = ay,
		bx = bx,
		by = by,
		startTime = startTime,
		endTime = endTime
	}
	self.depositCount = self.depositCount + 1
	self.lastDeposit = endTime
	self.expires = endTime + self.options.cooling + self.options.retention

	return true
end

function MARK:ClearPending()
	for index = #self.pending, 1, -1 do
		self.pending[index] = nil
	end
end

function MARK:AgeBy(seconds)
	if (self.disposed or !ix.surfaceDamage.IsFinite(seconds) or seconds < 0) then return false end

	self.born = self.born - seconds
	self.lastDeposit = self.lastDeposit - seconds
	self.expires = self.expires - seconds

	for _, segment in ipairs(self.pending) do
		segment.startTime = segment.startTime - seconds
		segment.endTime = segment.endTime - seconds
	end

	return true
end

function MARK:IsValid(now)
	now = now or CurTime()

	if (self.disposed or !ix.surfaceDamage.IsFinite(now) or now < self.born or now >= self.expires) then
		return false
	end

	return ix.surfaceDamage.IsSupportedAttachment(self.attachment)
end

function MARK:Remove()
	if (self.disposed) then return end

	self.disposed = true
	self.attachment = nil
	self:ClearPending()
	ix.surfaceDamage.UnregisterMark(self)
end

ix.meta.surfaceDamage = MARK
