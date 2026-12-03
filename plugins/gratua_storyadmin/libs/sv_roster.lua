local ROSTER_CACHE_TIME = 30

ix.storyadmin.roster = ix.storyadmin.roster or {accounts = {}, byChar = {}, byAccount = {}, at = 0}

function ix.storyadmin.InvalidateRoster()
	ix.storyadmin.roster.at = 0
end

local function Decode(raw)
	if (!isstring(raw) or raw == "" or raw == "NULL") then
		return {}
	end

	local decoded = util.JSONToTable(raw)
	return istable(decoded) and decoded or {}
end

local function OfflineCharacter(row, data)
	local entry = {
		charID = tonumber(row.id) or 0,
		name = tostring(row.name or "?"),
		steamID = row.steamid,
		offline = true,
		faction = ix.storyadmin.FactionName(row.faction),
		factionIndex = tonumber(row.faction),
		money = tonumber(row.money),
		description = row.description,
		model = row.model,
		createTime = tonumber(row.create_time),
		lastJoin = tonumber(row.last_join_time),
		pinned = data.ixPinnedQuest,
		finishedList = ix.storyadmin.SortedKeys(data.ixFinishedQuests),
		abandoned = ix.storyadmin.SortedKeys(data.ixAbandonedQuests),
		codex = ix.storyadmin.CodexOverrides(data.ixCodexOverrides),
		flags = ix.storyadmin.FlagList(data.ixQuestFlags),
		data = ix.storyadmin.DataList(data),
		quests = {},
		sessions = {}
	}

	entry.finished = #entry.finishedList

	for questID, runtime in pairs(istable(data.ixActiveQuests) and data.ixActiveQuests or {}) do
		if (istable(runtime)) then
			ix.quest:NormalizeRuntime(runtime)

			local def = ix.quest:Get(questID)

			if (def) then
				entry.quests[#entry.quests + 1] = ix.storyadmin.BuildQuestView(def, runtime,
					ix.storyadmin.QuestViewOptions())
			else
				entry.quests[#entry.quests + 1] = ix.storyadmin.MissingQuestView(questID, runtime.node)
			end
		end
	end

	table.sort(entry.quests, function(a, b) return a.id < b.id end)

	entry.issues = ix.storyadmin.CharacterIssues(entry)

	return entry
end

function ix.storyadmin.RefreshRoster(callback)
	local roster = ix.storyadmin.roster

	if (roster.at > CurTime() - ROSTER_CACHE_TIME) then
		return callback()
	end

	local accounts, order = {}, {}

	local function Account(steamID)
		steamID = tostring(steamID or "?")

		if (!accounts[steamID]) then
			accounts[steamID] = {steamID = steamID, characters = {}}
			order[#order + 1] = accounts[steamID]
		end

		return accounts[steamID]
	end

	local playerQuery = mysql:Select("ix_players")
	playerQuery:Select("steamid")
	playerQuery:Select("steam_name")
	playerQuery:Select("play_time")
	playerQuery:Select("last_join_time")
	playerQuery:Callback(function(players)
		for _, row in ipairs(players or {}) do
			local entry = Account(row.steamid)
			entry.nick = tostring(row.steam_name or "?")
			entry.playTime = tonumber(row.play_time)
			entry.lastJoin = tonumber(row.last_join_time)
		end

		local charQuery = mysql:Select("ix_characters")
		charQuery:Select("id")
		charQuery:Select("name")
		charQuery:Select("steamid")
		charQuery:Select("faction")
		charQuery:Select("money")
		charQuery:Select("description")
		charQuery:Select("model")
		charQuery:Select("create_time")
		charQuery:Select("last_join_time")
		charQuery:Where("schema", Schema.folder)
		charQuery:Callback(function(chars)
			local rows = {}

			for _, row in ipairs(chars or {}) do
				local id = tonumber(row.id)
				if (id) then
					rows[id] = row
				end
			end

			local dataQuery = mysql:Select("ix_characters_data")
			dataQuery:Select("id")
			dataQuery:Select("data")
			dataQuery:Where("key", "data")
			dataQuery:Callback(function(blobs)
				local byID = {}

				for _, row in ipairs(blobs or {}) do
					byID[tonumber(row.id) or 0] = Decode(row.data)
				end

				local byChar = {}

				for id, row in pairs(rows) do
					local entry = Account(row.steamid)
					local character = OfflineCharacter(row, byID[id] or {})

					entry.characters[#entry.characters + 1] = character
					byChar[id] = character
				end

				for _, entry in ipairs(order) do
					table.sort(entry.characters, function(a, b) return a.name < b.name end)
					entry.nick = entry.nick or (entry.characters[1] and entry.characters[1].name) or entry.steamID
				end

				table.sort(order, function(a, b) return tostring(a.nick) < tostring(b.nick) end)

				ix.storyadmin.roster = {
					accounts = order,
					byChar = byChar,
					byAccount = accounts,
					at = CurTime()
				}
				callback()
			end)
			dataQuery:Execute()
		end)
		charQuery:Execute()
	end)
	playerQuery:Execute()
end

function ix.storyadmin.BuildAccountSection()
	local live = {}

	for _, client in player.Iterator() do
		local character = client:GetCharacter()

		if (character) then
			live[character:GetID()] = character:BuildStoryEntry(false)
		end
	end

	local out = {}

	for _, entry in ipairs(ix.storyadmin.roster.accounts) do
		local characters, online = {}, false

		for _, stored in ipairs(entry.characters) do
			local resolved = live[stored.charID]

			if (resolved) then
				online = true
				resolved.faction = resolved.faction or stored.faction
				resolved.description = stored.description
				resolved.model = stored.model
				resolved.createTime = stored.createTime
				resolved.factionIndex = stored.factionIndex
				live[stored.charID] = nil
			end

			characters[#characters + 1] = resolved or stored
		end

		out[#out + 1] = {
			steamID = entry.steamID,
			nick = entry.nick,
			playTime = entry.playTime,
			lastJoin = entry.lastJoin,
			online = online or nil,
			characters = characters
		}
	end

	local orphans = {}
	for _, resolved in pairs(live) do
		orphans[#orphans + 1] = resolved
	end

	if (#orphans > 0) then
		table.sort(orphans, function(a, b) return a.name < b.name end)

		out[#out + 1] = {
			steamID = orphans[1].steamID or "?",
			nick = orphans[1].nick or orphans[1].name,
			online = true,
			characters = orphans
		}
	end

	return out
end
