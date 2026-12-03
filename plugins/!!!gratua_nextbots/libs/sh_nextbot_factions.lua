D_NB_ALLY = 1
D_NB_ENEMY = 2
D_NB_NEUTRAL = 3

ix.nbFactions = ix.nbFactions or {}
ix.nbFactions.list = ix.nbFactions.list or {}

function ix.nbFactions.Register(id, relations, default)
	ix.nbFactions.list[id] = {
		relations = relations or {},
		default = default or D_NB_NEUTRAL
	}
end

function ix.nbFactions.Exists(id)
	return ix.nbFactions.list[id] != nil
end

function ix.nbFactions.GetRelation(factionA, factionB)
	if (factionA == factionB) then return D_NB_ALLY end

	local def = ix.nbFactions.list[factionA]
	if (!def) then return D_NB_NEUTRAL end

	return def.relations[factionB] or def.default
end

ix.nbFactions.Register("nb_faction", {}, D_NB_NEUTRAL)

ix.nbFactions.Register("red", {blue = D_NB_ENEMY})
ix.nbFactions.Register("blue", {red = D_NB_ENEMY})
