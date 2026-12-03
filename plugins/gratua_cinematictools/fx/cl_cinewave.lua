ix.cinematic = ix.cinematic or {}
ix.cinematic.wave = ix.cinematic.wave or {}
ix.cinematic.wave.cache = ix.cinematic.wave.cache or {}

local BUCKETS = 480
local SUBSAMPLES = 6

local function BuildPeaks(path)
	local f = file.Open(path, "rb", "GAME")
	if (!f) then return false end

	local ok, peaks = pcall(function()
		if (f:Read(4) != "RIFF") then return false end
		f:ReadLong()
		if (f:Read(4) != "WAVE") then return false end

		local bits, channels, blockAlign, dataPos, dataSize
		local guard = 0
		while (!f:EndOfFile() and guard < 64) do
			guard = guard + 1
			local tag = f:Read(4)
			if (!tag or #tag < 4) then break end
			local sz = f:ReadLong()
			if (!sz or sz <= 0) then break end
			if (tag == "fmt ") then
				local fmt = f:ReadShort()
				channels = f:ReadShort()
				f:ReadLong()
				f:ReadLong()
				blockAlign = f:ReadShort()
				bits = f:ReadShort()
				if (sz > 16) then
					f:Skip(sz - 16)
				end

				if (fmt != 1) then return false end
			elseif (tag == "data") then
				dataPos, dataSize = f:Tell(), sz
				break
			else
				f:Skip(sz)
			end
		end

		if (!dataPos or !bits or !blockAlign or blockAlign <= 0) then return false end
		dataSize = math.min(dataSize, f:Size() - dataPos)
		local totalFrames = math.floor(dataSize / blockAlign)
		if (totalFrames < 2) then return false end

		local maxAmp = (bits == 8) and 128 or 32768
		local fpb = totalFrames / BUCKETS
		local out = {}
		for b = 0, BUCKETS - 1 do
			local peak = 0
			for s = 0, SUBSAMPLES - 1 do
				local frame = math.floor((b + s / SUBSAMPLES) * fpb)
				if (frame >= totalFrames) then break end
				f:Seek(dataPos + frame * blockAlign)
				local v = 0

				if (bits == 8) then
					v = math.abs((f:ReadByte() or 128) - 128)
				elseif (bits == 16) then
					v = math.abs(f:ReadShort() or 0)
				end

				if (v > peak) then
					peak = v
				end
			end
			out[b + 1] = math.Clamp(peak / maxAmp, 0, 1)
		end

		return out
	end)

	f:Close()
	return (ok and peaks) or false
end

function ix.cinematic.wave.Peaks(soundPath)
	if (!soundPath or soundPath == "") then return end
	local full = soundPath:find("^sound/") and soundPath or ("sound/"..soundPath)

	local c = ix.cinematic.wave.cache[full]
	if (c != nil) then return c or nil end

	if (string.lower(string.GetExtensionFromFilename(full) or "") != "wav") then
		ix.cinematic.wave.cache[full] = false
		return
	end

	local ok, peaks = pcall(BuildPeaks, full)
	ix.cinematic.wave.cache[full] = (ok and peaks) or false
	return ix.cinematic.wave.cache[full] or nil
end
