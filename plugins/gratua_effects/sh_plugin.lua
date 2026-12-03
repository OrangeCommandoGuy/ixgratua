local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Effects"
PLUGIN.author = "Naast"
PLUGIN.description = "Composites entity-attached visual effects through one shared stencil mask and a baked render-target atlas."

local SYNC_HOOK_PRIORITY = 10000

function PLUGIN:GetHookCallPriority(hookName)
	if (hookName == "PlayerLoadedCharacter") then
		return SYNC_HOOK_PRIORITY
	end
end

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.Include("sv_hooks.lua")
ix.util.Include("cl_hooks.lua")

ix.vfx.LoadFrom(PLUGIN.folder.."/vfx")
