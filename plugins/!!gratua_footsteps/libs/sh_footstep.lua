ix.footstep = ix.footstep or {}
ix.footstep.sets = ix.footstep.sets or {}
ix.footstep.providers = ix.footstep.providers or {}
ix.footstep.models = ix.footstep.models or {}
ix.footstep.factions = ix.footstep.factions or {}
ix.footstep.classes = ix.footstep.classes or {}

ix.footstep.emitting = false

ix.footstep.NETVAR = "footstepSet"
ix.footstep.DEFAULT_SET = "surface"
ix.footstep.ENGINE_MUTE_MS = 100000

ix.footstep.PRIORITY_MODEL = 10
ix.footstep.PRIORITY_FACTION = 20
ix.footstep.PRIORITY_CLASS = 30
ix.footstep.PRIORITY_ITEM = 40
ix.footstep.PRIORITY_OVERRIDE = 50

ix.footstep.CONFIG_ENABLED = "footstepAnim"
ix.footstep.CONFIG_PLANT = "footstepPlant"
ix.footstep.CONFIG_RAISE = "footstepRaise"
ix.footstep.CONFIG_DELAY = "footstepDelay"

ix.footstep.LEFT = 0
ix.footstep.RIGHT = 1

ix.footstep.BONES = {
	[ix.footstep.LEFT] = "ValveBiped.Bip01_L_Foot",
	[ix.footstep.RIGHT] = "ValveBiped.Bip01_R_Foot"
}

local DEFAULT_LEVEL = 75
local DEFAULT_PLANT = 5.3
local DEFAULT_RAISE = 9
local DEFAULT_DELAY = 0.2
local DEFAULT_PITCH = {95, 105}
local MIN_HYSTERESIS = 1
local INTERVAL_SCALE = 0.5
local RUN_SPEED = 150
local CROUCH_SCALE = 0.65

local MATERIAL_NAMES = {
	[65] = "antlion",
	[66] = "bloodyflesh",
	[67] = "concrete",
	[68] = "dirt",
	[69] = "eggshell",
	[70] = "flesh",
	[71] = "grate",
	[72] = "alienflesh",
	[73] = "clip",
	[74] = "snow",
	[76] = "plastic",
	[77] = "metal",
	[78] = "sand",
	[79] = "foliage",
	[80] = "computer",
	[83] = "slosh",
	[84] = "tile",
	[85] = "grass",
	[86] = "vent",
	[87] = "wood",
	[88] = "default",
	[89] = "glass",
	[90] = "warpshield"
}

function ix.footstep.GetMaterialName(index)
	return MATERIAL_NAMES[index]
end

function ix.footstep.IsStepSound(name)
	if (!isstring(name)) then
		return false
	end

	name = string.lower(name)

	return string.find(name, "footstep", 1, true) != nil or string.find(name, "%.step") != nil
end

function ix.footstep.RegisterSet(id, data)
	if (!isstring(id) or id == "") then
		ErrorNoHalt("[ix.footstep] RegisterSet expects a string identifier\n")
		return
	end

	data = data or {}
	data.id = id
	data.level = data.level or DEFAULT_LEVEL
	data.volume = data.volume or 1
	data.pitch = data.pitch or DEFAULT_PITCH

	ix.footstep.sets[id] = data

	return data
end

function ix.footstep.GetSet(id)
	return ix.footstep.sets[id]
end

function ix.footstep.AddProvider(id, priority, callback)
	if (!isstring(id) or !isfunction(callback)) then
		ErrorNoHalt("[ix.footstep] AddProvider expects an identifier and a function\n")
		return
	end

	local providers = ix.footstep.providers

	for i = #providers, 1, -1 do
		if (providers[i].id == id) then
			table.remove(providers, i)
		end
	end

	providers[#providers + 1] = {
		id = id,
		priority = priority or 0,
		callback = callback
	}

	table.sort(providers, function(a, b)
		if (a.priority == b.priority) then
			return a.id < b.id
		end

		return a.priority > b.priority
	end)
end

function ix.footstep.SetForModel(model, id)
	ix.footstep.models[string.lower(model)] = id
end

function ix.footstep.SetForFaction(faction, id)
	ix.footstep.factions[faction] = id
end

function ix.footstep.SetForClass(class, id)
	ix.footstep.classes[class] = id
end

function ix.footstep.SetOverride(client, id)
	client.ixFootstepOverride = id
end

function ix.footstep.Resolve(client)
	local providers = ix.footstep.providers

	for i = 1, #providers do
		local result = providers[i].callback(client)

		if (result and ix.footstep.sets[result]) then
			return result
		end
	end

	return ix.footstep.DEFAULT_SET
end

