local ix = ix
local math = math
local util = util
local Angle = Angle
local Vector = Vector
local Lerp = Lerp
local LerpVector = LerpVector
local LerpAngle = LerpAngle
local IsValid = IsValid
local isvector = isvector
local isnumber = isnumber
local vector_origin = vector_origin
local setmetatable = setmetatable
local table = table
local FrameTime = FrameTime
local input = input
local ScrW = ScrW
local ScrH = ScrH

ix.capture = ix.capture or {}
ix.capture.cam = ix.capture.cam or {}
ix.capture.queue = ix.capture.queue or {}
ix.capture.blend = ix.capture.blend or 0
ix.capture.Mainstream = ix.capture.Mainstream or false

local function SortByPriority(a, b)
	return (a.priority or 0) > (b.priority or 0)
end

function ix.capture:Play(data)
	data = ix.meta.cameraShot:New(data)

	if (data.skipIfActive and (self.active or #self.queue > 0 or self.blend > 0)) then
		return false
	end

	self.queue[#self.queue + 1] = data
	table.sort(self.queue, SortByPriority)

	if (data.instant and self.active and data.priority > (self.active.priority or 0)) then
		self.lastShot = self.active
		self.active = nil
	end

	return data
end

function ix.capture:Promote()
	local shot = table.remove(self.queue, 1)

	if (shot) then
		shot:Reset()
		self.active = shot
	end
end

function ix.capture:Stop(id)
	if (self.active and (id == nil or self.active.id == id)) then
		self.lastShot = self.active
		self.active = nil
	end

	if (id != nil) then
		for i = #self.queue, 1, -1 do
			if (self.queue[i].id == id) then
				table.remove(self.queue, i)
			end
		end
	end
end

function ix.capture:Clear()
	self.queue = {}
	self.lastShot = self.active
	self.active = nil
end

function ix.capture:IsActive()
	return self.active != nil or self.blend > 0
end

function ix.capture:Advance(ft)
	if (!self.active and self.blend <= 0 and #self.queue > 0) then
		self:Promote()
	end

	if (self.active) then
		local shot = self.active
		local bFinished = shot:Advance(ft)
		self.blend = math.min(1, self.blend + ft / math.max(shot.blendIn, 1e-4))

		if (bFinished) then
			self.lastShot = shot
			self.active = nil
		end
	elseif (self.blend > 0) then
		local blendOut = (self.lastShot and self.lastShot.blendOut) or 0.6
		self.blend = math.max(0, self.blend - ft / math.max(blendOut, 1e-4))

		if (self.blend <= 0) then
			self.lastShot = nil
			self.lastShotView = nil
		end
	end

	self.Mainstream = self.active or false
end

function ix.capture.BlendViews(a, b, f)
	return {
		origin = LerpVector(f, a.origin, b.origin),
		angles = LerpAngle(f, a.angles, b.angles),
		fov = Lerp(f, a.fov or 75, b.fov or 75),
		drawviewer = (f >= 0.5) and b.drawviewer or a.drawviewer
	}
end

function ix.capture:GetView(client, baseFn)
	self:Advance(FrameTime())

	local shot = self.active or self.lastShot

	if (!shot and self.blend <= 0) then
		return baseFn()
	end

	local base = baseFn()
	local shotView = (shot and shot:Solve(client, base)) or self.lastShotView
	self.lastShotView = shotView

	if (!shotView) then return base end
	if (!base) then return shotView end

	return ix.capture.BlendViews(base, shotView, ix.camera.Ease(self.blend))
end

function ix.capture.cam:Observe(id, target, angles, distance, fov, bRandAngles, bInstant, bSkip, length, priority, vecOffset)
	if (bRandAngles) then
		angles = Angle(math.random(5, 25), math.random(-360, 360), math.random(-25, 25))
	end

	return ix.capture:Play({
		id = id,
		mode = "orbit",
		target = target,
		angles = angles or Angle(),
		distance = distance or 100,
		fov = fov or 75,
		duration = length,
		priority = priority or 0,
		vecOffset = isvector(vecOffset) and vecOffset or nil,
		instant = bInstant,
		skipIfActive = bSkip
	})
end

function ix.capture.cam:Path(id, target, path, options)
	options = options or {}

	return ix.capture:Play({
		id = id,
		mode = "path",
		target = target,
		path = path,
		pathLocal = options.pathLocal,
		pathTime = options.pathTime or options.duration or 6,
		loop = options.loop,
		bone = options.bone,
		vecOffset = isvector(options.offset) and options.offset or nil,
		fov = options.fov or 70,
		duration = options.duration,
		priority = options.priority or 0,
		blendIn = options.blendIn,
		blendOut = options.blendOut,
		posSettle = options.posSettle,
		aimSettle = options.aimSettle,
		roll = options.roll,
		parallax = options.parallax,
		instant = options.instant,
		skipIfActive = options.skip
	})
end

function ix.capture.cam:ObserveAngle(id, target, fov, length, options)
	options = options or {}

	return ix.capture:Play({
		id = id,
		mode = "angle",
		target = target,
		fov = fov or 60,
		duration = length,
		priority = options.priority or 0,
		blendIn = options.blendIn,
		blendOut = options.blendOut,
		aimSettle = options.settle,
		roll = options.roll,
		vecOffset = isvector(options.offset) and options.offset or nil,
		instant = options.instant != false,
		skipIfActive = options.skip
	})
end
