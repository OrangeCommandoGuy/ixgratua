local MODIFIER = MODIFIER

local math_sin = math.sin
local ipairs = ipairs
local Angle = Angle
local CurTime = CurTime
local CreateClientConVar = CreateClientConVar

local TWO_PI = 6.2831853071796

MODIFIER.priority = 8
MODIFIER.phase = "offset"
MODIFIER.maxLOD = 1

local CHAIN = {
	{bone = "spine", weight = 0.3},
	{bone = "spine2", weight = 0.55},
	{bone = "chest", weight = 1},
	{bone = "neck", weight = -0.35}
}

local rate = CreateClientConVar("euphoria_breath_rate", "0.24", true, false)
local depth = CreateClientConVar("euphoria_breath_depth", "1.5", true, false)

function MODIFIER:ShouldRun(rig, entity)
	return ix.config.Get("euphoriaBreathing", true)
end

function MODIFIER:Apply(rig, entity, boneCount)
	local bones = ix.euphoria.ResolveBones(entity)
	if (!bones) then return end

	local phase = (entity:EntIndex() % 17) * 0.37
	local swell = math_sin(CurTime() * rate:GetFloat() * TWO_PI + phase) * depth:GetFloat()

	for _, info in ipairs(CHAIN) do
		local bone = bones[info.bone]

		if (bone) then
			rig:AddOffset(bone, Angle(swell * info.weight, 0, 0))
		end
	end
end
