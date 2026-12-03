local math_max = math.max
local math_Clamp = math.Clamp
local ipairs = ipairs
local tostring = tostring
local math_floor = math.floor
local string_format = string.format
local string_Trim = string.Trim
local string_Explode = string.Explode
local tonumber = tonumber
local string_sub = string.sub
local pairs = pairs
local table_sort = table.sort
local math_min = math.min

ix.cinematic = ix.cinematic or {}

ix.cinematic.transport = ix.cinematic.transport or {}

ix.cinematic.transport.MODES = {"once", "loop", "bounce"}
ix.cinematic.transport.SPEEDS = {0.25, 0.5, 1, 2, 4}
ix.cinematic.transport.DISPLAYS = {"seconds", "frames", "timecode"}

function ix.cinematic.transport.NewState()
	return {
		playing = false,
		mode = "loop",
		speed = 1,
		dir = 1,
		playhead = 0,
		record = true,
		lockPlayhead = false,
		display = "seconds",
		rangeOn = false,
		rangeIn = 0,
		rangeOut = 0
	}
end

function ix.cinematic.transport.Bounds(state, duration)
	if (state.rangeOn and state.rangeOut > state.rangeIn) then
		return math_max(0, state.rangeIn), state.rangeOut
	end

	return 0, math_max(0, duration or 0)
end

function ix.cinematic.transport.Advance(state, dt, duration)
	if (!state.playing or !dt or dt <= 0) then return state.playhead end

	local from, to = ix.cinematic.transport.Bounds(state, duration)
	if (to <= from) then
		state.playhead = from

		return from
	end

	local t = state.playhead + dt * (state.speed or 1) * (state.dir or 1)

	if (state.mode == "bounce") then
		local span = to - from
		local guard = 0
		while (guard < 64) do
			if (t > to) then
				t = to - (t - to)
				state.dir = -1
			elseif (t < from) then
				t = from + (from - t)
				state.dir = 1
			else
				break
			end

			guard = guard + 1

			if (span <= 0) then break end
		end
	elseif (state.mode == "loop") then
		local span = to - from
		if (span > 0) then
			t = from + ((t - from) % span)
		else
			t = from
		end
	else
		if (t >= to) then
			t = to
			state.playing = false
		end

		if (t < from) then
			t = from
		end
	end

	state.playhead = t

	return t
end

function ix.cinematic.transport.Seek(state, t, duration)
	local from, to = ix.cinematic.transport.Bounds(state, duration)
	state.playhead = math_Clamp(t or 0, from, to)

	return state.playhead
end

function ix.cinematic.transport.TogglePlay(state, duration)
	state.playing = !state.playing

	if (state.playing) then
		local from, to = ix.cinematic.transport.Bounds(state, duration)
		if (state.mode == "once" and state.playhead >= to - 1e-4) then
			state.playhead = from
			state.dir = 1
		end
	end

	return state.playing
end

function ix.cinematic.transport.CycleMode(state)
	local index = 1

	for i, mode in ipairs(ix.cinematic.transport.MODES) do
		if (mode == state.mode) then
			index = i

			break
		end
	end

	state.mode = ix.cinematic.transport.MODES[index % #ix.cinematic.transport.MODES + 1]
	state.dir = 1

	return state.mode
end

function ix.cinematic.transport.CycleSpeed(state)
	local index = 1

	for i, speed in ipairs(ix.cinematic.transport.SPEEDS) do
		if (speed == state.speed) then
			index = i

			break
		end
	end

	state.speed = ix.cinematic.transport.SPEEDS[index % #ix.cinematic.transport.SPEEDS + 1]

	return state.speed
end

function ix.cinematic.transport.CycleDisplay(state)
	local index = 1

	for i, mode in ipairs(ix.cinematic.transport.DISPLAYS) do
		if (mode == state.display) then
			index = i

			break
		end
	end

	state.display = ix.cinematic.transport.DISPLAYS[index % #ix.cinematic.transport.DISPLAYS + 1]

	return state.display
end

function ix.cinematic.transport.Format(t, fps, display)
	fps = (fps and fps > 0) and fps or 30
	t = math_max(0, t or 0)

	if (display == "frames") then
		return tostring(math_floor(t * fps + 0.5))
	end

	if (display == "timecode") then
		local total = math_floor(t * fps + 0.5)
		local frames = total % fps
		local seconds = math_floor(total / fps)

		return string_format("%02d:%02d:%02d", math_floor(seconds / 60), seconds % 60, frames)
	end

	return string_format("%.2f", t)
end

function ix.cinematic.transport.Parse(text, fps)
	fps = (fps and fps > 0) and fps or 30
	text = string_Trim(tostring(text or ""))
	if (text == "") then return nil end

	local parts = string_Explode(":", text)
	if (#parts == 3) then
		local m, s, f = tonumber(parts[1]), tonumber(parts[2]), tonumber(parts[3])
		if (m and s and f) then return m * 60 + s + f / fps end

		return nil
	end

	if (#parts == 2) then
		local m, s = tonumber(parts[1]), tonumber(parts[2])
		if (m and s) then return m * 60 + s end

		return nil
	end

	local n = tonumber(text)
	if (!n) then return nil end
	if (string_sub(text, -1) == "f") then return n / fps end

	return n
end

function ix.cinematic.transport.JumpTimes(tl)
	local set = {}

	for _, track in ipairs((tl and tl.tracks) or {}) do
		for _, key in ipairs(track.keys or {}) do
			set[math_floor((key.t or 0) * 1000 + 0.5)] = true
		end

		for _, clip in ipairs(track.clips or {}) do
			set[math_floor((clip.t or 0) * 1000 + 0.5)] = true

			if ((clip.dur or 0) > 0) then
				set[math_floor(((clip.t or 0) + clip.dur) * 1000 + 0.5)] = true
			end
		end
	end

	local out = {}

	for ms in pairs(set) do
		out[#out + 1] = ms / 1000
	end

	table_sort(out)

	return out
end

function ix.cinematic.transport.Jump(state, tl, dir)
	local times = ix.cinematic.transport.JumpTimes(tl)
	local current = state.playhead or 0

	if (dir < 0) then
		for i = #times, 1, -1 do
			if (times[i] < current - 0.002) then
				state.playhead = times[i]

				return times[i]
			end
		end
	else
		for i = 1, #times do
			if (times[i] > current + 0.002) then
				state.playhead = times[i]

				return times[i]
			end
		end
	end

	return current
end

function ix.cinematic.transport.SetRangeFromSelection(state, selection)
	local lo, hi

	for _, entry in ipairs(selection or {}) do
		local from = entry.item.t or 0
		local to = from + (entry.item.dur or 0)
		lo = lo and math_min(lo, from) or from
		hi = hi and math_max(hi, to) or to
	end

	if (!lo or hi <= lo) then return false end

	state.rangeIn, state.rangeOut, state.rangeOn = lo, hi, true

	return true
end

function ix.cinematic.transport.ScrollForLock(state, viewWidth, pps, scroll)
	if (!state.lockPlayhead or !pps or pps <= 0) then return scroll end

	return (state.playhead or 0) - (viewWidth * 0.5) / pps
end
