ix.event = ix.event or {}

function ix.event.DefPos(def)
	local p = def.pos
	if (isvector(p)) then return p end
	if (istable(p)) then return Vector(p.x or p[1] or 0, p.y or p[2] or 0, p.z or p[3] or 0) end
	return Vector(0, 0, 0)
end

function ix.event.DefAng(def)
	local a = def.ang or def.rot
	if (istable(a)) then return Angle(a.p or a[1] or 0, a.y or a[2] or 0, a.r or a[3] or 0) end
	return Angle(0, 0, 0)
end

function ix.event.ResolveActor(event, ref)
	return ix.meta.event.ResolveActor(event, ref)
end

function ix.event.SpawnEntity(event, def)
	return ix.meta.event.SpawnEntity(event, def)
end

function ix.event.BuildSelectionFilter(selection)
	if (!selection or selection == "" or selection == "all") then return nil end

	local filter = {}

	if (istable(selection)) then
		for _, part in ipairs(selection) do
			filter[tostring(part)] = true
		end
	else
		for _, part in ipairs(string.Explode(",", selection)) do
			filter[string.Trim(part)] = true
		end
	end

	return filter
end

function ix.event.CountSpawnedAlive(event, selection)
	return ix.meta.event.CountSpawnedAlive(event, selection)
end

function ix.event.DespawnSelection(event, selection)
	return ix.meta.event.DespawnSelection(event, selection)
end

function ix.event.ShouldSpawn(def, rng)
	local chance = tonumber(def.spawnChance) or 0
	if (chance <= 0 or chance >= 100) then return true end
	return (rng or math.random)(1, 100) <= chance
end

function ix.event.CoverSpawn(event, candidates)
	return ix.meta.event.CoverSpawn(event, candidates)
end

function ix.event.SpawnSelection(event, selection)
	return ix.meta.event.SpawnSelection(event, selection)
end
