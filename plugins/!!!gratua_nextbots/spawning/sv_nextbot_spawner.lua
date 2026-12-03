ix.nbSpawner = ix.nbSpawner or {}

function ix.nbSpawner.SnapToGround(pos)
	local tr = util.TraceLine({
		start = pos + Vector(0, 0, 64),
		endpos = pos - Vector(0, 0, 512),
		mask = MASK_SOLID_BRUSHONLY
	})

	if (tr.StartSolid or !tr.Hit) then return end

	local ground = tr.HitPos

	if (navmesh.IsLoaded()) then
		local area = navmesh.GetNearestNavArea(ground + Vector(0, 0, 16), false, 200)
		if (!IsValid(area)) then return end

		return area:GetClosestPointOnArea(ground) + Vector(0, 0, 8)
	end

	return ground + Vector(0, 0, 8)
end

local function CandidatePoint(center, radius)
	local p = center + VectorRand() * radius
	p.z = center.z

	return ix.nbSpawner.SnapToGround(p) or center
end

function ix.nbSpawner.IsHiddenFromPlayers(pos)
	local bsp = NikNaks and NikNaks.CurrentMap
	local check = pos + Vector(0, 0, 40)

	for _, ply in player.Iterator() do
		if (!ply:Alive()) then continue end

		local eye = ply:EyePos()
		local toPos = check - eye
		local dist = toPos:Length()

		if (dist > 0 and ply:EyeAngles():Forward():Dot(toPos / dist) < 0.26) then continue end

		if (bsp and !bsp:PVSCheck(eye, check)) then continue end

		if (!util.TraceLine({
			start = eye,
			endpos = check,
			filter = ply,
			mask = MASK_SOLID_BRUSHONLY
		}).Hit) then
			return false
		end
	end

	return true
end

function ix.nbSpawner.FindSpawnPos(center, radius)
	local fallback

	for attempt = 1, 10 do
		local pos = CandidatePoint(center, radius)
		fallback = pos

		if (ix.nbSpawner.IsHiddenFromPlayers(pos)) then
			return pos
		end
	end

	return fallback or center
end

function ix.nbSpawner.FreePos(pos, bot)
	local free = bot.FindFreeHullPos and bot:FindFreeHullPos(pos)

	if (!free) then
		ErrorNoHalt("[gratua_nextbots] no free hull position for "..tostring(bot).." at "..tostring(pos).."\n")

		return pos
	end

	return free
end

function ix.nbSpawner.IsNextbotClass(class)
	return scripted_ents.IsBasedOn(class, "nb_core") and list.Get("NPC")[class] != nil
end

local spawnTick, spawnedThisTick = -1, 0

function ix.nbSpawner.CanSpawnMore()
	local governor = ix.nextbotGovernor

	if (governor and governor.SpawnsAllowed and !governor.SpawnsAllowed()) then
		return false
	end

	local maxBots = ix.config.Get("nbMaxBots", 48)

	if (maxBots > 0 and table.Count(ix.nextbotManager.GetBots()) >= maxBots) then
		return false
	end

	local tick = engine.TickCount()

	if (tick != spawnTick) then
		spawnTick = tick
		spawnedThisTick = 0
	end

	return spawnedThisTick < math.max(1, ix.config.Get("nbMaxSpawnPerTick", 3))
end

function ix.nbSpawner.Spawn(class, pos, faction, options)
	if (!ix.nbSpawner.IsNextbotClass(class)) then return nil, "class" end
	if (!ix.nbSpawner.CanSpawnMore()) then return nil, "spawnRefused" end

	options = options or {}
	local run = options.labRun
	if (run and (!ix.nbLab
		or ix.nbLab.active != run
		or !run:IsCurrent(options.labGeneration)
		or run.state != "spawning"
		or !ix.nbLab.Integer(options.labActorID, 1)
		or class != "nb_darver_grunt")) then
		return nil, "generation"
	end

	local bot = ents.Create(class)
	if (!IsValid(bot)) then return nil, "create" end
	if (run and !run:Track(bot, options.labActorID)) then
		bot:Remove()
		return nil, "ownership"
	end

	spawnedThisTick = spawnedThisTick + 1
	bot:SetPos(pos)
	if (run) then
		bot.isFriendlyToPlayers = true
		bot.targetsNPCs = false
		bot:SetFaction(faction)
		local ok = pcall(function()
			bot:Spawn()
			bot:Activate()
			bot:SetPos(ix.nbSpawner.FreePos(pos, bot))
		end)
		if (!ok) then return nil, "spawnError" end
	else
		bot:Spawn()
		bot:Activate()
		bot:SetPos(ix.nbSpawner.FreePos(pos, bot))
	end

	if (faction) then
		bot:SetFaction(faction)
	end

	if (options.friendlyToPlayers != nil) then
		bot.isFriendlyToPlayers = options.friendlyToPlayers
	end

	if (options.targetsNPCs) then
		bot.targetsNPCs = true
	end

	bot.idleHomePos = pos

	if (options.guardRadius) then
		bot.idleWanderRadius = options.guardRadius
	end

	return bot
end

function ix.nbSpawner.SpawnSquad(class, center, count, faction, options)
	options = options or {}
	local spread = options.spread or (60 + 15 * count)
	local spawned = {}
	local squad

	for i = 1, count do
		local bot = ix.nbSpawner.Spawn(class, ix.nbSpawner.FindSpawnPos(center, spread), faction, options)
		if (IsValid(bot)) then
			spawned[#spawned + 1] = bot

			if (ix.nbSquad) then
				if (!squad or squad:IsFull()) then
					squad = ix.nbSquad.Create(options.maxSquad or bot.maxSquad)
				end

				squad:AddMember(bot)
			end
		end
	end

	return spawned
end

function ix.nbSpawner.CountFaction(faction)
	local n = 0

	for bot in pairs(ix.nextbotManager.GetBots()) do
		if (IsValid(bot) and bot:Health() > 0 and (!faction or bot:GetFaction() == faction)) then
			n = n + 1
		end
	end

	return n
end

function ix.nbSpawner.Clear()
	local removed = 0

	for bot in pairs(ix.nextbotManager.GetBots()) do
		if (IsValid(bot)) then
			bot:Remove()
			removed = removed + 1
		end
	end

	return removed
end

ix.nbSpawner.director = ix.nbSpawner.director or {active = false}

function ix.nbSpawner.StartDirector(class, faction, cap, anchor)
	local d = ix.nbSpawner.director
	d.active, d.class, d.faction, d.cap, d.anchor = true, class, faction, cap, anchor

	timer.Create("ixNbDirector", 5, 0, function()
		if (!d.active) then
			timer.Remove("ixNbDirector")
			return
		end

		local deficit = d.cap - ix.nbSpawner.CountFaction(d.faction)
		if (deficit <= 0) then return end

		ix.nbSpawner.SpawnSquad(d.class, d.anchor, math.min(deficit, 5), d.faction, {guardRadius = 1500})
	end)
end

function ix.nbSpawner.StopDirector()
	ix.nbSpawner.director.active = false
	timer.Remove("ixNbDirector")
end
