ix.ambient = ix.ambient or {}

local istable = istable
local isstring = isstring
local pairs = pairs

function ix.ambient.BuildPresetPayload()
	local out = {}

	for id, preset in pairs(ix.ambient.presets) do
		out[id] = {kind = preset.kind, title = preset:GetTitle(), bStored = preset:IsStored()}
	end

	return out
end

function ix.ambient.OpenEditor(client, entity)
	if (!ix.ambient.CanManage(client)) then return false end

	local payload = ix.ambient.IsEmitter(entity) and entity:BuildAmbientPayload() or nil
	if (!payload) then return false end

	netstream.Start(client, "ixAmbientEditOpen", entity:EntIndex(), payload)

	return true
end

local function Guard(client, index)
	if (!ix.ambient.CanManage(client)) then return nil end

	local entity = Entity(index)
	if (!ix.ambient.IsEmitter(entity)) then return nil end

	return entity
end

netstream.Hook("ixAmbientApply", function(client, index, cfg)
	local entity = Guard(client, index)
	if (!entity or !istable(cfg)) then return end

	entity:ApplyAmbient(cfg)
	entity:SaveAmbient()

	ix.log.Add(client, "ambientEdit", entity:GetAmbientName())
end)

netstream.Hook("ixAmbientToggleRequest", function(client, index)
	local entity = Guard(client, index)
	if (!entity) then return end

	entity:ToggleAmbient(0)

	ix.log.Add(client, "ambientToggle", entity:GetAmbientName(),
		entity:GetActive() and "on" or "off")
end)

netstream.Hook("ixAmbientDelete", function(client, index)
	local entity = Guard(client, index)
	if (!entity) then return end

	local name = entity:GetAmbientName()

	netstream.Start(nil, "ixAmbientRemove", entity:EntIndex())
	entity:RemoveAmbient()

	ix.log.Add(client, "ambientDelete", name)
end)

netstream.Hook("ixAmbientEditRequest", function(client, index)
	local entity = Guard(client, index)
	if (!entity) then return end

	ix.ambient.OpenEditor(client, entity)
end)

netstream.Hook("ixAmbientTeleport", function(client, index)
	local entity = Guard(client, index)
	if (!entity or client:InVehicle()) then return end

	local target = entity:GetPos()
	local offset = Vector(56, 56, 40)

	client:SetPos(target + offset)
	client:SetEyeAngles((-offset):Angle())

	ix.log.Add(client, "ambientTeleport", entity:GetAmbientName())
end)

netstream.Hook("ixAmbientMove", function(client, index)
	local entity = Guard(client, index)
	if (!entity) then return end

	local trace = client:GetEyeTrace()
	if (!trace.Hit) then return end

	entity:SetPos(trace.HitPos + trace.HitNormal * 4)
	entity:SaveAmbient()
	entity:SyncAmbient()
end)

netstream.Hook("ixAmbientPresetSave", function(client, id, kind, cfg)
	if (!ix.ambient.CanManage(client)) then return end
	if (!isstring(id) or !istable(cfg)) then return end

	local preset = ix.ambient.StorePreset(id, kind, cfg)
	if (!preset) then return end

	netstream.Start(client, "ixAmbientPresets", ix.ambient.BuildPresetPayload())
	ix.log.Add(client, "ambientPreset", preset.id)
end)

netstream.Hook("ixAmbientPresetDelete", function(client, id)
	if (!ix.ambient.CanManage(client)) then return end
	if (!isstring(id)) then return end

	if (ix.ambient.DeletePreset(id)) then
		netstream.Start(client, "ixAmbientPresets", ix.ambient.BuildPresetPayload())
		ix.log.Add(client, "ambientPresetDelete", id)
	end
end)

netstream.Hook("ixAmbientSetPos", function(client, index, pos)
	local entity = Guard(client, index)
	if (!entity or !isvector(pos)) then return end

	local clamped = Vector(
		math.Clamp(pos.x, -16384, 16384),
		math.Clamp(pos.y, -16384, 16384),
		math.Clamp(pos.z, -16384, 16384)
	)

	entity:SetPos(clamped)
	entity:SaveAmbient()
	entity:SyncAmbient()
end)

netstream.Hook("ixAmbientEditing", function(client, bState)
	ix.ambient.SetEditing(client, bState == true)
end)

netstream.Hook("ixAmbientRequestPresets", function(client)
	if (!ix.ambient.CanManage(client)) then return end

	netstream.Start(client, "ixAmbientPresets", ix.ambient.BuildPresetPayload())
end)
