ix.pcs = ix.pcs or {}
ix.pcs.sessions = ix.pcs.sessions or {}
ix.pcs.currentSession = ix.pcs.currentSession or false
ix.pcs.tempHooks = ix.pcs.tempHooks or {}

function ix.pcs:AddSessionHooks(session, realm)
	local hooks = session.hooks and session.hooks[realm]

	if (!hooks) then return end

	for hookID, hookFunc in pairs(hooks) do
		hook.Add(hookID, session.uniqueID, hookFunc)
		ix.pcs.tempHooks[#ix.pcs.tempHooks + 1] = {id = hookID, identifier = session.uniqueID}
	end
end

function ix.pcs:StartSession(session, audience)
	session = istable(session) and session or ix.pcs.sessions[session]

	if (!session or ix.pcs.currentSession) then
		return
	end

	if (SERVER) then return ix.pcs:StartServerSession(session, audience) end

	ix.pcs.currentSession = session
	ix.pcs:AddSessionHooks(session, "sh")

	ix.pcs:AddSessionHooks(session, "cl")
end

function ix.pcs:ClearSessionHooks()
	for _, hookData in ipairs(ix.pcs.tempHooks) do
		hook.Remove(hookData.id, hookData.identifier)
	end

	ix.pcs.tempHooks = {}
end

function ix.pcs:EndSession()
	if (!ix.pcs.currentSession) then return end
	if (SERVER) then return ix.pcs:EndServerSession() end

	ix.pcs:ClearSessionHooks()
	ix.pcs.currentSession = false
end

function ix.pcs:LoadCharacter(path)
	local uniqueID = path:match("sh_([_%w]+)%.lua$")

	if (!uniqueID) then
		return
	end

	PCHAR = {}
	PCHAR.uniqueID = uniqueID

	ix.util.Include(path)

	local data = table.Copy(PCHAR)
	PCHAR = nil

	return uniqueID, data
end

function ix.pcs:LoadCharacters(directory)
	local files = file.Find(directory.."/*", "LUA")
	local chars = {}

	for _, v in ipairs(files) do
		local id, data = ix.pcs:LoadCharacter(directory.."/"..v)

		if (id) then
			chars[id] = data
		end
	end

	return chars
end

function ix.pcs:LoadSession(originPath, path, uniqueID)
	if (!isstring(uniqueID)) then
		ErrorNoHalt("[PCS] Attempted to register a session without a valid uniqueID.\n")
		return
	end

	SESSION = ix.pcs.sessions[uniqueID] or {}
	SESSION.uniqueID = uniqueID

	ix.util.Include(path)

	SESSION.hooks = SESSION.hooks or {}
	SESSION.characters = ix.pcs:LoadCharacters(originPath.."/characters")

	ix.pcs.sessions[uniqueID] = SESSION
	SESSION = nil
end

function ix.pcs:LoadSessions(directory)
	local _, dirs = file.Find(directory.."/*", "LUA")

	for _, dir in ipairs(dirs) do
		local files = file.Find(directory.."/"..dir.."/*", "LUA")

		for _, v in ipairs(files) do
			ix.pcs:LoadSession(directory.."/"..dir, directory.."/"..dir.."/"..v, dir)
		end
	end
end
