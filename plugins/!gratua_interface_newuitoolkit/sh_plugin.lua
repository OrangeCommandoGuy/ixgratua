local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Cuun Interface Toolkit"
PLUGIN.author = "Naast"
PLUGIN.description = "Derma re-implementation of the Gra'tua Cuun (CUUN) HUD design system. "..
	"Adaptive panels, controls and screen widgets ported from the HTML/CSS reference — "..
	"no baked .png chrome, no Awesomium. Open the live showcase with the 'gratua_uikit' console command."

ix.util.Include("cl_afk.lua")
ix.util.Include("cl_plugin.lua")

local fonts = {
	"sofiasans_extrabold",
	"sofiasans_bold",
	"sofiasans_bolditalic",
	"sofiasans_extrabolditalic",
	"sofiasans_italic",
	"sofiasans_light",
	"sofiasans_lightitalic",
	"sofiasans_regular",
	"sofiasans_semibold",
	"sofiasans_semibolditalic",
	"opensans_extrabold",
	"opensans_bold",
	"opensans_bolditalic",
	"opensans_extrabolditalic",
	"opensans_italic",
	"opensans_light",
	"opensans_lightitalic",
	"opensans_regular",
	"opensans_semibold",
	"opensans_semibolditalic"
}

for i, name in ipairs(fonts) do
	resource.AddFile("resource/fonts/"..name..".ttf")
end
