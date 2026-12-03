netstream.Hook("ixCrewMOBRefresh", function(client, entity)
	if (!IsValid(entity) or entity:GetClass() != "ix_crew_mobile_base") then
		return
	end

	entity:RefreshTerminal(client)
end)

netstream.Hook("ixCrewMOBInventory", function(client, entity)
	if (!IsValid(entity) or entity:GetClass() != "ix_crew_mobile_base") then
		return
	end

	entity:OpenMOBInventory(client)
end)
