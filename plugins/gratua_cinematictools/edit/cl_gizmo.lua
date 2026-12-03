local Vector = Vector
local math_max = math.max
local math_abs = math.abs
local ipairs = ipairs
local math_cos = math.cos
local math_sin = math.sin
local util_IntersectRayWithPlane = util.IntersectRayWithPlane
local math_atan2 = math.atan2
local surface_SetDrawColor = surface.SetDrawColor
local surface_DrawRect = surface.DrawRect
local ix = ix
local string_upper = string.upper
local surface_DrawLine = surface.DrawLine
local surface_DrawOutlinedRect = surface.DrawOutlinedRect

ix.cinematic = ix.cinematic or {}

ix.cinematic.gizmo = ix.cinematic.gizmo or {}

ix.cinematic.gizmo.AXES = {
	{
		id = "x",
		dir = Vector(1, 0, 0),
		colour = "red"
	},
	{
		id = "y",
		dir = Vector(0, 1, 0),
		colour = "green"
	},
	{
		id = "z",
		dir = Vector(0, 0, 1),
		colour = "cyan"
	}
}

ix.cinematic.gizmo.RING_SEGMENTS = 48

function ix.cinematic.gizmo.HandleLength(origin, eyePos)
	return math_max(14, eyePos:Distance(origin) * 0.13)
end

function ix.cinematic.gizmo.AxisColour(id)
	local c = ix.gratua.colors
	if (id == "x") then return c.redHot end
	if (id == "y") then return c.tx end

	return c.redMid
end

ix.cinematic.gizmo.MIN_AXIS_DENOM = 0.02

function ix.cinematic.gizmo.AxisParam(origin, dir, rayStart, rayDir)
	local w0 = origin - rayStart
	local b = dir:Dot(rayDir)
	local denom = 1 - b * b
	if (math_abs(denom) < ix.cinematic.gizmo.MIN_AXIS_DENOM) then return 0, false end

	return (b * rayDir:Dot(w0) - dir:Dot(w0)) / denom, true
end

function ix.cinematic.gizmo.HitAxis(origin, mx, my, eyePos, tol)
	tol = tol or 11
	local length = ix.cinematic.gizmo.HandleLength(origin, eyePos)

	local best, bestDist
	for _, axis in ipairs(ix.cinematic.gizmo.AXES) do
		for step = 3, 10 do
			local point = (origin + axis.dir * length * (step / 10)):ToScreen()
			if (!point.visible) then continue end

			local d = (point.x - mx) ^ 2 + (point.y - my) ^ 2

			if (d <= tol * tol and (!bestDist or d < bestDist)) then
				best, bestDist = axis, d
			end
		end
	end

	return best
end

function ix.cinematic.gizmo.Rings(ang)
	local c = ix.gratua.colors
	return {
		{
			comp = "y",
			normal = Vector(0, 0, 1),
			u = Vector(1, 0, 0),
			v = Vector(0, 1, 0),
			colour = c.redHot,
			label = "YAW"
		},
		{
			comp = "p",
			normal = ang:Right(),
			u = ang:Forward(),
			v = ang:Up(),
			colour = c.tx,
			label = "PITCH"
		},
		{
			comp = "r",
			normal = ang:Forward(),
			u = ang:Right(),
			v = ang:Up(),
			colour = c.redMid,
			label = "ROLL"
		}
	}
end

function ix.cinematic.gizmo.HitRing(centre, radius, ang, mx, my, tol)
	tol = tol or 12
	local best, bestDist

	for _, ring in ipairs(ix.cinematic.gizmo.Rings(ang)) do
		for i = 0, ix.cinematic.gizmo.RING_SEGMENTS - 1 do
			local theta = i / ix.cinematic.gizmo.RING_SEGMENTS * math.pi * 2
			local point = (centre + (ring.u * math_cos(theta) + ring.v * math_sin(theta)) * radius):ToScreen()
			if (!point.visible) then continue end

			local d = (point.x - mx) ^ 2 + (point.y - my) ^ 2

			if (d <= tol * tol and (!bestDist or d < bestDist)) then
				best, bestDist = ring, d
			end
		end
	end

	return best
end

function ix.cinematic.gizmo.RingAngle(ring, centre, rayStart, rayDir)
	local hit = util_IntersectRayWithPlane(rayStart, rayDir, centre, ring.normal)
	if (!hit) then return nil end

	local d = hit - centre

	return math_atan2(d:Dot(ring.v), d:Dot(ring.u))
