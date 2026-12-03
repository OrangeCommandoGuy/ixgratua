ix.event = ix.event or {}

local function EventForRegion(region)
	if (!region or !region.id) then return end
	local evId, zoneId = string.match(tostring(region.id), "^event:([^:]+):(.+)$")
	if (!evId) then return end

	local event = ix.event:Get(evId)
	if (!event) then return end

	for _, z in ipairs(event:GetZones()) do
		if (z.id == zoneId) then return event, z end
	end
	return event
end

function ix.event.KickPlayer(event, zone, client)
	return ix.meta.event.KickPlayer(event, zone, client)
end

function ix.event.KickArea(event)
	return ix.meta.event.KickArea(event)
end

function ix.event.HandleRegionEnter(region, client)
	local event, zone = EventForRegion(region)
	if (!event or !event.active) then return end

	hook.Run("OnEventZoneEnter", event, zone, client)
	if (zone and zone.onEnter and zone.onEnter != "") then
		ix.event.EmitSignal(event, zone.onEnter)
	end

	if (!zone or !zone.kickOnEnter) then return end

	if (client.ixEventKickAt and CurTime() < client.ixEventKickAt) then return end
	client.ixEventKickAt = CurTime() + 1

	ix.event.KickPlayer(event, zone, client)
end

function ix.event.HandleRegionLeave(region, client)
	local event, zone = EventForRegion(region)
	if (!event or !event.active) then return end

	hook.Run("OnEventZoneLeave", event, zone, client)
	if (zone and zone.onLeave and zone.onLeave != "") then
		ix.event.EmitSignal(event, zone.onLeave)
	end
end
