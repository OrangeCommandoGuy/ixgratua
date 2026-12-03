local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Status Effects"
PLUGIN.description = "Does the thing"
PLUGIN.author = "Naast & kawasaniac's particles"

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.Include("sv_util.lua")
ix.util.Include("sv_hooks.lua")
ix.util.Include("sh_hooks.lua")
ix.statusEffect.LoadFrom(PLUGIN.folder.."/statusEffects")

game.AddParticles("reborn_status.pcf")
game.AddParticles("reborn_coollightning.pcf")

ix.config.Add("corpseMax", 8, "Максимальное количество возможных трупов игроков.", nil, {
	data = {min = 0, max = 20},
	category = "Persistent Corpses"
})
