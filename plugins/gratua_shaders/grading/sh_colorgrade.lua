ix.colorgrade = ix.colorgrade or {}

ix.colorgrade.VERSION = 1
ix.colorgrade.MAX_CURVE_POINTS = 12
ix.colorgrade.MAX_NAME_LENGTH = 128
ix.colorgrade.MAX_TITLE_LENGTH = 256
ix.colorgrade.MAX_CUBE_BYTES = 4194304
ix.colorgrade.MAX_LUT_SIZE = 33
ix.colorgrade.MAX_LUT_VALUES = 107811
ix.colorgrade.LUT_OUTPUT_LIMIT = 16
ix.colorgrade.DEFAULT_CUBE_SIZE = 17
ix.colorgrade.MAX_NUMBER_TOKEN_BYTES = 64
ix.colorgrade.TRANSPORT = {
	CHUNK_BYTES = 16384,
	MAX_DOCUMENT_BYTES = 4194304,
	MAX_CHUNKS = 256,
	MAX_TOKEN_LENGTH = 96,
	MAX_MAP_LENGTH = 128,
	MAX_JSON_DEPTH = 8,
	MAX_JSON_ITEMS = 120000,
	TRANSFER_TIMEOUT = 30,
	SYNC_DELAY = 1,
	TICK_INTERVAL = 0.05
}
ix.colorgrade.CURVE_CHANNELS = {"master", "red", "green", "blue"}
ix.colorgrade.PIPELINE = {
	lumaR = 0.2126,
	lumaG = 0.7152,
	lumaB = 0.0722,
	temperatureScale = 0.35,
	tintRedBlueScale = 0.15,
	tintGreenScale = -0.3,
	contrastScale = 50,
	toneScale = 0.25,
	endpointScale = 0.15,
	primaryCeiling = 16,
	wheelColorScale = 0.25,
	wheelLumScale = 0.2,
	wheelBalanceScale = 0.25,
	wheelWidthBase = 0.05,
	wheelWidthScale = 0.45,
	mixerChromaScale = 4,
	mixerLumScale = 0.25,
	dehazeBlackScale = 0.12,
	dehazeVeilScale = 0.15,
	dehazeVeilValue = 0.7,
	dehazeSaturationScale = 0.15,
	fadeScale = 0.22,
	fadeLift = 0.11
}
ix.colorgrade.GROUPS = {
	{key = "basic", label = "gradeGroupBasic"},
	{key = "primaries", label = "gradeGroupPrimaries"},
	{key = "wheels", label = "gradeGroupWheels"},
	{key = "curves", label = "gradeGroupCurves"},
	{key = "mixer", label = "gradeGroupMixer"},
	{key = "finishing", label = "gradeGroupFinishing"},
	{key = "lut", label = "gradeGroupLUT"}
}
ix.colorgrade.MIXER_BANDS = {
	{key = "red", label = "gradeMixerRed", center = 0},
	{key = "orange", label = "gradeMixerOrange", center = 30},
	{key = "yellow", label = "gradeMixerYellow", center = 60},
	{key = "green", label = "gradeMixerGreen", center = 120},
	{key = "aqua", label = "gradeMixerAqua", center = 180},
	{key = "blue", label = "gradeMixerBlue", center = 240},
	{key = "purple", label = "gradeMixerPurple", center = 275},
	{key = "magenta", label = "gradeMixerMagenta", center = 315}
}
ix.colorgrade.SPATIAL_PARAMETERS = {
	clarity = true,
	sharpen = true,
	vignette = true,
	vignetteMidpoint = true,
	vignetteFeather = true,
	grain = true,
	grainSize = true
}
ix.colorgrade.PARAMETERS = {}
ix.colorgrade.PARAMETER_BY_KEY = {}

local parameterRows = {
	{"basic", "temperature", 0, -100, 100, 0},
	{"basic", "tint", 0, -100, 100, 0},
	{"basic", "exposure", 0, -6, 6, 2},
	{"basic", "contrast", 0, -100, 100, 0},
	{"basic", "pivot", 0.5, 0.05, 0.95, 2},
	{"basic", "highlights", 0, -100, 100, 0},
	{"basic", "shadows", 0, -100, 100, 0},
	{"basic", "whites", 0, -100, 100, 0},
	{"basic", "blacks", 0, -100, 100, 0},
	{"basic", "saturation", 0, -100, 100, 0},
	{"basic", "vibrance", 0, -100, 100, 0},
	{"basic", "hue", 0, -180, 180, 1},
	{"primaries", "liftR", 0, -1, 1, 3},
	{"primaries", "liftG", 0, -1, 1, 3},
	{"primaries", "liftB", 0, -1, 1, 3},
	{"primaries", "liftY", 0, -1, 1, 3},
	{"primaries", "gammaR", 1, 0.1, 4, 3},
	{"primaries", "gammaG", 1, 0.1, 4, 3},
	{"primaries", "gammaB", 1, 0.1, 4, 3},
	{"primaries", "gammaY", 1, 0.1, 4, 3},
	{"primaries", "gainR", 1, 0, 4, 3},
	{"primaries", "gainG", 1, 0, 4, 3},
	{"primaries", "gainB", 1, 0, 4, 3},
	{"primaries", "gainY", 1, 0, 4, 3},
	{"primaries", "offsetR", 0, -1, 1, 3},
	{"primaries", "offsetG", 0, -1, 1, 3},
	{"primaries", "offsetB", 0, -1, 1, 3},
	{"primaries", "offsetY", 0, -1, 1, 3},
	{"wheels", "shadowHue", 0, 0, 360, 1},
	{"wheels", "shadowSat", 0, 0, 100, 1},
	{"wheels", "shadowLum", 0, -100, 100, 1},
	{"wheels", "midHue", 0, 0, 360, 1},
	{"wheels", "midSat", 0, 0, 100, 1},
	{"wheels", "midLum", 0, -100, 100, 1},
	{"wheels", "highHue", 0, 0, 360, 1},
	{"wheels", "highSat", 0, 0, 100, 1},
	{"wheels", "highLum", 0, -100, 100, 1},
	{"wheels", "balance", 0, -100, 100, 1},
	{"wheels", "blending", 50, 0, 100, 1},
	{"finishing", "dehaze", 0, -100, 100, 1},
	{"finishing", "clarity", 0, -100, 100, 1},
	{"finishing", "sharpen", 0, 0, 100, 1},
	{"finishing", "vignette", 0, -100, 100, 1},
	{"finishing", "vignetteMidpoint", 0.6, 0.1, 1, 2},
	{"finishing", "vignetteFeather", 0.5, 0.05, 1, 2},
	{"finishing", "grain", 0, 0, 100, 1},
	{"finishing", "grainSize", 1, 0.5, 4, 2},
	{"finishing", "fade", 0, 0, 100, 1},
	{"finishing", "strength", 100, 0, 100, 1},
	{"finishing", "lutStrength", 100, 0, 100, 1}
}

