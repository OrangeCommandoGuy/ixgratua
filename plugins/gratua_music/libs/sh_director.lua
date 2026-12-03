ix.director = ix.director or {}

ix.director.TIERS = {"ambient", "tense", "combat"}
ix.director.TIER_RANK = {ambient = 1, tense = 2, combat = 3}
ix.director.STALL_GRACE = 2

ix.director.DEFAULT_TUNING = {
	tenseRadius = 2200,
	combatRadius = 1500,
	tenseHold = 6,
	combatHold = 8,
	blend = 4,
	fadeIn = 4
}

local TUNING_BOUNDS = {
	tenseRadius = {128, 20000},
	combatRadius = {128, 20000},
	tenseHold = {0, 120},
	combatHold = {0, 120},
	blend = {0, 30},
	fadeIn = {0, 30}
}

local function Clamp(value, fallback, lo, hi)
	value = tonumber(value)

	if (!value) then
		return fallback
	end

	return math.Clamp(value, lo, hi)
end

function ix.director.NormalizeTuning(raw)
	raw = istable(raw) and raw or {}

	local out = {}

	for key, fallback in pairs(ix.director.DEFAULT_TUNING) do
		local bounds = TUNING_BOUNDS[key]
		out[key] = Clamp(raw[key], fallback, bounds[1], bounds[2])
	end

	if (out.combatRadius > out.tenseRadius) then
		out.combatRadius = out.tenseRadius
	end

	return out
end

function ix.director.NormalizeTarget(raw)
	if (!istable(raw)) then
		return nil
	end

	local comp = isstring(raw.comp) and string.Trim(raw.comp) or ""

	if (comp == "") then
		return nil
	end

	local target = {
		comp = comp,
		volume = Clamp(raw.volume, 1, 0, 2),
		loop = raw.loop != false
	}

	local section = isstring(raw.section) and string.Trim(raw.section) or ""

	if (section != "") then
		target.section = section
	end

	local loopCrossfade = Clamp(raw.loopCrossfade, 0, 0, 30)

	if (loopCrossfade > 0) then
		target.loopCrossfade = loopCrossfade
	end

	if (istable(raw.layers)) then
		local layers = {}
		local count = 0

		for name, volume in pairs(raw.layers) do
			if (isstring(name)) then
				layers[name] = Clamp(volume, 1, 0, 2)
				count = count + 1
			end
		end

		if (count > 0) then
			target.layers = layers
		end
	end

	return target
end

function ix.director.NormalizeTier(raw)
	raw = istable(raw) and raw or {}

	local targets = {}

	for _, rawTarget in ipairs(raw.targets or {}) do
		local target = ix.director.NormalizeTarget(rawTarget)

		if (target) then
			targets[#targets + 1] = target
		end
	end

	local tier = {targets = targets}
	local blend = tonumber(raw.blend)

	if (blend) then
		tier.blend = math.Clamp(blend, 0, 30)
	end

	return tier
end

local function NormalizeMaps(raw)
	local maps = {}

	if (istable(raw)) then
		for key, value in pairs(raw) do
			if (isstring(value) and string.Trim(value) != "") then
				maps[string.lower(string.Trim(value))] = true
			elseif (isstring(key) and value) then
				maps[string.lower(string.Trim(key))] = true
			end
		end
	end

	return maps
end

function ix.director.NormalizePlaylist(id, raw)
	raw = istable(raw) and raw or {}
	id = string.Trim(tostring(id or raw.id or ""))

	local tiers = {}
	local rawTiers = istable(raw.tiers) and raw.tiers or {}

	for _, tierName in ipairs(ix.director.TIERS) do
		tiers[tierName] = ix.director.NormalizeTier(rawTiers[tierName])
	end

	return {
		id = id,
		name = (isstring(raw.name) and string.Trim(raw.name) != "") and string.Trim(raw.name) or id,
		global = raw.global == true,
		maps = NormalizeMaps(raw.maps),
		tuning = ix.director.NormalizeTuning(raw.tuning),
		tiers = tiers
	}
end

function ix.director.MapsToList(def)
	local list = {}

	for map in pairs((def and def.maps) or {}) do
		list[#list + 1] = map
	end

	table.sort(list)

	return list
end

function ix.director.CountTargets(def)
	local count = 0

	for _, tierName in ipairs(ix.director.TIERS) do
		local tier = def.tiers[tierName]
		count = count + (tier and #tier.targets or 0)
	end

	return count
end

function ix.director.NearestTier(def, desiredTier)
	if (!def or !def.tiers) then return nil end

	local rank = ix.director.TIER_RANK[desiredTier] or 1

	for r = rank, 1, -1 do
		local tierName = ix.director.TIERS[r]
		local tier = def.tiers[tierName]

		if (tier and #tier.targets > 0) then
			return tierName
		end
	end

	return nil
end

function ix.director.PlaylistUsesSeam(def)
	if (!def or !def.tiers) then return false end

	for _, tierName in ipairs(ix.director.TIERS) do
		local tier = def.tiers[tierName]

		for _, target in ipairs((tier and tier.targets) or {}) do
			if ((target.loopCrossfade or 0) > 0) then
				return true
			end
		end
	end

	return false
end

function ix.director.ValidatePlaylist(def)
	if (!istable(def)) then
		return false, "notTable"
	end

	if (!isstring(def.id) or def.id == "") then
		return false, "noID"
	end

	if (ix.director.CountTargets(def) == 0) then
		return false, "noTargets"
	end

	return true
end

function ix.director.DecideTier(now, lastFightAt, lastThreatAt, tuning)
	tuning = tuning or ix.director.DEFAULT_TUNING

	if (lastFightAt and lastFightAt > 0 and (now - lastFightAt) <= tuning.combatHold) then
		return "combat"
	end

	if (lastThreatAt and lastThreatAt > 0 and (now - lastThreatAt) <= tuning.tenseHold) then
		return "tense"
	end

	return "ambient"
end

function ix.director.ResolveActive(playlists, mapSel, map)
	playlists = playlists or {}
	mapSel = mapSel or {}
	map = string.lower(tostring(map or ""))

	local selected = mapSel[map]

	if (selected and playlists[selected]) then
		return playlists[selected], "selected"
	end

	local ids = {}

	for id in pairs(playlists) do
		ids[#ids + 1] = id
	end

	table.sort(ids)

	for _, id in ipairs(ids) do
		if (playlists[id].maps and playlists[id].maps[map]) then
			return playlists[id], "map"
		end
	end

	for _, id in ipairs(ids) do
		if (playlists[id].global) then
			return playlists[id], "global"
		end
	end

	return nil
end

function ix.director.PickTarget(tier, index)
	if (!tier or #tier.targets == 0) then
		return nil, 0
	end

	index = ((index or 0) % #tier.targets) + 1

	return tier.targets[index], index
end

function ix.director.ShouldReapply(s, tier, bPlaying, length, elapsed, now)
	if (s.target == nil or tier != s.tier) then
		return true
	end

	if (s.target.loop != false) then
		return !bPlaying and (now - (s.lastEstablish or 0)) > ix.director.STALL_GRACE
	end

	if (!bPlaying) then
		return true
	end

	if (s.advanced or !length or length <= 0) then
		return false
	end

	local window = math.min(s.blend or ix.director.DEFAULT_TUNING.blend, length * 0.5)

	return (length - (elapsed or 0)) <= window
end

function ix.director.SeamGains(progress)
	progress = math.Clamp(progress or 0, 0, 1)

	local angle = progress * (math.pi * 0.5)

	return math.cos(angle), math.sin(angle)
end
