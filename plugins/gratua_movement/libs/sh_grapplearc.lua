ix.movement = ix.movement or {}

local ARC_SCALE = 0.25
local ARC_REFERENCE = 1200
local ARC_MIN = 0.15
local ARC_MAX = 2.5

local BOW_STEPS = {1, 0.55, 0.3, 0.12, 0}
local ARC_CHECKS = 10

function ix.movement.GrappleApex(dist, bow)
	return (dist * ARC_SCALE) * math.Clamp(dist / ARC_REFERENCE, ARC_MIN, ARC_MAX) * (bow or 1)
end

function ix.movement.GrappleArc(from, to, fraction, bow)
	local pos = LerpVector(fraction, from, to)

	pos.z = pos.z + 4 * ix.movement.GrappleApex(from:Distance(to), bow) * fraction * (1 - fraction)

	return pos
end

function ix.movement.GrappleTangent(from, to, fraction, bow)
	local along = to - from

	along.z = along.z + 4 * ix.movement.GrappleApex(from:Distance(to), bow) * (1 - 2 * fraction)

	return along:Angle()
end

function ix.movement.GrappleArcClear(client, from, to, bow)
	local last = from

	for i = 1, ARC_CHECKS - 1 do
		local point = ix.movement.GrappleArc(from, to, i / ARC_CHECKS, bow)
		local tr = util.TraceLine({
			start = last,
			endpos = point,
			filter = client,
			mask = MASK_SOLID_BRUSHONLY
		})

		if (tr.Hit) then return false end

		last = point
	end

	return true
end

function ix.movement.GrappleBow(client, from, to)
	for i = 1, #BOW_STEPS do
		local bow = BOW_STEPS[i]

		if (ix.movement.GrappleArcClear(client, from, to, bow)) then
			return bow
		end
	end

	return nil
end
