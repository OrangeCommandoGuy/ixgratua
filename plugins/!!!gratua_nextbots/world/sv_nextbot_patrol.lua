ix.nbPatrol = ix.nbPatrol or {}
ix.nbPatrol.aiNodes = ix.nbPatrol.aiNodes or {}
ix.nbPatrol.routes = ix.nbPatrol.routes or {}

function ix.nbPatrol.RecordNode(pos)
	if (!isvector(pos) or pos == vector_origin) then return end
	ix.nbPatrol.aiNodes[#ix.nbPatrol.aiNodes + 1] = pos
end

function ix.nbPatrol.OnEntityCreated(ent)
	if (!IsValid(ent)) then return end
	if (string.sub(ent:GetClass() or "", 1, 9) != "info_node") then return end

	local pos = ent:GetPos()
	if (pos != vector_origin) then
		ix.nbPatrol.RecordNode(pos)
	else
		timer.Simple(0, function()
			if (IsValid(ent)) then
				ix.nbPatrol.RecordNode(ent:GetPos())
			end
		end)
	end
end

function ix.nbPatrol.GetFallbackRoute(origin, count)
	count = count or 6

	local pool = {}
	if (#ix.nbPatrol.aiNodes > 0) then
		for _, p in ipairs(ix.nbPatrol.aiNodes) do
			pool[#pool + 1] = p
		end
	elseif (navmesh.IsLoaded()) then
		for _, area in ipairs(navmesh.Find(origin, 2500, 64, 250)) do
			pool[#pool + 1] = area:GetCenter()
		end
	end

	if (#pool == 0) then return end

	local route, used, cur = {}, {}, origin

	for _ = 1, math.min(count, #pool) do
		local best, bestI, bestD
		for j, p in ipairs(pool) do
			if (used[j]) then continue end

			local d = cur:DistToSqr(p)
			if (!bestD or d < bestD) then
				best, bestI, bestD = p, j, d
			end
		end

		if (!best) then break end

		used[bestI] = true
		route[#route + 1] = best
		cur = best
	end

	return route
end

local function SavePath()
	return "gratua_nb/patrol_"..game.GetMap()..".json"
end

function ix.nbPatrol.Save()
	local data = {}

	for _, route in ipairs(ix.nbPatrol.routes) do
		local pts = {}

		for _, p in ipairs(route) do
			pts[#pts + 1] = {p.x, p.y, p.z}
		end

		data[#data + 1] = pts
	end

	file.CreateDir("gratua_nb")
	file.Write(SavePath(), util.TableToJSON(data))
end

function ix.nbPatrol.AddRoute(points)
	if (!points or #points < 2) then return end

	ix.nbPatrol.routes[#ix.nbPatrol.routes + 1] = points
	ix.nbPatrol.Save()

	return #ix.nbPatrol.routes
end

function ix.nbPatrol.GetNearestRoute(origin)
	local best, bestD

	for _, route in ipairs(ix.nbPatrol.routes) do
		if (#route == 0) then continue end

		local d = origin:DistToSqr(route[1])
		if (!bestD or d < bestD) then
			best, bestD = route, d
		end
	end

	return best
end

function ix.nbPatrol.Load()
	local raw = file.Read(SavePath(), "DATA")
	if (!raw) then return end

	ix.nbPatrol.routes = {}

	for _, pts in ipairs(util.JSONToTable(raw) or {}) do
		local route = {}

		for _, p in ipairs(pts) do
			route[#route + 1] = Vector(p[1], p[2], p[3])
		end

		ix.nbPatrol.routes[#ix.nbPatrol.routes + 1] = route
	end
end
