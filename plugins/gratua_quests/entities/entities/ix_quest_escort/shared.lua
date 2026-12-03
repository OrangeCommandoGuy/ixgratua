ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "@questEscortLoader"
ENT.Spawnable = false
ENT.PhysgunDisabled = true
ENT.DisableDuplicator = true
ENT.DoNotDuplicate = true
ENT.DefaultModel = "models/loader/ships/loader.mdl"
ENT.DefaultSpeed = 100
ENT.EscortMinSpeed = 30
ENT.EscortMaxSpeed = 240
ENT.EscortMinHullRadius = 8
ENT.EscortMinHullHeight = 16

local HOVER_CLEARANCE = Vector(0, 0, 1)
local CONTACT_CLEARANCE = Vector(0, 0, 0.03125)
local HOVER_LIFTS = {
	Vector(0, 0, 24),
	Vector(0, 0, 96),
	Vector(0, 0, 384),
	Vector(0, 0, 1536)
}
local RECOVERY_LIFT = HOVER_LIFTS[#HOVER_LIFTS]
local RECOVERY_CLEARANCES = {HOVER_CLEARANCE, CONTACT_CLEARANCE}

function ENT:GetEscortHullDimensions(mins, maxs)
	local x = math.max(math.abs(mins.x), math.abs(maxs.x), self.EscortMinHullRadius)
	local y = math.max(math.abs(mins.y), math.abs(maxs.y), self.EscortMinHullRadius)
	local top = math.max(mins.z + self.EscortMinHullHeight, maxs.z)

	return x, y, top, math.sqrt(x * x + y * y)
end

local function IsBlocked(trace)
	return trace.Hit or trace.StartSolid or trace.AllSolid
end

local function IsWorldGeometry(trace)
	return trace.HitWorld and !trace.HitSky and (trace.HitBox or 0) == 0 and trace.HitTexture != "**studio**"
end

local function IgnoreEntities()
	return false
end

local function IsTerrain(trace)
	if (!IsWorldGeometry(trace) or trace.StartSolid or trace.AllSolid) then return false end

	local slope = trace.HitNormal.z
	return slope > 0 or (slope == 0 and trace.HitTexture == "**displacement**")
end

local function Settle(owner, reached, target, filter)
	if (target.z > reached.z) then
		if (!IsBlocked(owner:TraceEscortHull(reached, target, filter))) then return target end
		return
	end

	local trace = owner:TraceEscortHull(reached, target - HOVER_CLEARANCE, filter)
	if (!IsBlocked(trace)) then return target end
	if (trace.StartSolid or trace.AllSolid) then return end

	if (!IsTerrain(trace)) then
		if (!IsBlocked(owner:TraceEscortHull(reached, target, filter))) then return target end
		return
	end

	local height = math.max(target.z, trace.HitPos.z + HOVER_CLEARANCE.z)
	local settled = Vector(target.x, target.y, height)
	if (height > reached.z and IsBlocked(owner:TraceEscortHull(reached, settled, filter))) then return reached end

	return settled
end

function ENT:GetEscortPlacementPose(target, filter)
	local occupied = self:TraceEscortHull(target, target, filter)
	if (!IsBlocked(occupied)) then
		return Settle(self, target, target, filter)
	end

	if (!occupied.StartSolid or !IsWorldGeometry(occupied)) then return end

	local escape = self:TraceEscortHull(target, target + RECOVERY_LIFT, IgnoreEntities, true)
	local exit = escape.FractionLeftSolid or 0
	if (!escape.StartSolid or escape.AllSolid or exit <= 0) then return end

	local exitPos = target + RECOVERY_LIFT * exit
	local remaining = ((escape.Fraction or 1) - exit) * RECOVERY_LIFT.z

	for _, clearance in ipairs(RECOVERY_CLEARANCES) do
		if (clearance.z >= remaining) then continue end

		local pose = exitPos + clearance
		local sweep = self:TraceEscortHull(target, pose, filter)
		if (!sweep.StartSolid or sweep.AllSolid or (sweep.Fraction or 1) < 1) then continue end

		if (!IsBlocked(self:TraceEscortHull(pose, pose, filter))) then return pose end
	end
end

function ENT:GetEscortMovePose(from, target)
	if (target.z > from.z and !IsBlocked(self:TraceEscortHull(from, target))) then
		return Settle(self, target, target)
	end

	local across = Vector(target.x, target.y, from.z)
	local sweep = self:TraceEscortHull(from, across)
	if (!IsBlocked(sweep)) then return Settle(self, across, target) end

	if (target.z < from.z and !IsBlocked(self:TraceEscortHull(from, target))) then
		return Settle(self, target, target)
	end

	if (!IsTerrain(sweep)) then return end

	for _, lift in ipairs(HOVER_LIFTS) do
		local raised = from + lift
		local overhead = self:TraceEscortHull(from, raised)
		if (overhead.StartSolid or overhead.AllSolid) then return end

		if (overhead.Hit) then
			raised = overhead.HitPos - CONTACT_CLEARANCE
			if (raised.z <= from.z) then return end
		end

		across.z = raised.z
		sweep = self:TraceEscortHull(raised, across)
		if (!IsBlocked(sweep)) then return Settle(self, across, target) end
		if (overhead.Hit or !IsTerrain(sweep)) then return end
	end
end
