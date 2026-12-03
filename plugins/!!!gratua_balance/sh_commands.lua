local PLUGIN = PLUGIN

CAMI.RegisterPrivilege({
	Name = ix.balance.VIEW_PRIVILEGE,
	MinAccess = "admin"
})

CAMI.RegisterPrivilege({
	Name = ix.balance.MANAGE_PRIVILEGE,
	MinAccess = "superadmin"
})

ix.command.Add("Balance", {
	description = "@cmdBalance",
	adminOnly = true,
	privilege = "View Balance",
	OnRun = function(self, client)
		if (SERVER) then
			PLUGIN:GrantBalance(client)
		end
	end
})
