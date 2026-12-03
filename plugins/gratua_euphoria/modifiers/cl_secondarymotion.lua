local MODIFIER = MODIFIER

local ipairs = ipairs
local Angle = Angle
local vector_origin = vector_origin
local CreateClientConVar = CreateClientConVar
local math = math

MODIFIER.priority = 10
MODIFIER.phase = "offset"
MODIFIER.maxLOD = 1

local TRACKED = {
	{bone = "spine", weight = 0.25, torso = true},
	{bone = "spine2", weight = 0.4, torso = true},
	{bone = "chest", weight = 0.55, torso = true},
	{bone = "neck", weight = 0.8, level = 0.5},
	{bone = "head", weight = 1, level = 0.5},
	{bone = "shoulderL", weight = 0.45},
	{bone = "shoulderR", weight = 0.45}
}

local levelled = Angle(0, 0, 0)

local stiffness = CreateClientConVar("euphoria_secondary_stiffness", "120", true, false)
local damping = CreateClientConVar("euphoria_secondary_damping", "22", true, false)
local accelGain = CreateClientConVar("euphoria_secondary_accel", "0.012", true, false)
local turnGain = CreateClientConVar("euphoria_secondary_turn", "0.06", true, false)
local maxAngle = CreateClientConVar("euphoria_secondary_max", "14", true, false)

function MODIFIER:ShouldRun(rig, entity)
	return ix.config.Get("euphoriaSecondaryMotion", true)
end

function MODIFIER:Think(rig, entity, dt)
	local bones = ix.euphoria.ResolveBones(entity)
	if (!bones) then return end

	local state = rig:State(self.id)
	local accel = rig.localAccel or vector_origin
	local yawRate = rig.yawRate or 0

	local k = stiffness:GetFloat()
	local c = damping:GetFloat()
	local maxOff = maxAngle:GetFloat()

	local forcePitch = -accel.x * accelGain:GetFloat()
	local forceRoll = accel.y * accelGain:GetFloat()
	local forceYaw = -yawRate * turnGain:GetFloat()

	for _, info in ipairs(TRACKED) do
		local bone = bones[info.bone]
		if (!bone) then continue end

		local spring = state[bone]

		if (!spring) then
			spring = {off = Angle(0, 0, 0), vel = Angle(0, 0, 0)}
			state[bone] = spring
		end

		local off, vel = spring.off, spring.vel
		local w = info.weight

		vel.p = vel.p + ((forcePitch * w - off.p) * k - vel.p * c) * dt
		vel.y = vel.y + ((forceYaw * w - off.y) * k - vel.y * c) * dt

		if (!info.level) then
			vel.r = vel.r + ((forceRoll * w - off.r) * k - vel.r * c) * dt
		end

		rig:ClampSpring(spring, dt, maxOff)
	end
end

function MODIFIER:Apply(rig, entity, boneCount)
	local bones = ix.euphoria.ResolveBones(entity)
	if (!bones) then return end

	local state = rig:State(self.id)
	local carried = 0

	for _, info in ipairs(TRACKED) do
		if (info.torso) then
			local bone = bones[info.bone]
			local spring = bone and state[bone]

			if (spring) then
				carried = carried + spring.off.r
			end
		end
	end

	for _, info in ipairs(TRACKED) do
		local bone = bones[info.bone]
		local spring = bone and state[bone]

		if (spring) then
			local off = spring.off

			if (info.level) then
				levelled.p = off.p
				levelled.y = off.y
				levelled.r = -carried * info.level

				rig:AddOffset(bone, levelled)
			else
				rig:AddOffset(bone, off)
			end
		end
	end
end
