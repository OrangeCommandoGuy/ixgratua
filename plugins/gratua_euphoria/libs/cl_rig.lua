ix.euphoria = ix.euphoria or {}
ix.euphoria.rigs = ix.euphoria.rigs or {}

local IsValid = IsValid

function ix.euphoria.GetRig(entity)
	return ix.euphoria.rigs[entity]
end

function ix.euphoria.AttachRig(entity)
	if (!IsValid(entity)) then return end

	local existing = ix.euphoria.rigs[entity]
	if (existing) then return existing end

	local rig = ix.meta.euphoriaRig:New(entity)

	ix.euphoria.rigs[entity] = rig

	return rig
end

function ix.euphoria.RemoveRig(entity)
	local rig = ix.euphoria.rigs[entity]
	if (!rig) then return end

	if (IsValid(entity) and rig.callbackID) then
		entity:RemoveCallback("BuildBonePositions", rig.callbackID)
	end

	ix.euphoria.rigs[entity] = nil
end
