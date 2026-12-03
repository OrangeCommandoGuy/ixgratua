ix.storyadmin = ix.storyadmin or {}

ix.storyadmin.dialogueRing = ix.storyadmin.dialogueRing or ix.storyadmin.NewRing(ix.storyadmin.MAX_RECORDS)
ix.storyadmin.questRing = ix.storyadmin.questRing or ix.storyadmin.NewRing(ix.storyadmin.MAX_RECORDS)
ix.storyadmin.trails = ix.storyadmin.trails or {}
ix.storyadmin.sessions = ix.storyadmin.sessions or {}

local REFRESH_COOLDOWN = 0.5
local NAME_CACHE_TIME = 60

ix.storyadmin.names = ix.storyadmin.names or {}

function ix.storyadmin.RefreshNames(callback)
	if (ix.storyadmin.namesAt and ix.storyadmin.namesAt > CurTime() - NAME_CACHE_TIME) then
		return callback()
	end

	local query = mysql:Select("ix_characters")
	query:Select("id")
	query:Select("name")
	query:Select("steamid")
	query:Where("schema", Schema.folder)
	query:Callback(function(result)
		for _, row in ipairs(result or {}) do
			local id = tonumber(row.id)

			if (id) then
				ix.storyadmin.names[id] = {name = tostring(row.name or "?"), steamID = row.steamid}
			end
		end

		ix.storyadmin.namesAt = CurTime()
		callback()
	end)
	query:Execute()
end

function ix.storyadmin.CharName(charID)
	charID = tonumber(charID)
	if (!charID) then
		return nil
	end

	local character = ix.char.loaded[charID]
	if (character) then
		return character:GetName()
	end

	local cached = ix.storyadmin.names[charID]
	return cached and cached.name or nil
end

function ix.storyadmin.CharSteamID(charID)
	local cached = ix.storyadmin.names[tonumber(charID) or 0]
	return cached and cached.steamID or nil
end

function ix.storyadmin.CanManage(client)
	if (!IsValid(client) or !client:IsAdmin()) then
		return false
	end

	return CAMI.PlayerHasAccess(client, "Helix - Manage Story")
end

function ix.storyadmin.TrailKey(charID, questID)
	return tostring(charID)..":"..tostring(questID)
end

function ix.storyadmin.GetTrail(charID, questID)
	return ix.storyadmin.trails[ix.storyadmin.TrailKey(charID, questID)]
end

function ix.storyadmin.ClearTrail(charID, questID)
	ix.storyadmin.trails[ix.storyadmin.TrailKey(charID, questID)] = nil
end

function ix.storyadmin.ClearTrails(charID)
	local prefix = tostring(charID)..":"
	local width = #prefix
	local count = 0

	for key in pairs(ix.storyadmin.trails) do
		if (string.sub(key, 1, width) == prefix) then
			ix.storyadmin.trails[key] = nil
			count = count + 1
		end
	end

	return count
end

function ix.storyadmin.FactionName(index)
	local faction = ix.faction.indices[tonumber(index) or 0]

	return faction and faction.name or nil
end

function ix.storyadmin.EntityLabel(entity)
	if (!IsValid(entity)) then
		return nil
	end

	return entity:IsPlayer() and entity:Nick() or entity:GetClass()
end

function ix.storyadmin.MissingQuestView(questID, nodeID)
	return {
		id = questID,
		name = questID,
		node = nodeID,
		nodeType = "missing",
		objectives = {},
		vars = {},
		percent = 0,
		stageCount = 0
	}
end

function ix.storyadmin.QuestViewOptions()
	return {
		objectives = function(node) return ix.quest:GetObjectiveList(node) end,
		max = function(sub) return ix.quest:GetObjectiveMax(sub.objective, sub.args) end,
		name = function(sub)
			local objective = ix.quest:GetObjective(sub.objective)
			return objective and objective.name or sub.objective
		end,
		passive = function(sub) return !ix.quest:IsObjectiveRequired(sub) and sub.optional != true end
	}
end

