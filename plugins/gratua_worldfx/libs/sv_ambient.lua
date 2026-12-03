ix.ambient = ix.ambient or {}

local ents = ents
local ipairs = ipairs
local pairs = pairs
local IsValid = IsValid
local istable = istable

local EMITTER_CLASSES = {ix.ambient.SOUND_CLASS, ix.ambient.PARTICLE_CLASS}

function ix.ambient.GetAll(includeMounted)
	local out = {}

	for _, class in ipairs(EMITTER_CLASSES) do
		for _, entity in ipairs(ents.FindByClass(class)) do
			if (ix.ambient.IsEmitter(entity, includeMounted)) then
				out[#out + 1] = entity
			end
		end
	end

	return out
end

function ix.ambient.Get(name)
	name = ix.ambient.SanitiseName(name)
	if (name == "") then return nil end

	for _, entity in ipairs(ix.ambient.GetAll()) do
		local cfg = entity:GetAmbientConfig()

		if (cfg and cfg:GetName() == name) then return entity end
	end

	return nil
end

function ix.ambient.GetByTag(tag)
	local out = {}

	tag = ix.ambient.SanitiseName(tag)
	if (tag == "") then return out end

	for _, entity in ipairs(ix.ambient.GetAll()) do
		local cfg = entity:GetAmbientConfig()

		if (cfg and cfg:HasTag(tag)) then
			out[#out + 1] = entity
		end
	end

	return out
end

ix.ambient.bSolidMarkers = ix.ambient.bSolidMarkers or false
ix.ambient.bManualSolid = ix.ambient.bManualSolid or false
ix.ambient.editors = ix.ambient.editors or {}

function ix.ambient.HasEditors()
	local bAny = false

	for client in pairs(ix.ambient.editors) do
		if (IsValid(client) and ix.ambient.CanManage(client)) then
			bAny = true
		else
			ix.ambient.editors[client] = nil
		end
	end

	return bAny
end

function ix.ambient.RefreshSolidity()
	local bWant = ix.ambient.bManualSolid or ix.ambient.HasEditors()

	if (bWant == ix.ambient.bSolidMarkers) then return ix.ambient.bSolidMarkers end

	return ix.ambient.SetMarkersSolid(bWant)
end

function ix.ambient.SetEditing(client, bState)
	if (!IsValid(client) or !ix.ambient.CanManage(client)) then return end

	ix.ambient.editors[client] = bState and true or nil

	ix.ambient.RefreshSolidity()
end

function ix.ambient.SetMarkersSolid(bState)
	ix.ambient.bSolidMarkers = bState == true

	for _, entity in ipairs(ix.ambient.GetAll()) do
		entity:ApplyAmbientSolidity()
	end

	return ix.ambient.bSolidMarkers
end

function ix.ambient.FindByAim(client, maxDist, maxRadius)
	if (!IsValid(client)) then return nil end

	maxDist = maxDist or 2048
	maxRadius = maxRadius or 48

	local eye = client:EyePos()
	local dir = client:GetAimVector()
	local best, bestAlong

	for _, entity in ipairs(ix.ambient.GetAll()) do
		local delta = entity:WorldSpaceCenter() - eye
		local along = delta:Dot(dir)

		if (along < 0 or along > maxDist) then continue end
		if ((delta - dir * along):Length() > maxRadius) then continue end

		if (!best or along < bestAlong) then
			best, bestAlong = entity, along
		end
	end

	return best
end

function ix.ambient.SyncAll(client)
	for _, entity in ipairs(ix.ambient.GetAll(true)) do
		entity:SyncAmbient(client)
	end
end

function ix.ambient.SetActive(name, bState, fade)
	local entity = ix.ambient.Get(name)
	if (!IsValid(entity)) then return false end

	return entity:SetAmbientActive(bState, fade)
end

function ix.ambient.SetActiveByTag(tag, bState, fade)
	local count = 0

	for _, entity in ipairs(ix.ambient.GetByTag(tag)) do
		if (entity:SetAmbientActive(bState, fade)) then
			count = count + 1
		end
	end

	return count
end

function ix.ambient.Toggle(name, fade)
	local entity = ix.ambient.Get(name)
	if (!IsValid(entity)) then return false end

	return entity:ToggleAmbient(fade)
end

function ix.ambient.ToggleByTag(tag, fade)
	local count = 0

	for _, entity in ipairs(ix.ambient.GetByTag(tag)) do
		if (entity:ToggleAmbient(fade)) then
			count = count + 1
		end
	end

	return count
end

function ix.ambient.IsActive(name)
	local entity = ix.ambient.Get(name)

	return IsValid(entity) and entity:GetActive()
end

function ix.ambient.Dispatch(target, scope, state, fade)
	local bTag = scope == "tag"

	if (state == "toggle") then
		if (bTag) then return ix.ambient.ToggleByTag(target, fade) end

		return ix.ambient.Toggle(target, fade)
	end

	local bOn = state != "off"

	if (bTag) then return ix.ambient.SetActiveByTag(target, bOn, fade) end

	return ix.ambient.SetActive(target, bOn, fade)
end

function ix.ambient.Spawn(kind, pos, ang, cfg)
	local class = kind == "particle" and ix.ambient.PARTICLE_CLASS or ix.ambient.SOUND_CLASS
	local entity = ents.Create(class)

	if (!IsValid(entity)) then return nil end

	entity:SetPos(pos)
	entity:SetAngles(ang or angle_zero)
	entity:Spawn()
	entity:Activate()

	entity:ApplyAmbient(cfg or {})
	entity:SaveAmbient()

	return entity
end

function ix.ambient.PrepareMountedConfig(kind, cfg)
	if ((kind != "particle" and kind != "sound") or !istable(cfg)) then return end

	local clean = ix.ambient.Sanitise(kind, cfg)
	if (kind == "particle" and clean.effect == "") then return end
	if (kind == "sound" and #clean.beds + #clean.queue + #clean.scatter + #clean.playlist == 0) then return end

	clean.name = ""
	clean.tags = {}
	clean.preset = ""

	return setmetatable(clean, nil)
end

function ix.ambient.SpawnMounted(parent, kind, offset, ang, cfg)
	if (!IsValid(parent)) then return end

	local clean = ix.ambient.PrepareMountedConfig(kind, cfg)
	if (!clean) then return end

	local class = kind == "particle" and ix.ambient.PARTICLE_CLASS or ix.ambient.SOUND_CLASS
	local entity = ents.Create(class)
	if (!IsValid(entity)) then return end

	ix.ambient.mountSerial = (ix.ambient.mountSerial or 0) + 1
	local mountID = ix.ambient.mountSerial
	local pos, worldAng = LocalToWorld(offset, ang, parent:GetPos(), parent:GetAngles())
	entity.ixAmbientMountID = mountID
	entity.DoNotDuplicate = true
	entity:SetPos(pos)
	entity:SetAngles(worldAng)
	entity:Spawn()
	if (!IsValid(entity)) then return end

	entity:SetParent(parent)
	entity:SetLocalPos(offset)
	entity:SetLocalAngles(ang)
	entity:Activate()
	if (!IsValid(entity)) then return end

	entity:InitializeMountedAmbient(clean)

	return entity
end

function ix.ambient.SetupSaveEnts()
	if (!istable(ix.saveEnts)) then return 0 end

	local registered = 0

	for _, class in ipairs(EMITTER_CLASSES) do
		ix.saveEnts:RegisterEntity(class, true, true, true, {
			ShouldSave = function(entity)
				return !entity.ixAmbientMountID
			end,
			OnSave = function(entity, data)
				data.ambient = entity:GetAmbientConfig()

				return data
			end,
			OnRestore = function(entity, data)
				entity:ApplyAmbient(istable(data.ambient) and data.ambient or {})
			end
		})

		registered = registered + 1
	end

	return registered
end
