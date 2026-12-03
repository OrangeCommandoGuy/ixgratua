local PLUGIN = PLUGIN

ix.music = ix.music or {}
ix.director = ix.director or {}

ix.director.playlists = ix.director.playlists or {}
ix.director.mapSel = ix.director.mapSel or {}
ix.director.active = ix.director.active or nil
ix.director.dbIDs = ix.director.dbIDs or {}
ix.director.mapDbIDs = ix.director.mapDbIDs or {}

function ix.director.CanManage(client)
	return IsValid(client) and CAMI and CAMI.PlayerHasAccess(client, "Helix - Manage Music")
end

function ix.director.ClientDef(def)
	if (!def) then return false end

	return {
		id = def.id,
		name = def.name,
		tuning = def.tuning,
		tiers = def.tiers
	}
end

function ix.director.BroadcastActive(recipients)
	netstream.Start(recipients or player.GetAll(), "ixMusicActive", ix.director.ClientDef(ix.director.active))
end

function ix.director.ReResolve()
	local previous = ix.director.active
	ix.director.active = ix.director.ResolveActive(ix.director.playlists, ix.director.mapSel, game.GetMap())

	if (ix.director.active != previous) then
		ix.director.BroadcastActive()
	end
end

function ix.director.Store(def)
	ix.director.playlists[def.id] = def
end

function ix.director.SavePlaylistRow(def)
	local json = util.TableToJSON({
		name = def.name,
		global = def.global,
		maps = def.maps,
		tuning = def.tuning,
		tiers = def.tiers
	})

	if (ix.director.dbIDs[def.id]) then
		local query = mysql:Update("ix_music_playlists")
			query:Update("name", def.name or "")
			query:Update("data", json)
			query:Where("id", def.id)
		query:Execute()
	else
		ix.director.dbIDs[def.id] = true

		local query = mysql:Insert("ix_music_playlists")
			query:Insert("id", def.id)
			query:Insert("name", def.name or "")
			query:Insert("created", os.time())
			query:Insert("data", json)
		query:Execute()
	end
end

function ix.director.DeletePlaylistRow(id)
	if (!ix.director.dbIDs[id]) then return end

	ix.director.dbIDs[id] = nil

	local query = mysql:Delete("ix_music_playlists")
		query:Where("id", id)
	query:Execute()
end

function ix.director.SaveMapSelRow(map, id)
	if (id and id != "") then
		if (ix.director.mapDbIDs[map]) then
			local query = mysql:Update("ix_music_mapsel")
				query:Update("playlist", id)
				query:Where("map", map)
			query:Execute()
		else
			ix.director.mapDbIDs[map] = true

			local query = mysql:Insert("ix_music_mapsel")
				query:Insert("map", map)
				query:Insert("playlist", id)
			query:Execute()
		end
	elseif (ix.director.mapDbIDs[map]) then
		ix.director.mapDbIDs[map] = nil

		local query = mysql:Delete("ix_music_mapsel")
			query:Where("map", map)
		query:Execute()
	end
end

function ix.director.SavePlaylist(def)
	ix.director.Store(def)
	ix.director.SavePlaylistRow(def)

	ix.director.ReResolve()
end

function ix.director.DeletePlaylist(id)
	ix.director.playlists[id] = nil
	ix.director.DeletePlaylistRow(id)

	for map, selected in pairs(ix.director.mapSel) do
		if (selected == id) then
			ix.director.mapSel[map] = nil
			ix.director.SaveMapSelRow(map, nil)
		end
	end

	ix.director.ReResolve()
end

function ix.director.SetMapSelection(map, id)
	map = string.lower(tostring(map or ""))

	if (map == "") then return end

	if (id and id != "" and !ix.director.playlists[id]) then
		return false
	end

	if (id == nil or id == "") then
		ix.director.mapSel[map] = nil
	else
		ix.director.mapSel[map] = id
	end

	ix.director.SaveMapSelRow(map, ix.director.mapSel[map])
	ix.director.ReResolve()

	return true
end

function ix.director.LoadMapSel(callback)
	local query = mysql:Select("ix_music_mapsel")
		query:Callback(function(result)
			ix.director.mapSel = {}
			ix.director.mapDbIDs = {}

			if (istable(result)) then
				for _, row in ipairs(result) do
					if (isstring(row.map) and isstring(row.playlist)) then
						ix.director.mapSel[string.lower(row.map)] = row.playlist
						ix.director.mapDbIDs[string.lower(row.map)] = true
					end
				end
			end

			if (callback) then
				callback()
			end
		end)
	query:Execute()
end

