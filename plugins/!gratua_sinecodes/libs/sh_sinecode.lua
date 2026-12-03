ix.sinecode = ix.sinecode or {}

ix.sinecode.complexity = {
	[1] = {
		name = "Minimal",
		tolerance = 0.25,
		amplitude = {1, 30},
		frequency = {0.5, 3},
		phase = {0, math.pi * 2}
	},
	[2] = {
		name = "Low",
		tolerance = 0.15,
		amplitude = {1, 50},
		frequency = {0.25, 5},
		phase = {0, math.pi * 4}
	},
	[3] = {
		name = "Moderate",
		tolerance = 0.08,
		amplitude = {1, 70},
		frequency = {0.1, 8},
		phase = {0, math.pi * 5}
	},
	[4] = {
		name = "High",
		tolerance = 0.04,
		amplitude = {1, 90},
		frequency = {0.05, 10},
		phase = {0, math.pi * 6}
	},
	[5] = {
		name = "Maximum",
		tolerance = 0.02,
		amplitude = {1, 90},
		frequency = {0.001, 12},
		phase = {0, math.pi * 7}
	}
}

ix.sinecode.defaultLevel = 1

function ix.sinecode.GetComplexity(level)
	level = math.floor(tonumber(level) or ix.sinecode.defaultLevel)

	if (level < ix.sinecode.defaultLevel) then
		level = ix.sinecode.defaultLevel
	end

	level = math.Clamp(level, 1, #ix.sinecode.complexity)

	return ix.sinecode.complexity[level], level
end

function ix.sinecode.New(amplitude, frequency, phase)
	return ix.meta.sinecode:New(amplitude, frequency, phase)
end

function ix.sinecode.Generate(level)
	local data = ix.sinecode.GetComplexity(level)

	return ix.sinecode.New(
		math.Round(math.Rand(data.amplitude[1], data.amplitude[2]), 3),
		math.Round(math.Rand(data.frequency[1], data.frequency[2]), 3),
		math.Round(math.Rand(data.phase[1], data.phase[2]), 3)
	)
end

function ix.sinecode.Matches(target, transmitted, level)
	if (!target or !transmitted) then
		return false, 1, 0
	end

	local data = ix.sinecode.GetComplexity(level)
	local difference = target:DifferenceTo(transmitted, data)

	return difference <= data.tolerance, difference, data.tolerance
end