function ix.storyadmin.SortedKeys(tbl)
	local out = {}

	for key in pairs(istable(tbl) and tbl or {}) do
		out[#out + 1] = tostring(key)
	end

	table.sort(out)

	return out
end

ix.storyadmin.SKIP_DATA_KEYS = {
	ixActiveQuests = true,
	ixFinishedQuests = true,
	ixAbandonedQuests = true,
	ixQuestFlags = true,
	ixPinnedQuest = true
}

function ix.storyadmin.FlagList(tbl)
	local out = {}

	for key, value in pairs(istable(tbl) and tbl or {}) do
		out[#out + 1] = {key = tostring(key), value = tostring(value)}
	end

	table.sort(out, function(a, b) return a.key < b.key end)

	return out
end

function ix.storyadmin.DataList(tbl)
	local out = {}

	for key, value in pairs(istable(tbl) and tbl or {}) do
		if (!ix.storyadmin.SKIP_DATA_KEYS[key]) then
			out[#out + 1] = {
				key = tostring(key),
				value = istable(value) and util.TableToJSON(value) or tostring(value),
				structured = istable(value) or nil
			}
		end
	end

	table.sort(out, function(a, b) return a.key < b.key end)

	return out
end

function ix.storyadmin.SessionsFor(client)
	if (!IsValid(client) or !ix.dialogues or !istable(ix.dialogues.active)) then
		return {}
	end

	local out = {}

	for _, session in pairs(ix.dialogues.active) do
		local entry = session:BuildStoryRole(client)

		if (entry) then
			out[#out + 1] = entry
		end
	end

	table.sort(out, function(a, b) return (a.uid or 0) < (b.uid or 0) end)

	return out
end

function ix.storyadmin.BuildCrewSection()
	if (!ix.crew or !istable(ix.crew.list)) then
		return {}
	end

	local out = {}

	for _, crew in pairs(ix.crew.list) do
		out[#out + 1] = crew:BuildStoryEntry()
	end

	table.sort(out, function(a, b) return tostring(a.name) < tostring(b.name) end)

	return out
end

function ix.storyadmin.BuildDialogueSection()
	if (!ix.dialogues or !istable(ix.dialogues.active)) then
		return {}
	end

	local out = {}

	for _, session in pairs(ix.dialogues.active) do
		out[#out + 1] = session:BuildStoryEntry()
	end

	table.sort(out, function(a, b) return (a.uid or 0) < (b.uid or 0) end)

	return out
end

function ix.storyadmin.BuildRecordHeaders()
	local merged = ix.storyadmin.MergeRings({ix.storyadmin.dialogueRing, ix.storyadmin.questRing})
	local out = {}

	for _, record in ipairs(merged) do
		out[#out + 1] = ix.storyadmin.RecordHeader(record)
	end

	return out
end

function ix.storyadmin.FindRecord(serial)
	if (!tonumber(serial)) then
		return nil
	end

	for _, ring in ipairs({ix.storyadmin.dialogueRing, ix.storyadmin.questRing}) do
		for _, record in ipairs(ix.storyadmin.RingList(ring)) do
			if (record.serial == serial) then
				return record
			end
		end
	end

	return nil
end

function ix.storyadmin.BuildSnapshot()
	return {
		time = os.time(),
		accounts = ix.storyadmin.BuildAccountSection(),
		crews = ix.storyadmin.BuildCrewSection(),
		dialogues = ix.storyadmin.BuildDialogueSection(),
		records = ix.storyadmin.BuildRecordHeaders()
	}
end

function ix.storyadmin.CodexOverrides(overrides)
	local granted, revoked = {}, {}

	for id, state in pairs(istable(overrides) and overrides or {}) do
		if (state == true or state == "true") then
			granted[#granted + 1] = tostring(id)
		else
			revoked[#revoked + 1] = tostring(id)
		end
	end

	table.sort(granted)
	table.sort(revoked)

	return {granted = granted, revoked = revoked}
end

function ix.storyadmin.BuildRegistry()
	local quests = {}
	for id, def in pairs(ix.quest.definitions or {}) do
		quests[#quests + 1] = {id = id, name = def.name or id, crewQuest = def.bCrewQuest or nil}
	end

	table.sort(quests, function(a, b) return a.name < b.name end)

	local codex = {}

	for id, entry in pairs(ix.codex and ix.codex.GetAll() or {}) do
		codex[#codex + 1] = {
			id = id,
			title = entry:GetTitle(),
			category = entry:GetCategory(),
			draft = entry:IsDraft() or nil,
			order = entry:GetOrder(),
			faction = (entry:GetAudience().mode == "faction") and entry:GetAudience().faction or nil
		}
	end

	table.sort(codex, function(a, b)
		if (a.category != b.category) then
			return a.category < b.category
		end

		if (a.order != b.order) then
			return a.order < b.order
		end

		return a.title < b.title
	end)

	local dialogues = {}
	for _, id in ipairs(ix.dialogues:GetDialogueIDs()) do
		dialogues[#dialogues + 1] = id
	end

	table.sort(dialogues)

	local fields = {}
	ix.storyadmin.EachCharField(function(key, spec)
		fields[#fields + 1] = {key = key, kind = spec:GetKind()}
	end)

	table.sort(fields, function(a, b) return a.key < b.key end)

	local factions = {}
	for index, faction in pairs(ix.faction.indices) do
		factions[#factions + 1] = {index = index, name = faction.name}
	end

	table.sort(factions, function(a, b) return tostring(a.name) < tostring(b.name) end)

	local ranks = {}
	if (ix.crew and isfunction(ix.crew.DefaultRanks)) then
		for id, rank in pairs(ix.crew:DefaultRanks()) do
			ranks[#ranks + 1] = {id = id, name = rank.name or id}
		end

		table.sort(ranks, function(a, b) return a.id < b.id end)
	end

	return {
		quests = quests,
		codex = codex,
		dialogues = dialogues,
		charFields = fields,
		factions = factions,
		ranks = ranks
	}
end

function ix.storyadmin.Grant(client)
	if (!ix.storyadmin.CanManage(client)) then
		return
	end

	ix.storyadmin.RefreshNames(function()
		if (!IsValid(client)) then
			return
		end

		ix.storyadmin.RefreshRoster(function()
			if (!IsValid(client)) then
				return
			end

			local payload = ix.storyadmin.BuildSnapshot()
			payload.registry = ix.storyadmin.BuildRegistry()

			netstream.Start(client, "ixStoryAdminOpen", payload)
		end)
	end)
end

netstream.Hook("ixStoryAdminRefresh", function(client)
	if (!ix.storyadmin.CanManage(client)) then
		return
	end

	if ((client.ixStoryAdminNext or 0) > CurTime()) then
		return
	end

	client.ixStoryAdminNext = CurTime() + REFRESH_COOLDOWN
	netstream.Start(client, "ixStoryAdminSnapshot", ix.storyadmin.BuildSnapshot())

	ix.storyadmin.RefreshRoster(function() end)
end)

netstream.Hook("ixStoryAdminRecord", function(client, serial)
	if (!ix.storyadmin.CanManage(client)) then
		return
	end

	local record = ix.storyadmin.FindRecord(tonumber(serial))
	if (record) then
		netstream.Start(client, "ixStoryAdminRecordData", record)
	end
end)
