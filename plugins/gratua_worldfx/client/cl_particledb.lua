ix.ambient = ix.ambient or {}

local string = string
local table = table
local pairs = pairs
local ipairs = ipairs
local istable = istable

ix.ambient.particleDB = ix.ambient.particleDB or nil

function ix.ambient.HasParticleDB()
	return istable(PEPlus_PCFsByParticleName) and PEPlus_ReadAndProcessPCFs_StartupHasRun == true
end

local function GroupFor(pcf)
	local games = istable(PEPlus_GamePCFs) and PEPlus_GamePCFs[pcf] or nil

	if (istable(games)) then
		local names = {}

		for game in pairs(games) do names[#names + 1] = tostring(game) end

		if (#names > 0) then
			table.sort(names)

			return table.concat(names, " / ")
		end
	end

	local folder = string.match(pcf, "^particles/([^/]+)/")

	if (folder) then return folder end

	local fileName = string.GetFileFromFilename(pcf) or pcf

	return (string.gsub(fileName, "%.pcf$", ""))
end

function ix.ambient.BuildParticleDB(bForce)
	if (ix.ambient.particleDB and !bForce) then return ix.ambient.particleDB end
	if (!ix.ambient.HasParticleDB()) then return nil end

	local culled = {}

	for pcf, list in pairs(istable(PEPlus_CulledFx) and PEPlus_CulledFx or {}) do
		for _, name in ipairs(istable(list) and list or {}) do
			culled[name] = true
		end
	end

	local entries, byName, groups = {}, {}, {}

	for name, pcfs in pairs(PEPlus_PCFsByParticleName) do
		local pcf = istable(pcfs) and pcfs[1] or pcfs
		if (!isstring(pcf)) then continue end

		local group = GroupFor(pcf)
		local entry = {name = name, pcf = pcf, group = group, culled = culled[name] == true}

		entries[#entries + 1] = entry
		byName[name] = entry
		groups[group] = (groups[group] or 0) + 1
	end

	table.sort(entries, function(a, b) return a.name < b.name end)

	local groupList = {}

	for group, count in pairs(groups) do
		groupList[#groupList + 1] = {name = group, count = count}
	end

	table.sort(groupList, function(a, b)
		if (a.count != b.count) then return a.count > b.count end

		return a.name < b.name
	end)

	ix.ambient.particleDB = {entries = entries, byName = byName, groups = groupList}

	return ix.ambient.particleDB
end

function ix.ambient.IsKnownEffect(name)
	local db = ix.ambient.BuildParticleDB()
	if (!db) then return nil end

	return db.byName[name] != nil
end

function ix.ambient.GetEffectInfo(name)
	local db = ix.ambient.BuildParticleDB()

	return db and db.byName[name] or nil
end

function ix.ambient.SearchEffects(query, group, bIncludeCulled, limit)
	local db = ix.ambient.BuildParticleDB()
	if (!db) then return {}, 0 end

	query = string.lower(string.Trim(query or ""))
	limit = limit or 250

	local out, total = {}, 0

	for _, entry in ipairs(db.entries) do
		if (entry.culled and !bIncludeCulled) then continue end
		if (group and group != "" and entry.group != group) then continue end
		if (query != "" and !string.find(string.lower(entry.name), query, 1, true)) then continue end

		total = total + 1

		if (#out < limit) then
			out[#out + 1] = entry
		end
	end

	return out, total
end
