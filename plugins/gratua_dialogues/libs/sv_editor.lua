local PLUGIN = PLUGIN

ix.dialogues = ix.dialogues or {}
ix.dialogues.stored = ix.dialogues.stored or {}

local HOOK_SIG = {
	onEnter = "ctx, session",
	onExit = "ctx, session",
	condition = "ctx, session, client",
	effect = "ctx, session, client"
}

local DENIED = {
	file = true,
	os = true,
	debug = true,
	jit = true,
	_G = true,
	RunString = true,
	RunStringEx = true,
	CompileString = true,
	CompileFile = true,
	require = true,
	include = true,
	getfenv = true,
	setfenv = true,
	http = true,
	HTTP = true,
	sql = true,
	RunConsoleCommand = true,
	system = true
}

local hookEnv = setmetatable({}, {
	__index = function(_, k)
		if (DENIED[k]) then return nil end
		return _G[k]
	end
})

function ix.dialogues:CompileHook(code, signature, chunk)
	if (!isstring(code)) then return nil end
	code = string.Trim(code)
	if (code == "") then return nil end

	local factory = CompileString("return function("..signature..")\n"..code.."\nend", chunk, false)
	if (!isfunction(factory)) then
		ErrorNoHalt("[ixDialogue] compile failed "..chunk..": "..tostring(factory).."\n")

		return nil
	end

	setfenv(factory, hookEnv)

	local ok, fn = pcall(factory)
	if (!ok or !isfunction(fn)) then
		ErrorNoHalt("[ixDialogue] build failed "..chunk..": "..tostring(fn).."\n")

		return nil
	end

	return fn
end

function ix.dialogues:BuildRuntimeDef(id, stored)
	local def = table.Copy(stored)
	def.id = id

	for nodeID, node in pairs(def.nodes or {}) do
		node.onEnter = self:CompileHook(node.onEnter, HOOK_SIG.onEnter, "dlg:"..id..":"..nodeID..":onEnter")
		node.onExit = self:CompileHook(node.onExit, HOOK_SIG.onExit, "dlg:"..id..":"..nodeID..":onExit")

		if (istable(node.options)) then
			for i, opt in ipairs(node.options) do
				opt.condition = self:CompileHook(
					opt.condition,
					HOOK_SIG.condition,
					"dlg:"..id..":"..nodeID..":opt"..i..":condition"
				)
				opt.effect = self:CompileHook(
					opt.effect,
					HOOK_SIG.effect,
					"dlg:"..id..":"..nodeID..":opt"..i..":effect"
				)
			end
		end
	end

	return def
end

function ix.dialogues:RegisterStored(id, stored)
	self:Register(id, self:BuildRuntimeDef(id, stored))
end

function ix.dialogues:PersistStored()
	ix.data.Set("ixDialogueDefs", self.stored, false, true)
end

function ix.dialogues:LoadStored()
	self.stored = ix.data.Get("ixDialogueDefs", nil, false, true)

	if (!istable(self.stored)) then
		self.stored = {}
		self:PersistStored()
	end

	for id, stored in pairs(self.stored) do
		self:RegisterStored(id, stored)
	end
end

function ix.dialogues:ValidateStored(def)
	if (!istable(def) or !istable(def.nodes)) then return false, "dlgxNoNodes" end
	if (!def.start or !def.nodes[def.start]) then return false, "dlgxBadStart" end

	return true
end

function ix.dialogues:CanManage(client)
	if (!IsValid(client) or !client:IsSuperAdmin()) then return false end

	return CAMI.PlayerHasAccess(client, "Helix - Manage Dialogues")
end

function ix.dialogues:SendAssignMenu(client, entity)
	if (!self:CanManage(client) or !IsValid(entity)) then return end

	netstream.Start(
		client,
		"ixDlgAssignMenu",
		entity:EntIndex(),
		self:GetDialogueIDs(),
		entity:GetNetVar("ixDialogue")
	)
end

netstream.Hook("ixDlgAssignSet", function(client, entIndex, defID)
	if (!ix.dialogues:CanManage(client)) then return end

	local entity = Entity(tonumber(entIndex) or 0)
	if (!IsValid(entity) or entity:IsPlayer() or entity:IsWorld()) then return end

	defID = isstring(defID) and defID or ""
	if (defID != "" and !ix.dialogues:Has(defID)) then return end

	ix.dialogues:AssignEntity(entity, defID)

	if (defID == "") then
		client:NotifyLocalized("dlgxUnassigned")
	else
		client:NotifyLocalized("dlgxAssigned", defID)
	end
end)

