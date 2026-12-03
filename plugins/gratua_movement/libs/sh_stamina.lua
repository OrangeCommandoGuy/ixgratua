ix.movement = ix.movement or {}
ix.stamina = ix.stamina or {}
ix.stamina.drains = ix.stamina.drains or {}

local DEFAULT_MAX = 100

ix.stamina.CONFIG_MAX = "staminaMax"
ix.stamina.CONFIG_REGEN = "staminaRegen"
ix.stamina.CONFIG_DELAY = "staminaRegenDelay"
ix.stamina.CONFIG_CROUCH = "staminaCrouchBonus"
ix.stamina.CONFIG_RECOVER = "staminaExhaustRecover"

function ix.stamina.AddDrain(id, callback)
	ix.stamina.drains[id] = callback
	ix.stamina.ordered = nil
end

function ix.stamina.RemoveDrain(id)
	ix.stamina.drains[id] = nil
	ix.stamina.ordered = nil
end

function ix.stamina.TotalDrain(client, mv)
	local ids = ix.stamina.ordered

	if (!ids) then
		ids = {}

		for id in pairs(ix.stamina.drains) do
			ids[#ids + 1] = id
		end

		table.sort(ids)
		ix.stamina.ordered = ids
	end

	local total = 0

	for i = 1, #ids do
		local callback = ix.stamina.drains[ids[i]]

		total = total + (callback and callback(client, mv) or 0)
	end

	return total
end

function ix.stamina.InvalidateDrains()
	ix.stamina.ordered = nil
end

if (ix.charstat and ix.charstat.Register and !ix.charstat.Get(ix.stamina.CONFIG_MAX)) then
	ix.charstat.Register(ix.stamina.CONFIG_MAX, {base = 1, min = 0.25, max = 4})
end

local function Stat(client, key, fallback)
	local character = client.GetCharacter and client:GetCharacter()

	if (!character or !ix.charstat or !ix.charstat.Get or !ix.charstat.Get(key)) then
		return fallback
	end

	local value = ix.charstat.Resolve(character, key)

	return isnumber(value) and value or fallback
end

function ix.stamina.GetMax(client)
	local base = ix.config.Get(ix.stamina.CONFIG_MAX, DEFAULT_MAX)

	return math.max(1, base * Stat(client, ix.stamina.CONFIG_MAX, 1))
end

function ix.stamina.GetRegenRate(client)
	return math.max(0, ix.config.Get(ix.stamina.CONFIG_REGEN, 18))
		* Stat(client, ix.stamina.CONFIG_REGEN, 1)
end

local function Module()
	return ix.movement.Get and ix.movement.Get("stamina")
end

function ix.stamina.Get(client)
	local movement = Module()

	return movement and movement:GetStamina(client) or 0
end

function ix.stamina.GetFraction(client)
	return math.Clamp(ix.stamina.Get(client) / ix.stamina.GetMax(client), 0, 1)
end

function ix.stamina.Has(client, amount)
	return ix.stamina.Get(client) >= (amount or 0)
end

function ix.stamina.IsExhausted(client)
	local movement = Module()

	return movement != nil and movement:IsExhausted(client)
end

function ix.stamina.Consume(client, amount, guard, receiver, context)
	local movement = Module()

	if (!movement) then return !guard or guard(receiver, context) end

	return movement:Consume(client, amount or 0, guard, receiver, context)
end

function ix.stamina.Restore(client, amount)
	local movement = Module()

	if (movement) then
		movement:Restore(client, amount or 0)
	end
end
