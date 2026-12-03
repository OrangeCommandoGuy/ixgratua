local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua LVS Integration"
PLUGIN.author = "Naast"
PLUGIN.description = "Support layer for the LVS vehicle framework: toolkit options and binds, HUD re-routing, effect overrides, quiet notices, and a 3D2D cockpit base."

ix.lvs.SilenceUpdateChecks()
ix.lvs.SetupConfigs()

ix.util.Include("sv_plugin.lua")
ix.util.Include("cl_plugin.lua")