function ix.footstep.GetActive(client)
	local id = client.GetNetVar and client:GetNetVar(ix.footstep.NETVAR)

	return ix.footstep.sets[id] or ix.footstep.sets[ix.footstep.DEFAULT_SET]
end

function ix.footstep.IsSuppressed(client)
	local set = ix.footstep.GetActive(client)

	if (set and set.silent) then
		return true
	end

	return hook.Run("PlayerFootstepSuppress", client) == true
end

function ix.footstep.GetTuning(client)
	local set = ix.footstep.GetActive(client)
	local plant = set and set.plantHeight or ix.config.Get(ix.footstep.CONFIG_PLANT, DEFAULT_PLANT)
	local raise = set and set.raiseHeight or ix.config.Get(ix.footstep.CONFIG_RAISE, DEFAULT_RAISE)
	local delay = set and set.minDelay or ix.config.Get(ix.footstep.CONFIG_DELAY, DEFAULT_DELAY)

	if (raise <= plant) then
		raise = plant + MIN_HYSTERESIS
	end

	return {
		plantHeight = plant,
		raiseHeight = raise,
		minDelay = delay,
		minInterval = delay * INTERVAL_SCALE
	}
end

function ix.footstep.NewState()
	return {armed = {}, nextTime = {}, nextAny = 0}
end

function ix.footstep.StepUpdate(state, side, height, grounded, now, tuning)
	if (height > tuning.raiseHeight) then
		state.armed[side] = true

		return false
	end

	if (!grounded or !state.armed[side]) then
		return false
	end

	if (height > tuning.plantHeight) then
		return false
	end

	if (now < (state.nextTime[side] or 0) or now < (state.nextAny or 0)) then
		return false
	end

	state.armed[side] = false
	state.nextTime[side] = now + tuning.minDelay
	state.nextAny = now + tuning.minInterval

	return true
end

function ix.footstep.PickSound(value)
	if (istable(value)) then
		if (#value == 0) then
			return
		end

		return value[math.random(#value)]
	end

	return value
end

function ix.footstep.GetStepSound(set, surfaceData, side, materialName)
	if (set) then
		local override = set.materials and materialName and set.materials[materialName]

		if (override) then
			local path = side == ix.footstep.LEFT and (override.left or override.sound)
				or (override.right or override.sound)

			if (path) then
				return path
			end
		end

		local path = side == ix.footstep.LEFT and set.left or set.right

		if (!path) then
			path = set.sound
		end

		if (path) then
			return path
		end
	end

	if (!surfaceData) then
		return
	end

	return side == ix.footstep.LEFT and surfaceData.stepLeftSound or surfaceData.stepRightSound
end

function ix.footstep.CalcVolume(material, isRunning, isCrouching, waterLevel)
	local volume

	if (waterLevel == 1 or waterLevel == 2) then
		volume = isRunning and 0.6 or 0.4
	elseif (waterLevel == 3) then
		volume = (isRunning and 0.5 or 0.35) * 0.4
	elseif (material == MAT_DIRT) then
		volume = isRunning and 0.55 or 0.25
	elseif (material == MAT_VENT) then
		volume = isRunning and 0.7 or 0.4
	else
		volume = isRunning and 0.5 or 0.2
	end

	if (isCrouching) then
		volume = volume * CROUCH_SCALE
	end

	return volume
end

function ix.footstep.IsRunning(client)
	return client:GetVelocity():Length2D() > RUN_SPEED
end

ix.footstep.AddProvider("model", ix.footstep.PRIORITY_MODEL, function(client)
	return ix.footstep.models[string.lower(client:GetModel() or "")]
end)

ix.footstep.AddProvider("faction", ix.footstep.PRIORITY_FACTION, function(client)
	local character = client.GetCharacter and client:GetCharacter()

	return character and ix.footstep.factions[character:GetFaction()]
end)

ix.footstep.AddProvider("class", ix.footstep.PRIORITY_CLASS, function(client)
	local character = client.GetCharacter and client:GetCharacter()

	if (!character or !character.GetCharClass) then
		return
	end

	return ix.footstep.classes[character:GetCharClass()]
end)

ix.footstep.AddProvider("item", ix.footstep.PRIORITY_ITEM, function(client)
	local character = client.GetCharacter and client:GetCharacter()
	local inventory = character and character.GetInventory and character:GetInventory()
	local best, bestPriority

	for _, item in pairs(inventory and inventory:GetItems() or {}) do
		if (item.footstepSet and item:GetData("equip")) then
			local priority = item.footstepPriority or 0

			if (!bestPriority or priority > bestPriority) then
				best, bestPriority = item.footstepSet, priority
			end
		end
	end

	return best
end)

ix.footstep.AddProvider("override", ix.footstep.PRIORITY_OVERRIDE, function(client)
	return client.ixFootstepOverride
end)
