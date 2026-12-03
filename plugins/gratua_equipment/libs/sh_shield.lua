ix.shield = ix.shield or {}
ix.shield.tracked = ix.shield.tracked or {}

local DEFAULT_MAX = 100
local UNSET = -1

ix.shield.CONFIG_MAX = "shieldMax"
ix.shield.CONFIG_REGEN = "shieldRegen"
ix.shield.CONFIG_DELAY = "shieldRegenDelay"

ix.shield.VAR = "ixShield"
ix.shield.VAR_MAX = "ixShieldMax"
ix.shield.VAR_CHARGING = "ixShieldCharging"

ix.shield.PARTICLE_IMPACT = "hcea_shield_impact"
ix.shield.PARTICLE_DISPERSE = "hcea_shield_disperse"
ix.shield.PARTICLE_RECHARGED = "hcea_shield_recharged"

ix.shield.BYPASS_TYPES = bit.bor(DMG_FALL, DMG_DROWN, DMG_DROWNRECOVER, DMG_POISON,
	DMG_NERVEGAS, DMG_RADIATION, DMG_ACID, DMG_SLASH, DMG_CLUB)

if (ix.charstat and ix.charstat.Register and !ix.charstat.Get(ix.shield.CONFIG_MAX)) then
	ix.charstat.Register(ix.shield.CONFIG_MAX, {base = 1, min = 0, max = 4})
end

local function Stat(client, key, fallback)
	local character = client.GetCharacter and client:GetCharacter()

	if (!character or !ix.charstat or !ix.charstat.Get or !ix.charstat.Get(key)) then
		return fallback
	end

	local value = ix.charstat.Resolve(character, key)

	return isnumber(value) and value or fallback
end

function ix.shield.GetMax(ent)
	if (!IsValid(ent)) then return 0 end

	local override = ent:GetNWFloat(ix.shield.VAR_MAX, UNSET)

	if (override >= 0) then return override end
	if (!ent:IsPlayer()) then return 0 end

	local base = ix.config.Get(ix.shield.CONFIG_MAX, DEFAULT_MAX)

	return math.max(0, base * Stat(ent, ix.shield.CONFIG_MAX, 1))
end

function ix.shield.Get(ent)
	if (!IsValid(ent)) then return 0 end

	return math.max(0, ent:GetNWFloat(ix.shield.VAR, 0))
end

function ix.shield.GetFraction(ent)
	local maximum = ix.shield.GetMax(ent)

	if (maximum <= 0) then return 0 end

	return math.Clamp(ix.shield.Get(ent) / maximum, 0, 1)
end

function ix.shield.Has(ent)
	return ix.shield.GetMax(ent) > 0
end

function ix.shield.IsBroken(ent)
	return ix.shield.Has(ent) and ix.shield.Get(ent) <= 0
end

function ix.shield.GetRegenRate(ent)
	local base = math.max(0, ix.config.Get(ix.shield.CONFIG_REGEN, 12))

	if (!IsValid(ent) or !ent:IsPlayer()) then return base end

	return base * Stat(ent, ix.shield.CONFIG_REGEN, 1)
end

function ix.shield.GetRegenDelay()
	return math.max(0, ix.config.Get(ix.shield.CONFIG_DELAY, 5))
end

function ix.shield.AmmoMul(ent, dmginfo)
	if (!ix.gcammo or !ix.gcammo.LayerMul) then return 1 end

	return ix.gcammo.LayerMul(ix.gcammo.KindFromDamage(dmginfo, ent), "shield")
end

function ix.shield.CanBlock(dmginfo)
	return !dmginfo:IsDamageType(ix.shield.BYPASS_TYPES)
end

ix.shield.TYPE_MUL = {[DMG_SHOCK] = 3}

function ix.shield.TypeMul(dmginfo)
	local mul = 1

	for dmgType, value in pairs(ix.shield.TYPE_MUL) do
		if (value > mul and dmginfo:IsDamageType(dmgType)) then
			mul = value
		end
	end

	return mul
end

function ix.shield.DamageMul(ent, dmginfo)
	return ix.shield.AmmoMul(ent, dmginfo) * ix.shield.TypeMul(dmginfo)
end

function ix.shield.IsCharging(ent)
	return IsValid(ent) and ent:GetNWBool(ix.shield.VAR_CHARGING, false)
end

function ix.shield.IsExternallyCharged(ent)
	return IsValid(ent) and ent.ixShieldExternal == true
end

function ix.shield.HasGenerator(ent)
	if (!IsValid(ent)) then return false end
	if (!ent:IsPlayer()) then return ent.ixShieldNoRegen != true end

	return ent.ixShieldPack == true
end

function ix.shield.SetGenerator(client, bHas)
	if (!SERVER or !IsValid(client)) then return end

	client.ixShieldPack = bHas == true
end

function ix.shield.RefreshGenerator(client)
	if (!SERVER or !IsValid(client)) then return false end

	local character = client.GetCharacter and client:GetCharacter()

	if (!character) then
		client.ixShieldPack = false

		return false
	end

	local inventory = character.GetInventory and character:GetInventory()
	local items = client.GetItems and client:GetItems() or inventory and inventory:GetItems()

	for _, item in pairs(items or {}) do
		if (item.isShieldPack and item:GetData("equip")) then
			client.ixShieldPack = true

			return true
		end
	end

	client.ixShieldPack = false

	return false
end

function ix.shield.Track(ent)
	if (!SERVER or !IsValid(ent)) then return end

	ix.shield.tracked[ent] = true
end

function ix.shield.Untrack(ent)
	ix.shield.tracked[ent] = nil
end

function ix.shield.GetTracked()
	return ix.shield.tracked
end
