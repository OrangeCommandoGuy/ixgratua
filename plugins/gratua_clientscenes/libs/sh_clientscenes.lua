ix.clientScene = ix.clientScene or {}
ix.clientScene.list = ix.clientScene.list or {}

function ix.clientScene:Register(uniqueID, path)
	if (!uniqueID or type(uniqueID) != "string") then
		ErrorNoHalt("Attempted to register CSCENE without valid uniqueID.")
		return
	end

	if (CLIENT) then
		if (uniqueID) then
			CSCENE = ix.clientScene.list[uniqueID] or setmetatable({}, ix.meta.cscene)
			CSCENE.id = uniqueID

			if (path) then
				ix.util.Include(path)
			end

			CSCENE.name = CSCENE.name or uniqueID
			CSCENE.CSEnts = CSCENE.CSEnts or {}
			CSCENE.OnStart = CSCENE.OnStart
			CSCENE.Flow = CSCENE.Flow
			CSCENE.shots = CSCENE.shots

			ix.clientScene.list[uniqueID] = CSCENE

			CSCENE = nil
		end
	else
		ix.util.Include(path)
		ix.clientScene.list[uniqueID] = true
	end
end

function ix.clientScene.Load(path)
	local uniqueID = path:match("cl_([_%w]+)%.lua")

	if (uniqueID) then
		ix.clientScene:Register(uniqueID, path)
	end
end

function ix.clientScene.LoadFrom(directory)
	local files, _ = file.Find(directory.."/*", "LUA")

	for _, v in ipairs(files) do
		ix.clientScene.Load(directory.."/"..v)
	end
end
