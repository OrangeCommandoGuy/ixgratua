local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua World FX"
PLUGIN.author = "Naast"
PLUGIN.description = "Persistent, admin-editable soundscape and particle emitters that survive "..
	"map restarts through saveEnts and can be switched on and off by name or tag from the events "..
	"node graph and from cinematic actions."

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.IncludeDir(PLUGIN.folder.."/presets", true)
ix.util.IncludeDir(PLUGIN.folder.."/audio", true)
ix.util.IncludeDir(PLUGIN.folder.."/fx", true)
ix.util.IncludeDir(PLUGIN.folder.."/client", true)
ix.util.IncludeDir(PLUGIN.folder.."/integration", true)

CAMI.RegisterPrivilege({
	Name = ix.ambient.PRIVILEGE,
	MinAccess = "superadmin"
})

if (SERVER) then
	ix.log.AddType("ambientEdit", function(client, name)
		return string.format("%s edited ambient emitter '%s'.", client:Name(), tostring(name))
	end)

	ix.log.AddType("ambientToggle", function(client, name, state)
		return string.format("%s switched ambient emitter '%s' %s.", client:Name(), tostring(name), tostring(state))
	end)

	ix.log.AddType("ambientSpawn", function(client, name, kind)
		return string.format("%s placed a %s emitter '%s'.", client:Name(), tostring(kind), tostring(name))
	end)

	ix.log.AddType("ambientDelete", function(client, name)
		return string.format("%s removed ambient emitter '%s'.", client:Name(), tostring(name))
	end)

	ix.log.AddType("ambientPreset", function(client, id)
		return string.format("%s saved ambient preset '%s'.", client:Name(), tostring(id))
	end)

	ix.log.AddType("ambientPresetDelete", function(client, id)
		return string.format("%s deleted ambient preset '%s'.", client:Name(), tostring(id))
	end)

	ix.log.AddType("ambientTeleport", function(client, name)
		return string.format("%s teleported to ambient emitter '%s'.", client:Name(), tostring(name))
	end)

	function PLUGIN:RegisterSaveEnts()
		ix.ambient.SetupSaveEnts()
	end

	function PLUGIN:PhysgunPickup(client, entity)
		if (!ix.ambient.IsEmitter(entity)) then return end

		return ix.ambient.CanManage(client)
	end

	function PLUGIN:GravGunPickupAllowed(client, entity)
		if (!ix.ambient.IsEmitter(entity)) then return end

		return false
	end

	function PLUGIN:PhysgunDrop(client, entity)
		if (!ix.ambient.IsEmitter(entity)) then return end

		local physics = entity:GetPhysicsObject()

		if (IsValid(physics)) then
			physics:EnableMotion(false)
			physics:Sleep()
		end

		entity:SaveAmbient()
		entity:SyncAmbient()
	end

	function PLUGIN:PlayerDisconnected(client)
		if (ix.ambient.editors[client] == nil) then return end

		ix.ambient.editors[client] = nil
		ix.ambient.RefreshSolidity()
	end

	function PLUGIN:PlayerLoadedCharacter(client)
		timer.Simple(1, function()
			if (!IsValid(client)) then return end

			ix.ambient.SyncAll(client)
		end)
	end
end

local function SpawnAtTrace(client, kind, seed)
	local trace = client:GetEyeTrace()

	if (!trace.Hit) then return nil end

	local entity = ix.ambient.Spawn(kind, trace.HitPos + trace.HitNormal * 4, angle_zero, seed)

	if (IsValid(entity)) then
		ix.log.Add(client, "ambientSpawn", entity:GetAmbientName(), kind)
	end

	return entity
end

ix.command.Add("AmbientSpawn", {
	description = "@cmdAmbientSpawn",
	superAdminOnly = true,
	privilege = "Manage World FX",
	arguments = {bit.bor(ix.type.text, ix.type.optional)},
	OnRun = function(self, client, preset)
		local entity = SpawnAtTrace(client, "sound", {preset = preset or "", name = "soundscape"})

		if (!IsValid(entity)) then return "@ambientBadPosition" end

		ix.ambient.OpenEditor(client, entity)

		return "@ambientSpawned"
	end
})

