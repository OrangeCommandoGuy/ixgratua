local ix = ix
local isstring = isstring
local string_match = string.match
local file_Find = file.Find
local ipairs = ipairs
local pcall = pcall
local tostring = tostring
local pairs = pairs
local table_sort = table.sort
local netstream = netstream
local game_GetMap = game.GetMap
local table_insert = table.insert

ix.cinematic = ix.cinematic or {}

local function Gate(client)
	return ix.cinematic.CanManage and ix.cinematic.CanManage(client)
end

function ix.cinematic.LegacyDiskScan()
	local dir = ix.cinematic.sceneDirectory
	if (!isstring(dir) or dir == "") then return {} end

	local out = {}

	local function Consider(path, folder)
		local uniqueID = string_match(path, "sv_([_%w]+)%.lua")
		if (!uniqueID) then return end

		out[#out + 1] = {uniqueID = uniqueID, path = path, map = folder or "nomap"}
	end

	local loose, folders = file_Find(dir.."/*", "LUA")

	for _, name in ipairs(loose or {}) do
		Consider(dir.."/"..name, nil)
	end

	for _, folder in ipairs(folders or {}) do
		for _, name in ipairs(file_Find(dir.."/"..folder.."/*", "LUA") or {}) do
			Consider(dir.."/"..folder.."/"..name, folder)
		end
	end

	return out
end

function ix.cinematic.LegacyReadFromDisk(path, map)
	local previous = SCENE

	SCENE = ix.meta.scene:New(string_match(path, "sv_([_%w]+)%.lua") or "legacy", map or "nomap", path)

	local scene = SCENE
	local ok, err = pcall(function()
		ix.util.Include(path)

		if (scene.OnRegister) then
			scene:OnRegister()
		end
	end)

	SCENE = previous

	if (!ok) then return nil, tostring(err) end
	return scene
end

function ix.cinematic.LegacyIndex()
	local out, seenPath = {}, {}

	for id, scene in pairs(ix.cinematic.sceneList or {}) do
		local shots = scene.shots or {}
		out[#out + 1] = {
			key = id,
			uniqueID = id,
			name = scene.name or id,
			map = scene.map or "nomap",
			shots = #shots,
			registered = true
		}

		if (scene.path) then
			seenPath[scene.path] = true
		end
	end

	for _, entry in ipairs(ix.cinematic.LegacyDiskScan()) do
		if (!seenPath[entry.path]) then
			out[#out + 1] = {
				key = "disk:"..entry.path,
				uniqueID = entry.uniqueID,
				name = entry.uniqueID,
				map = entry.map,
				path = entry.path,
				registered = false
			}
		end
	end

	table_sort(out, function(a, b)
		if (a.registered != b.registered) then return a.registered end
		return a.uniqueID < b.uniqueID
	end)

	return out
end

netstream.Hook("ixCineLegacyList", function(client)
	if (!Gate(client)) then return end

	netstream.Start(client, "ixCineLegacyIndex", ix.cinematic.LegacyIndex())
end)

netstream.Hook("ixCineLegacyImport", function(client, key)
	if (!Gate(client)) then return end
	if (!isstring(key)) then return end

	local entry
	for _, v in ipairs(ix.cinematic.LegacyIndex()) do
		if (v.key == key) then
			entry = v

			break
		end
	end

	if (!entry) then
		client:ChatPrint(L("cineNoLegacyScene", client, tostring(key)))
		return
	end

	local scene, err
	if (entry.registered) then
		scene = ix.cinematic.sceneList[entry.uniqueID]
	else
		scene, err = ix.cinematic.LegacyReadFromDisk(entry.path, entry.map)
	end

	if (!scene) then
		client:ChatPrint(L("cineCouldNotRead", client, entry.uniqueID, tostring(err)))
		return
	end

	local shots = scene.shots or {}
	if (#shots == 0) then
		client:ChatPrint(L("cineNoShots", client, entry.uniqueID))
		return
	end

	local tl, notes = ix.cinematic.legacy.Convert(shots, entry.uniqueID.."_converted",
		game_GetMap())

	if (entry.map != "nomap" and entry.map != game_GetMap()) then
		table_insert(notes, 1, "authored for map '"..entry.map..
			"' -- every position is that map's, so re-anchor or re-key before judging it")
	end

	local result = ix.cinematic.timeline.Validate(tl)
	if (!result.ok) then
		client:ChatPrint(L("cineConversionInvalid", client, tostring(result.errors[1])))
		return
	end

	netstream.Start(client, "ixCineLegacyOpen", {
		json = ix.cinematic.timeline.ToJSON(tl),
		notes = notes,
		source = entry.uniqueID,
		shots = #shots
	})
end)
