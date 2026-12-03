ix.trip = ix.trip or {}
ix.trip.list = ix.trip.list or {}

function ix.trip.TimerID(client, id)
	return "ixTripThink."..client:SteamID64().."."..id
end

function ix.trip.EndTimerID(client, id)
	return "ixTripEnd."..client:SteamID64().."."..id
end

function ix.trip.Register(uniqueID, path)
	if (!isstring(uniqueID) or uniqueID == "") then
		ErrorNoHalt("[trips] Attempted to register a trip without a valid uniqueID\n")
		return
	end

	TRIP = ix.trip.list[uniqueID] or setmetatable({}, ix.meta.trip)
	TRIP.uniqueID = uniqueID

	if (path) then
		ix.util.Include(path)
	end

	ix.trip.list[uniqueID] = TRIP
	TRIP = nil
end

function ix.trip.Get(uniqueID)
	return ix.trip.list[uniqueID]
end

function ix.trip.GetAll()
	return ix.trip.list
end

function ix.trip.LoadTrip(path)
	local uniqueID = path:match("sh_([_%w]+)%.lua")

	if (uniqueID) then
		ix.trip.Register(uniqueID, path)
	end
end

function ix.trip.LoadFromDir(directory)
	for _, fileName in ipairs(file.Find(directory.."/*.lua", "LUA")) do
		ix.trip.LoadTrip(directory.."/"..fileName)
	end
end
