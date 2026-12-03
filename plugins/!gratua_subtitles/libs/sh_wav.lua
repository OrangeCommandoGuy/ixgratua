ix.subtitles = ix.subtitles or {}

ix.subtitles.wav = ix.subtitles.wav or {}
ix.subtitles.wav.MAX_BYTES = 64 * 1024 * 1024
ix.subtitles.wav.WINDOW_RATE = 30
ix.subtitles.wav.MAX_WINDOWS = 3000
ix.subtitles.wav.PROBE_BYTES = 192

ix.subtitles.wav.FORMAT_PCM = 1

local function U16(str, i)
	local a, b = string.byte(str, i, i + 1)
	if (!a or !b) then return nil end

	return a + b * 256
end

local function U32(str, i)
	local a, b, c, d = string.byte(str, i, i + 3)
	if (!a or !b or !c or !d) then return nil end

	return a + b * 256 + c * 65536 + d * 16777216
end

ix.subtitles.wav.U16, ix.subtitles.wav.U32 = U16, U32

function ix.subtitles.wav.Header(readAt, size)
	if (!size or size < 44) then return nil, "too small" end
	if (size > ix.subtitles.wav.MAX_BYTES) then return nil, "too large" end

	local riff = readAt(0, 12)
	if (!riff or #riff < 12) then return nil, "unreadable" end
	if (riff:sub(1, 4) != "RIFF" or riff:sub(9, 12) != "WAVE") then return nil, "not a RIFF/WAVE file" end

	local out = {size = size}
	local pos = 12

	while (pos + 8 <= size) do
		local head = readAt(pos, 8)
		if (!head or #head < 8) then break end

		local id = head:sub(1, 4)
		local length = U32(head, 5)
		if (!length) then break end

		local body = pos + 8

		if (id == "fmt ") then
			local fmt = readAt(body, math.min(length, 16))
			if (fmt and #fmt >= 16) then
				out.format = U16(fmt, 1)
				out.channels = math.max(1, U16(fmt, 3) or 1)
				out.rate = U32(fmt, 5) or 0
				out.byteRate = U32(fmt, 9) or 0
				out.align = math.max(1, U16(fmt, 13) or 1)
				out.bits = U16(fmt, 15) or 0
			end
		elseif (id == "data") then
			out.dataAt = body
			out.dataSize = math.min(length, size - body)
			break
		end

		pos = body + length + (length % 2)
		if (length <= 0) then break end
	end

	if (!out.format) then return nil, "no fmt chunk" end
	if (!out.dataAt) then return nil, "no data chunk" end

	if (!out.byteRate or out.byteRate <= 0) then
		out.byteRate = (out.rate or 0) * (out.channels or 1) * math.floor((out.bits or 0) / 8)
	end
	if (out.byteRate <= 0) then return nil, "no byte rate" end

	out.duration = out.dataSize / out.byteRate
	out.bPCM = out.format == ix.subtitles.wav.FORMAT_PCM and out.bits >= 8

	return out
end

local function BlockLevel(chunk, bits)
	local bytes = math.max(1, math.floor(bits / 8))
	local count = math.floor(#chunk / bytes)
	if (count < 1) then return 0 end

	local sum = 0

	if (bytes == 1) then
		for i = 1, count do
			local b = string.byte(chunk, i)
			sum = sum + math.abs(b - 128) / 127
		end
	else
		local skip = bytes - 2
		for i = 1, count do
			local at = (i - 1) * bytes + skip + 1
			local lo, hi = string.byte(chunk, at, at + 1)
			if (!lo or !hi) then break end

			local v = lo + hi * 256
			if (v >= 32768) then
				v = v - 65536
			end

			sum = sum + math.abs(v) / 32768
		end
	end

	return sum / count
end

ix.subtitles.wav.BlockLevel = BlockLevel

function ix.subtitles.wav.Envelope(readAt, header, opts)
	opts = opts or {}

	if (!header or !header.bPCM) then return nil, "not PCM" end

	local rate = opts.rate or ix.subtitles.wav.WINDOW_RATE
	local probe = opts.probe or ix.subtitles.wav.PROBE_BYTES
	local total = math.floor((header.duration or 0) * rate)

	if (total < 1) then return nil, "too short" end

	local maxWindows = opts.maxWindows or ix.subtitles.wav.MAX_WINDOWS
	if (total > maxWindows) then
		rate = rate * (maxWindows / total)
		total = maxWindows
	end

	local level, peak = {}, 0
	local step = header.byteRate / rate

	for i = 0, total - 1 do
		local at = header.dataAt + math.floor(i * step / header.align) * header.align
		local room = header.dataAt + header.dataSize - at
		if (room < header.align) then break end

		local chunk = readAt(at, math.min(probe, room))
		local value = chunk and BlockLevel(chunk, header.bits) or 0

		level[i + 1] = value

		if (value > peak) then
			peak = value
		end
	end

	if (#level < 1) then return nil, "no samples" end

	return {
		rate = rate,
		level = level,
		peak = peak,
		duration = header.duration
	}
end

ix.subtitles.wav.FLOOR = 0.004
ix.subtitles.wav.GATE = 0.11
ix.subtitles.wav.RELEASE = 0.45

function ix.subtitles.wav.Activity(env, opts)
	opts = opts or {}

	local floor = opts.floor or ix.subtitles.wav.FLOOR
	local hi = math.max((opts.gate or ix.subtitles.wav.GATE) * (env.peak or 0), floor)
	local lo = math.max(hi * (opts.release or ix.subtitles.wav.RELEASE), floor * 0.5)

	local out, bOpen = {}, false

	for i = 1, #env.level do
		out[i] = 0
	end

	for i = 1, #env.level do
		local v = env.level[i]

		if (bOpen) then
			if (v <= lo) then
				bOpen = false
			end
		elseif (v > hi) then
			bOpen = true

			local j = i - 1
			while (j >= 1 and out[j] == 0 and env.level[j] > lo) do
				out[j] = 1
				j = j - 1
			end
		end

		if (bOpen) then
			out[i] = 1
		end
	end

	return out
end

ix.subtitles.wav.MIN_SILENCE = 0.32
ix.subtitles.wav.MIN_SPEECH = 0.14
ix.subtitles.wav.PAD = 0.06

function ix.subtitles.wav.Segments(activity, rate, opts)
	opts = opts or {}

	local minSilence = opts.minSilence or ix.subtitles.wav.MIN_SILENCE
	local minSpeech = opts.minSpeech or ix.subtitles.wav.MIN_SPEECH
	local pad = opts.pad or ix.subtitles.wav.PAD

	local out, start, quiet = {}, nil, 0

	local function Close(at)
		if (!start) then return end

		local t0, t1 = (start - 1) / rate, at / rate
		if (t1 - t0 >= minSpeech) then
			out[#out + 1] = {t0 = math.max(0, t0 - pad), t1 = t1 + pad}
		end

		start = nil
	end

	for i = 1, #activity do
		if (activity[i] > 0) then
			if (!start) then
				start = i
			end

			quiet = 0
		elseif (start) then
			quiet = quiet + 1

			if (quiet / rate >= minSilence) then
				Close(i - quiet)
			end
		end
	end

	Close(#activity)

	return out
end

function ix.subtitles.wav.Analyse(readAt, size, opts)
	local header, err = ix.subtitles.wav.Header(readAt, size)
	if (!header) then return nil, err end

	local out = {duration = header.duration, header = header}

	local env = ix.subtitles.wav.Envelope(readAt, header, opts)
	if (!env) then return out end

	local activity = ix.subtitles.wav.Activity(env, opts)

	out.rate = env.rate
	out.activity = activity
	out.segments = ix.subtitles.wav.Segments(activity, env.rate, opts)

	out.level = env.level
	out.peak = env.peak

	return out
end