end

function ix.cinematic.gizmo.DrawAxes(origin, eyePos, hovered)
	local gc = ix.gratua
	local screen = origin:ToScreen()
	if (!screen.visible) then return end

	local length = ix.cinematic.gizmo.HandleLength(origin, eyePos)

	surface_SetDrawColor(gc.colors.tx)
	surface_DrawRect(screen.x - gc.Scale(3), screen.y - gc.Scale(3), gc.Scale(6), gc.Scale(6))

	for _, axis in ipairs(ix.cinematic.gizmo.AXES) do
		local tip = (origin + axis.dir * length):ToScreen()
		if (tip.visible) then
			local on = (hovered == axis.id)
			local colour = ix.cinematic.gizmo.AxisColour(axis.id)
			ix.cinematic.DrawThickLine(
				screen.x,
				screen.y,
				tip.x,
				tip.y,
				gc.Scale(on and 4 or 2.5),
				gc.WithAlpha(colour, on and 255 or 205)
			)

			local box = gc.Scale(on and 6 or 4)
			surface_SetDrawColor(colour)
			surface_DrawRect(tip.x - box, tip.y - box, box * 2, box * 2)

			gc.DrawText(
				string_upper(axis.id),
				gc.GetFont("label", on and 15 or 12),
				tip.x,
				tip.y - box - gc.Scale(9),
				colour,
				TEXT_ALIGN_CENTER,
				TEXT_ALIGN_CENTER
			)
		end
	end
end

function ix.cinematic.gizmo.DrawRings(centre, radius, ang, hovered)
	local gc = ix.gratua

	for _, ring in ipairs(ix.cinematic.gizmo.Rings(ang)) do
		local on = (hovered == ring.comp)
		local prev

		for i = 0, ix.cinematic.gizmo.RING_SEGMENTS do
			local theta = i / ix.cinematic.gizmo.RING_SEGMENTS * math.pi * 2
			local point = (centre + (ring.u * math_cos(theta) + ring.v * math_sin(theta)) * radius):ToScreen()
			if (prev and prev.visible and point.visible) then
				ix.cinematic.DrawThickLine(
					prev.x,
					prev.y,
					point.x,
					point.y,
					gc.Scale(on and 3.5 or 2),
					gc.WithAlpha(ring.colour, on and 255 or 170)
				)
			end

			prev = point
		end

		if (on) then
			local label = (centre + ring.u * radius):ToScreen()
			if (label.visible) then
				gc.DrawText(
					ring.label,
					gc.GetFont("label", 12),
					label.x,
					label.y - gc.Scale(12),
					ring.colour,
					TEXT_ALIGN_CENTER,
					TEXT_ALIGN_CENTER
				)
			end
		end
	end
end

function ix.cinematic.gizmo.DrawPath(points, colour, alpha)
	local prev
	surface_SetDrawColor(ix.gratua.WithAlpha(colour, alpha or 190))

	for _, world in ipairs(points or {}) do
		local point = world:ToScreen()
		if (point.visible) then
			if (prev) then
				surface_DrawLine(prev.x, prev.y, point.x, point.y)
			end

			prev = point
		else
			prev = nil
		end
	end
end

function ix.cinematic.gizmo.DrawMarkers(points, colour, radius, highlight)
	local gc = ix.gratua
	radius = radius or gc.Scale(3)

	for index, world in ipairs(points or {}) do
		local point = world:ToScreen()
		if (point.visible) then
			local on = (highlight == index)
			local r = on and radius * 1.6 or radius
			surface_SetDrawColor(on and gc.colors.tx or colour)
			surface_DrawRect(point.x - r, point.y - r, r * 2, r * 2)
			surface_SetDrawColor(gc.colors.ink)
			surface_DrawOutlinedRect(point.x - r, point.y - r, r * 2, r * 2, 1)
		end
	end
end

function ix.cinematic.gizmo.HitPoints(points, mx, my, tol)
	tol = tol or 10
	local best, bestDist

	for index, world in ipairs(points or {}) do
		local point = world:ToScreen()
		if (point.visible) then
			local d = (point.x - mx) ^ 2 + (point.y - my) ^ 2

			if (d <= tol * tol and (!bestDist or d < bestDist)) then
				best, bestDist = index, d
			end
		end
	end

	return best
end
