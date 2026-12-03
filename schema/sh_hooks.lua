function Schema:CanDrive(client, entity)
	return false
end

function Schema:OnPhysgunFreeze(weapon, physObj, entity, client)
	if (!IsValid(physObj)) then return false end
end
