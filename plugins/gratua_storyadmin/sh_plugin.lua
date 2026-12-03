local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Story Ops"
PLUGIN.author = "Naast"
PLUGIN.description = "Admin panel over the live quest and dialogue runtimes: who is on which "..
	"node, what every crew is running, which conversations are open, and how the last "..
	"hundred of each resolved - plus the log types for those beats."

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.IncludeDir(PLUGIN.folder.."/fields", true)

ix.util.Include("sv_hooks.lua")
