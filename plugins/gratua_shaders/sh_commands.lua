local PLUGIN = PLUGIN

PLUGIN.managePrivilege = "Helix - Manage Shaders"

CAMI.RegisterPrivilege({
	Name = PLUGIN.managePrivilege,
	MinAccess = "admin"
})

ix.command.Add("ShaderConfig", {
	description = "@cmdShaderConfig",
	adminOnly = true,
	OnRun = function(self, client)
		if (!PLUGIN:CanManage(client)) then
			return "@shaderNoAccess"
		end

		client.ixShaderEditorOpen = true
		PLUGIN:SendEditorState(client, true)
	end
})

ix.command.Add("RiftTune", {
	description = "@cmdRiftTune",
	adminOnly = true,
	arguments = {ix.type.string, ix.type.string, ix.type.string},
	OnRun = function(self, client, id, parameter, value)
		if (SERVER) then
			return ix.rift.RunCommand("RiftTune", client, id, parameter, value)
		end
	end
})

ix.command.Add("RiftEnable", {
	description = "@cmdRiftEnable",
	adminOnly = true,
	arguments = {ix.type.string, ix.type.string},
	OnRun = function(self, client, id, enabled)
		if (SERVER) then
			return ix.rift.RunCommand("RiftEnable", client, id, enabled)
		end
	end
})

ix.command.Add("RiftRemove", {
	description = "@cmdRiftRemove",
	adminOnly = true,
	arguments = {ix.type.string},
	OnRun = function(self, client, id)
		if (SERVER) then
			return ix.rift.RunCommand("RiftRemove", client, id)
		end
	end
})

ix.command.Add("RiftList", {
	description = "@cmdRiftList",
	adminOnly = true,
	arguments = {},
	OnRun = function(self, client)
		if (SERVER) then
			return ix.rift.RunCommand("RiftList", client)
		end
	end
})

ix.command.Add("RiftStart", {
	description = "@cmdRiftStart",
	adminOnly = true,
	arguments = {ix.type.string},
	OnRun = function(self, client, id)
		if (SERVER) then
			return ix.rift.RunCommand("RiftStart", client, id)
		end
	end
})

ix.command.Add("RiftEnd", {
	description = "@cmdRiftEnd",
	adminOnly = true,
	arguments = {},
	OnRun = function(self, client)
		if (SERVER) then
			return ix.rift.RunCommand("RiftEnd", client)
		end
	end
})

ix.command.Add("RiftCancel", {
	description = "@cmdRiftCancel",
	adminOnly = true,
	arguments = {},
	OnRun = function(self, client)
		if (SERVER) then
			return ix.rift.RunCommand("RiftCancel", client)
		end
	end
})

ix.command.Add("RiftBox", {
	description = "@cmdRiftBox",
	adminOnly = true,
	arguments = {
		ix.type.string,
		bit.bor(ix.type.string, ix.type.optional),
		bit.bor(ix.type.string, ix.type.optional),
		bit.bor(ix.type.string, ix.type.optional)
	},
	OnRun = function(self, client, id, width, depth, height)
		if (SERVER) then
			return ix.rift.RunCommand("RiftBox", client, id, width, depth, height)
		end
	end
})

ix.command.Add("ColorGrade", {
	description = "@cmdColorGrade",
	adminOnly = true,
	privilege = "Manage Shaders",
	OnCheckAccess = function(self, client)
		return IsValid(client) and client:IsPlayer() and client:IsAdmin()
	end,
	OnRun = function(self, client)
		if (SERVER) then
			return PLUGIN:OpenColorGrade(client)
		end
	end
})
