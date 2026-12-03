local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Quests"
PLUGIN.author = "Naast"
PLUGIN.description = "Node-based quest system with a graph editor and dialogue links."

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.Include("sv_hooks.lua")
ix.util.Include("sv_escort_attachments.lua")
ix.util.Include("sv_escort.lua")
ix.util.Include("sv_escort_archive.lua")
ix.util.Include("editor/sv_escort_editor.lua")
ix.util.Include("editor/cl_escort_editor.lua")
