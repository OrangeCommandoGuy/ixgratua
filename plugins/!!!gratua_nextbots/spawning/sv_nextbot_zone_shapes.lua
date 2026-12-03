ix.nbZone = ix.nbZone or {}
ix.nbZoneShapes = ix.nbZoneShapes or {}

ix.nbZoneShapes.sphere = {
	ContainsPoint = function(shape, pos)
		return pos:DistToSqr(shape.pos) <= shape.radius * shape.radius
	end,
	IsNear = function(shape, pos, pad)
		local r = shape.radius + (pad or 0)
		return pos:DistToSqr(shape.pos) <= r * r
	end,
	GetCenter = function(shape)
		return shape.pos
	end,
	RandomPointInside = function(shape)
		return shape.pos + VectorRand():GetNormalized() * (shape.radius * math.Rand(0, 1))
	end
}

ix.nbZoneShapes.polygon = {
	ContainsPoint = function(shape, pos)
		if (pos.z < shape.zMin or pos.z > shape.zMax) then return false end

		local poly = shape.points
		local inside = false
		local j = #poly
		for i = 1, #poly do
			local xi, yi = poly[i].x, poly[i].y
			local xj, yj = poly[j].x, poly[j].y

			if (((yi > pos.y) != (yj > pos.y)) and (pos.x < (xj - xi) * (pos.y - yi) / (yj - yi) + xi)) then
				inside = !inside
			end

			j = i
		end

		return inside
	end,
	IsNear = function(shape, pos, pad)
		pad = pad or 0
		if (pos.z < shape.zMin - pad or pos.z > shape.zMax + pad) then return false end
		if (ix.nbZoneShapes.polygon.ContainsPoint(shape, pos)) then return true end

		local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
		local poly = shape.points
		for i = 1, #poly do
			minX, maxX = math.min(minX, poly[i].x), math.max(maxX, poly[i].x)
			minY, maxY = math.min(minY, poly[i].y), math.max(maxY, poly[i].y)
		end

		return pos.x >= minX - pad and pos.x <= maxX + pad and pos.y >= minY - pad and pos.y <= maxY + pad
	end,
	GetCenter = function(shape)
		local sum, poly = Vector(0, 0, 0), shape.points
		for i = 1, #poly do
			sum = sum + Vector(poly[i].x, poly[i].y, 0)
		end

		local c = sum / #poly
		c.z = (shape.zMin + shape.zMax) * 0.5
		return c
	end,
	RandomPointInside = function(shape)
		local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
		local poly = shape.points
		for i = 1, #poly do
			minX, maxX = math.min(minX, poly[i].x), math.max(maxX, poly[i].x)
			minY, maxY = math.min(minY, poly[i].y), math.max(maxY, poly[i].y)
		end

		for _ = 1, 12 do
			local p = Vector(math.Rand(minX, maxX), math.Rand(minY, maxY), math.Rand(shape.zMin, shape.zMax))
			if (ix.nbZoneShapes.polygon.ContainsPoint(shape, p)) then return p end
		end

		return ix.nbZoneShapes.polygon.GetCenter(shape)
	end
}

function ix.nbZone.ContainsPoint(shape, pos)
	local h = shape and ix.nbZoneShapes[shape.kind]
	if (!h) then return false end

	return h.ContainsPoint(shape, pos)
end

function ix.nbZone.IsNear(shape, pos, pad)
	local h = shape and ix.nbZoneShapes[shape.kind]
	if (!h) then return false end

	return (h.IsNear or h.ContainsPoint)(shape, pos, pad)
end

function ix.nbZone.GetCenter(shape)
	local h = shape and ix.nbZoneShapes[shape.kind]
	if (!h) then return end

	return h.GetCenter(shape)
end

function ix.nbZone.RandomPointInside(shape)
	local h = shape and ix.nbZoneShapes[shape.kind]
	if (!h) then return end

	return h.RandomPointInside(shape)
end
