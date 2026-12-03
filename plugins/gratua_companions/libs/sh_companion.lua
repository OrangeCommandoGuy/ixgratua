ix.companion = ix.companion or {}
ix.companion.modules = ix.companion.modules or {}

ix.companion.STATE_STOWED = "stowed"
ix.companion.STATE_DEPLOYED = "deployed"
ix.companion.STATE_BROKEN = "broken"

ix.companion.DATA_CHASSIS = "cmpChassis"
ix.companion.DATA_READY = "cmpReadyAt"
ix.companion.DATA_MODULES = "cmpModules"
ix.companion.DATA_POWER = "cmpPower"

ix.companion.FX = {
	heal = {color = Color(96, 226, 160), beam = "tether"},
	stabilise = {color = Color(120, 220, 255), beam = "tether"},
	revive = {color = Color(255, 208, 120), beam = "tether"},
	recharge = {color = Color(90, 165, 255), beam = "energy"},
	shock = {color = Color(190, 150, 255), beam = "arc"},
	deploy = {color = Color(120, 200, 255), beam = "energy"},
	tow = {color = Color(255, 176, 92), beam = "tether"}
}

function ix.companion.GetFX(kind)
	return ix.companion.FX[kind]
end

function ix.companion.Deadline(now, seconds)
	return math.floor(now + math.max(0, seconds or 0))
end

function ix.companion.Remaining(readyAt, now)
	if (!isnumber(readyAt)) then
		return 0
	end

	return math.max(0, readyAt - now)
end

function ix.companion.ResolveState(readyAt, now, bDeployed)
	if (ix.companion.Remaining(readyAt, now) > 0) then
		return ix.companion.STATE_BROKEN
	end

	return bDeployed and ix.companion.STATE_DEPLOYED or ix.companion.STATE_STOWED
end

function ix.companion.FormatRemaining(seconds)
	seconds = math.max(0, math.floor(seconds or 0))

	local minutes = math.floor(seconds / 60)

	return string.format("%d:%02d", minutes, seconds - minutes * 60)
end

function ix.companion.ClampPower(value, max)
	return math.Clamp(tonumber(value) or 0, 0, math.max(0, tonumber(max) or 0))
end

function ix.companion.ResolveBody(ent)
	if (!IsValid(ent)) then
		return ent
	end

	local owner = ent.ixRagdollOwner

	if (IsValid(owner)) then
		return owner
	end

	if (IsValid(ent.ixPlayer)) then
		return ent.ixPlayer
	end

	if (ent.GetNetVar and IsValid(ent:GetNetVar("player"))) then
		return ent:GetNetVar("player")
	end

	return ent
end

function ix.companion.IsCarryable(client)
	if (!IsValid(client) or !client:IsPlayer()) then
		return false
	end

	if (IsValid(client.ixRagdoll)) then
		return true
	end

	local character = client:GetCharacter()

	if (character and character:GetBleedout() > 0) then
		return true
	end

	return (ix.medical and ix.medical.IsDowned and ix.medical.IsDowned(client)) or false
end

ix.companion.chassisCache = ix.companion.chassisCache or {}

function ix.companion.GetChassis(class)
	if (!isstring(class) or class == "") then
		return nil
	end

	local cached = ix.companion.chassisCache[class]

	if (cached) then
		return cached
	end

	local resolved = scripted_ents.Get(class)

	if (!resolved or !resolved.isCompanion) then
		return nil
	end

	ix.companion.chassisCache[class] = resolved

	return resolved
end

function ix.companion.IsChassis(class)
	return ix.companion.GetChassis(class) != nil
end

function ix.companion.GetChassisList()
	local list = {}

	for class in pairs(scripted_ents.GetList()) do
		local chassis = ix.companion.GetChassis(class)

		if (chassis and chassis.isCompanionSelectable) then
			list[class] = chassis
		end
	end

	return list
end

function ix.companion.SearchableInventories(character)
	if (!character or !character.GetInventory) then
		return {}
	end

	local searched = {}
	local main = character:GetInventory()

	if (main) then
		searched[#searched + 1] = main
	end

	local equipID = character.GetEquipInventory and character:GetEquipInventory()
	local equip = equipID and ix.item.inventories[equipID]

	if (equip) then
		searched[#searched + 1] = equip
	end

	return searched
end

function ix.companion.FindEquipped(character)
	if (!character or !character.GetInventory) then
		return nil
	end

	for _, inventory in ipairs(ix.companion.SearchableInventories(character)) do
		if (inventory) then
			for _, item in pairs(inventory:GetItems()) do
				if (item.isCompanion and item:GetData("equip")) then
					return item, ix.companion.GetChassis(item.chassis)
				end
			end
		end
	end
end

function ix.companion.RegisterModule(id, def)
	if (!isstring(id) or id == "") then
		ErrorNoHalt("[companions] attempted to register a module without an id\n")

		return false
	end

	if (!istable(def)) then
		ErrorNoHalt("[companions] module '"..id.."' rejected: definition is not a table\n")

		return false
	end

	local stored = table.Copy(def)
	stored.id = id

	setmetatable(stored, ix.meta.companionModule)
	ix.companion.modules[id] = stored

	return stored
end

function ix.companion.GetModule(id)
	return ix.companion.modules[id]
end

function ix.companion.ModulesFor(class)
	local list = {}

	for id, module in pairs(ix.companion.modules) do
		if (module:FitsChassis(class)) then
			list[id] = module
		end
	end

	return list
end
