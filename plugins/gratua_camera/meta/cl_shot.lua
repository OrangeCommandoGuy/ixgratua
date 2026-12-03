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

local TRACE_MINS = Vector(-8, -8, -8)
local TRACE_MAXS = Vector(8, 8, 8)

local SHOT = ix.meta.cameraShot or {}
SHOT.__index = SHOT

function SHOT:GetTarget()
	return IsValid(self.target) and self.target or nil
end

function SHOT:GetFocus()
	local ent = self:GetTarget()

	if (!ent) then
		return self.focusPos
	end

	local offset = self.vecOffset or vector_origin

	if (self.bone and ent.LookupBone) then
		local b = isnumber(self.bone) and self.bone or ent:LookupBone(self.bone)

		if (b and b >= 0) then
			if (ent.SetupBones) then
				ent:SetupBones()
			end

			local matrix = ent.GetBoneMatrix and ent:GetBoneMatrix(b)
			if (matrix) then
				return matrix:GetTranslation() + offset
			end

			local bonePos = ent:GetBonePosition(b)
			if (bonePos) then
				return bonePos + offset
			end
		end
	end

	return ent:LocalToWorld(ent:OBBCenter()) + offset
end

local PLX_POS = 2.75
local PLX_ANG = 1.25

function SHOT:ApplyParallax(view, ft)
	local strength = self.parallax or 0
	if (strength <= 0 or !view) then
		return view
	end

	local cx, cy = ScrW() * 0.5, ScrH() * 0.5
	local mxRaw, myRaw = input.GetCursorPos()
	local mx = math.Clamp(((mxRaw or cx) - cx) / cx, -1, 1)
	local my = math.Clamp(((myRaw or cy) - cy) / cy, -1, 1)

	local ang = view.angles
	local wishPos = ang:Right() * (mx * PLX_POS * strength) + ang:Up() * (-my * PLX_POS * strength)

	local settle = self.parallaxSettle or 0.18
	self.plxPos = self.plxPos or wishPos
	self.plxPos = ix.camera.DampVector(self.plxPos, wishPos, settle, ft)
	self.plxYaw = ix.camera.Damp(self.plxYaw or 0, mx * PLX_ANG * strength, settle, ft)
	self.plxPitch = ix.camera.Damp(self.plxPitch or 0, my * PLX_ANG * strength, settle, ft)

	local outAng = Angle(ang.p, ang.y, ang.r)
	outAng:RotateAroundAxis(ang:Up(), -self.plxYaw)
	outAng:RotateAroundAxis(ang:Right(), self.plxPitch)

	view.origin = view.origin + self.plxPos
	view.angles = outAng
	return view
end

local function Deadzone(held, live, dz, sz)
	if (dz <= 0 and sz <= 0) then return live end

	local delta = live - held
	local d = delta:Length()
	if (d <= dz) then return held end

	delta = delta / d
	local excess = d - dz
	if (sz > 0 and excess < sz) then
		excess = excess * (excess / sz)
	end

	return held + delta * excess
end

