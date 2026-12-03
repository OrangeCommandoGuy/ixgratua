local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Dialogue System"
PLUGIN.description = "Server-authoritative branching dialogues with SWTOR-style group conversations and a node-based editor."
PLUGIN.author = "Naast"

ix.util.Include(PLUGIN.folder.."/meta/sh_dialogue.lua")
ix.util.Include(PLUGIN.folder.."/meta/sv_dialogue.lua")
ix.util.Include(PLUGIN.folder.."/meta/cl_dialogue.lua")
ix.util.IncludeDir(PLUGIN.folder.."/nets", true)

for _, name in ipairs({
	"cl_ops",
	"cl_widgets",
	"cl_browser",
	"cl_catalog",
	"cl_markup",
	"cl_card",
	"cl_inspector",
	"cl_editor"
}) do
	ix.util.Include(PLUGIN.folder.."/editor/"..name..".lua")
end

ix.util.Include("cl_plugin.lua")
