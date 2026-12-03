netstream.Hook("ixCrewDepotResult", function(entity, success, message, amount)
	if (!IsValid(entity) or entity:GetClass() != "ix_crew_depot" or !isbool(success)
		or !isstring(message) or !isnumber(amount) or amount < 0 or amount > ix.crew.DEPOT_TRANSFER_LIMIT
		or amount != math.floor(amount)) then
		return
	end

	local client = LocalPlayer()
	local character = IsValid(client) and client:GetCharacter()
	local crew, depot = entity:GetDepotData()
	if (!character or !crew or !depot or entity:GetUser() != client or client:Get3D2DInteraction() != entity) then
		return
	end

	entity.ixDepotResult = {
		characterID = character:GetID(),
		success = success,
		message = message,
		amount = amount,
		at = RealTime()
	}
end)
