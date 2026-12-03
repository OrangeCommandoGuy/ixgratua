function ix.crew:SetOrbitalCooldown(crew, id, seconds)
	crew.orbitalCooldowns = crew.orbitalCooldowns or {}
	crew.orbitalCooldowns[id] = CurTime() + (tonumber(seconds) or 0)

	ix.crew:SyncCrew(crew:GetActiveMembers(), crew:GetID(), "orbitalCooldowns", crew.orbitalCooldowns, true)
end

function ix.crew:ClearOrbitalCooldown(crew, id)
	if (!crew.orbitalCooldowns or crew.orbitalCooldowns[id] == nil) then
		return
	end

	crew.orbitalCooldowns[id] = nil
	ix.crew:SyncCrew(crew:GetActiveMembers(), crew:GetID(), "orbitalCooldowns", crew.orbitalCooldowns, true)
end

netstream.Hook("ixCrewOrbitalRequest", function(client, id)
	local character = client.GetCharacter and client:GetCharacter()
	if (!character) then
		return
	end

	local def = ix.crew:GetOrbitalType(id)
	if (!def) then
		return client:NotifyLocalized("orbitalUnknown")
	end

	local bCanCall, reason = ix.crew:CanCallOrbital(character, id)
	if (!bCanCall) then
		return client:NotifyLocalized(reason or "orbitalUnknown")
	end

	local crew = client:HasCrew(true)
	if (!crew) then
		return client:NotifyLocalized("crewNotInCrew")
	end

	if (isfunction(crew.MemberHasPermission) and !crew:MemberHasPermission(character:GetID(), "callSupport")) then
		return client:NotifyLocalized("crewNoPermission")
	end

	if (client.ixThrowingNade) then
		return client:NotifyLocalized("orbitalBusy")
	end

	if (hook.Run("CrewCanCallOrbital", client, crew, def, client:GetEyeTrace().HitPos) == false) then
		return
	end

	local crewID = crew:GetID()

	ix.crew:SetOrbitalCooldown(crew, id, def.cooldown)

	ix.crew:ThrowSignalNade(client,
		function(nade)
			local char = client.GetCharacter and client:GetCharacter()
			local valid = IsValid(client) and char != nil and char:GetCrew() == crewID
			nade.ixOrbitalValid = valid

			if (!valid) then
				local liveCrew = ix.crew.list[crewID]
				if (liveCrew) then
					ix.crew:ClearOrbitalCooldown(liveCrew, id)
				end
			end

			return valid
		end,
		function(nade)
			if (!nade.ixOrbitalValid) then
				return
			end

			local liveCrew = ix.crew.list[crewID]
			if (!liveCrew) then
				return
			end

			hook.Run("OnCrewOrbitalCalled", client, liveCrew, def, nade:GetPos())
		end)

	client:NotifyLocalized("orbitalCalled")
end)
