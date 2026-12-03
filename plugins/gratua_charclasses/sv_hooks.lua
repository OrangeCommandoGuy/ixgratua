local PLUGIN = PLUGIN

netstream.Hook("ixPerformAbility", function(client, abilityID)
	if (!isstring(abilityID)) then return end

	client:PerformAbility(abilityID)
end)

function PLUGIN:PlayerButtonDown(client, button)
	local slot = self.slotBinds[button]
	if (!slot) then return end
	if (!ix.option.Get(client, "abilityDefaultBinds", true)) then return end

	local character = client:GetCharacter()
	if (!character) then return end

	local slots = character:GetAbilitySlots()
	local abilityID = slots and slots[slot]

	if (abilityID) then
		client:PerformAbility(abilityID)
	end
end

function PLUGIN:Think()
	for id, entry in pairs(ix.charclass.coroutines) do
		local bSuccess, err = coroutine.resume(entry.coroutine)

		if (!bSuccess) then
			ix.charclass.coroutines[id] = nil
			ErrorNoHalt("[charclasses] Ability '"..id.."' errored: "..tostring(err).."\n")

			pcall(entry.ability.Post, entry.ability, entry.character, entry.client, true, true)
		elseif (coroutine.status(entry.coroutine) == "dead") then
			ix.charclass.coroutines[id] = nil
		end
	end
end

function PLUGIN:PlayerDisconnected(client)
	for id, entry in pairs(ix.charclass.coroutines) do
		if (entry.client == client) then
			ix.charclass.coroutines[id] = nil
		end
	end
end

function PLUGIN:PostPlayerLoadout(client)
	ix.charstat.ApplyPassives(client)
end

function PLUGIN:CanPlayerUseCharacter(client, character)
	if (client.ixAbilities) then
		return false, "@abilitySwitchBlocked"
	end
end

local legacyAbilityIDs = {
	["secondbreath"] = "lasso",
	["camoflauge"] = "camouflage"
}

function PLUGIN:PlayerLoadedCharacter(client, character, currentChar)
	local slots = character:GetAbilitySlots()

	if (slots) then
		local bChanged = false

		for slot, abilityID in pairs(slots) do
			if (legacyAbilityIDs[abilityID]) then
				slots[slot] = legacyAbilityIDs[abilityID]
				bChanged = true
			end
		end

		if (bChanged) then
			character:SetAbilitySlots(slots)
		end
	end

	local class = character:GetClassTable()
	if (!class) then return end

	slots = character:GetAbilitySlots() or {}

	for _, slot in ipairs(ix.charclass.slots) do
		local abilityID = class[slot.."Ability"]

		if (abilityID and !slots[slot]) then
			character:SetAbilitySlot(slot, abilityID)
		end
	end
end