function ix.director.LoadPlaylists()
	local query = mysql:Select("ix_music_playlists")
		query:Callback(function(result)
			ix.director.playlists = {}
			ix.director.dbIDs = {}

			if (istable(result)) then
				for _, row in ipairs(result) do
					local data = row.data and util.JSONToTable(row.data)

					if (istable(data)) then
						ix.director.dbIDs[row.id] = true
						ix.director.playlists[row.id] = ix.director.NormalizePlaylist(row.id, data)
					end
				end
			end

			ix.director.LoadMapSel(function()
				ix.director.ReResolve()
				hook.Run("ixMusicDirectorLoaded")
			end)
		end)
	query:Execute()
end

function PLUGIN:DatabaseConnected()
	local playlistQuery = mysql:Create("ix_music_playlists")
		playlistQuery:Create("id", "VARCHAR(255) NOT NULL")
		playlistQuery:Create("name", "VARCHAR(255)")
		playlistQuery:Create("created", "INT(11)")
		playlistQuery:Create("data", "LONGTEXT")
		playlistQuery:PrimaryKey("id")
		playlistQuery:Callback(function()
			local mapQuery = mysql:Create("ix_music_mapsel")
				mapQuery:Create("map", "VARCHAR(64) NOT NULL")
				mapQuery:Create("playlist", "VARCHAR(255)")
				mapQuery:PrimaryKey("map")
				mapQuery:Callback(function()
					ix.director.LoadPlaylists()
				end)
			mapQuery:Execute()
		end)
	playlistQuery:Execute()
end

function ix.director.BuildCompIndex()
	local comps = {}

	for id, comp in pairs(ix.music.compositions or {}) do
		local sections = {}

		for name in pairs(comp.sections or {}) do
			sections[#sections + 1] = name
		end

		table.sort(sections)

		local layers = {}

		for _, layer in ipairs(comp.layers or {}) do
			layers[#layers + 1] = layer.name
		end

		comps[#comps + 1] = {id = id, sections = sections, layers = layers}
	end

	table.sort(comps, function(a, b) return a.id < b.id end)

	return comps
end

function ix.director.BuildEditorPayload()
	return {
		playlists = ix.director.playlists,
		mapSel = ix.director.mapSel,
		currentMap = game.GetMap(),
		comps = ix.director.BuildCompIndex()
	}
end

function ix.director.OpenEditor(client)
	if (!ix.director.CanManage(client)) then return end

	netstream.Start(client, "ixMusicEditorOpen", ix.director.BuildEditorPayload())
end

netstream.Hook("ixMusicRequest", function(client)
	ix.director.BroadcastActive(client)
end)

function PLUGIN:PlayerLoadedCharacter(client, character)
	if (ix.director.active == nil) then return end

	ix.director.BroadcastActive(client)
end

netstream.Hook("ixMusicSave", function(client, id, raw)
	if (!ix.director.CanManage(client)) then return end
	if (!isstring(id) or string.Trim(id) == "" or !istable(raw)) then return end

	local def = ix.director.NormalizePlaylist(id, raw)
	local ok, err = ix.director.ValidatePlaylist(def)

	if (!ok) then
		netstream.Start(client, "ixMusicNotify", "@musicSaveFailed", err, true)
		return
	end

	if (def.global) then
		for otherID, other in pairs(ix.director.playlists) do
			if (otherID != def.id and other.global) then
				other.global = false
				ix.director.SavePlaylistRow(other)
			end
		end
	end

	ix.director.SavePlaylist(def)

	netstream.Start(client, "ixMusicNotify", "@musicSaved", def.name, false)
	netstream.Start(client, "ixMusicEditorOpen", ix.director.BuildEditorPayload())
end)

netstream.Hook("ixMusicDelete", function(client, id)
	if (!ix.director.CanManage(client)) then return end
	if (!isstring(id) or !ix.director.playlists[id]) then return end

	local name = ix.director.playlists[id].name
	ix.director.DeletePlaylist(id)

	netstream.Start(client, "ixMusicNotify", "@musicDeleted", name, false)
	netstream.Start(client, "ixMusicEditorOpen", ix.director.BuildEditorPayload())
end)

netstream.Hook("ixMusicActivate", function(client, id)
	if (!ix.director.CanManage(client)) then return end

	id = isstring(id) and string.Trim(id) or ""

	if (id != "" and !ix.director.playlists[id]) then
		netstream.Start(client, "ixMusicNotify", "@musicSaveFirst", id, true)
		return
	end

	ix.director.SetMapSelection(game.GetMap(), id)

	if (id == "") then
		netstream.Start(client, "ixMusicNotify", "@musicCleared", game.GetMap(), false)
	else
		netstream.Start(client, "ixMusicNotify", "@musicActivated", ix.director.playlists[id].name, false)
	end

	if (ix.director.CanManage(client)) then
		netstream.Start(client, "ixMusicEditorOpen", ix.director.BuildEditorPayload())
	end
end)
