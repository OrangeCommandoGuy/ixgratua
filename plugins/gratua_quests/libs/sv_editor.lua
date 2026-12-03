ix.quest = ix.quest or {}
ix.quest.stored = ix.quest.stored or {}

local HOOK_SIG = {
	onEnter = "character, ctx",
	onComplete = "character, ctx",
	onFail = "character, ctx",
	condition = "character, ctx",
	requiresLua = "character"
}

function ix.quest:CompileHook(code, signature, chunk)
	if (!isstring(code)) then
		return nil
	end

	code = string.Trim(code)
	if (code == "") then
		return nil
	end

	local factory = CompileString("return function("..signature..")\n"..code.."\nend", chunk, false)
	if (!isfunction(factory)) then
		ErrorNoHalt("[ixQuest] compile failed "..chunk..": "..tostring(factory).."\n")

		return nil
	end

	local ok, fn = pcall(factory)
	if (!ok or !isfunction(fn)) then
		ErrorNoHalt("[ixQuest] build failed "..chunk..": "..tostring(fn).."\n")

		return nil
	end

	return fn
end

function ix.quest:BuildRuntimeDef(id, stored)
	local def = table.Copy(stored)
	def.id = id

	def.requiresLua = self:CompileHook(def.requiresLua, HOOK_SIG.requiresLua, "quest:"..id..":requires")

	for nodeID, node in pairs(def.nodes or {}) do
		node.onEnter = self:CompileHook(node.onEnter, HOOK_SIG.onEnter, "quest:"..id..":"..nodeID..":onEnter")
		node.onComplete = self:CompileHook(node.onComplete, HOOK_SIG.onComplete, "quest:"..id..":"..nodeID..":onComplete")
		node.onFail = self:CompileHook(node.onFail, HOOK_SIG.onFail, "quest:"..id..":"..nodeID..":onFail")

		if (istable(node.branches)) then
			for i, branch in ipairs(node.branches) do
				branch.condition = self:CompileHook(branch.condition, HOOK_SIG.condition, "quest:"..id..":"..nodeID..":branch"..i)
			end
		end
	end

	return def
end

function ix.quest:RegisterStored(id, stored)
	self:Register(id, self:BuildRuntimeDef(id, stored))
end

function ix.quest:PersistStored()
	ix.data.Set("ixQuestDefs", self.stored, false, true)
end

function ix.quest:LoadStored()
	self.stored = ix.data.Get("ixQuestDefs", nil, false, true)

	if (!istable(self.stored)) then
		self.stored = {}
		self:PersistStored()
	end

	for id, stored in pairs(self.stored) do
		self:RegisterStored(id, stored)
	end
end

function ix.quest:ValidateStored(def)
	if (!istable(def) or !istable(def.nodes)) then
		return false, L("dlgxNoNodes")
	end

	if (!def.start or !def.nodes[def.start]) then
		return false, L("questMissingInvalidStartNode")
	end

	if (def.bBounty != nil and !isbool(def.bBounty)) then
		return false, L("questBountyMustBeBoolean")
	end

	return true
end

