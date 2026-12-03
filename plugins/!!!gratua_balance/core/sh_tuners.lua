local PLUGIN = PLUGIN
local BAL = ix.balance

local function IsFinite(value)
	return isnumber(value) and value == value and value != math.huge and value != -math.huge
end

function PLUGIN:RegisterTuner(id, def)
	if (!isstring(id) or id == "" or !istable(def) or !isstring(def.config) or def.config == "") then
		return nil
	end

	def.id = id
	def.kind = def.kind or "number"
	def.domain = def.domain or "economy"
	def.group = def.group or def.domain
	def.moves = def.moves or {}

	if (!BAL.TUNER_KINDS[def.kind] or !BAL.TUNER_DOMAINS[def.domain]) then
		return nil
	end

	if (def.kind == "number") then
		if (!IsFinite(def.default)) then
			return nil
		end

		def.decimals = def.decimals or BAL.DEFAULT_DECIMALS
		def.min = IsFinite(def.min) and def.min or 0
		def.max = IsFinite(def.max) and def.max or math.max(def.min, def.default)
		def.step = def.step or 10 ^ -def.decimals
	elseif (!isbool(def.default)) then
		return nil
	end

	if (!BAL.tuners[id]) then
		BAL.tunerOrder[#BAL.tunerOrder + 1] = id
	end

	BAL.tuners[id] = def
	BAL.MISSING_KEYS[id] = nil

	return def
end

function PLUGIN:AdoptTuner(id, def)
	local stored = istable(ix.config.stored) and ix.config.stored[def.config]

	if (!stored) then
		BAL.MISSING_KEYS[id] = def.config

		return nil
	end

	local options = istable(stored.data) and stored.data or {}
	local data = istable(options.data) and options.data or options

	if (def.default == nil) then
		def.default = stored.default
	end

	def.kind = def.kind or (isbool(def.default) and "bool" or "number")
	def.min = def.min or data.min
	def.max = def.max or data.max
	def.decimals = def.decimals or data.decimals

	if (def.decimals == nil and isnumber(def.default) and math.floor(def.default) == def.default) then
		def.decimals = 0
	end

	def.adopted = true

	return self:RegisterTuner(id, def)
end

function PLUGIN:RegisterNewTuners()
	for _, def in ipairs(BAL.NEW_TUNERS) do
		self:RegisterTuner(def.id, def)
	end
end

function PLUGIN:RegisterAdoptedTuners()
	for _, def in ipairs(BAL.ADOPTED_TUNERS) do
		self:AdoptTuner(def.id, def)
	end
end

function PLUGIN:GetTuner(id)
	return BAL.tuners[id]
end

function PLUGIN:MissingKeyCount()
	local count = 0

	for _ in pairs(BAL.MISSING_KEYS) do
		count = count + 1
	end

	return count
end

function PLUGIN:TunerValue(id)
	local def = BAL.tuners[id]

	if (!def) then
		return nil
	end

	local value = ix.config.Get(def.config, def.default)

	if (def.kind == "bool") then
		return value == true
	end

	return tonumber(value) or def.default
end

function PLUGIN:TunerValues()
	local out = {}

	for _, id in ipairs(BAL.tunerOrder) do
		out[id] = self:TunerValue(id)
	end

	return out
end

function PLUGIN:ValidateTuner(id, value)
	local def = BAL.tuners[id]

	if (!def) then
		return false, "unknown"
	end

	if (def.kind == "bool") then
		if (!isbool(value)) then
			return false, "type"
		end

		return true, value
	end

	value = tonumber(value)

	if (!IsFinite(value)) then
		return false, "type"
	end

	return true, self:SnapValue(math.Clamp(value, def.min, def.max), def.step, def.decimals)
end

function PLUGIN:TunerRegistry()
	local out = {}

	for _, id in ipairs(BAL.tunerOrder) do
		local def = BAL.tuners[id]
		local moves = {}

		for indicatorID, link in pairs(def.moves) do
			moves[indicatorID] = {dir = link.dir or 1, elasticity = link.elasticity or 1}
		end

		out[#out + 1] = {
			id = id,
			config = def.config,
			domain = def.domain,
			group = def.group,
			kind = def.kind,
			min = def.min,
			max = def.max,
			step = def.step,
			decimals = def.decimals,
			format = def.format,
			default = def.default,
			adopted = def.adopted == true,
			moves = moves
		}
	end

	return out
end

function PLUGIN:BandTarget(band, lo, hi)
	local inset = self:BandWidth(lo, hi) * BAL.BAND_TARGET_INSET

	if (band == "high") then
		return hi - inset
	end

	return lo + inset
end

function PLUGIN:SuggestStep(tuner, link, observed, target, current)
	if (!isnumber(observed) or !isnumber(target) or !isnumber(current)) then
		return nil
	end

	if (observed <= 0 or target <= 0 or current == 0) then
		return nil
	end

	local elasticity = math.max(BAL.MIN_ELASTICITY, tonumber(link.elasticity) or 1)
	local direction = (link.dir or 1) < 0 and -1 or 1
	local raw = current * (target / observed) ^ (direction / elasticity)
	local step = tuner.step or (10 ^ -(tuner.decimals or 0))
	local maxStep = math.max(step, math.abs(current) * BAL.MAX_STEP_FRACTION)
	local delta = math.Clamp(raw - current, -maxStep, maxStep)
	local out = self:SnapValue(
		math.Clamp(current + delta, tuner.min or -math.huge, tuner.max or math.huge),
		step,
		tuner.decimals
	)

	if (out == current) then
		return nil
	end

	return out
end

function PLUGIN:EstimateEffect(value, link, current, candidate)
	if (!isnumber(value) or !isnumber(current) or current == 0 or !isnumber(candidate)) then
		return nil
	end

	local elasticity = math.max(BAL.MIN_ELASTICITY, tonumber(link.elasticity) or 1)
	local direction = (link.dir or 1) < 0 and -1 or 1

	if (candidate <= 0) then
		return (direction > 0) and 0 or value
	end

	return value * (candidate / current) ^ (direction * elasticity)
end

function PLUGIN:Advise(results, values)
	local advice = {}

	for _, id in ipairs(BAL.indicatorOrder) do
		local def = BAL.indicators[id]
		local result = results[id]

		if (def.kind == "value" and def.band and result and (result.band == "low" or result.band == "high")) then
			local target = self:BandTarget(result.band, def.band[1], def.band[2])
			local candidates = {}

			for tunerID, tuner in pairs(BAL.tuners) do
				local link = tuner.moves and tuner.moves[id]
				local current = values[tunerID]

				if (link and tuner.kind == "number" and isnumber(current)) then
					local suggested = self:SuggestStep(tuner, link, result.v, target, current)

					if (suggested) then
						local effects = {}

						for otherID, otherLink in pairs(tuner.moves) do
							local other = results[otherID]

							if (otherID != id and other and isnumber(other.v)) then
								effects[#effects + 1] = {
									indicator = otherID,
									from = other.v,
									to = self:EstimateEffect(other.v, otherLink, current, suggested)
								}
							end
						end

						table.sort(effects, function(a, b) return a.indicator < b.indicator end)

						candidates[#candidates + 1] = {
							tuner = tunerID,
							indicator = id,
							band = result.band,
							observed = result.v,
							target = target,
							current = current,
							suggested = suggested,
							rank = (tonumber(link.elasticity) or 1) * math.abs(suggested - current),
							confidence = result.confidence or 0,
							score = result.score or 0,
							effects = effects
						}
					end
				end
			end

			table.sort(candidates, function(a, b)
				if (a.rank == b.rank) then
					return a.tuner < b.tuner
				end

				return a.rank > b.rank
			end)

			for index = 1, math.min(#candidates, BAL.ADVICE_PER_INDICATOR) do
				candidates[index].alternative = index > 1
				advice[#advice + 1] = candidates[index]
			end
		end
	end

	table.sort(advice, function(a, b)
		if (a.score == b.score) then
			if (a.indicator == b.indicator) then
				return a.rank > b.rank
			end

			return a.indicator < b.indicator
		end

		return a.score < b.score
	end)

	while (#advice > BAL.MAX_ADVICE) do
		table.remove(advice)
	end

	return advice
end

function PLUGIN:FlowFactor(exponent, current, candidate, context)
	if (isfunction(exponent)) then
		return exponent(current, candidate, context)
	end

	if (!isnumber(current) or current <= 0 or !isnumber(candidate)) then
		return 1
	end

	if (candidate <= 0) then
		return (exponent > 0) and 0 or 1
	end

	return (candidate / current) ^ exponent
end

function PLUGIN:ProjectSupply(derived, results, tuner, current, candidate, hours, context)
	hours = math.Clamp(math.floor(tonumber(hours) or 24), 1, 72)
	context = context or {}

	local sum = derived.sum
	local windowHours = math.max(derived.hours, 1 / 60)
	local flows = tuner.flows or {}
	local faucet, sink = 0, 0

	for _, source in ipairs(BAL.SOURCES) do
		local fields = BAL.SOURCE_FIELDS[source]

		faucet = faucet + (sum[fields.faucet] / windowHours) * self:FlowFactor(
			flows[fields.faucet] or 0,
			current,
			candidate,
			context
		)
		sink = sink + (sum[fields.sink] / windowHours) * self:FlowFactor(
			flows[fields.sink] or 0,
			current,
			candidate,
			context
		)
	end

	local supply = tonumber(context.supply) or 0
	local series = {supply}

	for _ = 1, hours do
		supply = supply + faucet - sink
		series[#series + 1] = supply
	end

	local summary = {}

	for indicatorID, link in pairs(tuner.moves or {}) do
		local result = results[indicatorID]

		if (result and isnumber(result.v)) then
			summary[indicatorID] = {from = result.v, to = self:EstimateEffect(result.v, link, current, candidate)}
		end
	end

	return {
		tuner = tuner.id,
		current = current,
		candidate = candidate,
		hours = hours,
		faucet = faucet,
		sink = sink,
		series = series,
		summary = summary
	}
end

PLUGIN:RegisterNewTuners()
