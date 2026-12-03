local INDUSTRIAL_PREFIX = "industrialmusic/gratua_industrialplaylist - track "
local INDUSTRIAL_TRACKS = 56

local industrial = {}

for index = 1, INDUSTRIAL_TRACKS do
	industrial[index] = {path = INDUSTRIAL_PREFIX..index..".wav"}
end

ix.ambient.RegisterPreset("industrial_playlist", {
	kind = "sound",
	title = "Industrial playlist",
	role = "ambient",
	spatial = "2d",
	volume = 0.5,
	order = "random",
	loop = true,
	crossfade = 4,
	falloff = {inner = 768, outer = 3072},
	queue = industrial
})
