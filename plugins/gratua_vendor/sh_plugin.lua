local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Vendors"
PLUGIN.author = "Naast"
PLUGIN.description = "NPC vendors with randomized type-driven stock, spawn points, dialogue integration, "..
	"an in-game editor reached from the context menu and persistence through the saveEnts plugin. "..
	"Both static NPCs and nextbots can be vendors."

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)

ix.util.Include("sv_plugin.lua")
ix.util.Include("cl_plugin.lua")

CAMI.RegisterPrivilege({
	Name = "Helix - Manage Vendors",
	MinAccess = "superadmin"
})

ix.config.Add("vendorUseRange", 128, "How close a player must stand to use a vendor.", nil, {
	data = {min = 64, max = 512},
	category = "vendor"
})

ix.config.Add("vendorSpawnInterval", 10, "Seconds between vendor spawn point checks.", nil, {
	data = {min = 5, max = 120},
	category = "vendor"
})

ix.command.Add("VendorSpawn", {
	description = "@cmdVendorSpawn",
	superAdminOnly = true,
	privilege = "Manage Vendors",
	arguments = {
		bit.bor(ix.type.text, ix.type.optional)
	},
	OnRun = function(self, client, typeID)
		local bSuccess, fault = ix.vendor.SpawnAtTrace(client, typeID or "", false)

		if (!bSuccess) then
			return fault and "@"..fault or "@vendorBadPosition"
		end

		return "@vendorSpawned"
	end
})

ix.command.Add("VendorSpawnPoint", {
	description = "@cmdVendorSpawnPoint",
	superAdminOnly = true,
	privilege = "Manage Vendors",
	arguments = {
		bit.bor(ix.type.text, ix.type.optional)
	},
	OnRun = function(self, client, typeID)
		local bSuccess, fault = ix.vendor.SpawnAtTrace(client, typeID or "", true)

		if (!bSuccess) then
			return fault and "@"..fault or "@vendorBadPosition"
		end

		return "@vendorSpawnPointPlaced"
	end
})

ix.command.Add("VendorTypes", {
	description = "@cmdVendorTypes",
	superAdminOnly = true,
	privilege = "Manage Vendors",
	OnRun = function(self, client)
		ix.vendor.SendTypes(client)
	end
})

ix.command.Add("VendorEdit", {
	description = "@cmdVendorEdit",
	superAdminOnly = true,
	privilege = "Manage Vendors",
	OnRun = function(self, client)
		local entity = client:GetEyeTrace().Entity

		if (!IsValid(entity) or (entity:GetClass() != "gc_vendor_spawn" and !entity.ixVendor)) then
			return "@vendorNotVendor"
		end

		local payload = ix.vendor.BuildEditPayload(client, entity)

		if (payload) then
			netstream.Start(client, "ixVendorEditOpen", entity:EntIndex(), payload)
		end
	end
})

local function CanManageProperty(client)
	client = client or LocalPlayer()

	return CAMI.PlayerHasAccess(client, "Helix - Manage Vendors")
end

properties.Add("ixVendorEdit", {
	MenuLabel = "#Настроить торговца",
	Order = 900,
	MenuIcon = "icon16/cart_edit.png",
	PrependSpacer = true,

	Filter = function(self, entity, client)
		if (!IsValid(entity)) then return false end
		if (!entity:GetNetVar("ixVendor") and entity:GetClass() != "gc_vendor_spawn") then return false end

		return CanManageProperty(client)
	end,

	Action = function(self, entity)
		self:MsgStart()
			net.WriteEntity(entity)
		self:MsgEnd()
	end,

	Receive = function(self, length, client)
		local entity = net.ReadEntity()

		if (!IsValid(entity) or !self:Filter(entity, client)) then return end

		local payload = ix.vendor.BuildEditPayload(client, entity)

		if (payload) then
			netstream.Start(client, "ixVendorEditOpen", entity:EntIndex(), payload)
		end
	end
})

properties.Add("ixVendorMake", {
	MenuLabel = "#Сделать торговцем",
	Order = 901,
	MenuIcon = "icon16/cart_add.png",

	Filter = function(self, entity, client)
		if (!IsValid(entity) or entity:GetNetVar("ixVendor")) then return false end
		if (!scripted_ents.IsBasedOn(entity:GetClass(), "nb_core")) then return false end

		return CanManageProperty(client)
	end,

	Action = function(self, entity)
		self:MsgStart()
			net.WriteEntity(entity)
		self:MsgEnd()
	end,

	Receive = function(self, length, client)
		local entity = net.ReadEntity()

		if (!IsValid(entity) or !self:Filter(entity, client)) then return end

		netstream.Start(client, "ixVendorMakeMenu", entity:EntIndex(), ix.vendor.GetTypeIDs())
	end
})

properties.Add("ixVendorRemove", {
	MenuLabel = "#Убрать торговца",
	Order = 902,
	MenuIcon = "icon16/cart_delete.png",

	Filter = function(self, entity, client)
		if (!IsValid(entity) or !entity:GetNetVar("ixVendor")) then return false end
		if (!scripted_ents.IsBasedOn(entity:GetClass(), "nb_core")) then return false end

		return CanManageProperty(client)
	end,

	Action = function(self, entity)
		self:MsgStart()
			net.WriteEntity(entity)
		self:MsgEnd()
	end,

	Receive = function(self, length, client)
		local entity = net.ReadEntity()

		if (!IsValid(entity) or !self:Filter(entity, client)) then return end

		ix.vendor.RemoveVendorComponent(client, entity)
	end
})
