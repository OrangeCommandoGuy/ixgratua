netstream.Hook("ixCrewBountyRefresh", function(client, entity)
	if (!IsValid(entity) or entity:GetClass() != "ix_crew_bounty_picker") then
		return
	end

	entity:RefreshTerminal(client)
end)

netstream.Hook("ixCrewBountyAccept", function(client, entity, questID, revision)
	if (!IsValid(entity) or entity:GetClass() != "ix_crew_bounty_picker") then
		return
	end

	entity:AcceptBounty(client, questID, revision)
end)
