ix.charstat = ix.charstat or {}
ix.charstat.registry = ix.charstat.registry or {}
ix.charstat.providers = ix.charstat.providers or {}

function ix.charstat.Register(key, data)
	data.key = key
	data.base = tonumber(data.base) or 0

	ix.charstat.registry[key] = data
end

function ix.charstat.Get(key)
	return ix.charstat.registry[key]
end

function ix.charstat.AddProvider(id, callback)
	ix.charstat.providers[id] = callback
end

function ix.charstat.NormalizeModifier(value)
	if (isnumber(value)) then
		return {flat = value, mult = 0}
	end

	if (istable(value)) then
		return {flat = tonumber(value.flat) or 0, mult = tonumber(value.mult) or 0}
	end

	return {flat = 0, mult = 0}
end

function ix.charstat.NormalizeBlock(modifiers)
	local block = {stats = {}, skills = {}}

	if (!istable(modifiers)) then
		return block
	end

	for key, value in pairs(modifiers.stats or {}) do
		if (!ix.charstat.registry[key]) then
			ErrorNoHalt("[charstat] Modifier references unknown stat '"..tostring(key).."'\n")
			continue
		end

		block.stats[key] = ix.charstat.NormalizeModifier(value)
	end

	for skillID, add in pairs(modifiers.skills or {}) do
		block.skills[skillID] = tonumber(add) or 0
	end

	return block
end

function ix.charstat.Resolve(character, key)
	local data = ix.charstat.registry[key]

	if (!data) then
		ErrorNoHalt("[charstat] Resolve called for unknown stat '"..tostring(key).."'\n")
		return 0, {}
	end

	local flat, mult = 0, 1
	local breakdown = {}

	for _, provider in pairs(ix.charstat.providers) do
		local entries = provider(character, key)

		for _, entry in ipairs(entries or {}) do
			flat = flat + (entry.flat or 0)
			mult = mult * (1 + (entry.mult or 0))
			breakdown[#breakdown + 1] = entry
		end
	end

	local value = (data.base + flat) * mult

	if (data.min) then
		value = math.max(data.min, value)
	end

	if (data.max) then
		value = math.min(data.max, value)
	end

	return value, breakdown
end

local NO_VARS = {}

local function CachedValues(character)
	local cache = character.ixStatCache
	local vars = character.vars or NO_VARS
	local traits, class = vars.traitData, vars.charClass

	if (!cache or cache.traits != traits or cache.class != class) then
		cache = {traits = traits, class = class, values = {}}
		character.ixStatCache = cache
	end

	return cache.values
end

function ix.charstat.Invalidate(character)
	character.ixStatCache = nil
end

function ix.charstat.Cached(character, key)
	if (ix.charstat.HasTimed(character)) then
		return (ix.charstat.Resolve(character, key))
	end

	local values = CachedValues(character)
	local value = values[key]

	if (value == nil) then
		value = (ix.charstat.Resolve(character, key))
		values[key] = value
	end

	return value
end

function ix.charstat.PlayerStat(client, key, fallback)
	if (!IsValid(client) or !client.GetCharacter) then
		return fallback
	end

	local character = client:GetCharacter()

	if (!character or !ix.charstat.registry[key]) then
		return fallback
	end

	return ix.charstat.Cached(character, key)
end

ix.charstat.Register("maxHealth", {base = 100, min = 25, max = 400})
ix.charstat.Register("moveSpeed", {base = 1, min = 0.5, max = 1.6})
ix.charstat.Register("staminaRegen", {base = 1, min = 0.25, max = 3})
ix.charstat.Register("meleeDamage", {base = 1, min = 0.25, max = 3})
ix.charstat.Register("recoilScale", {base = 1, min = 0.4, max = 2})
ix.charstat.Register("swayScale", {base = 1, min = 0.4, max = 2})
ix.charstat.Register("reloadSpeed", {base = 1, min = 0.5, max = 2})
ix.charstat.Register("cooldownScale", {base = 1, min = 0.4, max = 2})
ix.charstat.Register("damageScale", {base = 1, min = 0.25, max = 3})

ix.charstat.AddProvider("class", function(character, key)
	local class = character.GetClassTable and character:GetClassTable()
	local mod = class and class.modifiers and class.modifiers.stats and class.modifiers.stats[key]

	if (!mod) then
		return
	end

	return {{source = "class:"..class.uniqueID, flat = mod.flat, mult = mod.mult}}
end)

ix.charstat.AddProvider("traits", function(character, key)
	if (!ix.trait or !character.GetTraits) then
		return
	end

	local entries

	for traitID in pairs(character:GetTraits()) do
		local trait = ix.trait.Get(traitID)
		local mod = trait and trait.modifiers.stats and trait.modifiers.stats[key]

		if (mod) then
			entries = entries or {}
			entries[#entries + 1] = {source = "trait:"..traitID, flat = mod.flat, mult = mod.mult}
		end
	end

	return entries
end)

local function TimedTimerID(character, id)
	return "ixTimedStat."..character:GetID().."."..id
end

local function ReapplyTo(character)
	local client = character.GetPlayer and character:GetPlayer()

	if (IsValid(client) and ix.charstat.ApplyPassives) then
		ix.charstat.ApplyPassives(client)
	end
end

function ix.charstat.AddTimed(character, id, key, modifier, duration)
	if (!ix.charstat.registry[key]) then
		ErrorNoHalt("[charstat] Timed modifier references unknown stat '"..tostring(key).."'\n")
		return
	end

	local timed = character.ixTimedStats or {}
	character.ixTimedStats = timed

	local mod = ix.charstat.NormalizeModifier(modifier)
	mod.key = key
	mod.expires = CurTime() + duration
	timed[id] = mod

	ix.charstat.Invalidate(character)

	if (SERVER) then
		timer.Create(TimedTimerID(character, id), duration, 1, function()
			ix.charstat.RemoveTimed(character, id)
		end)

		ReapplyTo(character)
	end
end

function ix.charstat.RemoveTimed(character, id)
	local timed = character.ixTimedStats

	if (!timed or !timed[id]) then
		return
	end

	timed[id] = nil
	ix.charstat.Invalidate(character)

	if (SERVER) then
		timer.Remove(TimedTimerID(character, id))
		ReapplyTo(character)
	end
end

function ix.charstat.HasTimed(character)
	local timed = character.ixTimedStats

	if (!timed) then
		return false
	end

	local now = CurTime()
	local any = false

	for id, mod in pairs(timed) do
		if (mod.expires <= now) then
			timed[id] = nil
		else
			any = true
		end
	end

	return any
end

ix.charstat.AddProvider("timed", function(character, key)
	local timed = character.ixTimedStats

	if (!timed) then
		return
	end

	local now = CurTime()
	local entries

	for id, mod in pairs(timed) do
		if (mod.expires <= now) then
			timed[id] = nil
		elseif (mod.key == key) then
			entries = entries or {}
			entries[#entries + 1] = {source = "timed:"..id, flat = mod.flat, mult = mod.mult}
		end
	end

	return entries
end)
