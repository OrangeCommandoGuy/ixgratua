local PLAYER = FindMetaTable("Player")

function PLAYER:IsOnTrip(id)
	if (SERVER) then
		return self.ixTrips != nil and self.ixTrips[id] != nil
	end

	if (self != LocalPlayer()) then
		return false
	end

	return ix.trip.IsActive(id)
end

function PLAYER:GetActiveTrips()
	if (SERVER) then
		return self.ixTrips or {}
	end

	if (self != LocalPlayer()) then
		return {}
	end

	return ix.trip.GetActive()
end
