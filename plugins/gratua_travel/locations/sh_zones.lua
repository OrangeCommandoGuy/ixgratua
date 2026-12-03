ix.transfer = ix.transfer or {}
ix.transfer.zones = ix.transfer.zones or {}

local PAD_XY, PAD_UP, PAD_DOWN = 8, 16, 48

function ix.transfer.ZoneContains(zone, pos)
	return pos.x >= zone.min.x - PAD_XY and pos.x <= zone.max.x + PAD_XY
		and pos.y >= zone.min.y - PAD_XY and pos.y <= zone.max.y + PAD_XY
		and pos.z >= zone.min.z - PAD_DOWN and pos.z <= zone.max.z + PAD_UP
end

function ix.transfer.GetZoneFor(locationID)
	return ix.transfer.zones[locationID]
end

function ix.transfer.GetZoneAt(pos)
	local mainZone

	for locationID, zone in pairs(ix.transfer.zones) do
		if (ix.transfer.ZoneContains(zone, pos)) then
			if (ix.transfer.IsMainZone(locationID)) then
				mainZone = zone
			else
				return zone, locationID
			end
		end
	end

	if (mainZone) then
		return mainZone, ix.transfer.MAIN_ZONE
	end
end

function ix.transfer.IsInZone(client, zone)
	return IsValid(client) and client:Alive() and ix.transfer.ZoneContains(zone, client:GetPos())
end

function ix.transfer.SortedBox(a, b)
	return Vector(math.min(a.x, b.x), math.min(a.y, b.y), math.min(a.z, b.z)),
		Vector(math.max(a.x, b.x), math.max(a.y, b.y), math.max(a.z, b.z))
end
