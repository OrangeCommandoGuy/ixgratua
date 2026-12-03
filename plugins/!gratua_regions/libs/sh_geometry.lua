ix.region = ix.region or {}
ix.region.geo = ix.region.geo or {}

local mathHuge = math.huge

function ix.region.geo.PointInPolygon(px, py, verts)
	local inside = false
	local n = #verts
	local j = n

	for i = 1, n do
		local vi = verts[i]
		local vj = verts[j]

		if (((vi.y > py) != (vj.y > py))
			and (px < (vj.x - vi.x) * (py - vi.y) / (vj.y - vi.y) + vi.x)) then
			inside = !inside
		end

		j = i
	end

	return inside
end

function ix.region.geo.AABB(verts)
	local minx, miny = mathHuge, mathHuge
	local maxx, maxy = -mathHuge, -mathHuge

	for i = 1, #verts do
		local v = verts[i]
		if (v.x < minx) then
			minx = v.x
		end

		if (v.x > maxx) then
			maxx = v.x
		end

		if (v.y < miny) then
			miny = v.y
		end

		if (v.y > maxy) then
			maxy = v.y
		end
	end

	return {minx = minx, miny = miny, maxx = maxx, maxy = maxy}
end

function ix.region.geo.InAABB(px, py, box)
	return px >= box.minx and px <= box.maxx and py >= box.miny and py <= box.maxy
end

function ix.region.geo.InSphere(pos, center, radius)
	return pos:DistToSqr(center) <= radius * radius
end

function ix.region.geo.Centroid(verts)
	local sx, sy = 0, 0
	local n = #verts
	if (n == 0) then return 0, 0 end

	for i = 1, n do
		sx = sx + verts[i].x
		sy = sy + verts[i].y
	end

	return sx / n, sy / n
end
