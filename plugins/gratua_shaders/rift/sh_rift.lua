ix.rift = ix.rift or {}
ix.rift.stored = ix.rift.stored or {}

ix.rift.MAX_ID_LENGTH = 48
ix.rift.MAX_VOLUMES = 32
ix.rift.MAX_COORDINATE = 32768
ix.rift.MIN_SPAN = 8
ix.rift.MAX_SPAN = 8192
ix.rift.PARAMETERS = {
	intensity = {0, 1},
	distortion = {0, 2},
	displacement = {0, 3},
	emission = {0, 3},
	scale = {0.25, 4},
	speed = {0, 3},
	feather = {0, 256},
	density = {0, 2},
	membrane = {0, 1}
}

function ix.rift.IsFinite(value)
	return isnumber(value) and value == value and value > -math.huge and value < math.huge
end

function ix.rift.IsValidID(id)
	return isstring(id) and #id <= ix.rift.MAX_ID_LENGTH and id:match("^[a-zA-Z0-9_-]+$") != nil
end

function ix.rift.Validate(id, raw)
	if (!ix.rift.IsValidID(id)) then return nil, "riftInvalidID" end
	if (!istable(raw) or !isvector(raw.mins) or !isvector(raw.maxs)) then
		return nil, "riftInvalidBounds"
	end

	for _, axis in ipairs({"x", "y", "z"}) do
		local first, second = raw.mins[axis], raw.maxs[axis]
		if (!ix.rift.IsFinite(first) or !ix.rift.IsFinite(second)) then
			return nil, "riftInvalidBounds"
		end

		local span = math.abs(first - second)
		if (math.abs(first) > ix.rift.MAX_COORDINATE or math.abs(second) > ix.rift.MAX_COORDINATE
			or span < ix.rift.MIN_SPAN or span > ix.rift.MAX_SPAN) then
			return nil, "riftInvalidBounds"
		end
	end

	local data = {
		mins = Vector(math.min(raw.mins.x, raw.maxs.x), math.min(raw.mins.y, raw.maxs.y), math.min(raw.mins.z, raw.maxs.z)),
		maxs = Vector(math.max(raw.mins.x, raw.maxs.x), math.max(raw.mins.y, raw.maxs.y), math.max(raw.mins.z, raw.maxs.z))
	}

	if (raw.enabled != nil) then
		if (!isbool(raw.enabled)) then return nil, "riftInvalidParameter" end
		data.enabled = raw.enabled
	end

	for key, bounds in pairs(ix.rift.PARAMETERS) do
		local value = raw[key]

		if (value != nil) then
			if (!ix.rift.IsFinite(value)) then return nil, "riftInvalidParameter" end
			data[key] = math.Clamp(value, bounds[1], bounds[2])
		end
	end

	return data
end

function ix.rift.Set(id, raw)
	local data, reason = ix.rift.Validate(id, raw)
	if (!data) then return nil, reason end

	if (!ix.rift.stored[id]) then
		local count = 0

		for _ in pairs(ix.rift.stored) do
			count = count + 1
		end

		if (count >= ix.rift.MAX_VOLUMES) then return nil, "riftLimit" end
	end

	local previous = ix.rift.stored[id]
	if (previous) then
		previous:RemoveRegion()
	end

	local volume = ix.meta.rift:New(id, data)
	ix.rift.stored[id] = volume

	return volume
end

function ix.rift.GetSnapshot()
	local snapshot = {}

	for _, volume in pairs(ix.rift.stored) do
		snapshot[#snapshot + 1] = volume:GetSaveData()
	end

	table.sort(snapshot, function(first, second) return first.id < second.id end)

	return snapshot
end

function ix.rift.ApplySnapshot(snapshot)
	if (!istable(snapshot)) then return false end
	if (snapshot[1] == nil and next(snapshot) != nil) then return false end

	local validated = {}

	for index = 1, math.min(#snapshot, ix.rift.MAX_VOLUMES) do
		local raw = snapshot[index]

		if (istable(raw)) then
			local data = ix.rift.Validate(raw.id, raw)

			if (data and !validated[raw.id]) then
				validated[raw.id] = data
			end
		end
	end

	for id in pairs(ix.rift.stored) do
		ix.rift.Remove(id)
	end

	for id, data in pairs(validated) do
		ix.rift.Set(id, data)
	end

	return true
end

function ix.rift.Get(id)
	return ix.rift.stored[id]
end

function ix.rift.Remove(id)
	local volume = ix.rift.stored[id]
	if (!volume) then return false end

	volume:RemoveRegion()
	ix.rift.stored[id] = nil

	return true
end
