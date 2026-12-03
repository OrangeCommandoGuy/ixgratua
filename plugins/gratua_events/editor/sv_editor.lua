ix.event = ix.event or {}

function ix.event:GetNextbotClasses()
	local out = {}
	local npcs = list.Get("NPC")
	if (istable(npcs) and ix.nbSpawner and ix.nbSpawner.IsNextbotClass) then
		for class in pairs(npcs) do
			if (ix.nbSpawner.IsNextbotClass(class)) then
				out[#out + 1] = class
			end
		end
	end
	table.sort(out)
	return out
end

function ix.event:GetFactionList()
	local out = {}
	if (ix.nbFactions and istable(ix.nbFactions.list)) then
		for id in pairs(ix.nbFactions.list) do
			out[#out + 1] = id
		end
	end
	table.sort(out)
	return out
end

function ix.event:GetDoorTargets()
	local seen = {}
	for _, ent in ipairs(ents.GetAll()) do
		local name = ent.GetName and ent:GetName()
		if (isstring(name) and name != "") then
			seen[name] = true
		end
	end
	local out = {}

	for name in pairs(seen) do
		out[#out + 1] = name
	end

	table.sort(out)
	return out
end

local function DefaultNextbotModel(class)
	local guard = 0
	while (isstring(class) and guard < 8) do
		local stored = scripted_ents.GetStored(class)
		local t = stored and stored.t
		if (!istable(t)) then return end
		if (istable(t.nextbotModels) and t.nextbotModels[1]) then return t.nextbotModels[1] end
		class = t.Base
		guard = guard + 1
	end
end

function ix.event:GetNextbotModels()
	local out = {}
	for _, class in ipairs(self:GetNextbotClasses()) do
		local stored = scripted_ents.GetStored(class)
		local t = stored and stored.t
		if (istable(t)) then
			local entry = {model = DefaultNextbotModel(class), units = {}}

			if (istable(t.unitClasses)) then
				for uname, uc in pairs(t.unitClasses) do
					local m = (istable(uc.nextbotModels) and uc.nextbotModels[1]) or entry.model
					if (m) then
						entry.units[uname] = m
						entry.model = entry.model or m
					end
				end
			end

			if (entry.model) then
				out[class] = entry
			end
		end
	end
	return out
end

function ix.event:CanManage(client)
	return IsValid(client) and CAMI.PlayerHasAccess(client, "Helix - Manage Events")
end

function ix.event:GrantEditor(client)
	if (!self:CanManage(client)) then return end

	local defs = {}

	for id, ev in pairs(ix.event:GetAll()) do
		defs[id] = ev:GetSaveData()
	end

	local quest = ix.quest
	local escortTags = quest and quest.GetTrackedEscortTags and quest.GetTrackedEscortTags() or {}

	netstream.Start(client, "ixEventEditorOpen", {
		defs = defs,
		nodeSchema = ix.event.GetNodeSchema(),
		nextbotClasses = self:GetNextbotClasses(),
		nextbotModels = self:GetNextbotModels(),
		factions = self:GetFactionList(),
		doorTargets = self:GetDoorTargets(),
		escortTags = escortTags
	})
end

function ix.event:StoreEditorDef(id, def)
	if (!isstring(id) or id == "" or !istable(def)) then
		return nil, "eventInvalidData"
	end

	def.id = id
	ix.event.Sanitize(def)

	local graph = def.graph
	if (!istable(graph) or !graph.start or !(istable(graph.nodes) and istable(graph.nodes[graph.start]))) then
		return nil, "eventNoStartNode"
	end

	local issues, blockingError = ix.event:GetIssues(def)
	if (blockingError) then return nil, blockingError end

	local prev = ix.event.stored[id]
	local wasActive = prev and prev.active and true or false

	if (prev) then
		if (prev.active and prev.Deactivate) then
			prev:Deactivate(true)
		elseif (prev.isSuspended and prev.Teardown) then
			prev:Teardown()
		end
	end

	def.active = false
	local event = ix.meta.event:New(def)
	ix.event.stored[id] = event

	return event, nil, issues, wasActive
end

if (ix.log and ix.log.AddType) then
	local function Who(client)
		return IsValid(client) and client:Name() or "?"
	end

	ix.log.AddType("ixEventEdit", function(client, id) return L("eventSSavedEventS", Who(client), id) end)
	ix.log.AddType("ixEventPlay", function(client, id) return L("eventSStartedATestOf", Who(client), id) end)
	ix.log.AddType("ixEventStop", function(client, id) return L("eventSStoppedEventS", Who(client), id) end)
	ix.log.AddType("ixEventDelete", function(client, id) return L("eventSDeletedEventS", Who(client), id) end)
	ix.log.AddType("ixEventNew", function(client, id) return L("eventSCreatedEventS", Who(client), id) end)
end

local function Audit(client, kind, id)
	if (ix.log and ix.log.Add) then
		ix.log.Add(client, kind, id)
	end
end

netstream.Hook("ixEventEditorSave", function(client, id, def)
	if (!ix.event:CanManage(client)) then return end

	local event, errorKey, issues, wasActive = ix.event:StoreEditorDef(id, def)
	if (!event) then
		netstream.Start(client, "ixEventEditorNotify", L("dlgxSaveFailed", client, L(errorKey, client)), true)
		return
	end

	if (wasActive) then
		event:Activate()
	end

	ix.event.Save(event)

	local warn = istable(issues) and #issues > 0
	netstream.Start(client, "ixEventEditorNotify",
		L("eventSavedSS", client, id, warn and L("eventSRemarksCheck", client, #issues) or ""), warn)
	netstream.Start(client, "ixEventEditorSaved", id)
	Audit(client, "ixEventEdit", id)
end)

netstream.Hook("ixEventEditorDelete", function(client, id)
	if (!ix.event:CanManage(client) or !isstring(id)) then return end

	local ev = ix.event.stored[id]
	if (ev and ev.active and ev.Deactivate) then
		ev:Deactivate(true)
	elseif (ev and ev.isSuspended and ev.Teardown) then
		ev:Teardown()
	end

	ix.event.Delete(id)

	netstream.Start(client, "ixEventEditorNotify", L("eventDeletedS", client, id), false)
	Audit(client, "ixEventDelete", id)
end)

netstream.Hook("ixEventEditorPlay", function(client, id, def)
	if (!ix.event:CanManage(client)) then return end

	local event, errorKey
	if (istable(def)) then
		event, errorKey = ix.event:StoreEditorDef(id, def)
		if (!event) then
			netstream.Start(client, "ixEventEditorNotify", L("eventFailedToStartS", client, L(errorKey, client)), true)
			return
		end
	else
		event = ix.event:Get(id)
	end

	if (!event) then return end

	if (event.active) then
		event:Deactivate()
	end

	local test = {client = client, starting = true}
	event._editorTest = test
	event:Activate()

	test.starting = nil
	if (!event.active and event._editorTest == test) then event._editorTest = nil end

	if (istable(def)) then
		ix.event.Save(event)
	end

	if (test.failed or !event.active) then return end

	netstream.Start(client, "ixEventEditorNotify", L("eventTestSStarted", client, id), false)
	Audit(client, "ixEventPlay", id)
end)

netstream.Hook("ixEventEditorStop", function(client, id)
	if (!ix.event:CanManage(client) or !isstring(id)) then return end
	local ev = ix.event:Get(id)
	if (ev and ev.active and ev.Deactivate) then
		ev:Deactivate()
	end

	netstream.Start(client, "ixEventEditorNotify", L("eventTestSStopped", client, id), false)
	Audit(client, "ixEventStop", id)
end)

netstream.Hook("ixEventEditorNew", function(client, id)
	if (!ix.event:CanManage(client) or !isstring(id) or id == "") then return end

	id = ix.event.NormalizeID(id)
	if (ix.event:Get(id)) then
		netstream.Start(client, "ixEventEditorNotify", L("eventAlreadyExistsS", client, id), true)
		return
	end

	local def = ix.event.Sanitize({
		name = id,
		graph = {
			start = "start",
			nodes = {start = {kind = "start", x = 120, y = 200}}
		}
	})
	local event = ix.event:Register(id, def)
	ix.event.Save(event)
	netstream.Start(client, "ixEventEditorCreated", event:GetSaveData())
	Audit(client, "ixEventNew", id)
end)
