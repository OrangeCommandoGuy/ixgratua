ix.ambient = ix.ambient or {}

local math = math
local table = table
local ipairs = ipairs
local istable = istable

ix.ambient.MIN_GAIN = 0.004
ix.ambient.DEFAULT_INNER = 256
ix.ambient.DEFAULT_OUTER = 1024
ix.ambient.DEFAULT_OCCLUSION = 0.35
ix.ambient.DEFAULT_SMOOTH = 0.25
ix.ambient.MAX_FADE = 30
ix.ambient.DEFAULT_DUCK = 0.6
ix.ambient.DUCK_KEY = "ixAmbient"
ix.ambient.DUCK_ALL = ""
ix.ambient.END_TOLERANCE = 0.02
ix.ambient.RESUME_MARGIN = 0.25
ix.ambient.RESUME_RATE = 0.25
ix.ambient.REPAIR_INTERVAL = 5
ix.ambient.LOAD_TIMEOUT = 10
ix.ambient.EXHAUSTED_RETRY = 30

function ix.ambient.Falloff(inner, outer, dist)
	inner = math.max(0, tonumber(inner) or ix.ambient.DEFAULT_INNER)
	outer = math.max(inner + 1, tonumber(outer) or ix.ambient.DEFAULT_OUTER)
	dist = math.max(0, tonumber(dist) or 0)

	if (dist <= inner) then return 1 end
	if (dist >= outer) then return 0 end

	local t = (dist - inner) / (outer - inner)

	return 1 - (t * t * (3 - 2 * t))
end

local function SegmentDistSqr(px, py, ax, ay, bx, by)
	local dx, dy = bx - ax, by - ay
	local lenSqr = dx * dx + dy * dy

	if (lenSqr <= 0) then
		local ox, oy = px - ax, py - ay

		return ox * ox + oy * oy
	end

	local t = math.Clamp(((px - ax) * dx + (py - ay) * dy) / lenSqr, 0, 1)
	local ox, oy = px - (ax + dx * t), py - (ay + dy * t)

	return ox * ox + oy * oy
end

function ix.ambient.DistToPolygon(px, py, verts)
	local count = #verts
	if (count == 0) then return 0 end

	if (count > 2 and ix.region.geo.PointInPolygon(px, py, verts)) then return 0 end

	local best = math.huge
	local j = count

	for i = 1, count do
		local a, b = verts[i], verts[j]
		local distSqr = SegmentDistSqr(px, py, a.x, a.y, b.x, b.y)

		if (distSqr < best) then
			best = distSqr
		end

		j = i
	end

	return math.sqrt(best)
end

function ix.ambient.RegionDistance(region, pos)
	if (!region or !region.regionVerts) then return nil end

	local zMin = tonumber(region.zMin)
	local zMax = tonumber(region.zMax)
	local planar = ix.ambient.DistToPolygon(pos.x, pos.y, region.regionVerts)

	local vertical = 0
	if (zMin and pos.z < zMin) then
		vertical = zMin - pos.z
	elseif (zMax and pos.z > zMax) then
		vertical = pos.z - zMax
	end

	if (vertical <= 0) then return planar end

	return math.sqrt(planar * planar + vertical * vertical)
end

function ix.ambient.EffectiveDistance(cfg, listenerPos, emitterPos, region)
	if (cfg.region and cfg.region != "" and region) then
		local dist = ix.ambient.RegionDistance(region, listenerPos)

		if (dist) then return dist end
	end

	return listenerPos:Distance(emitterPos)
end

function ix.ambient.Gain(cfg, dist, bOccluded)
	local falloff = cfg.falloff or {}
	local gain = ix.ambient.Falloff(falloff.inner, falloff.outer, dist)

	if (gain <= 0) then return 0 end

	local occlude = cfg.occlude
	if (bOccluded and occlude and occlude.enabled) then
		gain = gain * math.Clamp(tonumber(occlude.factor) or ix.ambient.DEFAULT_OCCLUSION, 0, 1)
	end

	gain = gain * math.Clamp(tonumber(cfg.volume) or 1, 0, 1)

	return gain < ix.ambient.MIN_GAIN and 0 or gain
end

function ix.ambient.Approach(current, target, rate, delta)
	rate = tonumber(rate) or 0

	if (rate <= 0) then return target end

	local step = (delta or 0) / rate

	if (target > current) then return math.min(target, current + step) end

	return math.max(target, current - step)
end

