ix.cinematic = ix.cinematic or {}
ix.cinematic.sceneList = ix.cinematic.sceneList or {}
ix.cinematic.sceneCoroutines = ix.cinematic.sceneCoroutines or {}

function ix.cinematic.SceneAvailableOnMap(map)
	if (!map or map == "" or map == "nomap") then return true end
	return map == game.GetMap()
end

function ix.cinematic:RegisterScene(uniqueID, path)
	if (!uniqueID or type(uniqueID) != "string") then
		ErrorNoHalt("Attempted to register scene without valid uniqueID.")
		return
	end

	if (uniqueID) then
		local map = string.match(path, "scenes/([^/]+)")
		local sceneMap = (map and string.EndsWith(map, ".lua")) and "nomap" or map

		if (!ix.cinematic.SceneAvailableOnMap(sceneMap)) then return end

		SCENE = ix.meta.scene:New(uniqueID, sceneMap, path)

		if (path) then
			ix.util.Include(path)
		end

		ix.cinematic.sceneList[SCENE.uniqueID] = SCENE

		if (SCENE.OnRegister) then
			SCENE:OnRegister()
		end

		SCENE = nil
	end
end

function ix.cinematic:StartScene(uniqueID, clients, ...)
	local scene = ix.cinematic.sceneList[uniqueID]
	if (!scene) then return end

	if (ix.cinematic.storedCinemasters[uniqueID]) then
		ix.cinematic:EndScene(uniqueID)
	end

	scene:SetClients(clients)
	scene:Initialize(...)

	if (ix.gmwait and ix.gmwait.active) then
		ix.gmwait:Stop()
	end
end

function ix.cinematic:EndScene(uniqueID)
	local cinemaster = ix.cinematic.storedCinemasters[uniqueID]
	if (cinemaster) then
		cinemaster:Destroy()
	end
end

function ix.cinematic.LoadScene(path)
	local uniqueID = path:match("sv_([_%w]+)%.lua")

	if (uniqueID) then
		ix.cinematic:RegisterScene(uniqueID, path)
	end
end

function ix.cinematic.LoadScenes(directory)
	ix.cinematic.sceneDirectory = directory

	local noMapFiles = file.Find(directory.."/*", "LUA")
	for _, scenePath in ipairs(noMapFiles) do
		local path = directory.."/"..scenePath
		ix.cinematic.LoadScene(path)
	end

	local _, dirs = file.Find(directory.."/*", "LUA")

	for _, v in ipairs(dirs) do
		local files = file.Find(directory.."/"..v.."/*", "LUA")
		for _, scenePath in ipairs(files) do
			local path = directory.."/"..v.."/"..scenePath
			ix.cinematic.LoadScene(path)
		end
	end
end

function ix.cinematic.SendChapter(players, chapter, chapterName, creditsDuration, chapterDuration, snd)
	netstream.Start(players, "ixCinematicTransition", chapter, chapterName, creditsDuration, chapterDuration, snd)
end
