local MAX_ASSET = 192
local MAX_OFFSET = 1024
local MAX_REACH = 768
local MAX_BODYGROUPS = 32
local MAX_INDEX = 255
local MIN_SCALE = 0.05
local MAX_SCALE = 8
local MAX_WORLD_POS = 32768

local PROP_CLASSES = {
	prop_physics = true,
	prop_physics_multiplayer = true
}

local function Finite(value)
	return isnumber(value) and value > -math.huge and value < math.huge
end

local function BoundedVector(value, limit)
	return isvector(value) and math.abs(value.x) <= limit and math.abs(value.y) <= limit
		and math.abs(value.z) <= limit
end

local function FiniteAngle(value)
	return isangle(value) and Finite(value.p) and Finite(value.y) and Finite(value.r)
end

local function Index(value, max)
	if (Finite(value) and value >= 0 and value <= max and value % 1 == 0) then return value end
end

local function SanitizeModel(asset, restoring)
	if (!isstring(asset) or #asset > MAX_ASSET or !asset:match("^models/[%w_.%-%s/]+%.mdl$")
		or asset:find("..", 1, true) or asset:find("[%c]") or asset:find("//", 1, true)) then return end
	if (restoring or util.IsValidModel(asset)) then return asset end
end

local function SanitizeMaterial(asset)
	if (!isstring(asset) or #asset > MAX_ASSET or !asset:match("^[%w_][%w_.%-%s/]*$")
		or asset:find("..", 1, true) or asset:find("[%c]") or asset:find("//", 1, true)) then return end

	return asset
end

local function SanitizeColor(color)
	if (!istable(color) or !Finite(color.r) or !Finite(color.g) or !Finite(color.b) or !Finite(color.a)) then return end

	return {
		r = math.floor(math.Clamp(color.r, 0, MAX_INDEX)),
		g = math.floor(math.Clamp(color.g, 0, MAX_INDEX)),
		b = math.floor(math.Clamp(color.b, 0, MAX_INDEX)),
		a = math.floor(math.Clamp(color.a, 0, MAX_INDEX))
	}
end

local function SanitizeBodygroups(groups)
	if (!istable(groups)) then return end

	local out, seen = {}, {}
	for index = 1, MAX_BODYGROUPS do
		local entry = rawget(groups, index)
		if (!istable(entry)) then continue end

		local id = Index(entry.id, MAX_BODYGROUPS - 1)
		local value = Index(entry.value, MAX_INDEX)
		if (!id or !value or seen[id]) then continue end

		seen[id] = true
		out[#out + 1] = {id = id, value = value}
	end

	if (#out > 0) then return out end
end

function ix.quest.SanitizeEscortAttachment(raw, restoring)
	if (!istable(raw) or !BoundedVector(raw.offset, MAX_OFFSET)) then return end

	local ang = raw.ang
	if (ang != nil and !FiniteAngle(ang)) then return end

	local out = {
		mode = raw.mode,
		offset = Vector(raw.offset.x, raw.offset.y, raw.offset.z),
		ang = ang and Angle(math.NormalizeAngle(ang.p), math.NormalizeAngle(ang.y), math.NormalizeAngle(ang.r))
			or Angle(0, 0, 0)
	}

	if (raw.mode == "sound" or (raw.mode == "particle" and raw.cfg != nil)) then
		out.cfg = ix.ambient and ix.ambient.PrepareMountedConfig and ix.ambient.PrepareMountedConfig(raw.mode, raw.cfg)
		return out.cfg and out or nil
	end

	if (raw.mode == "particle") then
		if (!isstring(raw.asset) or #raw.asset > MAX_ASSET or !raw.asset:match("^[%w_.%-]+$")
			or raw.asset:find("..", 1, true)) then return end

		out.asset = raw.asset
		return out
	end

	if (raw.mode != "prop" and raw.mode != "merge") then return end

	out.asset = SanitizeModel(raw.asset, restoring)
	if (!out.asset) then return end

	out.skin = Index(raw.skin, MAX_INDEX)
	out.bodygroups = SanitizeBodygroups(raw.bodygroups)
	out.color = SanitizeColor(raw.color)
	out.material = SanitizeMaterial(raw.material)

	if (Finite(raw.scale) and raw.scale >= MIN_SCALE and raw.scale <= MAX_SCALE) then
		out.scale = raw.scale
	end

	return out
end

function ix.quest.CaptureEscortProp(client, entity, parentPos, parentAng)
	if (!IsValid(client) or !client:IsPlayer() or !client:IsAdmin() or !IsValid(entity)) then return end
	if (!BoundedVector(parentPos, MAX_WORLD_POS) or !FiniteAngle(parentAng)) then return end
	if (!PROP_CLASSES[entity:GetClass()] or entity:GetCreator() != client or entity:CreatedByMap()
		or entity:GetPersistent() or entity.ixSaveEntsID or entity.ixSaveEntsBeingCreated
		or entity:IsPlayerHolding() or entity:IsMarkedForDeletion() or IsValid(entity:GetParent())
		or next(entity:GetChildren()) or entity.Constraints and next(entity.Constraints)) then return end

	local pos, ang = entity:GetPos(), entity:GetAngles()
	if (!BoundedVector(pos, MAX_WORLD_POS) or !FiniteAngle(ang)
		or pos:DistToSqr(client:GetPos()) > MAX_REACH * MAX_REACH) then return end

	local offset, localAng = WorldToLocal(pos, ang, parentPos, parentAng)
	local groups = {}
	for id = 0, math.min(entity:GetNumBodyGroups(), MAX_BODYGROUPS) - 1 do
		local value = entity:GetBodygroup(id)
		if (value > 0) then
			groups[#groups + 1] = {id = id, value = value}
		end
	end

	local color = entity:GetColor()

	return ix.quest.SanitizeEscortAttachment({
		mode = "prop",
		asset = entity:GetModel(),
		offset = offset,
		ang = localAng,
		skin = entity:GetSkin(),
		bodygroups = groups,
		scale = entity:GetModelScale(),
		color = {r = color.r, g = color.g, b = color.b, a = color.a},
		material = entity:GetMaterial()
	})
end

function ix.quest.CaptureEscortEffect(client, entity, parentPos, parentAng)
	if (!IsValid(client) or !client:IsAdmin() or !ix.ambient or !ix.ambient.IsEmitter(entity)) then return end
	if (!BoundedVector(parentPos, MAX_WORLD_POS) or !FiniteAngle(parentAng)) then return end

	local pos, ang = entity:GetPos(), entity:GetAngles()
	if (!BoundedVector(pos, MAX_WORLD_POS) or !FiniteAngle(ang)
		or pos:DistToSqr(client:GetPos()) > MAX_REACH * MAX_REACH) then return end

	local current = entity:GetAmbientConfig()
	if (!istable(current)) then return end

	local offset, localAng = WorldToLocal(pos, ang, parentPos, parentAng)
	local kind = entity:GetClass() == ix.ambient.SOUND_CLASS and "sound" or "particle"
	local attachment = ix.quest.SanitizeEscortAttachment({mode = kind, offset = offset, ang = localAng, cfg = current})
	if (!attachment) then return end

	local cfg = attachment.cfg
	if (kind == "sound") then
		cfg.region = ""
	else
		cfg.attach, cfg.target, cfg.bone, cfg.angles = "world", "", "", angle_zero
	end

	return attachment
end
