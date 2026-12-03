local MODIFIER = MODIFIER

local ipairs = ipairs
local Angle = Angle
local CreateClientConVar = CreateClientConVar
local math = math

MODIFIER.priority = 15
MODIFIER.phase = "offset"
MODIFIER.maxLOD = 0

local CHAIN = {
	{bone = "neck", weight = 0.4},
	{bone = "head", weight = 0.6}
}

local maxYaw = CreateClientConVar("euphoria_lookat_maxyaw", "45", true, false)
local maxPitch = CreateClientConVar("euphoria_lookat_maxpitch", "35", true, false)
local yawGain = CreateClientConVar("euphoria_lookat_yaw", "0.5", true, false)
local pitchGain = CreateClientConVar("euphoria_lookat_pitch", "0.4", true, false)

function MODIFIER:ShouldRun(rig, entity)
	return ix.config.Get("euphoriaLookAt", true)
end

function MODIFIER:Apply(rig, entity, boneCount)
	local bones = ix.euphoria.ResolveBones(entity)
	if (!bones) then return end

	local eyeAngles = entity:EyeAngles()
	local deltaYaw = math.Clamp(
		math.AngleDifference(eyeAngles.y, entity:GetRenderAngles().y),
		-maxYaw:GetFloat(),
		maxYaw:GetFloat()
	)
	local pitch = math.Clamp(eyeAngles.p, -maxPitch:GetFloat(), maxPitch:GetFloat())

	local yg, pg = yawGain:GetFloat(), pitchGain:GetFloat()

	for _, info in ipairs(CHAIN) do
		local bone = bones[info.bone]

		if (bone) then
			rig:AddOffset(bone, Angle(pitch * info.weight * pg, deltaYaw * info.weight * yg, 0))
		end
	end
end