function SHOT:Solve(client, base)
	local ft = FrameTime()

	if (self.mode == "fixed") then
		local origin = self.originFn and self.originFn()
		local focus = self.focusFn and self.focusFn()
		if (!origin or !focus) then return base end

		local dz, sz = self.deadzone or 0, self.softzone or 0
		self.dzPos = Deadzone(self.dzPos or origin, origin, dz, sz)
		self.dzFocus = Deadzone(self.dzFocus or focus, focus, dz, sz)

		self.lerpedPos = self.lerpedPos or self.dzPos
		self.lerpedPos = ix.camera.DampVector(self.lerpedPos, self.dzPos, self.posSettle or 0.12, ft)

		local wishAng = (self.dzFocus - self.lerpedPos):Angle()
		self.lerpedAng = self.lerpedAng or wishAng
		self.lerpedAng = ix.camera.DampAngle(self.lerpedAng, wishAng, self.aimSettle or 0.12, ft)
		self.lerpedAng.r = self.roll or 0

		local outAng = self.lerpedAng
		if (self.angOffset) then
			outAng = Angle(outAng.p + self.angOffset.p, outAng.y + self.angOffset.y, outAng.r + self.angOffset.r)
		end

		return self:ApplyParallax({
			origin = self.lerpedPos,
			angles = outAng,
			fov = self.fov,
			drawviewer = true
		}, ft)
	end

	if (self.mode == "path" and self.path) then
		local ent = self:GetTarget()
		local points = self.path

		if (ent and self.pathLocal != false) then
			local buffer = self.pathBuf or {}
			self.pathBuf = buffer

			for i = 1, #self.path do
				buffer[i] = ent:LocalToWorld(self.path[i])
			end

			for i = #self.path + 1, #buffer do
				buffer[i] = nil
			end

			points = buffer
		end

		local u = self.pathU or 0
		if (self.pathTime and self.pathTime > 0) then
			u = self.elapsed / self.pathTime
			u = self.loop and (u % 1) or math.Clamp(u, 0, 1)
		end

		local wishPos = ix.camera.SamplePath(points, u, self.loop)
		self.lerpedPos = self.lerpedPos or wishPos
		self.lerpedPos = ix.camera.DampVector(self.lerpedPos, wishPos, self.posSettle or 0.15, ft)

		local focusPos = self:GetFocus() or (self.lerpedPos + (self.lerpedAng or Angle()):Forward() * 64)
		local wishAng = (focusPos - self.lerpedPos):Angle()
		self.lerpedAng = self.lerpedAng or wishAng
		self.lerpedAng = ix.camera.DampAngle(self.lerpedAng, wishAng, self.aimSettle or 0.15, ft)
		self.lerpedAng.r = self.roll or 0

		return self:ApplyParallax({
			origin = self.lerpedPos,
			angles = self.lerpedAng,
			fov = self.fov,
			drawviewer = true
		}, ft)
	end

	local focus = self:GetFocus()

	if (!focus) then
		return base
	end

	if (self.mode == "angle") then
		local origin = (base and base.origin) or client:EyePos()
		local wishAng = (focus - origin):Angle()

		self.lerpedAng = self.lerpedAng or wishAng
		self.lerpedAng = ix.camera.DampAngle(self.lerpedAng, wishAng, self.aimSettle or 0.25, ft)
		self.lerpedAng.r = self.roll or 0

		return self:ApplyParallax({
			origin = origin,
			angles = self.lerpedAng,
			fov = self.fov,
			drawviewer = true
		}, ft)
	end

	local ent = self:GetTarget()
	local dir = ent and ent:LocalToWorldAngles(self.angles):Forward() or self.angles:Forward()
	local wishPos = focus + dir * self.distance

	self.lerpedPos = self.lerpedPos or wishPos
	self.lerpedPos = ix.camera.DampVector(self.lerpedPos, wishPos, self.posSettle or 0.5, ft)

	local tr = util.TraceHull({
		start = focus,
		endpos = self.lerpedPos,
		filter = {client, ent},
		mins = TRACE_MINS,
		maxs = TRACE_MAXS
	})
	local origin = tr.Hit and tr.HitPos or self.lerpedPos

	local wishAng = (focus - origin):Angle()
	self.lerpedAng = self.lerpedAng or wishAng
	self.lerpedAng = ix.camera.DampAngle(self.lerpedAng, wishAng, self.aimSettle or 0.45, ft)
	self.lerpedAng.r = self.angles.r or 0

	return self:ApplyParallax({
		origin = origin,
		angles = self.lerpedAng,
		fov = self.fov,
		drawviewer = true
	}, ft)
end

function SHOT:New(data)
	data = data or {}
	setmetatable(data, self)
	data.mode = data.mode or "orbit"
	data.priority = data.priority or 0
	data.blendIn = data.blendIn or 0.6
	data.blendOut = data.blendOut or 0.6
	data.elapsed = 0
	data.angles = data.angles or Angle()
	data.distance = data.distance or 100
	data.fov = data.fov or 75

	return data
end

function SHOT:Reset()
	self.elapsed = 0
	self.lerpedPos = nil
	self.lerpedAng = nil

	return self
end

function SHOT:Advance(ft)
	self.elapsed = self.elapsed + ft

	return (self.duration and self.elapsed >= self.duration)
		or (self.target != nil and !IsValid(self.target))
end

ix.meta.cameraShot = SHOT
