local PLUGIN = PLUGIN

PLUGIN.name = "Melee"
PLUGIN.author = "Naast / apathyisdeath"
PLUGIN.description = "Melee plugin for gra'tua cuun."

PLUGIN.meleeKey = KEY_X

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.Include("sv_plugin.lua")
