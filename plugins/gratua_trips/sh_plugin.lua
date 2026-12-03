local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Trips"
PLUGIN.author = "Naast"
PLUGIN.description = "Registered client visual-effect 'trips' (derma + screenspace + world) driven server-side."

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)

ix.util.Include("cl_plugin.lua")
ix.util.Include("sv_hooks.lua")
ix.util.Include("sh_commands.lua")

ix.trip.LoadFromDir(PLUGIN.folder.."/trips")
