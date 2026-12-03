local PLUGIN = PLUGIN
local BAL = ix.balance
local BANDS = BAL.BANDS

function PLUGIN:RegisterIndicator(id, def)
	if (!isstring(id) or !istable(def) or !isfunction(def.Compute)) then
		return false
	end

	def.id = id
	def.kind = def.kind or "value"
	def.domain = def.domain or "economy"
	def.weight = def.weight or ((def.kind == "value") and 1 or BAL.LIST_WEIGHT)
	def.minSample = def.minSample or ((def.kind == "value") and 0 or BAL.MIN_POPULATION)

	if (!BAL.indicators[id]) then
		BAL.indicatorOrder[#BAL.indicatorOrder + 1] = id
	end

	BAL.indicators[id] = def

	return def
end

function PLUGIN:GetIndicator(id)
	return BAL.indicators[id]
end

function PLUGIN:IndicatorRegistry()
	local out = {}

	for _, id in ipairs(BAL.indicatorOrder) do
		local def = BAL.indicators[id]

		out[#out + 1] = {
			id = id,
			domain = def.domain,
			kind = def.kind,
			unit = def.unit,
			format = def.format,
			band = def.band,
			minSample = def.minSample,
			moves = def.moves or {},
			spark = def.Spark != nil
		}
	end

	return out
end

function PLUGIN:Evaluate(state, window)
	local derived = self:DeriveWindow(state, window)
	local results = {}

	state.bands = state.bands or {}

	for _, id in ipairs(BAL.indicatorOrder) do
		local def = BAL.indicators[id]
		local value, n, bounds = def.Compute(self, derived, state)

		n = n or 0

		local result = {v = value, n = n, bounds = bounds}
		local spark = state.sparks[id]

		if (spark) then
			result.trend = self:TrendOf(self:RingList(spark, nil, true))
		end

		if (def.kind != "value") then
			local rows = istable(value) and value or {}

			result.v = nil
			result.rows = rows
			result.count = #rows

			if (n < def.minSample) then
				result.band = "nodata"
				result.need = def.minSample - n
			elseif (def.band) then
				local bOver = #rows > def.band[2]

				result.band = bOver and "high" or "ok"
				result.score = bOver and 0 or 100
			else
				result.band = "info"
			end
		elseif (value == nil or value != value or n < def.minSample) then
			result.v = nil
			result.band = "nodata"
			result.need = math.max(0, def.minSample - n)
		elseif (!def.band) then
			result.band = "info"
		else
			local band, bNoisy = self:BandOf(value, def.band[1], def.band[2], bounds, state.bands[id])

			result.band = band
			result.noisy = bNoisy
			result.score = self:ScoreOf(value, def.band[1], def.band[2], bounds)
		end

		if (result.band != "nodata") then
			result.confidence = self:ConfidenceOf(n, def.minSample)
		end

		state.bands[id] = (result.band != "nodata") and result.band or nil
		results[id] = result
	end

	return results, derived
end

function PLUGIN:Rollup(results)
	local byDomain, byDomainWeight = {}, {}

	for _, id in ipairs(BAL.indicatorOrder) do
		local def = BAL.indicators[id]
		local result = results[id]

		if (result and result.score) then
			local list = byDomain[def.domain] or {}

			list[#list + 1] = {
				score = result.score,
				weight = def.weight * math.max(BAL.MIN_CONFIDENCE_WEIGHT, result.confidence or 1)
			}
			byDomain[def.domain] = list
			byDomainWeight[def.domain] = (byDomainWeight[def.domain] or 0) + def.weight
		end
	end

	local out = {}
	local overall = {}

	for _, domain in ipairs(BAL.DOMAINS) do
		local entries = byDomain[domain]

		if (entries and (byDomainWeight[domain] or 0) >= BAL.MIN_ROLLUP_WEIGHT) then
			local score = self:PowerMean(entries, BAL.ROLLUP_POWER)

			if (score) then
				out[domain] = score
				overall[#overall + 1] = {score = score, weight = 1}
			end
		end
	end

	if (#overall > 0) then
		out.overall = self:PowerMean(overall, BAL.ROLLUP_POWER)
	end

	return out
end

function PLUGIN:WeaponRows(state)
	local rows = {}
	local totalHits = 0

	for class, entry in pairs(state.weapons or {}) do
		local hits = entry.n or 0

		if (hits > 0) then
			totalHits = totalHits + hits
			rows[#rows + 1] = {
				key = class,
				n = hits,
				dmgPerHit = (entry.dmg or 0) / hits,
				kills = entry.kills or 0,
				killsPer100 = (entry.kills or 0) * 100 / hits,
				headShare = (entry.head or 0) / hits,
				killTime = ((entry.ktN or 0) > 0) and ((entry.ktSum or 0) / entry.ktN) or nil
			}
		end
	end

	for _, row in ipairs(rows) do
		row.share = (totalHits > 0) and (row.n / totalHits) or 0
	end

	table.sort(rows, function(a, b)
		if (a.n == b.n) then
			return a.key < b.key
		end

		return a.n > b.n
	end)

	return rows
end

local function PerHour(d, field)
	if (d.hours <= 0) then
		return nil
	end

	return d.sum[field] / d.hours
end

local function PerMinutePlayerRate(field)
	return function(plugin, open, sample)
		return (open[field] or 0) * 60 / math.max(1, sample.players or 0)
	end
end

local function Register(id, def)
	PLUGIN:RegisterIndicator(id, def)
end

Register("ecoSupplyOnline", {
	domain = "economy",
	unit = "cr",
	format = "money",
	Compute = function(plugin, d, state)
		return state.supply.online, state.supply.onlineCount or 0
	end,
	Spark = function(plugin, open, sample)
		return sample.supplyOnline or 0
	end
})

Register("ecoSupplyTotal", {
	domain = "economy",
	unit = "cr",
	format = "money",
	minSample = 1,
	Compute = function(plugin, d, state)
		return state.supply.total, state.supply.count or 0
	end,
	Spark = function(plugin, open, sample, state)
		return sample.supplyTotal or state.supply.total or 0
	end
})

Register("ecoFaucet", {
	domain = "economy",
	unit = "crh",
	format = "money",
	minSample = BAL.MIN_EVENTS,
	Compute = function(plugin, d)
		return PerHour(d, "moneyIn"), d.sum.moneyEvents
	end,
	Spark = function(plugin, open)
		return open.moneyIn or 0
	end
})

Register("ecoSink", {
	domain = "economy",
	unit = "crh",
	format = "money",
	minSample = BAL.MIN_EVENTS,
	Compute = function(plugin, d)
		return PerHour(d, "moneyOut"), d.sum.moneyEvents
	end,
	Spark = function(plugin, open)
		return open.moneyOut or 0
	end
})

Register("ecoSources", {
	domain = "economy",
	kind = "table",
	Compute = function(plugin, d)
		local rows = {}

		for _, source in ipairs(BAL.SOURCES) do
			local fields = BAL.SOURCE_FIELDS[source]
			local faucet, sink = d.sum[fields.faucet], d.sum[fields.sink]

			if (faucet > 0 or sink > 0) then
				rows[#rows + 1] = {
					key = source,
					faucet = faucet,
					sink = sink,
					n = faucet + sink
				}
			end
		end

		table.sort(rows, function(a, b)
			if (a.n == b.n) then
				return a.key < b.key
			end

			return a.n > b.n
		end)

		return rows, d.sum.moneyEvents
	end
})

Register("ecoFaucetSinkRatio", {
	domain = "economy",
	unit = "x",
	band = BANDS.ecoFaucetSinkRatio,
	minSample = BAL.MIN_EVENTS,
	moves = {"economyPrice", "economySell", "economyQuestMoney", "economyDialogueMoney", "economyQuestSplitParty"},
	Compute = function(plugin, d)
		local value, bounds = plugin:RatioOf(d.sum.moneyIn, math.max(d.sum.moneyOut, 1))

		return value, d.sum.moneyEvents, bounds
	end,
	Spark = function(plugin, open)
		return (open.moneyIn or 0) - (open.moneyOut or 0)
	end
})

Register("ecoNetFlow", {
	domain = "economy",
	unit = "crh",
	format = "money",
	minSample = BAL.MIN_EVENTS,
	Compute = function(plugin, d)
		if (d.hours <= 0) then
			return nil, 0
		end

		return (d.sum.moneyIn - d.sum.moneyOut) / d.hours, d.sum.moneyEvents
	end,
	Spark = function(plugin, open)
		return (open.moneyIn or 0) - (open.moneyOut or 0)
	end
})

Register("ecoVelocity", {
	domain = "economy",
	unit = "perh",
	band = BANDS.ecoVelocity,
	minSample = BAL.MIN_EVENTS,
	moves = {"economyPrice"},
	Compute = function(plugin, d, state)
		local supply = state.supply.online or 0

		if (d.hours <= 0 or supply <= 0) then
			return nil, 0
		end

		return ((d.sum.moneyIn + d.sum.moneyOut) / 2 / d.hours) / supply, d.sum.moneyEvents
	end
})

Register("ecoGini", {
	domain = "economy",
	unit = "frac",
	band = BANDS.ecoGini,
	minSample = BAL.MIN_CHARS,
	moves = {"economyStartMoney"},
	Compute = function(plugin, d, state)
		return state.supply.gini, state.supply.onlineCount or 0
	end,
	Spark = function(plugin, open, sample)
		return sample.gini or 0
	end
})

Register("ecoMedianWealth", {
	domain = "economy",
	unit = "cr",
	format = "money",
	minSample = BAL.MIN_CHARS,
	Compute = function(plugin, d, state)
		return state.supply.median, state.supply.onlineCount or 0
	end,
	Spark = function(plugin, open, sample)
		return sample.median or 0
	end
})

Register("ecoP90Wealth", {
	domain = "economy",
	unit = "cr",
	format = "money",
	minSample = BAL.MIN_CHARS,
	Compute = function(plugin, d, state)
		return state.supply.p90, state.supply.onlineCount or 0
	end
})

Register("ecoAffordability", {
	domain = "economy",
	unit = "x",
	band = BANDS.ecoAffordability,
	minSample = BAL.MIN_PRICES,
	moves = {"economyPrice", "economyStartMoney"},
	Compute = function(plugin, d, state)
		local price = state.vendors and state.vendors.medianPrice
		local wealth = state.supply.median

		if (!price or !wealth or wealth <= 0) then
			return nil, 0
		end

		return price / wealth, math.min(state.vendors.priceCount or 0, state.supply.onlineCount or 0)
	end
})

Register("ecoIncomePerPlayerHour", {
	domain = "economy",
	unit = "crh",
	format = "money",
	minSample = BAL.MIN_EVENTS,
	moves = {"economySell", "economyQuestMoney"},
	Compute = function(plugin, d)
		if (d.playerHours <= 0) then
			return nil, 0
		end

		return d.sum.moneyIn / d.playerHours, d.sum.moneyEvents
	end
})

Register("ecoHoursToAfford", {
	domain = "economy",
	unit = "h",
	band = BANDS.ecoHoursToAfford,
	minSample = BAL.MIN_EVENTS,
	moves = {"economyPrice", "economySell", "economyQuestMoney"},
	Compute = function(plugin, d, state)
		local price = state.vendors and state.vendors.medianPrice

		if (!price or d.playerHours <= 0) then
			return nil, 0
		end

		local income = d.sum.moneyIn / d.playerHours

		if (income <= 0) then
			return nil, 0
		end

		return price / income, math.min(d.sum.moneyEvents, (state.vendors.priceCount or 0) * BAL.MIN_EVENTS)
	end
})

Register("ecoNegativeBalances", {
	domain = "economy",
	unit = "n",
	band = BANDS.ecoNegativeBalances,
	minSample = 1,
	Compute = function(plugin, d, state)
		return state.supply.negatives, state.supply.count or 0
	end
})

Register("vendZeroPriced", {
	domain = "economy",
	kind = "list",
	band = BANDS.EMPTY,
	moves = {"economyPrice"},
	Compute = function(plugin, d, state)
		return state.vendors and state.vendors.zeroPriced or {}, state.vendors and state.vendors.count or 0
	end
})

Register("vendSellScaleHigh", {
	domain = "economy",
	kind = "list",
	band = BANDS.EMPTY,
	Compute = function(plugin, d, state)
		return state.vendors and state.vendors.sellScaleHigh or {}, state.vendors and state.vendors.count or 0
	end
})

Register("vendInfiniteMoney", {
	domain = "economy",
	kind = "list",
	moves = {"economySell"},
	Compute = function(plugin, d, state)
		return state.vendors and state.vendors.infiniteMoney or {}, state.vendors and state.vendors.count or 0
	end
})

Register("vendSellGeBuy", {
	domain = "economy",
	kind = "list",
	band = BANDS.EMPTY,
	moves = {"economySell", "economyPrice"},
	Compute = function(plugin, d, state)
		return state.vendors and state.vendors.sellGeBuy or {}, state.vendors and state.vendors.count or 0
	end
})

Register("questPartyMint", {
	domain = "economy",
	kind = "list",
	band = BANDS.EMPTY,
	moves = {"economyQuestSplitParty"},
	Compute = function(plugin, d, state)
		return state.quests and state.quests.partyMint or {}, state.quests and state.quests.count or 0
	end
})

Register("ecoItemSupply", {
	domain = "economy",
	kind = "table",
	Compute = function(plugin, d, state)
		return state.items and state.items.rows or {}, state.items and state.items.total or 0
	end
})

Register("crewDepotFill", {
	domain = "economy",
	unit = "frac",
	band = BANDS.crewDepotFill,
	minSample = 1,
	moves = {"crewResourceDropMult", "crewBaseRawMaterialCapacity", "crewBaseMaterialCapacity", "crewBaseHQMaterialCapacity"},
	Compute = function(plugin, d, state)
		return state.crews.depotFill, state.crews.depots or 0
	end,
	Spark = function(plugin, open, sample)
		return sample.depotFill or 0
	end
})

Register("crewDecayShare", {
	domain = "economy",
	unit = "frac",
	band = BANDS.crewDecayShare,
	minSample = 1,
	moves = {"crewDecayRate", "crewDecayInterval"},
	Compute = function(plugin, d)
		local lost = d.sum.depotDecayLost
		local inflow = d.sum.depotRaw + d.sum.depotMat + d.sum.depotHQ + lost
		local value, bounds = plugin:ProportionOf(lost, inflow)

		return value, inflow, bounds
	end
})

Register("crewRefineRate", {
	domain = "economy",
	unit = "perh",
	minSample = 1,
	Compute = function(plugin, d)
		return PerHour(d, "recipesCrafted"), d.sum.recipesCrafted
	end
})

Register("crewDeadCredits", {
	domain = "economy",
	kind = "list",
	Compute = function(plugin, d, state)
		return state.crews.deadCredits or {}, state.crews.count or 0
	end
})

Register("cmbDmgToPlayersHr", {
	domain = "combat",
	unit = "hph",
	minSample = BAL.MIN_HITS,
	moves = {"combatPlayerDamageTaken", "combatBotDamage"},
	Compute = function(plugin, d)
		local value, bounds = plugin:RateOf(d.sum.dmgInPlayers, d.playerHours)

		return value, d.sum.hitsOnPlayers, bounds
	end,
	Spark = PerMinutePlayerRate("dmgInPlayers")
})

Register("cmbFleshToPlayersHr", {
	domain = "combat",
	unit = "hph",
	minSample = BAL.MIN_HITS,
	moves = {"combatPlayerDamageTaken"},
	Compute = function(plugin, d)
		local value, bounds = plugin:RateOf(d.sum.fleshPlayers, d.playerHours)

		return value, d.sum.hitsOnPlayers, bounds
	end,
	Spark = PerMinutePlayerRate("fleshPlayers")
})

Register("cmbAbsorbShare", {
	domain = "combat",
	unit = "frac",
	band = BANDS.cmbAbsorbShare,
	minSample = BAL.MIN_HITS,
	moves = {"shieldMax", "shieldRegen", "shieldRegenDelay"},
	Compute = function(plugin, d)
		local incoming = d.sum.dmgInPlayers

		if (incoming <= 0) then
			return nil, 0
		end

		local absorbed = math.Clamp(incoming - d.sum.fleshPlayers, 0, incoming)
		local value, bounds = plugin:ProportionOf(absorbed, incoming)

		return value, d.sum.hitsOnPlayers, bounds
	end
})

Register("cmbDmgToBotsHr", {
	domain = "combat",
	unit = "hph",
	minSample = BAL.MIN_HITS,
	moves = {"combatDamageToBots"},
	Compute = function(plugin, d)
		local value, bounds = plugin:RateOf(d.sum.dmgInBots, d.playerHours)

		return value, d.sum.hitsOnBots, bounds
	end,
	Spark = PerMinutePlayerRate("dmgInBots")
})

Register("cmbBotAbsorbShare", {
	domain = "combat",
	unit = "frac",
	band = BANDS.cmbBotAbsorbShare,
	minSample = BAL.MIN_HITS,
	moves = {"combatDamageToBots"},
	Compute = function(plugin, d)
		local incoming = d.sum.dmgInBots

		if (incoming <= 0) then
			return nil, 0
		end

		local absorbed = math.Clamp(incoming - d.sum.fleshBots, 0, incoming)
		local value, bounds = plugin:ProportionOf(absorbed, incoming)

		return value, d.sum.hitsOnBots, bounds
	end
})

Register("cmbPlayerDeathsHr", {
	domain = "combat",
	unit = "perh",
	band = BANDS.cmbPlayerDeathsHr,
	minSample = BAL.MIN_PLAYER_MINUTES,
	moves = {"combatPlayerDamageTaken", "combatBotDamage", "DownGibFraction"},
	Compute = function(plugin, d)
		local value, bounds = plugin:RateOf(d.sum.playerDeaths, d.playerHours)

		return value, d.playerMinutes, bounds
	end,
	Spark = PerMinutePlayerRate("playerDeaths")
})

Register("cmbPlayerDownsHr", {
	domain = "combat",
	unit = "perh",
	band = BANDS.cmbPlayerDownsHr,
	minSample = BAL.MIN_PLAYER_MINUTES,
	moves = {"combatBotDamage", "combatPlayerDamageTaken"},
	Compute = function(plugin, d)
		local value, bounds = plugin:RateOf(d.sum.playerDowns, d.playerHours)

		return value, d.playerMinutes, bounds
	end,
	Spark = PerMinutePlayerRate("playerDowns")
})

Register("cmbDownToDeath", {
	domain = "combat",
	unit = "frac",
	band = BANDS.cmbDownToDeath,
	minSample = BAL.MIN_DOWNS,
	moves = {"DownTime", "DownReviveHealth", "combatHealing"},
	Compute = function(plugin, d)
		local value, bounds = plugin:ProportionOf(d.sum.downDeaths, d.sum.playerDowns)

		return value, d.sum.playerDowns, bounds
	end
})

Register("cmbReviveRate", {
	domain = "combat",
	unit = "frac",
	band = BANDS.cmbReviveRate,
	minSample = BAL.MIN_DOWNS,
	moves = {"DownReviveTime", "DownTime"},
	Compute = function(plugin, d)
		local value, bounds = plugin:ProportionOf(d.sum.playerRevives, d.sum.playerDowns)

		return value, d.sum.playerDowns, bounds
	end
})

Register("cmbBotKillsHr", {
	domain = "combat",
	unit = "perh",
	band = BANDS.cmbBotKillsHr,
	minSample = BAL.MIN_PLAYER_MINUTES,
	moves = {"combatDamageToBots", "nbMaxBots"},
	Compute = function(plugin, d)
		local value, bounds = plugin:RateOf(d.sum.botKills, d.playerHours)

		return value, d.playerMinutes, bounds
	end,
	Spark = PerMinutePlayerRate("botKills")
})

Register("cmbKD", {
	domain = "combat",
	unit = "x",
	band = BANDS.cmbKD,
	minSample = BAL.MIN_DEATHS,
	Compute = function(plugin, d)
		local value, bounds = plugin:RatioOf(d.sum.botKills, math.max(d.sum.playerDeaths, 1))

		return value, d.sum.playerDeaths, bounds
	end
})

Register("cmbKillTimeBots", {
	domain = "combat",
	unit = "s",
	band = BANDS.cmbKillTimeBots,
	minSample = BAL.MIN_KILLS,
	moves = {"combatDamageToBots", "combatBotHealth"},
	Compute = function(plugin, d, state)
		local values = plugin:RingList(state.res.killTimeBots, nil, true)
		local value, bounds = plugin:MedianWithInterval(values)

		return value, #values, bounds
	end
})

Register("cmbKillTimePlayers", {
	domain = "combat",
	unit = "s",
	band = BANDS.cmbKillTimePlayers,
	minSample = BAL.MIN_KILLS,
	moves = {"combatPlayerDamageTaken", "combatBotDamage"},
	Compute = function(plugin, d, state)
		local values = plugin:RingList(state.res.killTimePlayers, nil, true)
		local value, bounds = plugin:MedianWithInterval(values)

		return value, #values, bounds
	end
})

Register("cmbHeadshotShare", {
	domain = "combat",
	unit = "frac",
	band = BANDS.cmbHeadshotShare,
	minSample = BAL.MIN_HEAD_HITS,
	Compute = function(plugin, d)
		local hits = d.sum.hitsOnPlayers + d.sum.hitsOnBots
		local value, bounds = plugin:ProportionOf(d.sum.headHitsPlayers + d.sum.headHitsBots, hits)

		return value, hits, bounds
	end
})

Register("cmbSustain", {
	domain = "combat",
	unit = "x",
	band = BANDS.cmbSustain,
	minSample = BAL.MIN_HITS,
	moves = {"combatHealing", "HealingRegenRate", "HealingRegenBoostFactor"},
	Compute = function(plugin, d)
		local value, bounds = plugin:RatioOf(d.sum.healingHP, d.sum.fleshPlayers)

		return value, d.sum.hitsOnPlayers, bounds
	end
})

Register("cmbBotLethality", {
	domain = "combat",
	unit = "perboth",
	band = BANDS.cmbBotLethality,
	minSample = BAL.MIN_BOT_MINUTES,
	moves = {"combatBotDamage", "nbProficiency"},
	Compute = function(plugin, d)
		local value, bounds = plugin:RateOf(d.sum.botCausedDowns + d.sum.botCausedDeaths, d.botHours)

		return value, d.botMinutes, bounds
	end
})

Register("cmbWeaponTable", {
	domain = "combat",
	kind = "table",
	Compute = function(plugin, d, state)
		local rows = plugin:WeaponRows(state)

		plugin:Outliers(rows, "killsPer100", BAL.WEAPON_ROW_MIN_HITS)

		return plugin:TrimRows(rows, BAL.MAX_TABLE_ROWS), #rows
	end
})

Register("cmbWeaponOutliers", {
	domain = "combat",
	kind = "list",
	band = BANDS.EMPTY,
	minSample = BAL.MIN_WEAPONS,
	Compute = function(plugin, d, state)
		local rows = plugin:WeaponRows(state)
		local flagged, seen = {}, {}

		for _, metric in ipairs({"killsPer100", "dmgPerHit"}) do
			for _, row in ipairs(plugin:Outliers(rows, metric, BAL.WEAPON_ROW_MIN_HITS)) do
				if (!seen[row.key]) then
					seen[row.key] = true
					flagged[#flagged + 1] = {
						key = row.key,
						metric = metric,
						z = row.z,
						value = row[metric],
						n = row.n
					}
				end
			end
		end

		table.sort(flagged, function(a, b)
			return math.abs(a.z) > math.abs(b.z)
		end)

		return flagged, #rows
	end
})

Register("cmbBotClassTable", {
	domain = "combat",
	kind = "table",
	Compute = function(plugin, d, state)
		local rows = {}

		for key, entry in pairs(state.bots or {}) do
			local minutes = entry.n or 0

			if (minutes > 0) then
				rows[#rows + 1] = {
					key = key,
					n = minutes,
					dmgPerMin = (entry.dmgDealt or 0) / minutes,
					downs = entry.downs or 0,
					deaths = entry.deaths or 0,
					killed = entry.killed or 0
				}
			end
		end

		table.sort(rows, function(a, b)
			if (a.n == b.n) then
				return a.key < b.key
			end

			return a.n > b.n
		end)

		return plugin:TrimRows(rows, BAL.MAX_TABLE_ROWS), #rows
	end
})

Register("cmbUntunedWeapons", {
	domain = "combat",
	kind = "list",
	band = BANDS.EMPTY,
	Compute = function(plugin, d, state)
		return state.untunedWeapons or {}, state.weaponCount or 0
	end
})

Register("cmbMeleeShare", {
	domain = "combat",
	unit = "frac",
	minSample = BAL.MIN_HEAD_HITS,
	Compute = function(plugin, d)
		local hits = d.sum.hitsOnPlayers + d.sum.hitsOnBots
		local value, bounds = plugin:ProportionOf(d.sum.meleeHits, hits)

		return value, hits, bounds
	end
})

Register("prgCrewXPHr", {
	domain = "progression",
	unit = "xph",
	minSample = BAL.MIN_XP_BUCKETS,
	moves = {"progressionCrewXP", "crewXPQuestMult"},
	Compute = function(plugin, d)
		return PerHour(d, "crewXPGained"), d.minutes
	end,
	Spark = function(plugin, open)
		return open.crewXPGained or 0
	end
})

Register("prgTimeToNextLevel", {
	domain = "progression",
	unit = "h",
	band = BANDS.prgTimeToNextLevel,
	minSample = 1,
	moves = {"crewXPBase", "crewXPScaling", "crewXPQuestMult", "progressionCrewXP"},
	Compute = function(plugin, d, state)
		local rate = PerHour(d, "crewXPGained")
		local active = state.crews.active or 0

		if (!rate or rate <= 0 or active <= 0) then
			return nil, 0
		end

		local remaining = plugin:Median(state.crews.toNext or {})

		if (!remaining) then
			return nil, 0
		end

		return remaining / (rate / active), active
	end
})

Register("prgLevelSpread", {
	domain = "progression",
	unit = "lvl",
	band = BANDS.prgLevelSpread,
	minSample = BAL.MIN_CREWS,
	moves = {"crewXPScaling"},
	Compute = function(plugin, d, state)
		local levels = state.crews.levels or {}

		if (#levels == 0) then
			return nil, 0
		end

		local lo, hi = math.huge, -math.huge

		for _, level in ipairs(levels) do
			lo = math.min(lo, level)
			hi = math.max(hi, level)
		end

		return hi - lo, #levels
	end
})

Register("prgQuestCompletionsHr", {
	domain = "progression",
	unit = "perh",
	minSample = 1,
	Compute = function(plugin, d)
		if (d.playerHours <= 0) then
			return nil, 0
		end

		return d.sum.questsCompleted / d.playerHours, d.sum.questsCompleted
	end,
	Spark = PerMinutePlayerRate("questsCompleted")
})

Register("prgUnspentTraitPoints", {
	domain = "progression",
	unit = "n",
	Compute = function(plugin, d, state)
		return state.crews.traitPoints, state.crews.characters or 0
	end
})
