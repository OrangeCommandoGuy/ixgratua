ix.command.Add("CinematicEditorNew", {
	description = "@cineWCommand",
	adminOnly = true,
	privilege = "Manage Cinematics",
	OnCheckAccess = function(_, client)
		return IsValid(client) and client:IsAdmin()
	end,
	OnRun = function(_, client)
		if (SERVER) then ix.cinematic.OpenWorkspace(client) end
	end
})
