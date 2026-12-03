CAMI.RegisterPrivilege({
	Name = "Helix - Manage Music",
	MinAccess = "admin"
})

ix.config.Add("musicDirector", true, "Play passive dynamic music (ambient/tense/combat) when no scripted music is active.", nil, {
	category = "Music"
})

ix.command.Add("MusicDirector", {
	description = "Open the passive music playlist editor.",
	adminOnly = true,
	privilege = "Manage Music",
	OnRun = function(self, client)
		if (SERVER) then
			ix.director.OpenEditor(client)
		end
	end
})

ix.command.Add("MusicActivate", {
	description = "Set the active passive-music playlist for the current map. No id clears the override (falls back to the map/global default).",
	adminOnly = true,
	privilege = "Manage Music",
	arguments = bit.bor(ix.type.string, ix.type.optional),
	OnRun = function(self, client, id)
		if (CLIENT) then return end

		local director = ix.director
		id = id and string.Trim(id) or ""

		if (id != "" and !director.playlists[id]) then
			return "Unknown playlist: "..id
		end

		director.SetMapSelection(game.GetMap(), id)

		if (id == "") then
			return "Cleared the map override — falling back to the map/global default."
		end

		return "Active playlist for "..game.GetMap().." is now '"..director.playlists[id].name.."'."
	end
})

ix.command.Add("MusicList", {
	description = "List the stored passive-music playlists and what is active on this map.",
	adminOnly = true,
	privilege = "Manage Music",
	OnRun = function(self, client)
		if (CLIENT) then return end

		local director = ix.director
		local map = game.GetMap()
		local lines = {}

		local ids = {}

		for id in pairs(director.playlists) do
			ids[#ids + 1] = id
		end

		table.sort(ids)

		if (#ids == 0) then
			return "No playlists stored yet. Use /MusicDirector to create one."
		end

		for _, id in ipairs(ids) do
			local def = director.playlists[id]
			local tags = {}

			if (def.global) then
				tags[#tags + 1] = "global-default"
			end

			local maps = director.MapsToList(def)

			if (#maps > 0) then
				tags[#tags + 1] = "maps: "..table.concat(maps, ", ")
			end

			lines[#lines + 1] = string.format("%s (%s) — %d tracks%s", id, def.name,
				director.CountTargets(def), #tags > 0 and (" ["..table.concat(tags, "; ").."]") or "")
		end

		local active, how = director.ResolveActive(director.playlists, director.mapSel, map)
		lines[#lines + 1] = "---"
		lines[#lines + 1] = active
			and string.format("Active on %s: %s (%s)", map, active.id, how)
			or ("Active on "..map..": none (silent)")

		return table.concat(lines, "\n")
	end
})
