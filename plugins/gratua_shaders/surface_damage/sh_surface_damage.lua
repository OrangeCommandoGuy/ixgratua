ix.surfaceDamage = ix.surfaceDamage or {}

ix.surfaceDamage.DEFAULTS = {
	radius = 4,
	width = 2,
	depth = 1.8,
	rimWidth = 0.22,
	irregularity = 0.16,
	scorch = 0.35,
	scorchSpread = 0.7,
	heat = 1,
	emission = 1.6,
	glow = 0.35,
	cooling = 6,
	retention = 180,
	coldStrength = 1,
	tileSize = 96,
	seed = 1,
	hotColor = Color(255, 245, 190),
	warmColor = Color(255, 100, 12),
	coolColor = Color(145, 12, 3)
}

ix.surfaceDamage.FIELD_PIXELS = 256
ix.surfaceDamage.MIN_GROOVE_TEXELS = 4
ix.surfaceDamage.PATCH_MARGIN = 2
ix.surfaceDamage.MIN_EXTENT = 1
ix.surfaceDamage.MAX_MARKS = 32
ix.surfaceDamage.MAX_ACTIVE_TRAILS = 16
ix.surfaceDamage.MAX_PENDING_SEGMENTS = 128
ix.surfaceDamage.MAX_DEPOSITION_SECONDS = 32
ix.surfaceDamage.STATIONARY_DISTANCE = 0.125
ix.surfaceDamage.STATIONARY_INTERVAL = 0.05
ix.surfaceDamage.GAP_TIMEOUT = 0.25
ix.surfaceDamage.MAX_PREBIRTH_SECONDS = ix.surfaceDamage.GAP_TIMEOUT * 2 + ix.surfaceDamage.STATIONARY_INTERVAL
ix.surfaceDamage.MAX_STEP = 64
ix.surfaceDamage.MIN_NORMAL_DOT = 0.97
ix.surfaceDamage.FRAME_REFERENCE_THRESHOLD = 0.9
ix.surfaceDamage.PLANE_TOLERANCE = 0.5
ix.surfaceDamage.GEOMETRY_EPSILON = 0.000001

ix.surfaceDamage.OPTION_LIMITS = {
	radius = {0.25, 32},
	width = {0.25, 16},
	depth = {0, 8},
	rimWidth = {0, 1},
	irregularity = {0, 0.5},
	scorch = {0, 1},
	scorchSpread = {0, 4},
	heat = {0, 8},
	emission = {0, 8},
	glow = {0, 4},
	cooling = {0.05, 120},
	retention = {0, 600},
	coldStrength = {0, 1},
	tileSize = {32, 192},
	seed = {0, 2147483647}
}

function ix.surfaceDamage.IsFinite(value)
	return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

function ix.surfaceDamage.IsFiniteVector(value)
	return isvector(value) and ix.surfaceDamage.IsFinite(value.x)
		and ix.surfaceDamage.IsFinite(value.y) and ix.surfaceDamage.IsFinite(value.z)
end

function ix.surfaceDamage.NormalizeNormal(value)
	if (!ix.surfaceDamage.IsFiniteVector(value)) then return end

	local scale = math.max(math.abs(value.x), math.abs(value.y), math.abs(value.z))
	if (scale == 0) then return end

	local normal = Vector(value.x / scale, value.y / scale, value.z / scale)
	normal:Normalize()

	return normal
end

function ix.surfaceDamage.SanitizeOptions(source, seed)
	source = type(source) == "table" and source or {}
	local options = {}

	for key, limits in pairs(ix.surfaceDamage.OPTION_LIMITS) do
		local value = source[key]

		if (!ix.surfaceDamage.IsFinite(value)) then
			value = key == "seed" and seed or ix.surfaceDamage.DEFAULTS[key]
		end

		if (!ix.surfaceDamage.IsFinite(value)) then
			value = ix.surfaceDamage.DEFAULTS[key]
		end

		options[key] = math.Clamp(value, limits[1], limits[2])
	end

	options.seed = math.floor(options.seed)
	local minimumWidth = ix.surfaceDamage.MIN_GROOVE_TEXELS * options.tileSize / ix.surfaceDamage.FIELD_PIXELS
	local interior = options.tileSize / 2 - ix.surfaceDamage.PATCH_MARGIN - ix.surfaceDamage.MIN_EXTENT
	local footprint = 1 + options.irregularity + options.scorchSpread
	options.width = math.min(math.max(options.width, minimumWidth), 2 * interior / footprint)

	for _, key in ipairs({"hotColor", "warmColor", "coolColor"}) do
		local color = type(source[key]) == "table" and source[key] or {}
		local channels = {}

		for _, channel in ipairs({"r", "g", "b"}) do
			local value = color[channel]

			if (!ix.surfaceDamage.IsFinite(value)) then
				value = ix.surfaceDamage.DEFAULTS[key][channel]
			end

			channels[channel] = math.floor(math.Clamp(value, 0, 255))
		end

		options[key] = Color(channels.r, channels.g, channels.b)
	end

	return options
end

if (jit) then
	jit.off(ix.surfaceDamage.SanitizeOptions)
end
