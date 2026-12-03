local ACTION_INTERVAL = 0.25

ix.log.AddType("crewDepotTransfer", function(client, action, itemID, amount, crewID)
	return string.format(
		"%s %s %d depot item(s) (%s) for %s.",
		client:Name(),
		action,
		amount,
		tostring(itemID),
		crewID
	)
end)

netstream.Hook("ixCrewDepotAction", function(client, entity, action, itemID, amount)
	if (!IsValid(entity) or entity:GetClass() != "ix_crew_depot" or !isstring(action)
		or !IsValid(client) or !client:IsPlayer()) then
		return
	end

	if ((client.ixDepotActionAt or 0) > CurTime()) then return end

	client.ixDepotActionAt = CurTime() + ACTION_INTERVAL
	local success, message, transferred = entity:HandleDepotAction(client, action, itemID, amount)
	netstream.Start(client, "ixCrewDepotResult", entity, success, message, transferred or 0)
end)
