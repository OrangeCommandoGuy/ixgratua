local PLUGIN = PLUGIN
PLUGIN.name = "Gra'tua Events"
PLUGIN.author = "Naast"
PLUGIN.description = "Data-driven, SQL-persisted world events: a node-graph that spawns entities, drives map logic and applies area effects when toggled on."

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.IncludeDir(PLUGIN.folder.."/event", true)
ix.util.IncludeDir(PLUGIN.folder.."/node", true)
ix.util.IncludeDir(PLUGIN.folder.."/entity", true)
ix.util.IncludeDir(PLUGIN.folder.."/runtime", true)
ix.util.IncludeDir(PLUGIN.folder.."/area", true)
ix.util.IncludeDir(PLUGIN.folder.."/editor", true)

ix.util.Include("sv_hooks.lua")
ix.util.Include("cl_hooks.lua")
