local math_Clamp = math.Clamp
local math_floor = math.floor
local math_max = math.max
local tonumber = tonumber
local string_format = string.format

ix.cinematic = ix.cinematic or {}

ix.cinematic.onion = ix.cinematic.onion or {}

ix.cinematic.onion.MAX_SIDE = 8

function ix.cinematic.onion.NewState()
	return {
		enabled = false,
		before = 2,
		after = 2,
		step = 0.25,
		minAlpha = 26,
		maxAlpha = 130
	}
end

function ix.cinematic.onion.Clamp(state)
	state.before = math_Clamp(math_floor(state.before or 0), 0, ix.cinematic.onion.MAX_SIDE)
	state.after = math_Clamp(math_floor(state.after or 0), 0, ix.cinematic.onion.MAX_SIDE)
	state.step = math_max(0.01, tonumber(state.step) or 0.25)

	return state
end

function ix.cinematic.onion.Alpha(state, index, count)
	if (count <= 0) then return state.minAlpha end

	local frac = (count == 1) and 0 or ((index - 1) / (count - 1))

	return math_floor(state.maxAlpha + (state.minAlpha - state.maxAlpha) * frac)
end

ix.cinematic.onion.PAST = {r = 120, g = 150, b = 255}
ix.cinematic.onion.FUTURE = {r = 255, g = 96, b = 64}

function ix.cinematic.onion.Colour(past)
	return past and ix.cinematic.onion.PAST or ix.cinematic.onion.FUTURE
end

function ix.cinematic.onion.Times(state, t, duration)
	local out = {}
	if (!state or !state.enabled) then return out end

	ix.cinematic.onion.Clamp(state)
	duration = math_max(0, duration or 0)

	local seen = {[string_format("%.4f", t)] = true}

	local function Emit(count, dir)
		for i = 1, count do
			local at = t + dir * state.step * i
			if (at >= -0.0001 and at <= duration + 0.0001) then
				at = math_Clamp(at, 0, duration)

				local key = string_format("%.4f", at)
				if (!seen[key]) then
					seen[key] = true
					out[#out + 1] = {
						t = at,
						offset = at - t,
						past = dir < 0,
						alpha = ix.cinematic.onion.Alpha(state, i, count),
						colour = ix.cinematic.onion.Colour(dir < 0)
					}
				end
			end
		end
	end

	Emit(state.before, -1)
	Emit(state.after, 1)

	return out
end

function ix.cinematic.onion.Toggle(state)
	state.enabled = !state.enabled

	return state.enabled
end

function ix.cinematic.onion.Describe(state)
	if (!state or !state.enabled) then return "Onion off" end

	return string_format(
		"Onion  %d before / %d after  \xC2\xB7  %.2fs step",
		state.before,
		state.after,
		state.step
	)
end