function ix.ambient.RangeValue(range, fallback, rand)
	if (!istable(range)) then return tonumber(range) or fallback end

	local lo = tonumber(range[1]) or fallback
	local hi = tonumber(range[2]) or lo

	if (hi < lo) then
		lo, hi = hi, lo
	end

	return lo + (hi - lo) * math.Clamp(rand or 0, 0, 1)
end

function ix.ambient.ScatterDelay(entry, rand)
	return math.max(0.05, ix.ambient.RangeValue(entry.every, 10, rand))
end

function ix.ambient.ScatterDue(state, now)
	local due = {}

	for index, entry in ipairs(state.entries or {}) do
		local at = state.next[index]

		if (at and now >= at) then
			due[#due + 1] = index
		end
	end

	return due
end

function ix.ambient.DuckAmount(cfg, presence)
	local duck = cfg.duck

	if (!duck or !duck.enabled) then return 0 end

	return math.Clamp(tonumber(presence) or 0, 0, 1) * math.Clamp(tonumber(duck.amount) or 0, 0, 1)
end

function ix.ambient.MergeDucks(entries)
	local out = {}

	for _, entry in ipairs(entries or {}) do
		local id = entry.stream or ix.ambient.DUCK_ALL
		local amount = tonumber(entry.amount) or 0

		if (amount > (out[id] or 0)) then
			out[id] = amount
		end
	end

	return out
end

function ix.ambient.DuckFor(merged, id)
	merged = merged or {}

	return math.max(merged[ix.ambient.DUCK_ALL] or 0, merged[id] or 0)
end

function ix.ambient.SequenceEntries(cfg)
	if (cfg.role == "music") then
		local out = {}

		for _, path in ipairs(cfg.playlist or {}) do
			out[#out + 1] = {path = path, volume = 1, pitch = 100, fadeIn = 0}
		end

		return out
	end

	return istable(cfg.queue) and cfg.queue or {}
end

function ix.ambient.EntryFade(entry, cfg)
	local fade = tonumber(entry and entry.fadeIn) or 0

	if (fade > 0) then return fade end

	return tonumber(cfg.crossfade) or 0
end

function ix.ambient.RefillBag(count, randInt, last)
	local bag = {}

	for i = 1, count do
		bag[i] = i
	end

	for i = count, 2, -1 do
		local j = randInt(1, i)

		bag[i], bag[j] = bag[j], bag[i]
	end

	if (count > 1 and bag[count] == last) then
		bag[count], bag[1] = bag[1], bag[count]
	end

	return bag
end

function ix.ambient.DrawNext(cursor, count, randInt)
	if (!istable(cursor.bag) or #cursor.bag == 0 or cursor.bagCount != count) then
		cursor.bag = ix.ambient.RefillBag(count, randInt, cursor.last)
		cursor.bagCount = count
	end

	local index = table.remove(cursor.bag)
	cursor.last = index

	return index
end

function ix.ambient.QueueAdvance(cursor, count, order, bLoop, randInt)
	if (!istable(cursor) or count < 1) then return nil end

	local played = cursor.played or 0

	if (!bLoop and played >= count) then return nil end

	cursor.played = played + 1

	if (order == "random") then return ix.ambient.DrawNext(cursor, count, randInt) end

	local at = (cursor.at or 0) % count + 1
	cursor.at = at

	return at
end

function ix.ambient.SlotAction(kind, waited)
	if (kind == "live") then return "ok" end

	if (kind == "loading") then
		return (tonumber(waited) or 0) >= ix.ambient.LOAD_TIMEOUT and "restart" or "wait"
	end

	return "restart"
end

function ix.ambient.ShouldRetryExhausted(bExhausted, since, now)
	if (!bExhausted) then return false end

	return ((tonumber(now) or 0) - (tonumber(since) or 0)) >= ix.ambient.EXHAUSTED_RETRY
end

function ix.ambient.ClassifyPlayback(bStopped, elapsed, length)
	elapsed = tonumber(elapsed) or 0
	length = tonumber(length) or 0

	if (length <= 0) then return bStopped and "ended" or "playing" end
	if (elapsed >= length - ix.ambient.END_TOLERANCE) then return "ended" end
	if (!bStopped) then return "playing" end
	if (elapsed >= length - ix.ambient.RESUME_MARGIN) then return "ended" end

	return "interrupted"
end

function ix.ambient.ShouldHandOff(length, at, crossfade)
	length = tonumber(length) or 0
	at = tonumber(at) or 0
	crossfade = tonumber(crossfade) or 0

	if (crossfade <= 0 or length <= 0 or at <= 0) then return false end

	return (length - at) <= crossfade
end
