ix.vfx = ix.vfx or {}

local DEFAULT_ORDER = 100

ix.vfx.COLOR_MODIFY_IDENTITY = {
	["$pp_colour_addr"] = 0,
	["$pp_colour_addg"] = 0,
	["$pp_colour_addb"] = 0,
	["$pp_colour_brightness"] = 0,
	["$pp_colour_contrast"] = 1,
	["$pp_colour_colour"] = 1,
	["$pp_colour_mulr"] = 0,
	["$pp_colour_mulg"] = 0,
	["$pp_colour_mulb"] = 0
}

function ix.vfx.BlendColorModify(contributions)
	if (!contributions or #contributions == 0) then
		return nil
	end

	local total = 0

	for i = 1, #contributions do
		total = total + math.max(0, contributions[i].weight or 1)
	end

	if (total <= 0) then
		return nil
	end

	local identityShare = math.max(0, 1 - total)
	local divisor = math.max(1, total)
	local result = {}

	for key, identity in pairs(ix.vfx.COLOR_MODIFY_IDENTITY) do
		local sum = identity * identityShare

		for i = 1, #contributions do
			local weight = math.max(0, contributions[i].weight or 1)
			local value = contributions[i].tbl and contributions[i].tbl[key]

			if (value == nil) then
				value = identity
			end

			sum = sum + value * weight
		end

		result[key] = sum / divisor
	end

	return result
end

function ix.vfx.ComputeProjFactor(fovDegrees, screenWidth)
	if (!fovDegrees or fovDegrees <= 0 or fovDegrees >= 180 or !screenWidth or screenWidth <= 0) then
		return nil
	end

	return 2 * math.tan(math.rad(fovDegrees) * 0.5) / screenWidth
end

function ix.vfx.GetApparentPixelHeight(worldHeight, distance, projFactor)
	if (!worldHeight or worldHeight <= 0 or !projFactor or projFactor <= 0
	or !distance or distance <= 1) then
		return math.huge
	end

	return worldHeight / (distance * projFactor)
end

function ix.vfx.SortLayers(layers)
	table.sort(layers, function(a, b)
		local orderA = a.order or DEFAULT_ORDER
		local orderB = b.order or DEFAULT_ORDER

		if (orderA != orderB) then
			return orderA < orderB
		end

		return tostring(a.id) < tostring(b.id)
	end)

	return layers
end

function ix.vfx.SelectEmitters(candidates, maxCount)
	table.sort(candidates, function(a, b)
		if (a.distSqr != b.distSqr) then
			return a.distSqr < b.distSqr
		end

		return tostring(a.id) < tostring(b.id)
	end)

	if (maxCount and #candidates > maxCount) then
		for i = #candidates, maxCount + 1, -1 do
			candidates[i] = nil
		end
	end

	return candidates
end
