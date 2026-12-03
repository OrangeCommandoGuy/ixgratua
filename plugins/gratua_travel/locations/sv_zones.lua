local PRIVILEGE = "Helix - Manage Location Transfers"

function ix.transfer.CanManage(client)
	if (!IsValid(client)) then return false end

	local ok, has = pcall(CAMI.PlayerHasAccess, client, PRIVILEGE)
	if (ok and has != nil) then return has == true end

	return client:IsAdmin()
end

local function Serialize()
	local out = {}
	for locationID, zone in pairs(ix.transfer.zones) do
		out[locationID] = {min = zone.min, max = zone.max}
	end
	return out
end

function ix.transfer.SyncZones(target)
	netstream.Start(target or player.GetAll(), "ixTrZones", Serialize())
end

function ix.transfer.SetZone(locationID, cornerA, cornerB)
	local min, max = ix.transfer.SortedBox(cornerA, cornerB)
	ix.transfer.zones[locationID] = {min = min, max = max}

	ix.spaceFlights.store.SaveZone(string.lower(game.GetMap()), locationID, min, max)
	ix.transfer.SyncZones()
	return ix.transfer.zones[locationID]
end

function ix.transfer.RemoveZone(locationID)
	if (!ix.transfer.zones[locationID]) then return false end

	ix.transfer.zones[locationID] = nil
	ix.spaceFlights.store.DeleteZone(string.lower(game.GetMap()), locationID)
	ix.transfer.SyncZones()
	return true
end

function ix.transfer.LoadZones(callback)
	ix.transfer.zones = {}

	ix.spaceFlights.store.LoadZones(string.lower(game.GetMap()), function(zones)
		ix.transfer.zones = zones
		ix.transfer.SyncZones()

		if (callback) then
			callback()
		end
	end)
end

netstream.Hook("ixTrZoneAdd", function(client, locationID, cornerA, cornerB)
	if (!ix.transfer.CanManage(client)) then return end
	if (!isstring(locationID) or !isvector(cornerA) or !isvector(cornerB)) then return end
	if (!ix.transfer.IsMainZone(locationID) and !ix.spaceFlights.GetLocation(locationID)) then return end

	ix.transfer.SetZone(locationID, cornerA, cornerB)
	client:NotifyLocalized("trZoneSaved", locationID)
end)

hook.Add("PlayerInitialSpawn", "ixTransferZonesSync", function(client)
	timer.Simple(5, function()
		if (IsValid(client)) then
			ix.transfer.SyncZones(client)
		end
	end)
end)
