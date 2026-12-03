local PLUGIN = PLUGIN
local BAL = ix.balance

function PLUGIN:NewRing(max)
	return {
		max = math.max(1, math.floor(tonumber(max) or BAL.MAX_EVENTS)),
		items = {},
		head = 0,
		count = 0
	}
end

function PLUGIN:RingPush(ring, item)
	ring.head = (ring.head % ring.max) + 1
	ring.items[ring.head] = item
	ring.count = math.min(ring.count + 1, ring.max)

	return item
end

function PLUGIN:RingList(ring, limit, bOldestFirst)
	if (!istable(ring) or ring.count == 0) then
		return {}
	end

	local wanted = ring.count

	if (tonumber(limit)) then
		wanted = math.Clamp(math.floor(limit), 0, ring.count)
	end

	local out = {}

	for i = 1, wanted do
		local item = ring.items[ ((ring.head - i) % ring.max) + 1 ]

		if (bOldestFirst) then
			out[wanted - i + 1] = item
		else
			out[i] = item
		end
	end

	return out
end

function PLUGIN:RingLast(ring)
	if (!istable(ring) or ring.count == 0) then
		return nil
	end

	return ring.items[ring.head]
end

function PLUGIN:RingClear(ring)
	ring.items = {}
	ring.head = 0
	ring.count = 0
end

function PLUGIN:PushSample(reservoir, value)
	if (!isnumber(value) or value != value) then
		return
	end

	self:RingPush(reservoir, value)
end

function PLUGIN:NewState()
	local state = {
		minute = 0,
		open = {},
		minutes = self:NewRing(BAL.MINUTE_RING),
		closed = 0,
		hourKey = 0,
		hourOpen = {},
		hours = self:NewRing(BAL.HOUR_RING),
		weapons = {},
		bots = {},
		vendorItems = {},
		res = {},
		supply = {},
		crews = {},
		bands = {},
		events = self:NewRing(BAL.MAX_EVENTS),
		eventSerial = 0,
		sparks = {},
		ops = {hookCalls = 0, hookSeconds = 0, closeMs = 0, snapshotBytes = 0},
		sample = {}
	}

	for _, key in ipairs(BAL.RESERVOIRS) do
		state.res[key] = self:NewRing(BAL.RESERVOIR)
	end

	return state
end

function PLUGIN:EnsureState(state)
	if (!istable(state)) then
		return self:NewState()
	end

	local fresh = self:NewState()

	for key, value in pairs(fresh) do
		if (state[key] == nil) then
			state[key] = value
		end
	end

	for key, reservoir in pairs(fresh.res) do
		if (state.res[key] == nil) then
			state.res[key] = reservoir
		end
	end

	return state
end

function PLUGIN:AddCount(state, field, amount)
	local open = state.open
	open[field] = (open[field] or 0) + (amount or 1)
end

function PLUGIN:RecordMoney(state, source, delta)
	if (!isnumber(delta) or delta == 0) then
		return
	end

	local fields = BAL.SOURCE_FIELDS[source] or BAL.SOURCE_FIELDS.other

	self:AddCount(state, "moneyEvents", 1)

	if (delta > 0) then
		self:AddCount(state, "moneyIn", delta)
		self:AddCount(state, fields.faucet, delta)
	else
		self:AddCount(state, "moneyOut", -delta)
		self:AddCount(state, fields.sink, -delta)
	end
end

function PLUGIN:EncodeBucket(open, t)
	local out = {}

	for index, field in ipairs(BAL.FIELDS) do
		out[index] = open[field] or 0
	end

	out[1] = t or 0

	return out
end

function PLUGIN:BucketField(bucket, field)
	return bucket[BAL.FIELD_INDEX[field]] or 0
end

function PLUGIN:TouchKey(map, key, max)
	local entry = map[key]

	if (entry) then
		return entry
	end

	local count = 0
	local smallestKey, smallest

	for other, otherEntry in pairs(map) do
		count = count + 1

		if (!smallest or (otherEntry.n or 0) < smallest) then
			smallest = otherEntry.n or 0
			smallestKey = other
		end
	end

	if (count >= max and smallestKey) then
		map[smallestKey] = nil
	end

	entry = {n = 0}
	map[key] = entry

	return entry
end

function PLUGIN:BumpKey(map, key, max, field, amount)
	local entry = self:TouchKey(map, key, max)
	entry[field] = (entry[field] or 0) + (amount or 1)

	return entry
end

function PLUGIN:DecayMap(map, factor, floor)
	for key, entry in pairs(map) do
		for field, value in pairs(entry) do
			if (isnumber(value)) then
				entry[field] = value * factor
			end
		end

		if ((entry.n or 0) < floor) then
			map[key] = nil
		end
	end
end

function PLUGIN:PushEvent(state, kind, data)
	state.eventSerial = (state.eventSerial or 0) + 1

	local event = data or {}
	event.kind = kind
	event.serial = state.eventSerial
	event.at = event.at or 0

	self:RingPush(state.events, event)

	return event
end

