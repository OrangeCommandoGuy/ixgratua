local PLACEMENT = ix.meta.placement or {}
PLACEMENT.__index = PLACEMENT
PLACEMENT.id = ""
PLACEMENT.class = ""
PLACEMENT.maxDistance = 300
PLACEMENT.scaleMin = 0.25
PLACEMENT.scaleMax = 4
PLACEMENT.axisStep = 2
PLACEMENT.axisLimit = 128
PLACEMENT.rotationYaw = 0
PLACEMENT.allowWalls = false
PLACEMENT.allowCeilings = false
PLACEMENT.requireGround = true

local GROUND_TRACE_PAD = Vector(0, 0, 2)
local GROUND_TOLERANCE = 1

function PLACEMENT:ValidateGround(pos, ang, scale, context, filter)
	if (self.requireGround == false) then
		return true
	end

	if (!isvector(pos) or !isangle(ang) or !isnumber(scale)
		or scale <= 0 or scale != scale or scale == math.huge) then
		return false, "placementNoGround"
	end

	local model = self:ResolveModel(context)
	local info = isstring(model) and model != "" and util.GetModelInfo(model)
	local mins = info and info.HullMin
	if (!isvector(mins) or mins.z != mins.z or math.abs(mins.z) == math.huge) then
		return false, "placementNoGround"
	end

	local contact = pos + ang:Up() * (mins.z * scale)
	local lengthSquared = contact:LengthSqr()
	if (lengthSquared != lengthSquared or lengthSquared == math.huge) then
		return false, "placementNoGround"
	end

	local trace = util.TraceLine({
		start = contact + GROUND_TRACE_PAD,
		endpos = contact - GROUND_TRACE_PAD,
		filter = filter,
		mask = MASK_SOLID
	})

	if (!self:ValidateSurface(trace) or !isvector(trace.HitPos)
		or trace.HitNormal:GetNormalized().z < ix.placement.FLOOR_NORMAL_Z
		or trace.HitPos:DistToSqr(contact) > GROUND_TOLERANCE * GROUND_TOLERANCE) then
		return false, "placementNoGround"
	end

	return true
end

function PLACEMENT:ValidateSurface(trace)
	if (!istable(trace) or !trace.Hit or trace.HitSky or trace.StartSolid or trace.AllSolid) then
		return false, "placementNoSurface"
	end

	local normal = trace.HitNormal
	if (!isvector(normal)) then
		return false, "placementNoSurface"
	end

	local lengthSquared = normal:LengthSqr()
	if (lengthSquared <= 0 or lengthSquared != lengthSquared or lengthSquared == math.huge) then
		return false, "placementNoSurface"
	end

	local normalZ = normal:GetNormalized().z
	if (normalZ >= ix.placement.FLOOR_NORMAL_Z) then
		return true
	end

	if (normalZ <= -ix.placement.FLOOR_NORMAL_Z) then
		if (self.allowCeilings == true) then
			return true
		end

		return false, "placementCeilingNotAllowed"
	end

	if (self.allowWalls == true) then
		return true
	end

	return false, "placementWallNotAllowed"
end

function PLACEMENT:__tostring()
	return "placement["..self.id.."]"
end

function PLACEMENT:GetID()
	return self.id
end

function PLACEMENT:GetClass()
	return self.class
end

function PLACEMENT:IsCapable(key)
	local capabilities = self.capabilities

	return istable(capabilities) and capabilities[key] == true
end

function PLACEMENT:StepIndex()
	local steps = ix.placement.ROTATION_STEPS
	local want = tonumber(self.rotationStep) or ix.placement.DEFAULT_STEP

	for i = 1, #steps do
		if (steps[i] == want) then
			return i
		end
	end

	return 1
end

function PLACEMENT:ClampScale(scale)
	if (!self:IsCapable("scale")) then
		return 1
	end

	return math.Clamp(tonumber(scale) or 1, self.scaleMin, self.scaleMax)
end

function PLACEMENT:ClampAxis(value)
	local limit = self.axisLimit

	return math.Clamp(tonumber(value) or 0, -limit, limit)
end

function PLACEMENT:WithinRange(from, pos)
	local maxDistance = self.maxDistance

	return from:DistToSqr(pos) <= maxDistance * maxDistance
end

function PLACEMENT:ResolveModel(context)
	if (isfunction(self.GetModel)) then
		return self.GetModel(context) or self.model
	end

	return self.model
end

function PLACEMENT:NewState()
	return {
		yaw = ix.placement.NormalizeAngle(self.rotationYaw),
		pitch = 0,
		roll = 0,
		scale = 1,
		stepIndex = self:StepIndex(),
		axisIndex = 1,
		offsets = {x = 0, y = 0, z = 0},
		bSnap = self:IsCapable("snap"),
		bCollision = self:IsCapable("collision")
	}
end

function PLACEMENT:SanitizeState(state)
	state = istable(state) and state or {}

	local out = self:NewState()

	if (self:IsCapable("rotate") and state.yaw != nil) then
		out.yaw = ix.placement.NormalizeAngle(state.yaw)
	end

	if (self:IsCapable("pitch")) then
		out.pitch = ix.placement.NormalizeAngle(state.pitch)
	end

	if (self:IsCapable("roll")) then
		out.roll = ix.placement.NormalizeAngle(state.roll)
	end

	out.scale = self:ClampScale(state.scale)

	if (self:IsCapable("axis")) then
		local offsets = istable(state.offsets) and state.offsets or {}

		out.offsets = {
			x = self:ClampAxis(offsets.x),
			y = self:ClampAxis(offsets.y),
			z = self:ClampAxis(offsets.z)
		}
	end

	return out
end

function PLACEMENT:CanStartFor(client, context)
	if (isfunction(self.CanStart)) then
		return self.CanStart(client, context)
	end

	return true
end

function PLACEMENT:Validate(client, pos, ang, state, context)
	if (isfunction(self.OnValidate)) then
		return self.OnValidate(client, pos, ang, state, context)
	end

	return true
end

function PLACEMENT:Place(client, pos, ang, state, context)
	if (!self:ValidateGround(pos, ang, state.scale, context, client)) then
		return nil, false
	end

	if (isfunction(self.OnPlace)) then
		local entity = self.OnPlace(client, pos, ang, state, context)

		if (entity == true) then
			return nil, true
		end

		return entity, false
	end

	local entity = ents.Create(self.class)

	if (IsValid(entity)) then
		if (self.model) then
			entity:SetModel(self.model)
		end

		entity:SetPos(pos)
		entity:SetAngles(ang)
		entity:Spawn()

		if (state.scale != 1) then
			entity:SetModelScale(state.scale)
		end
	end

	return entity, false
end

ix.meta.placement = PLACEMENT
