ix.saberEffects = ix.saberEffects or {}
ix.saberEffects.contacts = nil
ix.saberEffects.RegisterContact = nil
ix.saberEffects.ClaimTrace = nil
ix.saberEffects.Tick = nil
ix.saberEffects.MountContent = nil
ix.saberEffects.LoadContent = nil
ix.saberEffects.pending = nil
ix.saberEffects.path = nil
ix.saberEffects.error = nil
ix.saberEffects.ready = true

local PREFIX = "ix_"
local EFFECTS = {
	saber_hitwall = true,
	saber_hitwall_cheap = true,
	saber_hit = true,
	saber_hit_generic = true,
	saber_block = true
}
local SOUNDS = {
	saber_hit = true,
	saber_lighthit = true,
	saber_hitwall = true,
	saber_hitwall_spark = true,
	saber_block = true,
	saber_pblock = true
}

local COORDINATE_LIMIT = 32768

local HIT_EVENTS = {
	hit = {effect = "saber_hit", sound = "saber_hit", level = 125},
	object = {effect = "saber_hit", sound = "saber_lighthit", level = 100},
	block = {effect = "saber_block", sound = "saber_block", level = 100},
	parry = {effect = "saber_block", sound = "saber_pblock", level = 100}
}

local function FiniteVector(value)
	if (!isvector(value)) then return false end

	return value.x == value.x and value.y == value.y and value.z == value.z
		and math.abs(value.x) <= COORDINATE_LIMIT and math.abs(value.y) <= COORDINATE_LIMIT
		and math.abs(value.z) <= COORDINATE_LIMIT
end

function ix.saberEffects.Play(name, position, normal, flags)
	if (!ix.saberEffects.ready or !EFFECTS[name]) then return false end

	local data = EffectData()
	data:SetOrigin(position)
	data:SetFlags(flags or 0)

	if (normal) then
		data:SetNormal(normal)
	end

	util.Effect(PREFIX..name, data, true, true)

	return true
end

function ix.saberEffects.PlaySound(name, position, level)
	if (!ix.saberEffects.ready) then return false end

	if (istable(name)) then
		if (#name == 0) then return false end

		name = name[math.random(#name)]
	end

	if (!isstring(name) or name == "") then return false end
	if (SOUNDS[name]) then name = PREFIX..name end

	if (level == nil) then
		sound.Play(name, position)
	else
		sound.Play(name, position, level)
	end

	return true
end

function ix.saberEffects.ReceiveHit(kind, position, normal, soundHost, impactSound)
	local event = HIT_EVENTS[kind]
	if (!event or !FiniteVector(position) or !FiniteVector(normal)
		or normal.x * normal.x + normal.y * normal.y + normal.z * normal.z == 0) then return false end
	if (impactSound != nil and !isstring(impactSound)) then return false end
	if (!ix.saberEffects.Play(event.effect, position, normal)) then return false end

	local name = impactSound == nil and PREFIX..event.sound or impactSound
	if (name == "") then return true end
	if (SOUNDS[name]) then name = PREFIX..name end

	if (IsValid(soundHost)) then
		soundHost:EmitSound(name)
	else
		ix.saberEffects.PlaySound(name, position, impactSound == nil and event.level or nil)
	end

	return true
end

netstream.Hook("ixSaberHit", function(kind, position, normal, soundHost, impactSound)
	ix.saberEffects.ReceiveHit(kind, position, normal, soundHost, impactSound)
end)