function PLUGIN:DeriveWindow(state, window)
	local buckets = self:RingList(state.minutes, window or BAL.WINDOW)
	local sum = {}

	for index = 2, #BAL.FIELDS do
		sum[BAL.FIELDS[index]] = 0
	end

	for _, bucket in ipairs(buckets) do
		for index = 2, #BAL.FIELDS do
			local field = BAL.FIELDS[index]
			sum[field] = sum[field] + (bucket[index] or 0)
		end
	end

	local minutes = #buckets

	return {
		sum = sum,
		minutes = minutes,
		hours = minutes / 60,
		playerMinutes = sum.playersOnline,
		playerHours = sum.playersOnline / 60,
		botMinutes = sum.botsAlive,
		botHours = sum.botsAlive / 60,
		first = buckets[#buckets] and buckets[#buckets][1] or 0,
		last = buckets[1] and buckets[1][1] or 0
	}
end

function PLUGIN:TopRows(map, metric, limit)
	local rows = {}

	for key, entry in pairs(map) do
		rows[#rows + 1] = {key = key, n = entry.n or 0, value = entry[metric] or 0}
	end

	table.sort(rows, function(a, b)
		if (a.value == b.value) then
			return a.key < b.key
		end

		return a.value > b.value
	end)

	while (#rows > (limit or BAL.TOP_ROWS)) do
		table.remove(rows)
	end

	return rows
end

function PLUGIN:TrimRows(rows, limit)
	local out = {}

	for index = 1, math.min(#rows, limit or BAL.MAX_TABLE_ROWS) do
		out[index] = rows[index]
	end

	return out
end

function PLUGIN:AccumulateHour(state, open, sample)
	local hourOpen = state.hourOpen

	for _, field in ipairs(BAL.HEADLINE) do
		hourOpen[field] = (hourOpen[field] or 0) + (open[field] or 0)
	end

	for _, field in ipairs(BAL.HEADLINE_LAST) do
		if (sample[field] != nil) then
			hourOpen[field] = sample[field]
		end
	end

	hourOpen.minutes = (hourOpen.minutes or 0) + 1
end

function PLUGIN:HourRow(state)
	return {
		h = state.hourKey,
		v = state.hourOpen,
		top = {
			weapons = self:TopRows(state.weapons, "kills"),
			bots = self:TopRows(state.bots, "dmgDealt"),
			items = self:TopRows(state.vendorItems, "n")
		}
	}
end

function PLUGIN:CloseBucket(state, minuteKey, sample)
	sample = sample or {}
	minuteKey = math.floor(tonumber(minuteKey) or 0)

	local open = state.open

	open.playersOnline = sample.players or 0
	open.botsAlive = sample.bots or 0
	open.supplyOnline = sample.supplyOnline or 0
	open.supplyTotal = sample.supplyTotal or (state.supply.total or 0)
	open.hookCalls = state.ops.hookCalls or 0
	open.hookSeconds = state.ops.hookSeconds or 0

	local bucket = self:EncodeBucket(open, minuteKey)

	self:RingPush(state.minutes, bucket)
	state.closed = (state.closed or 0) + 1

	for _, id in ipairs(BAL.indicatorOrder) do
		local def = BAL.indicators[id]

		if (def.Spark) then
			local ring = state.sparks[id]

			if (!ring) then
				ring = self:NewRing(BAL.MINUTE_RING)
				state.sparks[id] = ring
			end

			self:RingPush(ring, tonumber(def.Spark(self, open, sample, state)) or 0)
		end
	end

	local rolled
	local hourKey = math.floor(minuteKey / 60)

	if (state.hourKey != hourKey and next(state.hourOpen) != nil) then
		rolled = self:HourRow(state)
		self:RingPush(state.hours, rolled)
		state.hourOpen = {}
	end

	state.hourKey = hourKey
	self:AccumulateHour(state, open, sample)

	self:DecayMap(state.weapons, BAL.WINDOW_DECAY, BAL.PRUNE_FLOOR)
	self:DecayMap(state.bots, BAL.WINDOW_DECAY, BAL.PRUNE_FLOOR)
	self:DecayMap(state.vendorItems, BAL.WINDOW_DECAY, BAL.PRUNE_FLOOR)

	state.ops.hookCalls = 0
	state.ops.hookSeconds = 0
	state.open = {}
	state.minute = minuteKey
	state.sample = sample

	return bucket, rolled
end

function PLUGIN:SeriesSince(state, since)
	local out = {}
	local missing = math.max(0, math.min(BAL.MINUTE_RING, (state.closed or 0) - (tonumber(since) or 0)))

	if (missing == 0) then
		return out
	end

	for id, ring in pairs(state.sparks) do
		out[id] = self:RingList(ring, missing, true)
	end

	return out
end

function PLUGIN:HourSeries(state, field)
	local out = {}

	for _, row in ipairs(self:RingList(state.hours, nil, true)) do
		out[#out + 1] = tonumber(row.v and row.v[field]) or 0
	end

	return out
end

function PLUGIN:SourceSeries(state, window, points)
	local buckets = self:RingList(state.minutes, window or BAL.WINDOW, true)

	if (#buckets == 0) then
		return nil
	end

	local raw, totals = {}, {}

	for _, source in ipairs(BAL.SOURCES) do
		raw[source] = {faucet = {}, sink = {}}
		totals[source] = 0
	end

	for index, bucket in ipairs(buckets) do
		for _, source in ipairs(BAL.SOURCES) do
			local fields = BAL.SOURCE_FIELDS[source]
			local faucet = bucket[BAL.FIELD_INDEX[fields.faucet]] or 0
			local sink = bucket[BAL.FIELD_INDEX[fields.sink]] or 0

			raw[source].faucet[index] = faucet
			raw[source].sink[index] = sink
			totals[source] = totals[source] + faucet + sink
		end
	end

	local out = {}

	for _, source in ipairs(BAL.SOURCES) do
		if (totals[source] > 0) then
			out[#out + 1] = {
				key = source,
				total = totals[source],
				faucet = self:Downsample(raw[source].faucet, points or BAL.STACK_POINTS),
				sink = self:Downsample(raw[source].sink, points or BAL.STACK_POINTS)
			}
		end
	end

	if (#out == 0) then
		return nil
	end

	table.sort(out, function(a, b)
		if (a.total == b.total) then
			return a.key < b.key
		end

		return a.total > b.total
	end)

	return out
end

function PLUGIN:ReservoirHistograms(state)
	local out = {}

	for _, key in ipairs(BAL.RESERVOIRS) do
		local ring = state.res[key]

		if (ring) then
			local histogram = self:Histogram(self:RingList(ring, nil, true))

			if (histogram) then
				out[key] = histogram
			end
		end
	end

	return next(out) and out or nil
end

function PLUGIN:HourGrid(state, field)
	local out = {}

	for _, row in ipairs(self:RingList(state.hours, BAL.HEAT_HOURS, true)) do
		out[#out + 1] = {h = tonumber(row.h) or 0, v = tonumber(row.v and row.v[field]) or 0}
	end

	return (#out > 0) and out or nil
end

function PLUGIN:SourceFromPath(path)
	path = tostring(path or ""):gsub("\\", "/")

	if (path:find(BAL.HELIX_PATH, 1, true)) then
		if (path:find(BAL.HELIX_COMMANDS, 1, true)) then
			return "command"
		end

		return "helix"
	end

	local folder = path:match("plugins/([^/]+)/")

	if (folder) then
		return BAL.SOURCE_FOLDERS[folder] or "other"
	end

	if (path:find("/schema/", 1, true)) then
		return "other"
	end

	return nil
end

function PLUGIN:SourceFromStack(getinfo, level)
	local fallback = "helix"

	for depth = level or 3, (level or 3) + BAL.MAX_STACK_WALK do
		local info = getinfo(depth, "S")

		if (!info) then
			break
		end

		local source = tostring(info.source or info.short_src or "")

		if (source != "" and source != "=[C]" and !source:find(BAL.OWN_FOLDER, 1, true)) then
			local resolved = self:SourceFromPath(source)

			if (resolved == "command") then
				fallback = "command"
			elseif (resolved and resolved != "helix") then
				return resolved
			end
		end
	end

	return fallback
end

function PLUGIN:BuildSnapshot(state, results, rollup, advice, tunerValues, opts)
	opts = opts or {}

	local indicators = {}

	for id, result in pairs(results) do
		local entry = {
			v = result.v,
			n = result.n,
			band = result.band,
			score = result.score,
			need = result.need,
			bounds = result.bounds,
			trend = result.trend,
			confidence = result.confidence,
			noisy = result.noisy
		}

		if (result.rows) then
			entry.rows = self:TrimRows(result.rows, BAL.MAX_LINT_ROWS)
			entry.count = result.count
		end

		indicators[id] = entry
	end

	local snapshot = {
		time = opts.time or 0,
		closed = state.closed or 0,
		minutes = state.minutes.count,
		indicators = indicators,
		health = rollup,
		advisor = advice,
		tuners = tunerValues,
		events = self:RingList(state.events, opts.events or BAL.MAX_EVENTS),
		ops = {
			closeMs = state.ops.closeMs or 0,
			hookCalls = state.ops.hookCalls or 0,
			hookMs = (state.ops.hookSeconds or 0) * 1000,
			snapshotBytes = state.ops.snapshotBytes or 0,
			profiling = opts.profiling == true,
			missingKeys = opts.missingKeys or 0
		},
		sample = state.sample or {}
	}

	local bRolled = opts.full == true or (state.closed or 0) > (tonumber(opts.since) or 0)

	snapshot.charts = {lorenz = state.supply.lorenz}

	if (bRolled) then
		snapshot.charts.histograms = self:ReservoirHistograms(state)
		snapshot.charts.stack = self:SourceSeries(state)
	end

	if (opts.full) then
		snapshot.series = {}
		snapshot.charts.heat = self:HourGrid(state, "moneyIn")

		for id, ring in pairs(state.sparks) do
			snapshot.series[id] = self:RingList(ring, nil, true)
		end
	else
		snapshot.append = self:SeriesSince(state, opts.since)
	end

	return snapshot
end
