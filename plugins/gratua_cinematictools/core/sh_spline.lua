ix.cinematic = ix.cinematic or {}

function ix.cinematic.CatmullRom(p0, p1, p2, p3, t)
	local t2 = t * t
	local t3 = t2 * t

	return (
		(p1 * 2)
		+ (p2 - p0) * t
		+ (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2
		+ (p1 * 3 - p0 - p2 * 3 + p3) * t3
	) * 0.5
end

function ix.cinematic.Hermite(p1, t1, p2, t2, s)
	local s2 = s * s
	local s3 = s2 * s

	return p1 * (2 * s3 - 3 * s2 + 1)
		+ t1 * (s3 - 2 * s2 + s)
		+ p2 * (-2 * s3 + 3 * s2)
		+ t2 * (s3 - s2)
end

function ix.cinematic.HermiteArc(p1, t1, p2, t2, u, n)
	if (p1:DistToSqr(p2) <= 0.04) then return p1 end

	n = n or 16
	u = math.Clamp(u, 0, 1)

	local prev, total = ix.cinematic.Hermite(p1, t1, p2, t2, 0), 0
	local cum = {0}
	for i = 1, n do
		local pt = ix.cinematic.Hermite(p1, t1, p2, t2, i / n)
		total = total + pt:Distance(prev)
		cum[i + 1] = total
		prev = pt
	end

	if (total <= 0) then return ix.cinematic.Hermite(p1, t1, p2, t2, u) end

	local target = u * total
	for i = 1, n do
		if (cum[i + 1] >= target) then
			local seg = cum[i + 1] - cum[i]
			local f = (seg > 1e-6) and (target - cum[i]) / seg or 0
			return ix.cinematic.Hermite(p1, t1, p2, t2, ((i - 1) + f) / n)
		end
	end
	return p2
end

function ix.cinematic.KeyTangent(keys, i, toVector)
	local key = keys[i]
	if (key.tan) then return toVector(key.tan) end

	local prev = keys[i - 1] or key
	local nxt = keys[i + 1] or key
	return (toVector(nxt.v) - toVector(prev.v)) * 0.5
end