for index, row in ipairs(parameterRows) do
	local key = row[2]
	local parameter = {
		key = key,
		label = "grade"..key:sub(1, 1):upper()..key:sub(2),
		group = row[1],
		default = row[3],
		min = row[4],
		max = row[5],
		decimals = row[6]
	}
	ix.colorgrade.PARAMETERS[index] = parameter
	ix.colorgrade.PARAMETER_BY_KEY[key] = parameter
end

local DOCUMENT_KEYS = {
	version = true,
	enabled = true,
	name = true,
	params = true,
	curves = true,
	mixer = true,
	lut = true
}
local CURVE_KEYS = {
	master = true,
	red = true,
	green = true,
	blue = true
}
local MIXER_KEYS = {hue = true, saturation = true, luminance = true}
local LUT_KEYS = {
	title = true,
	size = true,
	domainMin = true,
	domainMax = true,
	values = true
}
local MIXER_FIELDS = {"hue", "saturation", "luminance"}

local function HasKeys(raw, allowed, limit)
	if (type(raw) != "table" or getmetatable(raw) != nil) then return false end

	local count = 0

	for key in next, raw do
		count = count + 1

		if (count > limit) then return false end

		if (type(key) != "string" or !allowed[key]) then return false end
	end

	return true
end

local function ArrayCount(raw, limit)
	if (type(raw) != "table" or getmetatable(raw) != nil) then return nil end

	local count, highest = 0, 0

	for key in next, raw do
		count = count + 1

		if (count > limit) then return nil end

		if (type(key) != "number" or key < 1 or key > limit or key % 1 != 0) then
			return nil
		end

		highest = math.max(highest, key)
	end

	if (highest != count) then return nil end

	return count
end

local function BoundedNumber(value, minimum, maximum)
	return ix.colorgrade.IsFinite(value) and value >= minimum and value <= maximum
end

local function ValidText(value, limit)
	return type(value) == "string" and #value <= limit and !value:find("[%z\1-\31\127]")
end

function ix.colorgrade.IsFinite(value)
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

function ix.colorgrade.IsValidName(value)
	return ValidText(value, ix.colorgrade.MAX_NAME_LENGTH)
end

function ix.colorgrade.Clamp(value, minimum, maximum)
	return math.min(math.max(value, minimum), maximum)
end

function ix.colorgrade.IsInteger(value, minimum, maximum)
	return ix.colorgrade.IsFinite(value) and value >= minimum and value <= maximum
		and value == math.floor(value)
end

function ix.colorgrade.IsToken(value)
	return type(value) == "string" and #value > 0 and #value <= ix.colorgrade.TRANSPORT.MAX_TOKEN_LENGTH
		and !value:find("[^%w:%._%-]")
end

