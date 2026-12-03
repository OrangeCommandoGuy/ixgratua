local EDIT_COOLDOWN = 1

ix.log.AddType("progressionSpend", function(client, traitID, remaining)
	return string.format("%s spent a trait point on '%s' (%d left)", client:Name(), traitID, remaining)
end)

ix.log.AddType("progressionAward", function(client, target, amount)
	return string.format("%s awarded %d trait point(s) to %s", client:Name(), amount, target)
end)

function ix.progression.Sync(client)
	local character = client:GetCharacter()

	if (!character) then return end

	netstream.Start(client, "ixProgSync", character:GetTraitPoints() or 0)
end

local function Throttled(client, key)
	local now = CurTime()
	local last = client[key] or 0

	if (now - last < EDIT_COOLDOWN) then
		return true
	end

	client[key] = now

	return false
end

netstream.Hook("ixProgSpend", function(client, traitID)
	if (!isstring(traitID) or Throttled(client, "ixProgSpendAt")) then return end

	local character = client:GetCharacter()

	if (!character) then return end

	local bCanSpend, errKey, errArg = ix.progression.CanSpend(character, traitID)

	if (!bCanSpend) then
		client:NotifyLocalized(errKey or "progNotInTree", errArg)

		return
	end

	local remaining = math.max(0, (character:GetTraitPoints() or 0) - 1)

	character:SetTraitPoints(remaining)

	local bGranted, grantErr, grantArg = character:GrantTrait(traitID, "progression")

	if (!bGranted) then
		character:SetTraitPoints(remaining + 1)
		client:NotifyLocalized(grantErr or "traitUnknown", grantArg)

		return
	end

	ix.log.Add(client, "progressionSpend", traitID, remaining)
	ix.progression.Sync(client)
end)

netstream.Hook("ixProgSlot", function(client, slot, abilityID)
	if (!isstring(slot) or !isstring(abilityID) or Throttled(client, "ixProgSlotAt")) then return end

	local character = client:GetCharacter()

	if (!character) then return end

	slot = string.lower(slot)
	abilityID = string.lower(abilityID)

	local bSet, reason

	if (abilityID == "") then
		bSet, reason = character:ClearAbilitySlot(slot)
	else
		bSet, reason = character:SetAbilitySlot(slot, abilityID)
	end

	if (!bSet) then
		client:NotifyLocalized((reason or "@invalidClassAbility"):sub(2))

		return
	end

	ix.progression.Sync(client)
end)

netstream.Hook("ixProgIdentity", function(client, alias, description)
	if (!isstring(alias) or !isstring(description) or Throttled(client, "ixProgIdentityAt")) then return end

	local character = client:GetCharacter()

	if (!character) then return end
	if (hook.Run("OnCharDescRequested", client) == false) then return end

	local cleanAlias, aliasErr, aliasArg = ix.identity.ValidateAlias(alias)

	if (cleanAlias == false) then
		client:NotifyLocalized(aliasErr, aliasArg)

		return
	end

	local cleanDesc = description
	local descVar = ix.char.vars and ix.char.vars.description

	if (descVar and descVar.OnValidate) then
		local value, errKey, errArg = descVar.OnValidate(character, description, {})

		if (value == false) then
			client:NotifyLocalized(errKey or "invalid", errArg or "description")

			return
		end

		cleanDesc = value
	end

	character:SetFakeName(cleanAlias)
	character:SetDescription(cleanDesc)
	client:NotifyLocalized("progIdentitySaved")
end)
