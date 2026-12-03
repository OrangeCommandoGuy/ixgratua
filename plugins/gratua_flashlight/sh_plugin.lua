local PLUGIN = PLUGIN
PLUGIN.name = "Gra'tua Flashlight"
PLUGIN.description = "A head-mounted flashlight that tracks the player's aim in third person."
PLUGIN.author = "Naast"
PLUGIN.flashlights = PLUGIN.flashlights or {}

PLUGIN.TOGGLE_KEY = KEY_F
PLUGIN.LIGHT_FOV = 65
PLUGIN.LIGHT_NEARZ = 12
PLUGIN.LIGHT_FARZ = 1024
PLUGIN.LIGHT_COLOR = "255 255 255"
PLUGIN.LIGHT_TEXTURE = "effects/flashlight/soft"
PLUGIN.HEAD_OFFSET = Vector(8, 0, 2)

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.Include("sv_hooks.lua")
