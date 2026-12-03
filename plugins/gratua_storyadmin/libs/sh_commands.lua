CAMI.RegisterPrivilege({
	Name = "Helix - Manage Story",
	MinAccess = "admin"
})

ix.command.Add("StoryAdmin", {
	description = "@cmdStoryAdmin",
	adminOnly = true,
	privilege = "Manage Story",
	OnRun = function(self, client)
		if (SERVER) then
			ix.storyadmin.Grant(client)
		end
	end
})
