ix.cinematic = ix.cinematic or {}

ix.cinematic.lights = ix.cinematic.lights or {}

ix.cinematic.lights.active = ix.cinematic.lights.active or {}

local INDEX_BASE = 21000

local function Slot(key)
	local hash = 0
	for i = 1, #key do
		hash = (hash * 31 + string.byte(key, i)) % 4096
	end

	return INDEX_BASE + hash
end

function ix.cinematic.lights.StopAll()
	for _, entry in pairs(ix.cinematic.lights.active) do
		local dl = DynamicLight(entry.index)
		if (dl) then
			dl.brightness = 0
			dl.size = 0
			dl.dietime = CurTime()
		end
	end
	ix.cinematic.lights.active = {}
end

function ix.cinematic.lights.Sync(list, resolve)
	local seen = {}

	for _, p in ipairs(list or {}) do
		local pos

		if (p.target and resolve) then
			pos = resolve(p.target, p.bone)
		end

		if (!pos and p.pos) then
			pos = ix.cinematic.util.ToVector(p.pos)
		end

		if (!pos) then continue end

		if (p.offset) then
			pos = pos + ix.cinematic.util.ToVector(p.offset)
		end

		local index = Slot(p.key or "light")
		seen[index] = true

		local dl = DynamicLight(index)
		if (!dl) then continue end

		local amount = math.Clamp(p.intensity or 1, 0, 1)
		dl.pos = pos
		dl.r = p.colour.r
		dl.g = p.colour.g
		dl.b = p.colour.b
		dl.brightness = p.brightness * amount
		dl.size = p.size
		dl.decay = p.decay
		dl.dietime = CurTime() + 0.1
		dl.style = 0

		ix.cinematic.lights.active[index] = {index = index}
	end

	for index, entry in pairs(ix.cinematic.lights.active) do
		if (!seen[index]) then
			local dl = DynamicLight(index)
			if (dl) then
				dl.brightness = 0
				dl.size = 0
				dl.dietime = CurTime()
			end
			ix.cinematic.lights.active[index] = nil
		end
	end
end