function ix.colorgrade.IsBoundedJSON(text)
	local limits = ix.colorgrade.TRANSPORT

	if (type(text) != "string" or #text == 0 or #text > limits.MAX_DOCUMENT_BYTES) then return false end

	local depth, items = 0, 0
	local quoted, escaped = false, false

	for index = 1, #text do
		local character = text:byte(index)

		if (quoted) then
			if (escaped) then
				escaped = false
			elseif (character == 92) then
				escaped = true
			elseif (character == 34) then
				quoted = false
			end
		elseif (character == 34) then
			quoted = true
		elseif (character == 123 or character == 91) then
			depth = depth + 1
			items = items + 1

			if (depth > limits.MAX_JSON_DEPTH or items > limits.MAX_JSON_ITEMS) then return false end
		elseif (character == 125 or character == 93) then
			depth = depth - 1

			if (depth < 0) then return false end
		elseif (character == 44) then
			items = items + 1

			if (items > limits.MAX_JSON_ITEMS) then return false end
		end
	end

	return depth == 0 and !quoted
end

function ix.colorgrade.DecodeDocument(text)
	if (!ix.colorgrade.IsBoundedJSON(text)) then return nil, "gradeInvalidDocument" end

	local success, raw = pcall(util.JSONToTable, text, true)

	if (!success or type(raw) != "table") then return nil, "gradeInvalidDocument" end

	return ix.meta.colorgrade:New(raw)
end

function ix.colorgrade.ValidateCurve(points)
	local count = ArrayCount(points, ix.colorgrade.MAX_CURVE_POINTS)

	if (!count or count < 2) then return nil, "gradeInvalidCurve" end

	local result = {}
	local previous = -1

	for index = 1, count do
		local point = points[index]

		if (ArrayCount(point, 2) != 2) then return nil, "gradeInvalidCurve" end

		local x, y = point[1], point[2]

		if (!BoundedNumber(x, 0, 1) or !BoundedNumber(y, 0, 1) or x <= previous) then
			return nil, "gradeInvalidCurve"
		end

		result[index] = {x, y}
		previous = x
	end

	if (result[1][1] != 0 or result[count][1] != 1) then return nil, "gradeInvalidCurve" end

	return result
end

function ix.colorgrade.SampleCurve(points, value)
	if (!ix.colorgrade.IsFinite(value)) then return 0 end

	value = ix.colorgrade.Clamp(value, 0, 1)

	if (type(points) != "table" or getmetatable(points) != nil) then return value end

	local count = #points

	if (count < 2 or count > ix.colorgrade.MAX_CURVE_POINTS) then return value end

	for index = 2, count do
		local first, second = points[index - 1], points[index]

		if (type(first) != "table" or type(second) != "table") then return value end

		if (!BoundedNumber(first[1], 0, 1) or !BoundedNumber(first[2], 0, 1)
			or !BoundedNumber(second[1], 0, 1) or !BoundedNumber(second[2], 0, 1)
			or second[1] <= first[1]) then
			return value
		end

		if (value <= second[1]) then
			local fraction = ix.colorgrade.Clamp((value - first[1]) / (second[1] - first[1]), 0, 1)

			return first[2] + (second[2] - first[2]) * fraction
		end
	end

	return points[count][2]
end

function ix.colorgrade.ValidateMixer(values, base)
	if (!HasKeys(values, MIXER_KEYS, #MIXER_FIELDS)) then return nil, "gradeInvalidMixer" end

	local result = {}

	for _, key in ipairs(MIXER_FIELDS) do
		local value = values[key]
		local limit = key == "hue" and 180 or 100

		if (value == nil) then
			value = base and base[key] or 0
		end

		if (!BoundedNumber(value, -limit, limit)) then return nil, "gradeInvalidMixer" end

		result[key] = value
	end

	return result
end

function ix.colorgrade.ValidateLUT(raw)
	if (!HasKeys(raw, LUT_KEYS, 5)) then return nil, "gradeInvalidLUT" end

	local size = raw.size

	if (!BoundedNumber(size, 2, ix.colorgrade.MAX_LUT_SIZE) or size % 1 != 0) then
		return nil, "gradeInvalidLUT"
	end

	local title = raw.title

	if (title == nil) then
		title = ""
	end
	if (!ValidText(title, ix.colorgrade.MAX_TITLE_LENGTH)) then return nil, "gradeInvalidLUT" end

	if (ArrayCount(raw.domainMin, 3) != 3 or ArrayCount(raw.domainMax, 3) != 3) then
		return nil, "gradeInvalidLUT"
	end

	local minimum, maximum = {}, {}

	for channel = 1, 3 do
		local low, high = raw.domainMin[channel], raw.domainMax[channel]

		if (!ix.colorgrade.IsFinite(low) or !ix.colorgrade.IsFinite(high)) then
			return nil, "gradeInvalidLUT"
		end

		if (high <= low or !ix.colorgrade.IsFinite(high - low)) then return nil, "gradeInvalidLUT" end

		minimum[channel], maximum[channel] = low, high
	end

	local expected = size * size * size * 3

	if (ArrayCount(raw.values, ix.colorgrade.MAX_LUT_VALUES) != expected) then
		return nil, "gradeInvalidLUT"
	end

	local values = {}

	for index = 1, expected do
		local value = raw.values[index]
		local limit = ix.colorgrade.LUT_OUTPUT_LIMIT

		if (!BoundedNumber(value, -limit, limit)) then return nil, "gradeInvalidLUT" end

		values[index] = value
	end

	return {
		title = title,
		size = size,
		domainMin = minimum,
		domainMax = maximum,
		values = values
	}
end

function ix.colorgrade.Validate(raw)
	if (raw == nil) then
		raw = {}
	end

	if (!HasKeys(raw, DOCUMENT_KEYS, 7)) then return nil, "gradeInvalidDocument" end

	if (raw.version != nil and raw.version != ix.colorgrade.VERSION) then
		return nil, "gradeInvalidDocument"
	end

	if (raw.enabled != nil and type(raw.enabled) != "boolean") then
		return nil, "gradeInvalidDocument"
	end

	local name = raw.name

	if (name == nil) then
		name = ""
	end
	if (!ix.colorgrade.IsValidName(name)) then return nil, "gradeInvalidDocument" end

	local rawParams = raw.params

	if (rawParams == nil) then
		rawParams = {}
	end
	if (!HasKeys(rawParams, ix.colorgrade.PARAMETER_BY_KEY, #ix.colorgrade.PARAMETERS)) then
		return nil, "gradeInvalidParameter"
	end

	local params = {}

	for _, parameter in ipairs(ix.colorgrade.PARAMETERS) do
		local value = rawParams[parameter.key]

		if (value == nil) then
			value = parameter.default
		end
		if (!BoundedNumber(value, parameter.min, parameter.max)) then return nil, "gradeInvalidParameter" end

		params[parameter.key] = value
	end

	local rawCurves = raw.curves

	if (rawCurves == nil) then
		rawCurves = {}
	end
	if (!HasKeys(rawCurves, CURVE_KEYS, #ix.colorgrade.CURVE_CHANNELS)) then
		return nil, "gradeInvalidCurve"
	end

	local curves = {}

	for _, channel in ipairs(ix.colorgrade.CURVE_CHANNELS) do
		local points = rawCurves[channel]

		if (points == nil) then
			points = {{0, 0}, {1, 1}}
		end

		local validated, reason = ix.colorgrade.ValidateCurve(points)

		if (!validated) then return nil, reason end

		curves[channel] = validated
	end

	local rawMixer = raw.mixer

	if (rawMixer != nil and ArrayCount(rawMixer, #ix.colorgrade.MIXER_BANDS) != #ix.colorgrade.MIXER_BANDS) then
		return nil, "gradeInvalidMixer"
	end

	local mixer = {}

	for index = 1, #ix.colorgrade.MIXER_BANDS do
		local values

		if (rawMixer != nil) then
			values = rawMixer[index]
		end
		if (values == nil) then
			values = {}
		end

		local validated, reason = ix.colorgrade.ValidateMixer(values)

		if (!validated) then return nil, reason end

		mixer[index] = validated
	end

	local lut

	if (raw.lut != nil) then
		local reason
		lut, reason = ix.colorgrade.ValidateLUT(raw.lut)

		if (!lut) then return nil, reason end
	end

	return {
		version = ix.colorgrade.VERSION,
		enabled = raw.enabled == true,
		name = name,
		params = params,
		curves = curves,
		mixer = mixer,
		lut = lut
	}
end

local function Luma(red, green, blue)
	local pipeline = ix.colorgrade.PIPELINE

	return red * pipeline.lumaR + green * pipeline.lumaG + blue * pipeline.lumaB
end

local function HueRGB(hue)
	local sector = (hue % 360) / 60
	local secondary = 1 - math.abs(sector % 2 - 1)

	if (sector < 1) then return 1, secondary, 0 end
	if (sector < 2) then return secondary, 1, 0 end
	if (sector < 3) then return 0, 1, secondary end
	if (sector < 4) then return 0, secondary, 1 end
	if (sector < 5) then return secondary, 0, 1 end

	return 1, 0, secondary
end

local function Smoothstep(low, high, value)
	local fraction = ix.colorgrade.Clamp((value - low) / (high - low), 0, 1)

	return fraction * fraction * (3 - 2 * fraction)
end

local function Primary(value, lift, gamma, gain, offset)
	if (lift == 0 and gamma == 1 and gain == 1 and offset == 0) then return value end

	local base = ix.colorgrade.Clamp(value + lift * (1 - value), 0, ix.colorgrade.PIPELINE.primaryCeiling)

	return base ^ (1 / gamma) * gain + offset
end

function ix.colorgrade.RGBToHSL(red, green, blue)
	local high, low = math.max(red, green, blue), math.min(red, green, blue)
	local difference = high - low
	local lightness = (high + low) * 0.5

	if (difference == 0 or lightness <= 0 or lightness >= 1) then return 0, 0, lightness end

	local saturation = ix.colorgrade.Clamp(difference / (1 - math.abs(2 * lightness - 1)), 0, 1)
	local hue

	if (high == red) then
		hue = ((green - blue) / difference) % 6
	elseif (high == green) then
		hue = (blue - red) / difference + 2
	else
		hue = (red - green) / difference + 4
	end

	return hue * 60, saturation, lightness
end

function ix.colorgrade.HSLToRGB(hue, saturation, lightness)
	local red, green, blue = HueRGB(hue)
	local chroma = (1 - math.abs(2 * lightness - 1)) * saturation
	local minimum = lightness - chroma * 0.5

	return red * chroma + minimum, green * chroma + minimum, blue * chroma + minimum
end

function ix.colorgrade.WheelRGB(hue, saturation)
	if (!ix.colorgrade.IsFinite(hue) or !ix.colorgrade.IsFinite(saturation)) then return 0, 0, 0 end

	local red, green, blue = HueRGB(hue)
	local luminance = Luma(red, green, blue)
	local amount = ix.colorgrade.Clamp(saturation, 0, 100) / 100

	return (red - luminance) * amount, (green - luminance) * amount, (blue - luminance) * amount
end

function ix.colorgrade.WheelWeights(luminance, balance, blending)
	local pipeline = ix.colorgrade.PIPELINE
	local center = 0.5 + balance / 100 * pipeline.wheelBalanceScale
	local width = pipeline.wheelWidthBase + blending / 100 * pipeline.wheelWidthScale
	local high = Smoothstep(center - width, center + width, luminance)
	local shadow = 1 - high
	local mid = 4 * shadow * high
	local total = 1 + mid

	return shadow / total, mid / total, high / total
end

function ix.colorgrade.SampleMixer(mixer, hue)
	hue = hue % 360

	local bands = ix.colorgrade.MIXER_BANDS
	local firstIndex = #bands
	local secondIndex = 1
	local firstHue = bands[firstIndex].center
	local secondHue = 360

	for index = 1, #bands - 1 do
		if (hue >= bands[index].center and hue < bands[index + 1].center) then
			firstIndex, secondIndex = index, index + 1
			firstHue, secondHue = bands[index].center, bands[index + 1].center

			break
		end
	end

	local fraction = (hue - firstHue) / (secondHue - firstHue)
	local first, second = mixer[firstIndex], mixer[secondIndex]

	return first.hue + (second.hue - first.hue) * fraction,
		first.saturation + (second.saturation - first.saturation) * fraction,
		first.luminance + (second.luminance - first.luminance) * fraction
end

function ix.colorgrade.Transform(red, green, blue, params, curves, mixer, lut)
	if (!ix.colorgrade.IsFinite(red) or !ix.colorgrade.IsFinite(green) or !ix.colorgrade.IsFinite(blue)) then
		return 0, 0, 0
	end

	local clamp = ix.colorgrade.Clamp
	local pipeline = ix.colorgrade.PIPELINE
	local originalR, originalG, originalB = clamp(red, 0, 1), clamp(green, 0, 1), clamp(blue, 0, 1)
	local strength = params.strength / 100

	if (strength == 0) then return originalR, originalG, originalB end

	red, green, blue = originalR, originalG, originalB

	local temperature, tint = params.temperature / 100, params.tint / 100
	local exposure = 2 ^ params.exposure
	red = red * exposure * 2 ^ (temperature * pipeline.temperatureScale + tint * pipeline.tintRedBlueScale)
	green = green * exposure * 2 ^ (tint * pipeline.tintGreenScale)
	blue = blue * exposure * 2 ^ (-temperature * pipeline.temperatureScale + tint * pipeline.tintRedBlueScale)

	if (params.contrast != 0) then
		local slope = 2 ^ (params.contrast / pipeline.contrastScale)
		local pivot = params.pivot
		red = (red - pivot) * slope + pivot
		green = (green - pivot) * slope + pivot
		blue = (blue - pivot) * slope + pivot
	end

	if (params.shadows != 0 or params.highlights != 0 or params.blacks != 0 or params.whites != 0) then
		local luminance = clamp(Luma(red, green, blue), 0, 1)
		local shadows, highlights = (1 - luminance) ^ 2, luminance ^ 2
		local tone = pipeline.toneScale * (params.shadows * shadows + params.highlights * highlights) / 100
		tone = tone + pipeline.endpointScale * (params.blacks * shadows ^ 2 + params.whites * highlights ^ 2) / 100
		red, green, blue = red + tone, green + tone, blue + tone
	end

	red = Primary(
		red,
		params.liftR + params.liftY,
		params.gammaR * params.gammaY,
		params.gainR * params.gainY,
		params.offsetR + params.offsetY
	)
	green = Primary(
		green,
		params.liftG + params.liftY,
		params.gammaG * params.gammaY,
		params.gainG * params.gainY,
		params.offsetG + params.offsetY
	)
	blue = Primary(
		blue,
		params.liftB + params.liftY,
		params.gammaB * params.gammaY,
		params.gainB * params.gainY,
		params.offsetB + params.offsetY
	)
	red, green, blue = clamp(red, 0, 1), clamp(green, 0, 1), clamp(blue, 0, 1)

	if (params.shadowSat != 0 or params.midSat != 0 or params.highSat != 0
		or params.shadowLum != 0 or params.midLum != 0 or params.highLum != 0) then
		local shadow, mid, high = ix.colorgrade.WheelWeights(Luma(red, green, blue), params.balance, params.blending)
		local shadowR, shadowG, shadowB = ix.colorgrade.WheelRGB(params.shadowHue, params.shadowSat)
		local midR, midG, midB = ix.colorgrade.WheelRGB(params.midHue, params.midSat)
		local highR, highG, highB = ix.colorgrade.WheelRGB(params.highHue, params.highSat)
		local luminance = (params.shadowLum * shadow + params.midLum * mid + params.highLum * high)
			/ 100 * pipeline.wheelLumScale
		red = red + (shadowR * shadow + midR * mid + highR * high) * pipeline.wheelColorScale + luminance
		green = green + (shadowG * shadow + midG * mid + highG * high) * pipeline.wheelColorScale + luminance
		blue = blue + (shadowB * shadow + midB * mid + highB * high) * pipeline.wheelColorScale + luminance
	end

	red = ix.colorgrade.SampleCurve(curves.red, ix.colorgrade.SampleCurve(curves.master, red))
	green = ix.colorgrade.SampleCurve(curves.green, ix.colorgrade.SampleCurve(curves.master, green))
	blue = ix.colorgrade.SampleCurve(curves.blue, ix.colorgrade.SampleCurve(curves.master, blue))

	local mixerActive = params.hue != 0 or params.saturation != 0 or params.vibrance != 0

	for index = 1, #ix.colorgrade.MIXER_BANDS do
		local band = mixer[index]

		if (band.hue != 0 or band.saturation != 0 or band.luminance != 0) then
			mixerActive = true

			break
		end
	end

	if (mixerActive) then
		local hue, saturation, lightness = ix.colorgrade.RGBToHSL(red, green, blue)
		local mixHue, mixSat, mixLum = ix.colorgrade.SampleMixer(mixer, hue)
		local chromaMask = clamp(saturation * pipeline.mixerChromaScale, 0, 1)
		local vibrance = 1 + params.vibrance / 100 * (1 - saturation)
		hue = (hue + params.hue + mixHue * chromaMask) % 360
		lightness = clamp(lightness + mixLum / 100 * pipeline.mixerLumScale * chromaMask, 0, 1)
		saturation = clamp(
			saturation * (1 + params.saturation / 100) * (1 + mixSat / 100 * chromaMask) * vibrance,
			0,
			1
		)
		red, green, blue = ix.colorgrade.HSLToRGB(hue, saturation, lightness)
	end

	if (params.dehaze != 0) then
		local amount = params.dehaze / 100

		if (amount > 0) then
			local black = amount * pipeline.dehazeBlackScale
			local scale = 1 / (1 - black)
			red, green, blue = (red - black) * scale, (green - black) * scale, (blue - black) * scale
		else
			local veil = -amount * pipeline.dehazeVeilScale
			local added = veil * pipeline.dehazeVeilValue
			red, green, blue = red * (1 - veil) + added, green * (1 - veil) + added, blue * (1 - veil) + added
		end

		local luminance = Luma(red, green, blue)
		local saturation = 1 + amount * pipeline.dehazeSaturationScale
		red = luminance + (red - luminance) * saturation
		green = luminance + (green - luminance) * saturation
		blue = luminance + (blue - luminance) * saturation
	end

	if (params.fade != 0) then
		local fade = params.fade / 100
		local scale, added = 1 - fade * pipeline.fadeScale, fade * pipeline.fadeLift
		red, green, blue = red * scale + added, green * scale + added, blue * scale + added
	end

	red, green, blue = clamp(red, 0, 1), clamp(green, 0, 1), clamp(blue, 0, 1)

	if (lut and params.lutStrength > 0) then
		local lutR, lutG, lutB = ix.colorgrade.SampleLUT(lut, red, green, blue)
		local amount = params.lutStrength / 100
		red = red + (lutR - red) * amount
		green = green + (lutG - green) * amount
		blue = blue + (lutB - blue) * amount
	end

	red, green, blue = clamp(red, 0, 1), clamp(green, 0, 1), clamp(blue, 0, 1)

	return originalR + (red - originalR) * strength,
		originalG + (green - originalG) * strength,
		originalB + (blue - originalB) * strength
end

local function ParseNumber(token)
	if (!token or #token > ix.colorgrade.MAX_NUMBER_TOKEN_BYTES) then return nil end

	local mantissa = token
	local exponentAt = token:find("[eE]")

	if (exponentAt) then
		local exponent = token:sub(exponentAt + 1)

		if (!exponent:match("^[+-]?%d+$")) then return nil end

		mantissa = token:sub(1, exponentAt - 1)
	end

	if (!mantissa:match("^[+-]?%d+%.?%d*$") and !mantissa:match("^[+-]?%.%d+$")) then return nil end

	local value = tonumber(token)

	if (!ix.colorgrade.IsFinite(value)) then return nil end

	return value
end

local function ParseTriple(line)
	local first, second, third = line:match("^(%S+)%s+(%S+)%s+(%S+)$")

	return ParseNumber(first), ParseNumber(second), ParseNumber(third)
end

function ix.colorgrade.ParseCube(text)
	if (type(text) != "string" or #text > ix.colorgrade.MAX_CUBE_BYTES) then
		return nil, "gradeInvalidLUT"
	end

	if (text:find("[%z\1-\8\11\12\14-\31\127]")) then return nil, "gradeInvalidLUT" end
	if (text:sub(1, 3) == "\239\187\191") then
		text = text:sub(4)
	end

	local lut = {
		title = "",
		domainMin = {0, 0, 0},
		domainMax = {1, 1, 1},
		values = {}
	}
	local hasTitle, hasMinimum, hasMaximum, hasRange = false, false, false, false
	local dataStarted = false
	local count = 0

	for source in (text.."\n"):gmatch("([^\n]*)\n") do
		local line = source:match("^%s*(.-)%s*$")
		local isTitle = line:match("^TITLE%s") != nil

		if (!isTitle) then
			line = line:match("^[^#]*"):match("^%s*(.-)%s*$")
		end

		if (line == "") then continue end

		local directive, payload = line:match("^(%S+)%s*(.*)$")

		if (directive == "TITLE") then
			if (hasTitle or dataStarted) then return nil, "gradeInvalidLUT" end

			local title, suffix = payload:match('^"([^"]*)"(.*)$')

			if (!title or !ValidText(title, ix.colorgrade.MAX_TITLE_LENGTH)
				or (!suffix:match("^%s*$") and !suffix:match("^%s*#"))) then
				return nil, "gradeInvalidLUT"
			end

			lut.title, hasTitle = title, true
		elseif (directive == "LUT_3D_SIZE") then
			if (lut.size or dataStarted) then return nil, "gradeInvalidLUT" end

			local size = ParseNumber(payload)

			if (!BoundedNumber(size, 2, ix.colorgrade.MAX_LUT_SIZE) or size % 1 != 0) then
				return nil, "gradeInvalidLUT"
			end

			lut.size = size
		elseif (directive == "DOMAIN_MIN" or directive == "DOMAIN_MAX") then
			if (hasRange or dataStarted) then return nil, "gradeInvalidLUT" end
			if ((directive == "DOMAIN_MIN" and hasMinimum) or (directive == "DOMAIN_MAX" and hasMaximum)) then
				return nil, "gradeInvalidLUT"
			end

			local red, green, blue = ParseTriple(payload)

			if (!red or !green or !blue) then return nil, "gradeInvalidLUT" end

			if (directive == "DOMAIN_MIN") then
				lut.domainMin, hasMinimum = {red, green, blue}, true
			else
				lut.domainMax, hasMaximum = {red, green, blue}, true
			end
		elseif (directive == "LUT_3D_INPUT_RANGE") then
			if (hasRange or hasMinimum or hasMaximum or dataStarted) then return nil, "gradeInvalidLUT" end

			local first, second = payload:match("^(%S+)%s+(%S+)$")
			local low, high = ParseNumber(first), ParseNumber(second)

			if (!low or !high or high <= low or !ix.colorgrade.IsFinite(high - low)) then
				return nil, "gradeInvalidLUT"
			end

			lut.domainMin, lut.domainMax = {low, low, low}, {high, high, high}
			hasRange = true
		else
			if (!lut.size) then return nil, "gradeInvalidLUT" end

			count = count + 3

			if (count > lut.size * lut.size * lut.size * 3) then return nil, "gradeInvalidLUT" end

			local red, green, blue = ParseTriple(line)
			local limit = ix.colorgrade.LUT_OUTPUT_LIMIT

			if (!BoundedNumber(red, -limit, limit) or !BoundedNumber(green, -limit, limit)
				or !BoundedNumber(blue, -limit, limit)) then
				return nil, "gradeInvalidLUT"
			end

			lut.values[count - 2], lut.values[count - 1], lut.values[count] = red, green, blue
			dataStarted = true
		end
	end

	return ix.colorgrade.ValidateLUT(lut)
end

local function LutAxis(value, low, high, size)
	local position = (ix.colorgrade.Clamp(value, low, high) - low) / (high - low) * (size - 1)
	local first = math.floor(position)

	return first, math.min(first + 1, size - 1), position - first
end

local function LutChannel(values, first, second, third, fourth, fifth, sixth, seventh, eighth, red, green, blue)
	local a, b, c, d = values[first], values[second], values[third], values[fourth]
	local e, f, g, h = values[fifth], values[sixth], values[seventh], values[eighth]
	local limit = ix.colorgrade.LUT_OUTPUT_LIMIT

	if (!BoundedNumber(a, -limit, limit) or !BoundedNumber(b, -limit, limit)
		or !BoundedNumber(c, -limit, limit) or !BoundedNumber(d, -limit, limit)
		or !BoundedNumber(e, -limit, limit) or !BoundedNumber(f, -limit, limit)
		or !BoundedNumber(g, -limit, limit) or !BoundedNumber(h, -limit, limit)) then
		return nil
	end

	local frontLow, frontHigh = a + (b - a) * red, c + (d - c) * red
	local backLow, backHigh = e + (f - e) * red, g + (h - g) * red
	local front, back = frontLow + (frontHigh - frontLow) * green, backLow + (backHigh - backLow) * green

	return front + (back - front) * blue
end

function ix.colorgrade.SampleLUT(lut, red, green, blue)
	if (!ix.colorgrade.IsFinite(red) or !ix.colorgrade.IsFinite(green) or !ix.colorgrade.IsFinite(blue)) then
		return 0, 0, 0
	end

	if (type(lut) != "table" or getmetatable(lut) != nil) then return red, green, blue end

	local size, minimum, maximum, values = lut.size, lut.domainMin, lut.domainMax, lut.values

	if (!BoundedNumber(size, 2, ix.colorgrade.MAX_LUT_SIZE) or size % 1 != 0
		or type(minimum) != "table" or type(maximum) != "table" or type(values) != "table") then
		return red, green, blue
	end

	if (getmetatable(minimum) != nil or getmetatable(maximum) != nil or getmetatable(values) != nil) then
		return red, green, blue
	end

	for channel = 1, 3 do
		local low, high = minimum[channel], maximum[channel]

		if (!ix.colorgrade.IsFinite(low) or !ix.colorgrade.IsFinite(high)
			or high <= low or !ix.colorgrade.IsFinite(high - low)) then
			return red, green, blue
		end
	end

	local r0, r1, rf = LutAxis(red, minimum[1], maximum[1], size)
	local g0, g1, gf = LutAxis(green, minimum[2], maximum[2], size)
	local b0, b1, bf = LutAxis(blue, minimum[3], maximum[3], size)
	local stride = size * 3
	local plane = size * stride
	local first = b0 * plane + g0 * stride + r0 * 3
	local second = b0 * plane + g0 * stride + r1 * 3
	local third = b0 * plane + g1 * stride + r0 * 3
	local fourth = b0 * plane + g1 * stride + r1 * 3
	local fifth = b1 * plane + g0 * stride + r0 * 3
	local sixth = b1 * plane + g0 * stride + r1 * 3
	local seventh = b1 * plane + g1 * stride + r0 * 3
	local eighth = b1 * plane + g1 * stride + r1 * 3
	local resultR = LutChannel(
		values,
		first + 1,
		second + 1,
		third + 1,
		fourth + 1,
		fifth + 1,
		sixth + 1,
		seventh + 1,
		eighth + 1,
		rf,
		gf,
		bf
	)
	local resultG = LutChannel(
		values,
		first + 2,
		second + 2,
		third + 2,
		fourth + 2,
		fifth + 2,
		sixth + 2,
		seventh + 2,
		eighth + 2,
		rf,
		gf,
		bf
	)
	local resultB = LutChannel(
		values,
		first + 3,
		second + 3,
		third + 3,
		fourth + 3,
		fifth + 3,
		sixth + 3,
		seventh + 3,
		eighth + 3,
		rf,
		gf,
		bf
	)

	if (!resultR or !resultG or !resultB) then return red, green, blue end

	return resultR, resultG, resultB
end

local function PresetMixer(overrides)
	local mixer = {}

	for index = 1, #ix.colorgrade.MIXER_BANDS do
		mixer[index] = overrides[index] or {hue = 0, saturation = 0, luminance = 0}
	end

	return mixer
end

ix.colorgrade.PRESETS = {
	{
		id = "amberMemory",
		label = "gradePresetAmberMemory",
		params = {
			temperature = 18,
			contrast = 10,
			highlights = -18,
			shadows = 10,
			vibrance = 12,
			shadowHue = 218,
			shadowSat = 10,
			highHue = 42,
			highSat = 16,
			fade = 10,
			grain = 10
		},
		curves = {master = {{0, 0.025}, {0.25, 0.22}, {0.65, 0.69}, {1, 0.97}}}
	},
	{
		id = "silverNoir",
		label = "gradePresetSilverNoir",
		params = {
			saturation = -100,
			contrast = 24,
			highlights = -12,
			blacks = -12,
			grain = 18,
			vignette = 18
		},
		curves = {master = {{0, 0.015}, {0.2, 0.12}, {0.7, 0.79}, {1, 0.985}}}
	},
	{
		id = "coolDusk",
		label = "gradePresetCoolDusk",
		params = {
			temperature = -24,
			tint = 4,
			exposure = -0.15,
			contrast = 8,
			highlights = -15,
			shadowHue = 228,
			shadowSat = 18,
			highHue = 36,
			highSat = 8,
			saturation = -8,
			fade = 6
		}
	},
	{
		id = "softPortrait",
		label = "gradePresetSoftPortrait",
		params = {
			temperature = 8,
			tint = 5,
			exposure = 0.12,
			contrast = -7,
			highlights = -16,
			shadows = 10,
			vibrance = 8,
			midHue = 28,
			midSat = 7,
			fade = 5
		},
		mixer = PresetMixer({[2] = {hue = -3, saturation = -5, luminance = 6}})
	},
	{
		id = "desertPrint",
		label = "gradePresetDesertPrint",
		params = {
			temperature = 27,
			contrast = 16,
			highlights = -20,
			blacks = -6,
			saturation = -12,
			highHue = 48,
			highSat = 18,
			dehaze = 12,
			grain = 12
		},
		mixer = PresetMixer({[4] = {hue = -12, saturation = -25, luminance = 0}})
	},
	{
		id = "tealEmber",
		label = "gradePresetTealEmber",
		params = {
			contrast = 18,
			shadowHue = 186,
			shadowSat = 32,
			midHue = 30,
			midSat = 6,
			highHue = 33,
			highSat = 24,
			balance = -8,
			blending = 65,
			vibrance = 14,
			vignette = 12
		}
	},
	{
		id = "fadedArchive",
		label = "gradePresetFadedArchive",
		params = {
			temperature = 12,
			tint = -5,
			contrast = -12,
			saturation = -28,
			fade = 48,
			grain = 26,
			grainSize = 1.6,
			shadowHue = 158,
			shadowSat = 10,
			highHue = 49,
			highSat = 14
		},
		curves = {blue = {{0, 0.025}, {0.5, 0.49}, {1, 0.94}}}
	},
	{
		id = "nightCyan",
		label = "gradePresetNightCyan",
		params = {
			temperature = -34,
			exposure = -0.4,
			contrast = 22,
			shadows = -8,
			shadowHue = 194,
			shadowSat = 24,
			midHue = 220,
			midSat = 10,
			highlights = -10,
			vignette = 24
		}
	},
	{
		id = "forestChrome",
		label = "gradePresetForestChrome",
		params = {
			temperature = -5,
			tint = -7,
			contrast = 12,
			vibrance = 24,
			dehaze = 14,
			shadowHue = 166,
			shadowSat = 9,
			highHue = 55,
			highSat = 7,
			clarity = 12
		},
		mixer = PresetMixer({
			[3] = {hue = 8, saturation = -8, luminance = 0},
			[4] = {hue = -9, saturation = 14, luminance = -5}
		})
	},
	{
		id = "bleachedDrama",
		label = "gradePresetBleachedDrama",
		params = {
			contrast = 28,
			saturation = -45,
			highlights = -22,
			shadows = -8,
			whites = 10,
			shadowHue = 216,
			shadowSat = 8,
			dehaze = 16,
			clarity = 18,
			grain = 16
		},
		curves = {master = {{0, 0.01}, {0.3, 0.21}, {0.7, 0.79}, {1, 0.98}}}
	}
}
ix.colorgrade.PRESET_BY_ID = {}

for _, preset in ipairs(ix.colorgrade.PRESETS) do
	ix.colorgrade.PRESET_BY_ID[preset.id] = preset
end

function ix.colorgrade.Preset(id)
	local preset = type(id) == "string" and ix.colorgrade.PRESET_BY_ID[id]

	if (!preset) then return nil, "gradeInvalidPreset" end

	return ix.meta.colorgrade:New({
		enabled = true,
		params = preset.params,
		curves = preset.curves,
		mixer = preset.mixer
	})
end
