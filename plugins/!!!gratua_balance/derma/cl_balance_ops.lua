local PLUGIN = PLUGIN

ix.balance.ui = ix.balance.ui or {
	series = {},
	pending = {},
	indicatorByID = {},
	tunerByID = {},
	kept = {}
}

ix.balance.ui.kept = ix.balance.ui.kept or {}

ix.balance.ui.PENDING_TIMEOUT = 5
ix.balance.ui.REFRESH_INTERVAL = 2
ix.balance.ui.BAR_H = 64
ix.balance.ui.LIVE_H = 48
ix.balance.ui.RAIL_W = 420
ix.balance.ui.PAD_X = 18
ix.balance.ui.PAD_T = 10
ix.balance.ui.PAD_B = 34
ix.balance.ui.GAP = 12
ix.balance.ui.METER_SEGMENTS = 20
ix.balance.ui.SCORE_GOOD = 80
ix.balance.ui.SCORE_FAIR = 50
ix.balance.ui.SEARCH_W = 250
ix.balance.ui.TITLE_W = 190
ix.balance.ui.LIVE_BLOCK_W = 236
ix.balance.ui.SPARK_LINE_ALPHA = 230
ix.balance.ui.SPARK_BAND_ALPHA = 22
ix.balance.ui.SPARK_OVERLAY_ALPHA = 150
ix.balance.ui.DOT_RADIUS = 5
ix.balance.ui.ROW_H = 46
ix.balance.ui.BAR_ROW_H = 22
ix.balance.ui.HEAD_H = 30
ix.balance.ui.TABLE_ROW_H = 24
ix.balance.ui.CARD_H = 156
ix.balance.ui.CARD_DETAIL_H = 220
ix.balance.ui.CARD_PAD = 14
ix.balance.ui.SPARK_H = 42
ix.balance.ui.SPARK_DETAIL_H = 64
ix.balance.ui.CHIP_H = 26
ix.balance.ui.TUNER_ROW_H = 78
ix.balance.ui.ADVICE_ROW_H = 70
ix.balance.ui.LABEL_FRAC = 0.4
ix.balance.ui.BUTTON_W = 84
ix.balance.ui.BUTTON_H = 34
ix.balance.ui.APPLIED_FLASH = 2
ix.balance.ui.VERDICT_LINES = 3
ix.balance.ui.OVERVIEW_COLUMNS = 3
ix.balance.ui.OVERVIEW_ADVICE = 4
ix.balance.ui.PROJECT_HOURS = 24
ix.balance.ui.FX_ABERRATION = 0.02
ix.balance.ui.FX_VHS = 0.001
ix.balance.ui.FX_GRAIN = 0.075

ix.balance.ui.PLOT_H = 150
ix.balance.ui.PLOT_TALL_H = 210
ix.balance.ui.PLOT_SQUARE_H = 230
ix.balance.ui.GAUGE_H = 150
ix.balance.ui.RADAR_H = 230
ix.balance.ui.BULLET_H = 40
ix.balance.ui.RADAR_AXES = 12

ix.balance.ui.RESERVOIR_FOR = {
	cmbKillTimeBots = "killTimeBots",
	cmbKillTimePlayers = "killTimePlayers",
	cmbDmgToPlayersHr = "hitDamagePlayers",
	cmbFleshToPlayersHr = "hitDamagePlayers",
	cmbAbsorbShare = "hitDamagePlayers",
	cmbDmgToBotsHr = "hitDamageBots",
	cmbBotAbsorbShare = "hitDamageBots",
	cmbHeadshotShare = "hitDamageBots",
	ecoAffordability = "vendorPrices",
	ecoHoursToAfford = "vendorPrices",
	ecoMedianWealth = "vendorPrices",
	questPartyMint = "partySize"
}

ix.balance.ui.RESERVOIR_UNIT = {
	killTimeBots = "s",
	killTimePlayers = "s",
	hitDamagePlayers = "n",
	hitDamageBots = "n",
	partySize = "n",
	vendorPrices = "cr"
}

ix.balance.ui.FLOW_INDICATORS = {
	ecoFaucet = true,
	ecoSink = true,
	ecoSources = true,
	ecoNetFlow = true,
	ecoFaucetSinkRatio = true
}

