local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Placement API"
PLUGIN.author = "Naast"
PLUGIN.description = "Ghost-preview placement sessions: a plugin registers what may be placed, the player positions it in-world, and the server re-validates before it spawns."

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