function ix.quest:GetDialogueList()
	local out = {}

	if (ix.dialogues and istable(ix.dialogues.definitions)) then
		for id in pairs(ix.dialogues.definitions) do
			out[#out + 1] = id
		end
	end

	table.sort(out)

	return out
end

function ix.quest:GetFactionList()
	local out = {}

	if (ix.faction and istable(ix.faction.indices)) then
		for _, faction in ipairs(ix.faction.indices) do
			out[#out + 1] = {uniqueID = faction.uniqueID, name = faction.name or faction.uniqueID}
		end
	end

	return out
end

function ix.quest:GetItemList()
	local out = {}

	if (ix.item and istable(ix.item.list)) then
		for id, item in pairs(ix.item.list) do
			out[id] = item.name or id
		end
	end

	return out
end

function ix.quest:GetDialoguePreviews()
	local out = {}

	if (ix.dialogues and istable(ix.dialogues.definitions)) then
		for id, def in pairs(ix.dialogues.definitions) do
			local startNode = istable(def.nodes) and def.start and def.nodes[def.start]
			local text = istable(startNode) and startNode.text
			if (isstring(text) and text != "") then
				out[id] = ix.gratua.TrimText(text, 160)
			end
		end
	end

	return out
end

function ix.quest:GetServerSchemas()
	local schemas = {conditions = self.conditions, actions = self.actions}

	if (ix.dialogues and istable(ix.dialogues.definitions)) then
		schemas.dialogues = {}

		for dID in pairs(ix.dialogues.definitions) do
			schemas.dialogues[dID] = true
		end
	end

	if (ix.item and istable(ix.item.list)) then
		schemas.items = {}

		for itemID in pairs(ix.item.list) do
			schemas.items[itemID] = true
		end
	end

	return schemas
end

function ix.quest:CanManage(client)
	if (!IsValid(client) or !client:IsSuperAdmin()) then return false end

	return CAMI.PlayerHasAccess(client, "Helix - Manage Quests")
end

local LOCALISED_FIELDS = {name = true, description = true, label = true}

local function LocaliseSchema(tbl, client)
	local out = {}

	for k, v in pairs(tbl) do
		if (istable(v)) then
			out[k] = LocaliseSchema(v, client)
		elseif (isstring(v) and LOCALISED_FIELDS[k]) then
			out[k] = L(v, client)
		else
			out[k] = v
		end
	end

	return out
end

function ix.quest:GrantEditor(client)
	if (!self:CanManage(client)) then return end

	netstream.Start(client, "ixQuestEditorOpen", {
		defs = self.stored,
		objectives = LocaliseSchema(self:GetObjectiveSchema(), client),
		dialogues = self:GetDialogueList(),
		dialoguePreviews = self:GetDialoguePreviews(),
		escortTags = self.GetEscortTags(),
		conditions = LocaliseSchema(self:GetConditionSchema(), client),
		actions = LocaliseSchema(self:GetActionSchema(), client),
		factions = self:GetFactionList(),
		items = self:GetItemList()
	})
end

function ix.quest:StoreEditorDef(id, def)
	if (!isstring(id) or id == "" or !istable(def)) then
		return false, L("eventInvalidData")
	end

	local ok, err = self:ValidateStored(def)
	if (!ok) then
		return false, err
	end

	self:NormalizeNodes(def)

	self.stored[id] = def
	self:PersistStored()
	self:RegisterStored(id, def)

	local issues = self:GetIssues(def, self.objectives, self:GetServerSchemas())
	if (#issues > 0) then
		ErrorNoHalt("[ixQuest] saved quest '"..id.."' with "..#issues.." issue(s):\n")

		for _, issue in ipairs(issues) do
			ErrorNoHalt("  - "..issue.."\n")
		end
	end

	return true, nil, issues
end

netstream.Hook("ixQuestEditorSave", function(client, id, def)
	if (!ix.quest:CanManage(client)) then
		return
	end

	local ok, err, issues = ix.quest:StoreEditorDef(id, def)
	if (!ok) then
		netstream.Start(client, "ixQuestEditorNotify", L("dlgxSaveFailed", client, err), true)

		return
	end

	local note = L("questSavedQuestS", client, id)
	local bWarn = istable(issues) and #issues > 0
	if (bWarn) then
		note = L("questSSRemarksSeeCheck", client, note, #issues)
	end

	netstream.Start(client, "ixQuestEditorNotify", note, bWarn)
	netstream.Start(client, "ixQuestEditorSaved", id)
end)

netstream.Hook("ixQuestEditorDelete", function(client, id)
	if (!ix.quest:CanManage(client)) then
		return
	end

	if (!isstring(id)) then
		return
	end

	ix.quest.stored[id] = nil
	ix.quest.definitions[id] = nil
	ix.quest:PersistStored()

	netstream.Start(client, "ixQuestEditorNotify", L("questDeletedQuestS", client, id), false)
end)

netstream.Hook("ixQuestEditorExport", function(client, id)
	if (!ix.quest:CanManage(client)) then
		return
	end

	local stored = ix.quest.stored[id]
	if (!stored) then
		return
	end

	local path = ix.quest:ExportLua(id, stored)
	netstream.Start(client, "ixQuestEditorNotify", L("dlgxExported", client, path), false)
end)

netstream.Hook("ixQuestEditorPlay", function(client, id, def, startNode)
	if (!ix.quest:CanManage(client)) then
		return
	end

	if (istable(def)) then
		local ok, err = ix.quest:StoreEditorDef(id, def)
		if (!ok) then
			netstream.Start(client, "ixQuestEditorNotify", L("eventFailedToStartS", client, err), true)

			return
		end
	end

	if (!ix.quest:Has(id)) then
		netstream.Start(client, "ixQuestEditorNotify", L("questUnknownQuestS", client, tostring(id)), true)

		return
	end

	local character = client:GetCharacter()
	if (!character) then
		return
	end

	character:ClearFinishedQuest(id)
	character:AbandonQuest(id)

	local ok, reason = character:SetActiveQuest(id)
	if (ok == false) then
		netstream.Start(
			client,
			"ixQuestEditorNotify",
			L("eventFailedToStartS", client, tostring(reason)),
			true
		)

		return
	end

	if (isstring(startNode)) then
		local d = ix.quest:Get(id)
		if (d and istable(d.nodes) and d.nodes[startNode] and startNode != d.start) then
			ix.quest:EnterNode(character, id, startNode)
			netstream.Start(client, "ixQuestEditorNotify", L("questTestFromNodeS", client, startNode), false)
		end
	end
end)

local function Quote(v)
	return string.format("%q", tostring(v or ""))
end

local function IsArray(t)
	if (next(t) == nil) then
		return true
	end

	local n = 0

	for k in pairs(t) do
		if (!isnumber(k)) then
			return false
		end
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

		if (#parts == 0) then
			return "{}"
		end

		return "{\n"..table.concat(parts, ",\n").."\n"..ind.."}"
	end

	if (isstring(v)) then
		return Quote(v)
	end

	if (isnumber(v) or isbool(v)) then
		return tostring(v)
	end

	return "nil"
end

function ix.quest:ExportLua(id, stored)
	local copy = table.Copy(stored)
	copy.id = nil

	local out = "-- Generated by the quest editor. Drop into a plugin/schema to register.\n"
		.."ix.quest:Register("..Quote(id)..", "..Ser(copy, "")..")\n"

	file.CreateDir("gratua_quests")
	local path = "gratua_quests/"..string.lower(string.gsub(id, "[^%w_]", "_"))..".lua.txt"
	file.Write(path, out)

	return path
end