function ix.dialogues:GrantEditor(client)
	if (!self:CanManage(client)) then return end

	netstream.Start(client, "ixDlgEditorOpen", self.stored)
end

netstream.Hook("ixDlgEditorSave", function(client, id, def)
	if (!ix.dialogues:CanManage(client)) then return end
	if (!isstring(id) or id == "" or !istable(def)) then return end

	local ok, err = ix.dialogues:ValidateStored(def)
	if (!ok) then
		netstream.Start(client, "ixDlgEditorNotify", L("dlgxSaveFailed", client, err), true)

		return
	end

	ix.dialogues.stored[id] = def
	ix.dialogues:PersistStored()
	ix.dialogues:RegisterStored(id, def)

	netstream.Start(client, "ixDlgEditorNotify", L("dlgxSaved", client, id), false)
end)

netstream.Hook("ixDlgEditorDelete", function(client, id)
	if (!ix.dialogues:CanManage(client)) then return end
	if (!isstring(id)) then return end

	ix.dialogues.stored[id] = nil
	ix.dialogues.definitions[id] = nil
	ix.dialogues:PersistStored()

	netstream.Start(client, "ixDlgEditorNotify", L("dlgxDeleted", client, id), false)
end)

netstream.Hook("ixDlgEditorExport", function(client, id)
	if (!ix.dialogues:CanManage(client)) then return end

	local stored = ix.dialogues.stored[id]
	if (!stored) then return end

	local path = ix.dialogues:ExportLua(id, stored)
	netstream.Start(client, "ixDlgEditorNotify", L("dlgxExported", client, path), false)
end)

netstream.Hook("ixDlgEditorPlay", function(client, id, bGroup)
	if (!ix.dialogues:CanManage(client)) then return end
	if (!ix.dialogues:Has(id)) then return end

	if (client.ixCurrentDialogue) then
		ix.dialogues:CloseAllForPlayer(client, true)
	end

	local target = client:GetEyeTrace().Entity
	local root = IsValid(target) and target or client

	if (bGroup) then
		ix.dialogues:StartGroup(id, root, client)
	else
		ix.dialogues:Start(id, root, client)
	end
end)

function PLUGIN:InitPostEntity()
	ix.dialogues:LoadStored()
end

local function Quote(v) return string.format("%q", tostring(v or "")) end

local function IsArray(t)
	if (next(t) == nil) then return true end
	local n = 0

	for k in pairs(t) do
		if (!isnumber(k)) then return false end
		n = n + 1
	end

	return n == #t
end

local function Ser(v, ind, key)
	if (HOOK_SIG[key] and isstring(v) and string.Trim(v) != "") then
		local body = v:gsub("\n", "\n"..ind.."\t")

		return "function("..HOOK_SIG[key]..")\n"..ind.."\t"..body.."\n"..ind.."end"
	end

	if (istable(v)) then
		local parts = {}
		if (IsArray(v)) then
			for i = 1, #v do
				parts[#parts + 1] = ind.."\t"..Ser(v[i], ind.."\t")
			end
		else
			for k, val in pairs(v) do
				local keystr = (isstring(k) and k:match("^[%a_][%w_]*$")) and k or ("["..(isstring(k) and Quote(k) or tostring(k)).."]")
				parts[#parts + 1] = ind.."\t"..keystr.." = "..Ser(val, ind.."\t", k)
			end
		end

		if (#parts == 0) then return "{}" end

		return "{\n"..table.concat(parts, ",\n").."\n"..ind.."}"
	end

	if (isstring(v)) then return Quote(v) end
	if (isnumber(v) or isbool(v)) then return tostring(v) end

	return "nil"
end

function ix.dialogues:ExportLua(id, stored)
	local copy = table.Copy(stored)
	copy.id = nil

	local out = "-- Generated by the dialogue editor. Drop into a plugin/schema to register.\n"
		.."ix.dialogues:Register("..Quote(id)..", "..Ser(copy, "")..")\n"

	file.CreateDir("gratua_dialogues")
	local path = "gratua_dialogues/"..string.lower(string.gsub(id, "[^%w_]", "_"))..".lua.txt"
	file.Write(path, out)

	return path
end