ix.balance.ui.TABS = {
	{key = "overview", phrase = "balTabOverview"},
	{key = "economy", phrase = "balTabEconomy"},
	{key = "combat", phrase = "balTabCombat"},
	{key = "progression", phrase = "balTabProgression"},
	{key = "advisor", phrase = "balTabAdvisor"},
	{key = "events", phrase = "balTabEvents"}
}

ix.balance.ui.DOMAIN_TABS = {economy = true, combat = true, progression = true}
ix.balance.ui.DOMAIN_PHRASE = {
	economy = "balDomainEconomy",
	combat = "balDomainCombat",
	progression = "balDomainProgression"
}
ix.balance.ui.TREND_ARROW = {rising = "^", up = "^", falling = "v", down = "v", flat = "-"}

ix.balance.ui.STATE = ix.balance.ui.STATE or {
	tab = "overview",
	selection = {},
	problemsOnly = false,
	auto = true
}

function PLUGIN:AppendSeries(id, points)
	local series = ix.balance.ui.series[id] or {}

	for _, value in ipairs(points) do
		series[#series + 1] = value
	end

	while (#series > ix.balance.MINUTE_RING) do
		table.remove(series, 1)
	end

	ix.balance.ui.series[id] = series
end

function PLUGIN:MergeSnapshot(snapshot)
	if (istable(snapshot.series)) then
		ix.balance.ui.series = {}

		for id, points in pairs(snapshot.series) do
			ix.balance.ui.series[id] = points
		end
	elseif (istable(snapshot.append)) then
		for id, points in pairs(snapshot.append) do
			self:AppendSeries(id, points)
		end
	end

	if (istable(snapshot.hours)) then
		ix.balance.ui.hours = snapshot.hours
	end

	local charts = istable(snapshot.charts) and snapshot.charts or {}

	for _, key in ipairs({"heat", "histograms", "stack"}) do
		if (istable(charts[key])) then
			ix.balance.ui.kept[key] = charts[key]
		end

		charts[key] = ix.balance.ui.kept[key]
	end

	snapshot.charts = charts
	snapshot.series = nil
	snapshot.append = nil
	ix.balance.ui.snapshot = snapshot

	return snapshot
end

function PLUGIN:Charts()
	return (ix.balance.ui.snapshot and ix.balance.ui.snapshot.charts) or {}
end

function PLUGIN:SetRegistry(registry)
	ix.balance.ui.registry = registry
	ix.balance.ui.indicatorByID = {}
	ix.balance.ui.tunerByID = {}

	for _, def in ipairs(registry.indicators or {}) do
		ix.balance.ui.indicatorByID[def.id] = def
	end

	for _, def in ipairs(registry.tuners or {}) do
		ix.balance.ui.tunerByID[def.id] = def
	end
end

function PLUGIN:ClientSeries(id)
	return ix.balance.ui.series[id] or {}
end

function PLUGIN:IsPending(id)
	local entry = ix.balance.ui.pending[id]

	if (!entry) then
		return false
	end

	if ((CurTime() - entry.at) > ix.balance.ui.PENDING_TIMEOUT) then
		ix.balance.ui.pending[id] = nil

		return false
	end

	return true
end

function PLUGIN:RequestApply(id, value)
	ix.balance.ui.pending[id] = {value = value, at = CurTime()}

	netstream.Start("ixBalanceApply", id, value)
end

function PLUGIN:RequestReset(id)
	ix.balance.ui.pending[id] = {at = CurTime()}

	netstream.Start("ixBalanceReset", id)
end

function PLUGIN:RequestProjection(id, value, hours)
	netstream.Start("ixBalanceProject", id, value, hours)
end

function PLUGIN:ClearPending(id)
	ix.balance.ui.pending[id] = nil
end

function PLUGIN:CapitaliseWord(text)
	text = tostring(text or "")

	return text:sub(1, 1):upper()..text:sub(2)
end

function PLUGIN:HasPhrase(key)
	local stored = ix.lang and ix.lang.stored

	if (!istable(stored)) then
		return false
	end

	local language = (ix.option and ix.option.Get("language", "english")) or "english"
	local phrases = stored[language] or stored.english

	if (istable(phrases) and phrases[key] != nil) then
		return true
	end

	return istable(stored.english) and stored.english[key] != nil
end

function PLUGIN:GetPhrase(key, ...)
	if (!self:HasPhrase(key)) then
		return nil
	end

	return L(key, ...)
end

function PLUGIN:IndicatorDef(id)
	return ix.balance.ui.indicatorByID[id]
end

function PLUGIN:TunerDef(id)
	return ix.balance.ui.tunerByID[id]
end

function PLUGIN:IndicatorLabel(id)
	return self:GetPhrase("balI"..id) or id
end

function PLUGIN:IndicatorDesc(id)
	return self:GetPhrase("balI"..id.."D")
end

function PLUGIN:TunerLabel(id)
	return self:GetPhrase("balT"..id) or id
end

function PLUGIN:TunerDesc(id)
	return self:GetPhrase("balT"..id.."D")
end

function PLUGIN:SourceLabel(source)
	return self:GetPhrase("balSrc"..self:CapitaliseWord(source)) or source
end

function PLUGIN:UnitLabel(unit)
	if (!unit) then
		return ""
	end

	return self:GetPhrase("balUnit"..self:CapitaliseWord(unit)) or unit
end

function PLUGIN:FormatValue(value, def)
	if (value == nil) then
		return "—"
	end

	local unit = def and def.unit

	if (unit == "frac") then
		return self:Compact(value * 100, 0).."%"
	end

	if (unit == "cr" or unit == "crh" or (def and def.format == "money")) then
		return string.Comma(math.Round(value))
	end

	if (unit == "s" or unit == "h") then
		return self:Compact(value, (value < 10) and 1 or 0)
	end

	if (unit == "n" or unit == "lvl") then
		return tostring(math.Round(value))
	end

	return self:Compact(value)
end

function PLUGIN:Duration(seconds)
	seconds = math.Round(tonumber(seconds) or 0)

	if (seconds >= 86400) then
		return self:Compact(seconds / 86400, 1)..L("gcUnitDay")
	elseif (seconds >= 3600) then
		return self:Compact(seconds / 3600, 1)..L("gcUnitHour")
	elseif (seconds >= 60) then
		return self:Compact(seconds / 60, 1)..L("gcUnitMin")
	end

	return tostring(seconds)..L("gcUnitSec")
end

function PLUGIN:FormatTuner(value, def)
	if (value == nil) then
		return "—"
	end

	if (def.kind == "bool") then
		return L(value and "balOn" or "balOff")
	end

	if (def.format == "mult") then
		return "x"..string.format("%."..tostring(def.decimals or 2).."f", value)
	end

	if (def.format == "money") then
		return string.Comma(math.Round(value))
	end

	if (def.format == "duration") then
		return self:Duration(value)
	end

	local decimals = def.decimals or 0

	if (decimals <= 0) then
		return tostring(math.Round(value))
	end

	return string.format("%."..tostring(decimals).."f", value)
end

function PLUGIN:SpreadText(def, result)
	local bounds = result and result.bounds

	if (!bounds or !bounds[1] or !bounds[2]) then
		return nil
	end

	return L("balSpread", self:FormatValue(bounds[1], def), self:FormatValue(bounds[2], def))
end

function PLUGIN:TrendText(result)
	if (!result or result.trend == nil) then
		return nil
	end

	local word = self:TrendWord(result.trend)

	if (word == "flat") then
		return nil
	end

	local arrow = ix.balance.ui.TREND_ARROW[word] or ""
	local phrase = "balTrend"..self:CapitaliseWord(word)
	local percent = self:Compact(math.abs(result.trend) * 100, 0)

	return arrow.." "..L(phrase, percent)
end

function PLUGIN:BandAccent(result)
	if (!result) then
		return nil
	end

	local band = result.band

	if (band == "ok") then
		return "green"
	elseif (band == "info") then
		return "cyan"
	elseif (band == "nodata") then
		return nil
	end

	return ((result.score or 0) >= ix.balance.ui.SCORE_FAIR) and "amber" or "red"
end

function PLUGIN:ScoreAccent(score)
	if (!score) then
		return nil
	end

	if (score >= ix.balance.ui.SCORE_GOOD) then
		return "green"
	elseif (score >= ix.balance.ui.SCORE_FAIR) then
		return "amber"
	end

	return "red"
end

function PLUGIN:Verdict(def, result)
	if (!def) then
		return ""
	end

	if (!result or result.band == "nodata") then
		if (result and result.need and result.need > 0) then
			return L("balNeedMore", result.need, result.n or 0, (result.n or 0) + result.need)
		end

		return L("balNoData")
	end

	if (def.kind != "value") then
		local count = result.count or 0

		if (count == 0) then
			return self:GetPhrase("balV"..def.id.."Ok") or L("balListEmpty")
		end

		if (self:HasPhrase("balV"..def.id.."High")) then
			return L("balV"..def.id.."High", count)
		end

		return L("balListCount", count)
	end

	local text = self:FormatValue(result.v, def)

	if (result.band == "info" or !def.band) then
		return self:IndicatorDesc(def.id) or text
	end

	local lo, hi = self:FormatValue(def.band[1], def), self:FormatValue(def.band[2], def)

	if (result.noisy) then
		return L("balNoisy", text, lo, hi)
	end

	local key = "balV"..def.id..self:CapitaliseWord(result.band)

	if (self:HasPhrase(key)) then
		return L(key, text, lo, hi)
	end

	return L("balBand", lo, hi)
end

function PLUGIN:BandText(def)
	if (!def or !def.band) then
		return ""
	end

	return L("balBand", self:FormatValue(def.band[1], def), self:FormatValue(def.band[2], def))
end

function PLUGIN:AccentColor(key)
	local GC = ix.gratua

	if (!key) then
		return GC.colors.txFaint
	end

	return GC.Accent(key).main
end

function PLUGIN:PaintDot(x, y, key)
	local GC = ix.gratua
	local color = self:AccentColor(key)

	GC.DrawFilledCircle(x, y, GC.Scale(ix.balance.ui.DOT_RADIUS), GC.WithAlpha(color, 60), 14)
	GC.DrawFilledCircle(x, y, GC.Scale(ix.balance.ui.DOT_RADIUS) * 0.55, color, 14)
end

function PLUGIN:PaintPane(w, h)
	ix.gratua.DrawSurfacePanel(0, 0, w, h, {alpha = 235, shadow = false})
end

function PLUGIN:Pressable(PANEL)
	function PANEL:OnCursorEntered()
		if (!self.disabled) then
			ix.gratua.PlayHover(self)
		end
	end

	function PANEL:OnCursorExited()
		self.armed = nil
	end

	function PANEL:OnMousePressed(code)
		if (code == MOUSE_LEFT and !self.disabled) then
			ix.gratua.PlayPress(self)
			self.armed = true
		end
	end

	function PANEL:OnMouseReleased(code)
		local armed = self.armed
		self.armed = nil

		if (code == MOUSE_LEFT and armed and !self.disabled and self.DoClick) then
			self:DoClick()
		end
	end
end

function PLUGIN:ReservoirFor(id)
	local key = ix.balance.ui.RESERVOIR_FOR[id]

	if (!key) then
		return nil
	end

	return key, self:Charts().histograms and self:Charts().histograms[key] or nil
end

function PLUGIN:ReservoirLabel(key)
	return self:GetPhrase("balChartRes"..self:CapitaliseWord(key)) or key
end

function PLUGIN:ReservoirFormatter(key)
	local unit = ix.balance.ui.RESERVOIR_UNIT[key]

	if (unit == "s") then
		return function(value) return self:Compact(value, 1).."s" end
	end

	if (unit == "cr") then
		return function(value) return string.Comma(math.Round(value)) end
	end

	return function(value) return self:Compact(value, 1) end
end

function PLUGIN:WeaponCloud()
	local snapshot = ix.balance.ui.snapshot
	local indicators = snapshot and snapshot.indicators
	local result = indicators and indicators.cmbWeaponTable
	local rows = result and result.rows

	if (!istable(rows)) then
		return {}
	end

	local out = {}

	for _, row in ipairs(rows) do
		if ((row.n or 0) > 0) then
			out[#out + 1] = {
				x = row.dmgPerHit or 0,
				y = row.killsPer100 or 0,
				size = row.n or 1,
				label = tostring(row.key),
				outlier = row.z != nil and math.abs(row.z) >= ix.balance.OUTLIER_Z
			}
		end
	end

	return out
end
