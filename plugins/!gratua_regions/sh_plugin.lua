local PLUGIN = PLUGIN
PLUGIN.name = "Gra'tua Regions"
PLUGIN.author = "Naast"
PLUGIN.description = "Reusable area primitive: polygon/box shapes with a Z band, membership tracking with enter/leave hooks, and world rendering. Consumers own the geometry."

ix.util.Include(PLUGIN.folder.."/meta/sh_region.lua")
ix.util.Include(PLUGIN.folder.."/meta/cl_region.lua")
ix.util.IncludeDir(PLUGIN.folder.."/region", true)
ix.util.IncludeDir(PLUGIN.folder.."/membership", true)
ix.util.IncludeDir(PLUGIN.folder.."/render", true)
