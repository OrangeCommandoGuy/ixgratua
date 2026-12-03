local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Door Lock"
PLUGIN.author = "Naast"
PLUGIN.description = "Persistent, configurable keypads for map doors."

CAMI.RegisterPrivilege({
	Name = "Helix - Manage Door Locks",
	MinAccess = "admin"
})

ix.util.Include("persistence/sv_doorlock.lua")
ix.util.Include("sv_plugin.lua")
ix.util.Include("cl_plugin.lua")
ix.util.Include("sh_commands.lua")
