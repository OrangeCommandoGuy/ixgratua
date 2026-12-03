local PLUGIN = PLUGIN

PLUGIN.name = "Hitmarkers"
PLUGIN.author = "Naast"
PLUGIN.description = "Combat feedback — tiered hit/crit/kill markers, damage numbers, kill confirms, a per-life streak and a personal killfeed, styled on the GRA'TUA CUUN kit."

ix.util.Include("sv_hooks.lua")
ix.util.Include("cl_hooks.lua")

if (CLIENT) then
	ix.option.Add("hmEnabled", ix.type.bool, true, {category = "Hitmarkers"})
	ix.option.Add("hmSound", ix.type.bool, true, {category = "Hitmarkers"})
	ix.option.Add("hmDamage", ix.type.bool, true, {category = "Hitmarkers"})
	ix.option.Add("hmFlash", ix.type.bool, true, {category = "Hitmarkers"})
end
