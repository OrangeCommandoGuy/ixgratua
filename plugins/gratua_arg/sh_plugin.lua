local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua ARG"
PLUGIN.author = "Naast"
PLUGIN.description = "An Imperial authorization sequence and ready room for played character sessions."

ix.arg = ix.arg or {}
ix.util.Include("sh_text.lua")

local function OnConfigChanged()
	if (SERVER) then ix.arg.RefreshConfig() end
end

ix.config.Add("argEnabled", false, L("argConfigEnabledDescription"), OnConfigChanged, {
	category = "argCategory",
	nameKey = "argConfigEnabled"
})

ix.config.Add("argReadyRequired", 2, L("argConfigRequiredDescription"), OnConfigChanged, {
	category = "argCategory",
	nameKey = "argConfigRequired",
	data = {min = 1, max = game.MaxPlayers()}
})

ix.config.Add("argPCSSession", "", L("argConfigSessionDescription"), OnConfigChanged, {
	category = "argCategory",
	nameKey = "argConfigSession"
})

ix.config.Add("argOpeningScene", "", L("argConfigOpeningDescription"), OnConfigChanged, {
	category = "argCategory",
	nameKey = "argConfigOpening"
})

ix.util.Include("sequence/sh_boot.lua")
ix.util.Include("sequence/sv_questions.lua")
ix.util.Include("meta/sv_argplayer.lua")
ix.util.Include("sv_arg.lua")
ix.util.Include("sh_commands.lua")
ix.util.Include("cl_media.lua")
ix.util.Include("cl_arg.lua")
