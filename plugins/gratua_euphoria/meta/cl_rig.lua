local RIG = ix.meta.euphoriaRig or {}
RIG.__index = RIG

local ipairs = ipairs
local pairs = pairs
local IsValid = IsValid
local Matrix = Matrix
local Vector = Vector
local Lerp = Lerp
local LerpVector = LerpVector
local setmetatable = setmetatable
local vector_origin = vector_origin
local CreateClientConVar = CreateClientConVar
local math = math
local table = table
local Angle = Angle

local smoothing = CreateClientConVar(
	"euphoria_smoothing",
	"10",
	true,
	false,
	"Euphoria motion smoothing response rate (lower = smoother, higher = snappier)."
)

local MAX_STEP = 0.05

local MAX_SPRING_VEL = 4000
local huge = math.huge

local function Bad(x)
	return x != x or x == huge or x == -huge
end

local sortedModifiers, sortedVersion

local function GetModifiers()
	local list = ix.euphoria.modifiers or {}
	local version = ix.euphoria.modifierVersion or 0

	if (sortedModifiers and sortedVersion == version) then
		return sortedModifiers
	end

	sortedModifiers = {}

	for _, modifier in pairs(list) do
		sortedModifiers[#sortedModifiers + 1] = modifier
	end

	table.sort(sortedModifiers, function(a, b)
		return (a.priority or 0) < (b.priority or 0)
	end)

	sortedVersion = version

	return sortedModifiers
end

function RIG:New(entity)
	local rig = setmetatable({
		entity = entity,
		state = {},
		offsets = {},
		world = {},
		live = {},
		lod = 0,
		active = false,
		localAccel = vector_origin,
		yawRate = 0,
		prevVelocity = entity:GetVelocity(),
		prevYaw = entity:GetRenderAngles().y
	}, self)

	rig.callbackID = entity:AddCallback("BuildBonePositions", function(_, boneCount)
		rig:Solve(boneCount)
	end)

	return rig
end

function RIG:State(id)
	local bag = self.state[id]

	if (!bag) then
		bag = {}
		self.state[id] = bag
	end

	return bag
end

function RIG:AddOffset(bone, ang)
	if (!bone or !ang) then return end

	local current = self.offsets[bone]

	if (current) then
		current.p = current.p + ang.p
		current.y = current.y + ang.y
		current.r = current.r + ang.r
	else
		self.offsets[bone] = Angle(ang.p, ang.y, ang.r)
	end
end

function RIG:ClampSpring(spring, dt, maxOff)
	local off, vel = spring.off, spring.vel

	if (Bad(off.p) or Bad(off.y) or Bad(off.r) or Bad(vel.p) or Bad(vel.y) or Bad(vel.r)) then
		off.p, off.y, off.r = 0, 0, 0
		vel.p, vel.y, vel.r = 0, 0, 0

		return
	end

	vel.p = math.Clamp(vel.p, -MAX_SPRING_VEL, MAX_SPRING_VEL)
	vel.y = math.Clamp(vel.y, -MAX_SPRING_VEL, MAX_SPRING_VEL)
	vel.r = math.Clamp(vel.r, -MAX_SPRING_VEL, MAX_SPRING_VEL)

	off.p = math.Clamp(off.p + vel.p * dt, -maxOff, maxOff)
	off.y = math.Clamp(off.y + vel.y * dt, -maxOff, maxOff)
	off.r = math.Clamp(off.r + vel.r * dt, -maxOff, maxOff)
end

function RIG:Runs(modifier)
	if (self.lod > (modifier.maxLOD or 0)) then return false end
	if (modifier.ShouldRun and !modifier:ShouldRun(self, self.entity)) then return false end

	return true
end

function RIG:BuildHierarchy(boneCount)
	local entity = self.entity

	if (self.hierarchyModel == entity:GetModel() and self.order) then
		return
	end

	local parent, order, queued = {}, {}, {}

	local function Visit(i)
		if (queued[i] or i < 0 or i >= boneCount) then return end

		local p = entity:GetBoneParent(i)
		parent[i] = p

		if (p and p >= 0 and p < boneCount) then
			Visit(p)
		end

		queued[i] = true
		order[#order + 1] = i
	end

	for i = 0, boneCount - 1 do
		Visit(i)
	end

	self.parent = parent
	self.order = order
	self.hierarchyModel = entity:GetModel()
end

function RIG:Update(dt)
	local entity = self.entity
	if (!IsValid(entity)) then return end

	local velocity = entity:GetVelocity()
	local angles = entity:GetRenderAngles()

	if (!self.active or dt <= 0) then
		self.localAccel = vector_origin
		self.yawRate = 0
		self.prevVelocity = velocity
		self.prevYaw = angles.y

		return
	end

	local rawAccel = (velocity - self.prevVelocity) / dt
	local targetAccel = Vector(rawAccel:Dot(angles:Forward()), rawAccel:Dot(angles:Right()), rawAccel.z)
	local targetYaw = math.AngleDifference(angles.y, self.prevYaw) / dt

	local t = math.Clamp(dt * smoothing:GetFloat(), 0, 1)
	self.localAccel = LerpVector(t, self.localAccel or vector_origin, targetAccel)
	self.yawRate = Lerp(t, self.yawRate or 0, targetYaw)

	self.prevVelocity = velocity
	self.prevYaw = angles.y

	local stepDt = math.min(dt, MAX_STEP)

	for _, modifier in ipairs(GetModifiers()) do
		if (modifier.Think and self:Runs(modifier)) then
			modifier:Think(self, entity, stepDt)
		end
	end
end

function RIG:Solve(boneCount)
	local entity = self.entity
	if (!IsValid(entity) or !self.active or boneCount < 1) then return end

	self:BuildHierarchy(boneCount)

	local live = self.live

	for i = 0, boneCount - 1 do
		live[i] = entity:GetBoneMatrix(i)
	end

	local offsets = self.offsets

	for key in pairs(offsets) do
		offsets[key] = nil
	end

	local modifiers = GetModifiers()

	for _, modifier in ipairs(modifiers) do
		if (modifier.phase != "ik" and modifier.Apply and self:Runs(modifier)) then
			modifier:Apply(self, entity, boneCount)
		end
	end

	local world = self.world
	local parent = self.parent
	local localMatrix = self.localMatrix or Matrix()
	local rotation = self.rotationMatrix or Matrix()
	self.localMatrix = localMatrix
	self.rotationMatrix = rotation

	for _, i in ipairs(self.order) do
		local lw = live[i]

		if (lw) then
			local p = parent[i]
			local off = offsets[i]
			local result = world[i] or Matrix()

			if (p and p >= 0 and live[p] and world[p]) then
				localMatrix:Set(live[p])
				localMatrix:InvertTR()
				localMatrix:Mul(lw)

				if (off) then
					rotation:Identity()
					rotation:SetAngles(off)
					localMatrix:Mul(rotation)
				end

				result:Set(world[p])
				result:Mul(localMatrix)
			else
				result:Set(lw)

				if (off) then
					rotation:Identity()
					rotation:SetAngles(off)
					result:Mul(rotation)
				end
			end

			world[i] = result
			entity:SetBoneMatrix(i, result)
		end
	end

	for _, modifier in ipairs(modifiers) do
		if (modifier.phase == "ik" and modifier.Apply and self:Runs(modifier)) then
			modifier:Apply(self, entity, boneCount)
		end
	end
end

ix.meta.euphoriaRig = RIG
