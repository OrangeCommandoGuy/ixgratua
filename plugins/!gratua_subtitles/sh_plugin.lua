local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Subtitles"
PLUGIN.author = "Naast"
PLUGIN.description = "One caption stack, timed off the audio it belongs to, that every other system draws through."

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)

if (CLIENT) then
	ix.option.Add("subtitles", ix.type.bool, true, {category = "subtitles"})
	ix.option.Add("subtitleScale", ix.type.number, 1, {
		category = "subtitles",
		min = 0.7,
		max = 2,
		decimals = 2
	})
end
