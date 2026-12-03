local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Comlink"
PLUGIN.author = "Naast"
PLUGIN.description = "In-world codec comlink: scripted dialogue calls, player-to-player calls with accept/reject, and a contact list."

ix.util.IncludeDir(PLUGIN.folder.."/calls", true)
ix.util.IncludeDir(PLUGIN.folder.."/scripted", true)
ix.util.IncludeDir(PLUGIN.folder.."/presence", true)

ix.util.Include("cl_plugin.lua")

function PLUGIN:InitializedPlugins()
	ix.comlink:RegisterExamples()
end
