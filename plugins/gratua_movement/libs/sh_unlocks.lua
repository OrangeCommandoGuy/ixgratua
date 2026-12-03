ix.movement = ix.movement or {}

ix.movement.BASELINE = {
	sprint = true,
	dodge = true,
	animations = true,
	impact = true,
	jumpassist = true,
	landing = true,
	mantle = true,
	shuffle = true,
	predtrace = true,
	downed = true,
	jumppack = true,
	stamina = true
}

local EMPTY = {}

ix.movement.UNLOCK_ALL = "movementUnlockAll"

function ix.movement.IsUnlockOverride()
	return ix.config and ix.config.Get and ix.config.Get(ix.movement.UNLOCK_ALL, false) == true
end

function ix.movement.InvalidateUnlocks(character)
	local cache = character and character.ixMoveUnlocks

	if (cache) then
		cache.stale = true
	end
end

function ix.movement.ResetUnlocks(character)
	if (character) then
		character.ixMoveUnlocks = nil
	end
end

local function TraitsMatch(cache, traitData)
	local count = 0

	for id in pairs(traitData) do
		count = count + 1

		if (!cache.traitKeys[id]) then
			return false
		end
	end

	return count == cache.traitCount
end

function ix.movement.GetUnlocks(client)
	if (ix.movement.IsUnlockOverride()) then return nil end

	if (!IsValid(client)) then return nil end

	local character = client.GetCharacter and client:GetCharacter()
	if (!character or !character.GetMovements) then return nil end

	local classID = character.GetCharClass and character:GetCharClass() or ""
	local traitData = character.GetTraitData and character:GetTraitData() or EMPTY
	local cache = character.ixMoveUnlocks

	if (cache and !cache.stale and cache.class == classID and TraitsMatch(cache, traitData)) then
		return cache.set
	end

	local granted = character:GetMovements()
	local previous = cache and cache.set
	local traitKeys, traitCount = {}, 0

	for id in pairs(traitData) do
		traitKeys[id] = true
		traitCount = traitCount + 1
	end

	character.ixMoveUnlocks = {
		class = classID, traitKeys = traitKeys, traitCount = traitCount, set = granted
	}

	if (previous) then
		ix.movement.OnUnlocksChanged(client, previous, granted)
	else
		ix.movement.ResetUngranted(client, granted)
	end

	return granted
end

ix.movement.REQUIRES = ix.movement.REQUIRES or {}

ix.movement.REQUIRES.jumppack = function(client)
	local get = ix.movement.Get
	local movement = get and get("jumppack")

	return movement != nil and movement:IsPackEquipped(client) == true
end

function ix.movement.MeetsRequirement(client, id)
	local requirement = ix.movement.REQUIRES[id]

	if (!requirement) then return true end
	if (!IsValid(client)) then return false end

	return requirement(client) == true
end

function ix.movement.CanUse(client, id)
	if (!ix.movement.MeetsRequirement(client, id)) then return false end
	if (ix.movement.BASELINE[id]) then return true end

	local granted = ix.movement.GetUnlocks(client)
	if (!granted) then return true end

	return granted[id] != nil
end

function ix.movement.ResetFor(client, id)
	local movement = ix.movement.list and ix.movement.list[id]

	if (movement and isfunction(movement.PlayerSpawn)) then
		movement:PlayerSpawn(client)
	end
end

function ix.movement.ResetUngranted(client, granted)
	for id in pairs(ix.movement.list or EMPTY) do
		if (!granted[id] and !ix.movement.BASELINE[id]) then
			ix.movement.ResetFor(client, id)
		end
	end
end

function ix.movement.OnUnlocksChanged(client, previous, current)
	for id in pairs(previous) do
		if (!current[id] and !ix.movement.BASELINE[id]) then
			ix.movement.ResetFor(client, id)
		end
	end
end
