ix.euphoria = ix.euphoria or {}

local IsValid = IsValid
local ipairs = ipairs
local pairs = pairs

local BONE_NAMES = {
	pelvis = {"ValveBiped.Bip01_Pelvis"},
	spine = {"ValveBiped.Bip01_Spine", "ValveBiped.Bip01_Spine1"},
	spine2 = {"ValveBiped.Bip01_Spine2", "ValveBiped.Bip01_Spine1"},
	chest = {"ValveBiped.Bip01_Spine4", "ValveBiped.Bip01_Spine2"},
	neck = {"ValveBiped.Bip01_Neck1", "ValveBiped.Bip01_Neck"},
	head = {"ValveBiped.Bip01_Head1", "ValveBiped.Bip01_Head"},
	hipL = {"ValveBiped.Bip01_L_Thigh"},
	kneeL = {"ValveBiped.Bip01_L_Calf"},
	footL = {"ValveBiped.Bip01_L_Foot"},
	hipR = {"ValveBiped.Bip01_R_Thigh"},
	kneeR = {"ValveBiped.Bip01_R_Calf"},
	footR = {"ValveBiped.Bip01_R_Foot"},
	shoulderL = {"ValveBiped.Bip01_L_UpperArm"},
	elbowL = {"ValveBiped.Bip01_L_Forearm"},
	handL = {"ValveBiped.Bip01_L_Hand"},
	shoulderR = {"ValveBiped.Bip01_R_UpperArm"},
	elbowR = {"ValveBiped.Bip01_R_Forearm"},
	handR = {"ValveBiped.Bip01_R_Hand"}
}

function ix.euphoria.ResolveBones(entity)
	if (!IsValid(entity)) then return end

	local model = entity:GetModel()
	local cache = entity.ixEuphoriaBones

	if (cache and cache.model == model) then
		return cache
	end

	cache = {model = model}

	for key, candidates in pairs(BONE_NAMES) do
		for _, name in ipairs(candidates) do
			local index = entity:LookupBone(name)

			if (index) then
				cache[key] = index
				break
			end
		end
	end

	entity.ixEuphoriaBones = cache

	return cache
end
