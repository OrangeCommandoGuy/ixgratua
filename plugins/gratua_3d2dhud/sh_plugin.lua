local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua 3D2D Interface"
PLUGIN.author = "Naast"
PLUGIN.description = "Implementation of most 3D2D HUD things is here."

ix.option.Add("disable3D2DHud", ix.type.bool, false, {
	category = "Miscellaneous"
})

ix.util.Include("cl_plugin.lua")

function PLUGIN:CanDrawAmmoHUD()
	return false
end
