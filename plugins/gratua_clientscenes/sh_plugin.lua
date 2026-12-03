local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Client Scenes"
PLUGIN.author = "Naast"
PLUGIN.description = "mlem"

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.Include("cl_plugin.lua")
ix.util.Include("cl_hooks.lua")

ix.clientScene.LoadFrom(PLUGIN.folder.."/cscenes")
