local PLUGIN = PLUGIN

PLUGIN.name = "Loading Screen"
PLUGIN.description = "FO4-style hologram loading screen: server-authoritative start/finish, click-to-enter resolve."
PLUGIN.author = "Naast"

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)

function PLUGIN:PlayerMovementRestricted(client)
	if (SERVER and ix.loading and ix.loading.active[client]) or
		(CLIENT and client == LocalPlayer() and IsValid(ix.gui.loading)) then
		return true
	end
end
