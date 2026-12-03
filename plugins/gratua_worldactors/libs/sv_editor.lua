ix.actor = ix.actor or {}

local IsValid = IsValid
local istable = istable
local isstring = isstring
local pairs = pairs
local table = table

function ix.actor.GetDialogueIDs()
	local out = {""}

	if (istable(ix.dialogues)) then
		for defID in pairs(ix.dialogues.definitions or {}) do
			out[#out + 1] = defID
		end
	end

	table.sort(out)

	return out
end

function ix.actor.BuildPresetPayload()
	local out = {}

	for id, preset in pairs(ix.actor.presets) do
		out[id] = {title = preset.title or id, bStored = preset.bStored == true}
	end

	return out
end

function ix.actor.BuildEditPayload(entity)
	if (!ix.actor.IsActor(entity)) then return nil end

	if (!entity.ixActorEditIdentity) then
		ix.actor.editIdentity = (ix.actor.editIdentity or 0) + 1
		entity.ixActorEditIdentity = ix.actor.editIdentity
		entity:SetNetVar("ixActorEditIdentity", entity.ixActorEditIdentity)
	end

	return {
		cfg = entity.ixConfig or {},
		identity = entity.ixActorEditIdentity,
		configRevision = entity.ixActorConfigRevision or 0,
		active = entity:GetActive(),
		dead = entity:GetDead(),
		health = entity:Health(),
		bFixedUse = entity.actorUseMode != nil,
		presets = ix.actor.BuildPresetPayload(),
		dialogues = ix.actor.GetDialogueIDs()
	}
end

function ix.actor.BuildBrowsePayload()
	local out = {}

	for _, entity in ipairs(ix.actor.GetAll()) do
		local cfg = entity.ixConfig or {}

		out[#out + 1] = {
			index = entity:EntIndex(),
			name = cfg.name or "?",
			label = cfg.label or "",
			tags = cfg.tags or {},
			useMode = cfg.useMode or "none",
			lines = #(cfg.speeches or {}),
			active = entity:GetActive(),
			dead = entity:GetDead(),
			pos = entity:GetPos()
		}
	end

	return out
end

function ix.actor.OpenBrowser(client)
	if (!ix.actor.CanManage(client)) then return false end

	netstream.Start(client, "ixActorBrowser", ix.actor.BuildBrowsePayload())

	return true
end

function ix.actor.OpenEditor(client, entity)
	if (!ix.actor.CanManage(client)) then return false end

	local payload = ix.actor.BuildEditPayload(entity)
	if (!payload) then return false end

	ix.actor.Watch(entity, client)
	netstream.Start(client, "ixActorEditOpen", entity:EntIndex(), payload)

	return true
end

local function Guard(client, index)
	if (!ix.actor.CanManage(client)) then return nil end

	local entity = Entity(tonumber(index) or 0)
	if (!ix.actor.IsActor(entity)) then return nil end

	return entity
end

local MAX_PLACE_SQR = 1024 * 1024

function ix.actor.TracePlacement(client)
	local trace = client:GetEyeTrace()

	if (!trace.Hit or trace.HitPos:DistToSqr(client:GetPos()) > MAX_PLACE_SQR) then return nil end

	return trace.HitPos + trace.HitNormal * 2
end

netstream.Hook("ixActorBrowseRequest", function(client)
	ix.actor.OpenBrowser(client)
end)

netstream.Hook("ixActorEditRequest", function(client, index)
	local entity = Guard(client, index)
	if (!entity) then return end

	ix.actor.OpenEditor(client, entity)
end)

netstream.Hook("ixActorTeleport", function(client, index)
	local entity = Guard(client, index)
	if (!entity) then return end

	client:SetPos(entity:GetPos() + entity:GetForward() * 64 + Vector(0, 0, 8))
	client:SetEyeAngles((entity:GetPos() - client:GetPos()):Angle())
end)

netstream.Hook("ixActorSetPos", function(client, index, pos)
	local entity = Guard(client, index)
	if (!entity or !isvector(pos)) then return end

	if (!util.IsInWorld(pos)) then return end
	if (pos:DistToSqr(client:GetPos()) > MAX_PLACE_SQR) then return end

	entity:SetPos(pos)
	ix.actor.Save(entity)
end)

netstream.Hook("ixActorSetAngles", function(client, index, angles)
	local entity = Guard(client, index)
	if (!entity or !isangle(angles)) then return end

	entity:SetAngles(Angle(math.NormalizeAngle(angles.p), math.NormalizeAngle(angles.y),
		math.NormalizeAngle(angles.r)))
	ix.actor.Save(entity)
end)

netstream.Hook("ixActorSetBone", function(client, index, name, angles, pos)
	local entity = Guard(client, index)
	if (!entity) then return end

	name = ix.actor.SanitiseText(name, ix.actor.MAX_NAME)
	if (name == "") then return end

	local cfg = entity.ixConfig
	if (!istable(cfg)) then return end

	cfg.bones = istable(cfg.bones) and cfg.bones or {}

	local bone = ix.actor.SanitiseBone({
		a = isangle(angles) and {angles.p, angles.y, angles.r} or nil,
		p = isvector(pos) and {pos.x, pos.y, pos.z} or nil
	})

	if (bone and !entity:LookupBone(name)) then return end
	if (bone == nil and cfg.bones[name] == nil) then return end

	if (bone and cfg.bones[name] == nil and table.Count(cfg.bones) >= ix.actor.MAX_BONES) then
		return
	end

	cfg.bones[name] = bone

	ix.actor.ApplyBones(entity, cfg)
	ix.actor.Save(entity)
	ix.actor.PushAppearance(entity, {bones = cfg.bones})
end)

local function IsPositiveInteger(value)
	return isnumber(value) and value > 0 and value % 1 == 0
end

local function EditTarget(index, identity, configRevision)
	local entity = Entity(index)
	if (!ix.actor.IsActor(entity)) then return nil end
	if (!isnumber(identity) or identity != entity.ixActorEditIdentity) then return nil end
	if (configRevision != (entity.ixActorConfigRevision or 0)) then return nil end

	return entity
end

local function RejectEdit(client, index, requestID)
	netstream.Start(client, "ixActorApplyRejected", index, requestID)
end

local function AcknowledgeEdit(client, entity, requestID)
	netstream.Start(client, "ixActorEditOpen", entity:EntIndex(), ix.actor.BuildEditPayload(entity), true, requestID)
end

local function CanUploadItems(items, previous)
	local authored = {}

	for _, item in ipairs(previous or {}) do
		authored[item.model] = true
	end

	local _, bRejected = ix.actor.SanitiseItems(items, function(model)
		return authored[model] or util.IsValidModel(model)
	end)

	return !bRejected
end

netstream.Hook("ixActorApply", function(client, index, cfg, requestID, identity, configRevision)
	if (!ix.actor.CanManage(client) or !IsPositiveInteger(index) or !IsPositiveInteger(requestID)) then return end

	local entity = EditTarget(index, identity, configRevision)
	if (!entity or !istable(cfg)) then
		RejectEdit(client, index, requestID)
		return
	end

	if (!CanUploadItems(cfg.items, entity.ixConfig and entity.ixConfig.items)) then
		RejectEdit(client, index, requestID)
		return
	end

	ix.actor.Apply(entity, cfg)
	ix.actor.Save(entity)

	ix.log.Add(client, "actorEdit", entity.ixConfig.name)
	AcknowledgeEdit(client, entity, requestID)
end)

function ix.actor.DeleteFor(client, entity)
	if (!ix.actor.CanManage(client) or !ix.actor.IsActor(entity)) then return end
	if (entity:GetClass() == ix.actor.VENDOR_CLASS and !ix.vendor.CanManage(client)) then return end

	local name = entity.ixConfig and entity.ixConfig.name or "?"

	ix.actor.Remove(entity)
	ix.log.Add(client, "actorDelete", name)
end

netstream.Hook("ixActorDelete", function(client, index)
	ix.actor.DeleteFor(client, Entity(tonumber(index) or 0))
end)

netstream.Hook("ixActorAction", function(client, index, action, value, identity, configRevision, requestID)
	if (action == "reseed") then
		if (!ix.actor.CanManage(client) or !IsPositiveInteger(index) or !IsPositiveInteger(requestID)) then return end

		local entity = EditTarget(index, identity, configRevision)
		if (!entity or !ix.actor.Reapply(entity)) then
			RejectEdit(client, index, requestID)
			return
		end

		AcknowledgeEdit(client, entity, requestID)
		return
	end

	local entity = Guard(client, index)
	if (!entity) then return end

	if (action == "moveHere") then
		local pos = ix.actor.TracePlacement(client)
		if (!pos) then return end

		entity:SetPos(pos)
		ix.actor.Save(entity)
	elseif (action == "faceMe") then
		entity:SetAngles(Angle(0, (client:GetPos() - entity:GetPos()):Angle().yaw, 0))
		ix.actor.Save(entity)
	elseif (action == "toggle") then
		ix.actor.SetEntityActive(entity, !entity:GetActive())
		ix.log.Add(client, "actorToggle", entity.ixConfig.name, entity:GetActive() and "on" or "off")
	elseif (action == "speak") then
		ix.actor.Speak(entity, value)
	elseif (action == "clearBones") then
		local cfg = entity.ixConfig

		cfg.bones = {}

		ix.actor.ApplyBones(entity, cfg)
		ix.actor.Save(entity)
		ix.actor.PushAppearance(entity, {bones = cfg.bones})

		return
	elseif (action == "revive") then
		ix.actor.Revive(entity)
		ix.actor.SetEntityActive(entity, true)
	elseif (action == "kill") then
		ix.actor.Kill(entity, client)
		ix.log.Add(client, "actorKill", entity.ixConfig.name)
	elseif (action == "vendor") then
		if (!istable(ix.vendor) or !ix.vendor.CanManage(client)) then return end

		if (!entity.ixVendor) then
			local cfg = entity.ixConfig

			cfg.useMode = "vendor"
			ix.actor.ApplyBindings(entity, cfg)
			ix.actor.Save(entity)
		end

		if (entity.ixVendor) then
			netstream.Start(client, "ixVendorEditOpen", entity:EntIndex(),
				ix.vendor.BuildEditPayload(client, entity))
		end

		return
	else
		return
	end

	netstream.Start(client, "ixActorEditOpen", entity:EntIndex(), ix.actor.BuildEditPayload(entity))
end)

netstream.Hook("ixActorPresetSave", function(client, id, cfg)
	if (!ix.actor.CanManage(client)) then return end
	if (!isstring(id) or !istable(cfg)) then return end

	local preset = ix.actor.StorePreset(id, cfg)
	if (!preset) then return end

	netstream.Start(client, "ixActorPresets", ix.actor.BuildPresetPayload())
	ix.log.Add(client, "actorPreset", preset.id)
end)

netstream.Hook("ixActorPresetDelete", function(client, id)
	if (!ix.actor.CanManage(client)) then return end
	if (!isstring(id)) then return end

	if (ix.actor.DeletePreset(id)) then
		netstream.Start(client, "ixActorPresets", ix.actor.BuildPresetPayload())
		ix.log.Add(client, "actorPresetDelete", id)
	end
end)
