local PLUGIN = PLUGIN

local IsValid = IsValid
local LocalPlayer = LocalPlayer
local FrameTime = FrameTime
local ipairs = ipairs
local pairs = pairs
local player = player
local next = next

local LOD_FULL = 0
local LOD_CHEAP = 1
local LOD_SKIP = 2

local function Teardown()
	for entity in pairs(ix.euphoria.rigs) do
		ix.euphoria.RemoveRig(entity)
	end
end

function PLUGIN:Think()
	if (!ix.config.Get("euphoriaEnabled", true)) then
		if (next(ix.euphoria.rigs)) then
			Teardown()
		end

		return
	end

	local localPlayer = LocalPlayer()
	if (!IsValid(localPlayer)) then return end

	local origin = localPlayer:GetPos()
	local full = ix.config.Get("euphoriaLODDistance", 2048)
	local fullSqr = full * full
	local cheapSqr = (full * 2) * (full * 2)
	local dt = FrameTime()

	for _, client in ipairs(player.GetAll()) do
		local boneCount = client:GetBoneCount()
		local eligible = client:Alive() and !client:GetNoDraw() and boneCount and boneCount > 0

		if (eligible) then
			local rig = ix.euphoria.GetRig(client) or ix.euphoria.AttachRig(client)

			if (rig) then
				local distSqr = origin:DistToSqr(client:GetPos())
				local lod = LOD_SKIP

				if (distSqr <= fullSqr) then
					lod = LOD_FULL
				elseif (distSqr <= cheapSqr) then
					lod = LOD_CHEAP
				end

				rig.lod = lod
				rig.distance = distSqr
				rig.active = lod < LOD_SKIP and !client:IsDormant()

				rig:Update(dt)
			end
		elseif (ix.euphoria.GetRig(client)) then
			ix.euphoria.RemoveRig(client)
		end
	end

	for entity in pairs(ix.euphoria.rigs) do
		if (!IsValid(entity)) then
			ix.euphoria.RemoveRig(entity)
		end
	end
end
