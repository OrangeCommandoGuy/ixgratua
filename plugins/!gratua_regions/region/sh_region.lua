ix.region = ix.region or {}
ix.region.stored = ix.region.stored or {}
ix.region.TICK = ix.region.TICK or 0.5

function ix.region.Create(id, data)
	local region = ix.meta.region:New(id, data)
	ix.region.stored[id] = region

	return region
end

function ix.region.Remove(id)
	local region = ix.region.stored[id]
	if (region and region.members) then
		for key, client in pairs(region.members) do
			region.members[key] = nil
			hook.Run("RegionLeave", region, client)
		end
	end

	ix.region.stored[id] = nil
end

function ix.region.Get(id)
	return ix.region.stored[id]
end

function ix.region.GetAll()
	return ix.region.stored
end

function ix.region.CurrentMap()
	return (game and game.GetMap and game.GetMap()) or ""
end
