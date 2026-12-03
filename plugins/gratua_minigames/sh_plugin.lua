local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Minigames"
PLUGIN.author = "Naast"
PLUGIN.description = "The Reclamator minigame suite — diegetic device screens drawn on the "..
	"Gra'tua Cuun UI toolkit. Ships the Mining Cut (Резак) seam-tracing game used to "..
	"work crew raw-material seams, plus the rest of the salvage suite."

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.IncludeDir(PLUGIN.folder.."/games", true)

ix.util.Include("cl_hooks.lua")
ix.util.Include("sv_hooks.lua")

function PLUGIN:PlayerMovementRestricted(client)
	if (client:HasMiniGame()) then
		return true
	end
end
