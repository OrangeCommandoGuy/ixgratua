ix.region = ix.region or {}

function ix.region.LivePlayers()
	local out = {}

	for _, client in player.Iterator() do
		if (IsValid(client) and client:IsPlayer() and client:Alive()) then
			out[#out + 1] = {
				key = client:SteamID64() or tostring(client:EntIndex()),
				client = client,
				pos = client:GetPos() + client:OBBCenter()
			}
		end
	end

	return out
end

function ix.region.Poll(players)
	players = players or ix.region.LivePlayers()
	local map = ix.region.CurrentMap()

	for _, region in pairs(ix.region.stored) do
		if (region.map != "" and region.map != map) then continue end

		local members = region.members
		local seen = {}

		for i = 1, #players do
			local p = players[i]

			if (region:Contains(p.pos)) then
				seen[p.key] = p.client

				if (!members[p.key]) then
					members[p.key] = p.client
					hook.Run("RegionEnter", region, p.client)
				end
			end
		end

		for key, client in pairs(members) do
			if (!seen[key]) then
				members[key] = nil
				hook.Run("RegionLeave", region, client)
			end
		end
	end
end

timer.Create("ixRegionTick", ix.region.TICK, 0, function()
	ix.region.Poll()
end)
