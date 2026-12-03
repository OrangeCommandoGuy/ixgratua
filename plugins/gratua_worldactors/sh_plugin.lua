local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua World Actors"
PLUGIN.author = "Naast"
PLUGIN.description = "Placeable, persistent, admin-editable actors built on the scenic character "..
	"base: a real collider, optional mortality, authored animation, subtitled and unsubtitled "..
	"speech, and bindings into dialogues, vendors and the events node graph."

ix.util.IncludeDir(PLUGIN.folder.."/client", true)
ix.util.IncludeDir(PLUGIN.folder.."/integration", true)
ix.util.Include("sv_plugin.lua")

CAMI.RegisterPrivilege({
	Name = ix.actor.PRIVILEGE,
	MinAccess = "superadmin"
})

if (SERVER) then
	ix.log.AddType("actorSpawn", function(client, name)
		return string.format("%s placed actor '%s'.", client:Name(), tostring(name))
	end)

	ix.log.AddType("actorEdit", function(client, name)
		return string.format("%s edited actor '%s'.", client:Name(), tostring(name))
	end)

	ix.log.AddType("actorToggle", function(client, name, state)
		return string.format("%s switched actor '%s' %s.", client:Name(), tostring(name), tostring(state))
	end)

	ix.log.AddType("actorKill", function(client, name)
		return string.format("%s killed actor '%s'.", client:Name(), tostring(name))
	end)

	ix.log.AddType("actorDelete", function(client, name)
		return string.format("%s removed actor '%s'.", client:Name(), tostring(name))
	end)

	ix.log.AddType("actorPrefix", function(client, prefix, count)
		return string.format("%s set the actor prefix '%s' on %s actor(s).",
			client:Name(), tostring(prefix), tostring(count))
	end)

	ix.log.AddType("actorGroup", function(client, prefix, state, count)
		return string.format("%s switched actor group '%s' %s (%s actor(s)).",
			client:Name(), tostring(prefix), tostring(state), tostring(count))
	end)

	ix.log.AddType("actorPreset", function(client, id)
		return string.format("%s saved actor preset '%s'.", client:Name(), tostring(id))
	end)

	ix.log.AddType("actorPresetDelete", function(client, id)
		return string.format("%s deleted actor preset '%s'.", client:Name(), tostring(id))
	end)
end

ix.command.Add("ActorSpawn", {
	description = "@cmdActorSpawn",
	superAdminOnly = true,
	privilege = "Manage Actors",
	arguments = {bit.bor(ix.type.text, ix.type.optional)},
	OnRun = function(self, client, preset)
		local pos = ix.actor.TracePlacement(client)
		if (!pos) then return "@actorBadPosition" end

		local angles = Angle(0, (client:GetPos() - pos):Angle().yaw, 0)
		local entity = ix.actor.Spawn(pos, angles, {preset = preset or "", name = "actor"})

		if (!IsValid(entity)) then return "@actorBadPosition" end

		ix.log.Add(client, "actorSpawn", entity.ixConfig.name)
		ix.actor.OpenEditor(client, entity)

		return "@actorSpawned"
	end
})

ix.command.Add("ActorEdit", {
	description = "@cmdActorEdit",
	superAdminOnly = true,
	privilege = "Manage Actors",
	OnRun = function(self, client)
		if (!ix.actor.OpenEditor(client, client:GetEyeTrace().Entity)) then
			return "@actorNotActor"
		end
	end
})

