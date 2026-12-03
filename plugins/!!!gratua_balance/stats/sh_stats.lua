local PLUGIN = PLUGIN
local BAL = ix.balance

function PLUGIN:Sorted(values)
	local out = {}

	for _, value in ipairs(values) do
		if (isnumber(value) and value == value) then
			out[#out + 1] = value
		end
	end

	table.sort(out)

	return out
end

function PLUGIN:Median(values)
	local sorted = self:Sorted(values)
	local n = #sorted

	if (n == 0) then
		return nil
	end

	if (n % 2 == 1) then
		return sorted[(n + 1) / 2]
	end

	return (sorted[n / 2] + sorted[n / 2 + 1]) / 2
end

function PLUGIN:Percentile(values, fraction)
	local sorted = self:Sorted(values)
	local n = #sorted

	if (n == 0) then
		return nil
	end

	return sorted[math.Clamp(math.ceil(fraction * n), 1, n)]
end

function PLUGIN:MedianWithInterval(values)
	local sorted = self:Sorted(values)
	local n = #sorted

	if (n == 0) then
		return nil
	end

	local value = (n % 2 == 1) and sorted[(n + 1) / 2] or (sorted[n / 2] + sorted[n / 2 + 1]) / 2

	if (n < 3) then
		return value
	end

	local half = BAL.Z95 * math.sqrt(n) / 2
	local lo = math.Clamp(math.floor(n / 2 - half), 1, n)
	local hi = math.Clamp(math.ceil(n / 2 + half) + 1, 1, n)

	return value, {sorted[lo], sorted[hi]}
end

function PLUGIN:MAD(values)
	local median = self:Median(values)

	if (median == nil) then
		return nil
	end

	local deviations = {}

	for _, value in ipairs(values) do
		if (isnumber(value)) then
			deviations[#deviations + 1] = math.abs(value - median)
		end
	end

	return self:Median(deviations), median
end

function PLUGIN:Gini(values)
	local sorted = self:Sorted(values)
	local n = #sorted

	if (n < 2) then
		return 0
	end

	local total, weighted = 0, 0

	for index, value in ipairs(sorted) do
		value = math.max(0, value)
		total = total + value
		weighted = weighted + index * value
	end

	if (total <= 0) then
		return 0
	end

	local raw = (2 * weighted) / (n * total) - (n + 1) / n

	return math.Clamp(raw * n / (n - 1), 0, 1)
end

function PLUGIN:WilsonInterval(successes, trials)
	if (!isnumber(trials) or trials <= 0) then
		return nil
	end

	local p = math.Clamp(successes / trials, 0, 1)
	local z2 = BAL.Z95 * BAL.Z95
	local denom = 1 + z2 / trials
	local centre = (p + z2 / (2 * trials)) / denom
	local margin = (BAL.Z95 / denom) * math.sqrt(p * (1 - p) / trials + z2 / (4 * trials * trials))

	return {math.max(0, centre - margin), math.min(1, centre + margin)}
end

function PLUGIN:CountInterval(count, exposure)
	if (!isnumber(exposure) or exposure <= 0) then
		return nil
	end

	local margin = BAL.Z95 * math.sqrt(math.max(0, count) + 0.5)

	return {math.max(0, count - margin) / exposure, (count + margin) / exposure}
end

function PLUGIN:ProportionOf(part, whole)
	if (!isnumber(whole) or whole <= 0) then
		return nil, nil
	end

	return part / whole, self:WilsonInterval(part, whole)
end

function PLUGIN:RateOf(count, exposure)
	if (!isnumber(exposure) or exposure <= 0) then
		return nil, nil
	end

	return count / exposure, self:CountInterval(count, exposure)
end

function PLUGIN:RatioOf(part, whole)
	if (!isnumber(whole) or whole <= 0) then
		return nil, nil
	end

	return part / whole, self:CountInterval(part, whole)
end

function PLUGIN:Slope(values)
	local n = #values

	if (n < 3) then
		return 0, 0
	end

	local sumX, sumY, sumXY, sumXX = 0, 0, 0, 0

	for index, value in ipairs(values) do
		sumX = sumX + index
		sumY = sumY + value
		sumXY = sumXY + index * value
		sumXX = sumXX + index * index
	end

	local denom = n * sumXX - sumX * sumX

	if (denom == 0) then
		return 0, sumY / n
	end

	return (n * sumXY - sumX * sumY) / denom, sumY / n
end

function PLUGIN:TrendOf(values, points)
	local n = #values

	if (n < 3) then
		return nil
	end

	local window = {}

	for index = math.max(1, n - (points or BAL.TREND_POINTS) + 1), n do
		window[#window + 1] = values[index]
	end

	local slope, mean = self:Slope(window)

	if (math.abs(mean) < 0.000001) then
		return nil
	end

	return (slope * #window) / math.abs(mean)
end

function PLUGIN:TrendWord(trend)
	if (trend == nil or math.abs(trend) < BAL.TREND_DEADZONE) then
		return "flat"
	end

	if (trend > 0) then
		return (trend >= BAL.TREND_STRONG) and "rising" or "up"
	end

	return (trend <= -BAL.TREND_STRONG) and "falling" or "down"
end

function PLUGIN:BandWidth(lo, hi)
	local width = hi - lo

	if (width <= 0) then
		return math.max(math.abs(hi), 1)
	end

	return width
end

function PLUGIN:PlainBand(value, lo, hi)
	if (value < lo) then
		return "low"
	elseif (value > hi) then
		return "high"
	end

	return "ok"
end

function PLUGIN:StickyBand(previous, value, lo, hi)
	local pad = self:BandWidth(lo, hi) * BAL.BAND_HYSTERESIS

	if (previous == "ok") then
		return self:PlainBand(value, lo - pad, hi + pad)
	elseif (previous == "low") then
		return self:PlainBand(value, lo + pad, hi + pad)
	elseif (previous == "high") then
		return self:PlainBand(value, lo - pad, hi - pad)
	end

	return self:PlainBand(value, lo, hi)
end

function PLUGIN:BandOf(value, lo, hi, bounds, previous)
	local band = self:StickyBand(previous, value, lo, hi)

	if (!bounds or band == "ok") then
		return band, false
	end

	if (band == "high" and bounds[1] <= hi) then
		return "ok", true
	end

	if (band == "low" and bounds[2] >= lo) then
		return "ok", true
	end

	return band, false
end

function PLUGIN:ScoreOf(value, lo, hi, bounds)
	local width = self:BandWidth(lo, hi)
	local distance = 0

	if (value < lo) then
		local edge = (bounds and bounds[2]) and math.min(bounds[2], lo) or value
		distance = lo - edge
	elseif (value > hi) then
		local edge = (bounds and bounds[1]) and math.max(bounds[1], hi) or value
		distance = edge - hi
	end

	return math.max(0, 100 * (1 - math.max(0, distance) / width))
end

function PLUGIN:ConfidenceOf(n, minSample)
	if (!minSample or minSample <= 0) then
		return 1
	end

	return math.Clamp((tonumber(n) or 0) / (minSample * BAL.CONFIDENCE_FULL), 0, 1)
end

function PLUGIN:PowerMean(entries, power, floor)
	local sum, weight = 0, 0

	for _, entry in ipairs(entries) do
		local score = math.max(floor or BAL.SCORE_FLOOR, entry.score)
		local w = entry.weight or 1

		sum = sum + w * score ^ power
		weight = weight + w
	end

	if (weight <= 0) then
		return nil, 0
	end

	return (sum / weight) ^ (1 / power), weight
end

function PLUGIN:SnapValue(value, step, decimals)
	if (step and step > 0) then
		value = math.Round(value / step) * step
	end

	local mult = 10 ^ math.max(0, decimals or 0)

	return math.Round(value * mult) / mult
end

function PLUGIN:Downsample(series, points)
	local n = #series
	points = math.max(1, math.floor(points or BAL.SPARK_POINTS))

	if (n <= points) then
		local copy = {}

		for index = 1, n do
			copy[index] = series[index]
		end

		return copy
	end

	local out = {}
	local size = n / points

	for bin = 1, points do
		local from = math.floor((bin - 1) * size) + 1
		local to = math.floor(bin * size)
		local sum, count = 0, 0

		for index = from, math.max(from, to) do
			if (series[index] != nil) then
				sum = sum + series[index]
				count = count + 1
			end
		end

		out[bin] = (count > 0) and (sum / count) or 0
	end

	return out
end

function PLUGIN:Compact(value, decimals)
	local sign = (value < 0) and "-" or ""
	local a = math.abs(value)
	local suffix = ""

	if (a >= 1000000) then
		a = a / 1000000
		suffix = "M"
	elseif (a >= 10000) then
		a = a / 1000
		suffix = "K"
	end

	if (suffix != "") then
		local text = tostring(math.Round(a * 10) / 10):gsub("%.0$", "")

		return sign..text..suffix
	end

	decimals = decimals or ((a < 10) and 2 or (a < 100 and 1 or 0))

	if (decimals <= 0) then
		return sign..string.format("%d", math.floor(a + 0.5))
	end

	local mult = 10 ^ decimals
	local text = tostring(math.floor(a * mult + 0.5) / mult):gsub("%.0$", "")

	return sign..text
end

function PLUGIN:RobustZ(values)
	local mad, median = self:MAD(values)

	if (median == nil) then
		return {}
	end

	local out = {}

	if (mad and mad > 0) then
		for index, value in ipairs(values) do
			out[index] = BAL.MAD_SCALE * (value - median) / mad
		end

		return out
	end

	local sum = 0

	for _, value in ipairs(values) do
		sum = sum + value
	end

	local mean = sum / math.max(1, #values)
	local variance = 0

	for _, value in ipairs(values) do
		variance = variance + (value - mean) ^ 2
	end

	local deviation = math.sqrt(variance / math.max(1, #values))

	for index, value in ipairs(values) do
		out[index] = (deviation > 0) and ((value - mean) / deviation) or 0
	end

	return out
end

function PLUGIN:Outliers(rows, metric, minN, threshold)
	minN = minN or BAL.OUTLIER_MIN_N
	threshold = threshold or BAL.OUTLIER_Z

	local eligible, values = {}, {}

	for _, row in ipairs(rows) do
		if ((row.n or 0) >= minN and isnumber(row[metric])) then
			eligible[#eligible + 1] = row
			values[#values + 1] = row[metric]
		end
	end

	if (#eligible < 3) then
		return {}
	end

	local zs = self:RobustZ(values)
	local out = {}

	for index, row in ipairs(eligible) do
		row.z = zs[index]

		if (math.abs(zs[index]) >= threshold) then
			out[#out + 1] = row
		end
	end

	return out
end

function PLUGIN:Histogram(values, bins)
	local n = #values

	if (n == 0) then
		return nil
	end

	bins = math.max(2, math.floor(bins or BAL.HISTOGRAM_BINS))

	local low, high = math.huge, -math.huge

	for _, value in ipairs(values) do
		low = math.min(low, value)
		high = math.max(high, value)
	end

	if (high - low < 0.000001) then
		high = low + 1
	end

	local span = high - low
	local counts, peak = {}, 0

	for index = 1, bins do
		counts[index] = 0
	end

	for _, value in ipairs(values) do
		local slot = math.min(bins, math.floor((value - low) / span * bins) + 1)

		counts[slot] = counts[slot] + 1
		peak = math.max(peak, counts[slot])
	end

	return {
		bins = counts,
		low = low,
		high = high,
		peak = peak,
		n = n,
		median = self:Median(values),
		mean = self:Percentile(values, 0.5)
	}
end

function PLUGIN:LorenzCurve(values, points)
	local n = #values

	if (n < 2) then
		return nil
	end

	local sorted = self:Sorted(values)
	local total, shift = 0, math.min(0, sorted[1])

	for index = 1, n do
		sorted[index] = sorted[index] - shift
		total = total + sorted[index]
	end

	if (total <= 0) then
		return nil
	end

	points = math.max(2, math.floor(points or BAL.LORENZ_POINTS))

	local out, running, index = {0}, 0, 1

	for step = 1, points - 1 do
		local upto = math.floor(n * step / (points - 1))

		while (index <= upto) do
			running = running + sorted[index]
			index = index + 1
		end

		out[step + 1] = running / total
	end

	return out
end

function PLUGIN:Envelope(series, points)
	local n = #series

	if (n == 0) then
		return nil
	end

	points = math.max(1, math.floor(points or BAL.SPARK_POINTS))

	if (n <= points) then
		return nil
	end

	local low, high = {}, {}
	local size = n / points

	for bin = 1, points do
		local from = math.floor((bin - 1) * size) + 1
		local to = math.max(from, math.floor(bin * size))
		local lo, hi = math.huge, -math.huge

		for index = from, to do
			local value = series[index]

			if (value != nil) then
				lo = math.min(lo, value)
				hi = math.max(hi, value)
			end
		end

		low[bin] = (lo == math.huge) and 0 or lo
		high[bin] = (hi == -math.huge) and 0 or hi
	end

	return {low = low, high = high}
end
