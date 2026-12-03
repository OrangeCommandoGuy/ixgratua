ix.nbIdleSpot = ix.nbIdleSpot or {}
ix.nbIdleSpot.spots = ix.nbIdleSpot.spots or {}

function ix.nbIdleSpot.Register(spot)
	ix.nbIdleSpot.spots[spot] = true
end

function ix.nbIdleSpot.Unregister(spot)
	ix.nbIdleSpot.spots[spot] = nil
end

function ix.nbIdleSpot.FindFree(origin, radius, tag)
	local best, bestDist
	local r2 = radius * radius

	for spot in pairs(ix.nbIdleSpot.spots) do
		if (!IsValid(spot) or !spot:IsFree()) then continue end
		if (tag and spot:GetSpotTag() != tag) then continue end

		local d = origin:DistToSqr(spot:GetPos())
		if (d > r2) then continue end

		if (!bestDist or d < bestDist) then
			best, bestDist = spot, d
		end
	end

	return best
end

local function SavePath()
	return "gratua_nb/idlespots_"..game.GetMap()..".json"
end

function ix.nbIdleSpot.Save()
	local data = {}
	for spot in pairs(ix.nbIdleSpot.spots) do
		if (IsValid(spot)) then
			local p, a = spot:GetPos(), spot:GetAngles()
			data[#data + 1] = {
				px = p.x,
				py = p.y,
				pz = p.z,
				ay = a.y,
				tag = spot:GetSpotTag()
			}
		end
	end

	file.CreateDir("gratua_nb")
	file.Write(SavePath(), util.TableToJSON(data, true))

	return #data
end

function ix.nbIdleSpot.Load()
	local raw = file.Read(SavePath(), "DATA")
	if (!raw) then return 0 end

	local data = util.JSONToTable(raw) or {}
	for _, s in ipairs(data) do
		local e = ents.Create("gc_nb_idlespot")
		if (!IsValid(e)) then continue end

		e:SetPos(Vector(s.px, s.py, s.pz))
		e:SetAngles(Angle(0, s.ay, 0))
		e:Spawn()
		e:SetSpotTag(s.tag or "post")
	end

	return #data
end
