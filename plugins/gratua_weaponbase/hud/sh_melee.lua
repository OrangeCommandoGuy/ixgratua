ix.util.Include(PLUGIN.folder.."/meta/cl_melee_hud.lua")

if (SERVER) then return end

ix.meleeHUD = ix.meleeHUD or {}

function ix.meleeHUD.Get()
	if (!ix.meleeHUD.instance) then
		ix.meleeHUD.instance = ix.meta.meleeHUD:New()
	end

	return ix.meleeHUD.instance
end
