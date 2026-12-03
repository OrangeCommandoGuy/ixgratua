local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Music"
PLUGIN.description = "Layered, beat-synced music orchestration."
PLUGIN.author = "Naast"

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.IncludeDir(PLUGIN.folder.."/client", true)

ix.music.Soundstream = ix.music.CreateStream("main")

if (CLIENT) then
	hook.Add("InitPostEntity", "ixSoundstreamRequestSync", function()
		netstream.Start("ixSoundstreamRequest")
	end)
end