ix.command.Add("ActorList", {
	description = "@cmdActorList",
	superAdminOnly = true,
	privilege = "Manage Actors",
	OnRun = function(self, client)
		local actors = ix.actor.GetAll()

		if (#actors == 0) then return "@actorNone" end

		for _, entity in ipairs(actors) do
			local cfg = entity.ixConfig or {}
			local pos = entity:GetPos()

			client:ChatPrint(string.format("%s [%s] %s — %s — %d %d %d",
				cfg.name or "?", cfg.label or "", entity:GetActive() and "on" or "off",
				table.concat(cfg.tags or {}, ", "),
				math.Round(pos.x), math.Round(pos.y), math.Round(pos.z)))
		end
	end
})

ix.command.Add("ViewActors", {
	description = "@cmdViewActors",
	superAdminOnly = true,
	privilege = "Manage Actors",
	OnRun = function(self, client)
		ix.actor.OpenBrowser(client)
	end
})

ix.command.Add("ActorGoto", {
	description = "@cmdActorGoto",
	superAdminOnly = true,
	privilege = "Manage Actors",
	arguments = {ix.type.text},
	OnRun = function(self, client, name)
		local entity = ix.actor.Get(name)
		if (!IsValid(entity)) then return "@actorNotFound" end

		client:SetPos(entity:GetPos() + entity:GetForward() * 64 + Vector(0, 0, 8))
		client:SetEyeAngles((entity:GetPos() - client:GetPos()):Angle())
	end
})

local function PrefixOutcome(client, entities, prefix, origin, radius)
	ix.actor.ShowSelection(client, entities, origin, radius)

	local count = ix.actor.ApplyPrefix(client, entities, prefix)

	ix.log.Add(client, "actorPrefix", prefix, count)
	client:NotifyLocalized("actorPrefixSet", count,
		prefix != "" and prefix or ix.actor.CLEAR_TOKEN)
end

ix.command.Add("ActorPrefix", {
	description = "@cmdActorPrefix",
	superAdminOnly = true,
	privilege = "Manage Actors",
	arguments = {ix.type.string},
	OnRun = function(self, client, text)
		local entity = client:GetEyeTrace().Entity

		if (!ix.actor.IsActor(entity)) then return "@actorNotActor" end

		PrefixOutcome(client, {entity}, ix.actor.ReadPrefix(text))
	end
})

ix.command.Add("ActorPrefixRadius", {
	description = "@cmdActorPrefixRadius",
	superAdminOnly = true,
	privilege = "Manage Actors",
	arguments = {ix.type.string, bit.bor(ix.type.number, ix.type.optional)},
	OnRun = function(self, client, text, radius)
		local entities, used = ix.actor.SelectRadius(client:GetPos(), radius)

		if (#entities == 0) then return "@actorNoneMatch" end

		PrefixOutcome(client, entities, ix.actor.ReadPrefix(text), client:GetPos(), used)
	end
})

ix.command.Add("ActorPrefixLook", {
	description = "@cmdActorPrefixLook",
	superAdminOnly = true,
	privilege = "Manage Actors",
	arguments = {ix.type.string},
	OnRun = function(self, client, text)
		local entities = ix.actor.SelectVisible(client)

		if (#entities == 0) then return "@actorNoneMatch" end

		PrefixOutcome(client, entities, ix.actor.ReadPrefix(text))
	end
})

ix.command.Add("ActorGroup", {
	description = "@cmdActorGroup",
	superAdminOnly = true,
	privilege = "Manage Actors",
	arguments = {ix.type.string, ix.type.string},
	OnRun = function(self, client, prefix, state)
		state = string.lower(state or "")

		if (!ix.actor.GROUP_STATE[state]) then return "@actorBadState" end

		local entities = ix.actor.GetByPrefix(prefix)

		if (#entities == 0) then return "@actorNoneMatch" end

		ix.actor.ShowSelection(client, entities)

		local count = 0

		if (state == "kill") then
			count = ix.actor.KillTargets(prefix, "prefix", client)
		elseif (state == "revive") then
			for _, entity in ipairs(entities) do
				ix.actor.Revive(entity)
				ix.actor.SetEntityActive(entity, true)

				count = count + 1
			end
		else
			count = ix.actor.Dispatch(prefix, "prefix", state)
		end

		ix.log.Add(client, "actorGroup", prefix, state, count)
		client:NotifyLocalized("actorGroupDone", count, prefix, state)
	end
})

ix.command.Add("ActorReseed", {
	description = "@cmdActorReseed",
	superAdminOnly = true,
	privilege = "Manage Actors",
	arguments = {ix.type.string},
	OnRun = function(self, client, prefix)
		local entities = ix.actor.GetByPrefix(prefix)

		if (#entities == 0) then return "@actorNoneMatch" end

		ix.actor.ShowSelection(client, entities)

		local count = ix.actor.ReapplyTargets(prefix, "prefix")

		ix.log.Add(client, "actorGroup", prefix, "reseed", count)
		client:NotifyLocalized("actorReseedDone", count, prefix)
	end
})

ix.command.Add("ActorPrefixList", {
	description = "@cmdActorPrefixList",
	superAdminOnly = true,
	privilege = "Manage Actors",
	OnRun = function(self, client)
		local prefixes = ix.actor.Prefixes()

		if (#prefixes == 0) then return "@actorNoPrefixes" end

		for _, prefix in ipairs(prefixes) do
			client:ChatPrint(string.format("%s — %d", prefix, #ix.actor.GetByPrefix(prefix)))
		end
	end
})

local function CanManageProperty(client)
	return ix.actor.CanManage(client or LocalPlayer())
end

properties.Add("ixActorEdit", {
	MenuLabel = "#Настроить актёра",
	Order = 920,
	MenuIcon = "icon16/user_edit.png",
	PrependSpacer = true,

	Filter = function(self, entity, client)
		return ix.actor.IsActor(entity) and CanManageProperty(client)
	end,

	Action = function(self, entity)
		self:MsgStart()
			net.WriteEntity(entity)
		self:MsgEnd()
	end,

	Receive = function(self, length, client)
		local entity = net.ReadEntity()

		if (!self:Filter(entity, client)) then return end

		ix.actor.OpenEditor(client, entity)
	end
})

properties.Add("ixActorToggle", {
	MenuLabel = "#Переключить актёра",
	Order = 921,
	MenuIcon = "icon16/user_go.png",

	Filter = function(self, entity, client)
		return ix.actor.IsActor(entity) and CanManageProperty(client)
	end,

	Action = function(self, entity)
		self:MsgStart()
			net.WriteEntity(entity)
		self:MsgEnd()
	end,

	Receive = function(self, length, client)
		local entity = net.ReadEntity()

		if (!self:Filter(entity, client)) then return end

		ix.actor.SetEntityActive(entity, !entity:GetActive())
		ix.log.Add(client, "actorToggle", entity.ixConfig.name, entity:GetActive() and "on" or "off")
	end
})

properties.Add("ixActorRemove", {
	MenuLabel = "#Удалить актёра",
	Order = 922,
	MenuIcon = "icon16/user_delete.png",

	Filter = function(self, entity, client)
		return ix.actor.IsActor(entity) and CanManageProperty(client)
	end,

	Action = function(self, entity)
		self:MsgStart()
			net.WriteEntity(entity)
		self:MsgEnd()
	end,

	Receive = function(self, length, client)
		local entity = net.ReadEntity()

		ix.actor.DeleteFor(client, entity)
	end
})
