local PLUGIN = PLUGIN

ix.log.AddType("tripStarted", function(client, id)
	return string.format("%s started experiencing the '%s' trip.", client:Name(), id)
end)

ix.log.AddType("tripEnded", function(client, id)
	return string.format("%s stopped experiencing the '%s' trip.", client:Name(), id)
end)

function PLUGIN:PlayerDeath(client)
	if (client.ixTrips) then
		client:StopAllTrips()
	end
end

function PLUGIN:PlayerDisconnected(client)
	if (client.ixTrips) then
		client:StopAllTrips()
	end
end
