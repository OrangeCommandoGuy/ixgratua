local PLUGIN = PLUGIN

PLUGIN.name = "Color Correction"
PLUGIN.description = "Map LUT color correction entities; the screen-space grade lives in gratua_shaders (cc.*)."
PLUGIN.author = "Naast"

if (SERVER) then
	function PLUGIN:InitPostEntity()
		local mapCC = ix.cc.maps[game.GetMap()]
		if (mapCC) then
			ix.cc:StartColorCorrection(mapCC)
		end
	end
end
