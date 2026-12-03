ix.nbDangers = ix.nbDangers or {}
ix.nbDangers.list = ix.nbDangers.list or {}

local DANGER_PATTERNS = {"grenade", "frag", "rpg_missile", "rocket", "_ball", "haywire", "sonic", "mine", "thrown"}

local function IsDanger(class)
	class = string.lower(class or "")

	for _, p in ipairs(DANGER_PATTERNS) do
		if (string.find(class, p, 1, true)) then return true end
	end

	return false
end

function ix.nbDangers.RegisterPattern(pattern)
	DANGER_PATTERNS[#DANGER_PATTERNS + 1] = string.lower(pattern)
end

function ix.nbDangers.Add(ent)
	if (IsValid(ent)) then
		ix.nbDangers.list[ent] = true
	end
end

function ix.nbDangers.OnEntityCreated(ent)
	if (IsValid(ent) and IsDanger(ent:GetClass())) then
		ix.nbDangers.list[ent] = true
		ix.nbDangers.Dispatch(ent)
	end
end

function ix.nbDangers.OnEntityRemoved(ent)
	ix.nbDangers.list[ent] = nil
end

ix.nbDangers.reflexRadius = 560
ix.nbDangers.reflexCap = 16

local reflexScratch = {}

function ix.nbDangers.Dispatch(ent)
	if (!ix.nextbotManager or !ix.nextbotManager.GetBotsInRadius) then return end

	local pos = ent:GetPos()
	local bots = ix.nextbotManager.GetBotsInRadius(pos, ix.nbDangers.reflexRadius, ix.nbDangers.reflexCap, reflexScratch)

	for i = 1, #bots do
		local bot = bots[i]

		if (bot:Health() > 0 and bot.OnDangerReflex
			and (!ix.nbLab or ix.nbLab.CanInteract(bot, ent))) then
			local seen = bot.nbDangerSeen

			if (!seen) then
				seen = setmetatable({}, {__mode = "k"})
				bot.nbDangerSeen = seen
			end

			if (!seen[ent]) then
				seen[ent] = true
				bot:OnDangerReflex(ent, pos)
			end
		end
	end
end

if (timer and timer.Create) then
	timer.Create("ixNbDangerPulse", 0.25, 0, function()
		local list = ix.nbDangers.list
		if (next(list) == nil) then return end

		for ent in pairs(list) do
			if (IsValid(ent)) then
				ix.nbDangers.Dispatch(ent)
			else
				list[ent] = nil
			end
		end
	end)
end

function ix.nbDangers.GetNearest(pos, radius, observer)
	local best, bestDistSqr = nil, radius * radius

	for ent in pairs(ix.nbDangers.list) do
		if (!IsValid(ent)) then
			ix.nbDangers.list[ent] = nil
			continue
		end

		if (ix.nbLab and !ix.nbLab.CanInteract(observer, ent)) then continue end

		local d = pos:DistToSqr(ent:GetPos())
		if (d < bestDistSqr) then
			best, bestDistSqr = ent, d
		end
	end

	return best
end
