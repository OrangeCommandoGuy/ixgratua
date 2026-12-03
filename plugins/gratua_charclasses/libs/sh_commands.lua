ix.command.Add("CharSetClass", {
	description = "@cmdCharSetClass",
	adminOnly = true,
	arguments = {ix.type.character, ix.type.string},
	OnRun = function(self, client, target, classID)
		classID = string.lower(string.Trim(classID))
		local class = ix.charclass.list[classID]

		if (!class) then
			local ids = table.GetKeys(ix.charclass.list)
			table.sort(ids)

			return "@invalidCharClass", table.concat(ids, ", ")
		end

		target:SetCharClass(classID)

		return "@charClassSet", target:GetName(), class:GetName(client)
	end
})

ix.command.Add("AbilitySlot", {
	description = "@cmdAbilitySlot",
	arguments = {ix.type.string, ix.type.string},
	OnRun = function(self, client, slot, abilityID)
		local character = client:GetCharacter()

		slot = string.lower(string.Trim(slot))
		abilityID = string.lower(string.Trim(abilityID))

		local bSuccess, reason = character:SetAbilitySlot(slot, abilityID)

		if (!bSuccess) then
			return reason
		end

		local ability = ix.charclass.GetAbility(character:GetCharClass(), abilityID)

		return "@abilitySlotSet", ability:GetName(client), slot
	end
})

ix.command.Add("Abilities", {
	description = "@cmdAbilities",
	OnRun = function(self, client)
		local character = client:GetCharacter()
		local class = character:GetClassTable()

		if (!class) then
			return "@noCharClass"
		end

		local slots = character:GetAbilitySlots() or {}
		local equipped = {}

		for slot, abilityID in pairs(slots) do
			equipped[abilityID] = slot
		end

		client:ChatPrint(class:GetName(client)..":")

		for abilityID, ability in SortedPairs(ix.charclass.GetAbilityTable(class:GetID()) or {}) do
			client:ChatPrint(
				string.format(
					"  %s — %s%s%s",
					abilityID,
					ability:GetName(client),
					ability.bUltimate and " [ULT]" or "",
					equipped[abilityID] and (" ("..equipped[abilityID]..")") or ""
				)
			)
		end
	end
})