ix.command.Add("AmbientParticle", {
	description = "@cmdAmbientParticle",
	superAdminOnly = true,
	privilege = "Manage World FX",
	arguments = {bit.bor(ix.type.text, ix.type.optional)},
	OnRun = function(self, client, effect)
		local entity = SpawnAtTrace(client, "particle", {effect = effect or "", name = "particle"})

		if (!IsValid(entity)) then return "@ambientBadPosition" end

		ix.ambient.OpenEditor(client, entity)

		return "@ambientSpawned"
	end
})

ix.command.Add("AmbientEdit", {
	description = "@cmdAmbientEdit",
	superAdminOnly = true,
	privilege = "Manage World FX",
	OnRun = function(self, client)
		local entity = client:GetEyeTrace().Entity

		if (!ix.ambient.IsEmitter(entity)) then
			entity = ix.ambient.FindByAim(client)
		end

		if (!ix.ambient.OpenEditor(client, entity)) then
			return "@ambientNotEmitter"
		end
	end
})

ix.command.Add("AmbientSolid", {
	description = "@cmdAmbientSolid",
	superAdminOnly = true,
	privilege = "Manage World FX",
	OnRun = function(self, client)
		ix.ambient.bManualSolid = !ix.ambient.bManualSolid

		local bSolid = ix.ambient.RefreshSolidity()

		return bSolid and "@ambientSolidOn" or "@ambientSolidOff"
	end
})

ix.command.Add("ViewSounds", {
	description = "@cmdViewSounds",
	superAdminOnly = true,
	privilege = "Manage World FX",
	OnRun = function(self, client)
		netstream.Start(client, "ixAmbientBrowser", "sound")
	end
})

ix.command.Add("ViewParticles", {
	description = "@cmdViewParticles",
	superAdminOnly = true,
	privilege = "Manage World FX",
	OnRun = function(self, client)
		netstream.Start(client, "ixAmbientBrowser", "particle")
	end
})

ix.command.Add("AmbientList", {
	description = "@cmdAmbientList",
	superAdminOnly = true,
	privilege = "Manage World FX",
	OnRun = function(self, client)
		local emitters = ix.ambient.GetAll()

		if (#emitters == 0) then return "@ambientNone" end

		for _, entity in ipairs(emitters) do
			local cfg = entity:GetAmbientConfig() or {}

			client:ChatPrint(string.format("%s [%s] %s — %s", entity:GetAmbientName(),
				entity:GetAmbientKind(), entity:GetActive() and "on" or "off",
				table.concat(cfg.tags or {}, ", ")))
		end
	end
})

local function CanManageProperty(client)
	return ix.ambient.CanManage(client or LocalPlayer())
end

properties.Add("ixAmbientEdit", {
	MenuLabel = "#Настроить эмиттер",
	Order = 910,
	MenuIcon = "icon16/sound_add.png",
	PrependSpacer = true,

	Filter = function(self, entity, client)
		return ix.ambient.IsEmitter(entity) and CanManageProperty(client)
	end,

	Action = function(self, entity)
		self:MsgStart()
			net.WriteEntity(entity)
		self:MsgEnd()
	end,

	Receive = function(self, length, client)
		local entity = net.ReadEntity()

		if (!self:Filter(entity, client)) then return end

		ix.ambient.OpenEditor(client, entity)
	end
})

properties.Add("ixAmbientToggle", {
	MenuLabel = "#Переключить эмиттер",
	Order = 911,
	MenuIcon = "icon16/lightbulb.png",

	Filter = function(self, entity, client)
		return ix.ambient.IsEmitter(entity) and CanManageProperty(client)
	end,

	Action = function(self, entity)
		self:MsgStart()
			net.WriteEntity(entity)
		self:MsgEnd()
	end,

	Receive = function(self, length, client)
		local entity = net.ReadEntity()

		if (!self:Filter(entity, client)) then return end

		entity:ToggleAmbient(0)
	end
})

properties.Add("ixAmbientRemove", {
	MenuLabel = "#Удалить эмиттер",
	Order = 912,
	MenuIcon = "icon16/sound_delete.png",

	Filter = function(self, entity, client)
		return ix.ambient.IsEmitter(entity) and CanManageProperty(client)
	end,

	Action = function(self, entity)
		self:MsgStart()
			net.WriteEntity(entity)
		self:MsgEnd()
	end,

	Receive = function(self, length, client)
		local entity = net.ReadEntity()

		if (!self:Filter(entity, client)) then return end

		netstream.Start(nil, "ixAmbientRemove", entity:EntIndex())
		entity:RemoveAmbient()
	end
})
