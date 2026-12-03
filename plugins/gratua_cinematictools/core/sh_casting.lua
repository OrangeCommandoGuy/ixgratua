ix.cinematic = ix.cinematic or {}

ix.cinematic.casting = ix.cinematic.casting or {}

function ix.cinematic.casting.Candidates(players, viewer, modelOf)
	modelOf = modelOf or function(ply) return ply:GetModel() end

	local out = {}
	for _, ply in ipairs(players or {}) do
		if (!ply or ply == viewer) then continue end

		local model = modelOf(ply)
		if (!model or model == "") then continue end

		out[#out + 1] = ply
	end

	return out
end

function ix.cinematic.casting.Shuffle(list, rand)
	rand = rand or math.random

	local out = {}

	for i, v in ipairs(list or {}) do
		out[i] = v
	end

	for i = #out, 2, -1 do
		local j = rand(i)
		out[i], out[j] = out[j], out[i]
	end

	return out
end

function ix.cinematic.casting.NewSheet(viewers, viewer, rand, modelOf)
	return {
		order = ix.cinematic.casting.Shuffle(ix.cinematic.casting.Candidates(viewers, viewer, modelOf), rand),
		taken = 0
	}
end

function ix.cinematic.casting.SheetsFor(viewers, rand, modelOf)
	local out = {}
	for _, viewer in ipairs(viewers or {}) do
		if (viewer) then
			out[viewer] = ix.cinematic.casting.NewSheet(viewers, viewer, rand, modelOf)
		end
	end

	return out
end

function ix.cinematic.casting.Draw(sheet)
	if (!sheet) then return nil end

	sheet.taken = sheet.taken + 1

	return sheet.order[sheet.taken]
end

function ix.cinematic.casting.Remaining(sheet)
	if (!sheet) then return 0 end
	return math.max(0, #sheet.order - sheet.taken)
end

function ix.cinematic.casting.Demand(tl)
	local n = 0
	for _, obj in ipairs((tl and tl.objects) or {}) do
		if (obj.kind != "camera" and obj.bindOther and !obj.bindPlayer) then
			n = n + 1
		end
	end

	return n
end

function ix.cinematic.casting.Shortfall(tl, viewerCount)
	return math.max(0, ix.cinematic.casting.Demand(tl) - math.max(0, (viewerCount or 0) - 1))
end

function ix.cinematic.casting.NeedsViewers(tl)
	local demand = ix.cinematic.casting.Demand(tl)
	return (demand > 0) and (demand + 1) or 0
end
