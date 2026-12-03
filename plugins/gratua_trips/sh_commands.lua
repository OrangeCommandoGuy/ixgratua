ix.command.Add("TripStart", {
	description = "@cmdTripStart",
	adminOnly = true,
	arguments = {
		ix.type.player,
		ix.type.string,
		bit.bor(ix.type.number, ix.type.optional)
	},
	OnRun = function(self, client, target, tripID, duration)
		tripID = string.lower(string.Trim(tripID))
		local trip = ix.trip.Get(tripID)

		if (!trip) then
			local ids = table.GetKeys(ix.trip.list)
			table.sort(ids)

			return "@tripInvalid", table.concat(ids, ", ")
		end

		target:StartTrip(tripID, duration)

		return "@tripStarted", trip:GetName(client), target:GetName()
	end
})

ix.command.Add("TripStop", {
	description = "@cmdTripStop",
	adminOnly = true,
	arguments = {
		ix.type.player,
		bit.bor(ix.type.string, ix.type.optional)
	},
	OnRun = function(self, client, target, tripID)
		if (tripID and tripID != "") then
			tripID = string.lower(string.Trim(tripID))

			if (!target:IsOnTrip(tripID)) then
				return "@tripNotActive"
			end

			target:StopTrip(tripID)
		else
			target:StopAllTrips()
		end

		return "@tripStopped", target:GetName()
	end
})

ix.command.Add("Trips", {
	description = "@cmdTrips",
	adminOnly = true,
	OnRun = function(self, client)
		client:ChatPrint(L("tripRegisteredTrips", client))

		for tripID, trip in SortedPairs(ix.trip.list) do
			client:ChatPrint(string.format("  %s — %s (%ss)", tripID, trip:GetName(client), trip:GetDuration()))
		end
	end
})
