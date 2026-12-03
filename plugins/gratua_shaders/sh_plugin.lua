local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Shaders"
PLUGIN.author = "Original: Meetric, Akabenko, Mercury | Helix port: Naast (+ a shit ton of Claude slop (sorry claude))"
PLUGIN.description = "Server-controllable GShader/Mercury post-processing, ConVar-free."

if (CLIENT) then
	function PLUGIN:OnClientReady(identifier, fn)
		if (IsValid(LocalPlayer())) then
			timer.Simple(0, fn)
			return
		end

		local thinkName = "ixShadersReady."..identifier
		hook.Add("Think", thinkName, function()
			if (!IsValid(LocalPlayer())) then return end
			hook.Remove("Think", thinkName)
			fn()
		end)
	end
end

ix.util.Include("sh_options.lua")
ix.util.Include("sh_schema.lua")
ix.util.Include("surface_damage/sh_options.lua")
ix.util.Include("surface_damage/sh_surface_damage.lua")
ix.util.Include("meta/cl_surface_damage.lua")
ix.util.Include("meta/cl_surface_damage_trail.lua")
ix.util.Include("surface_damage/cl_surface_damage.lua")
ix.util.Include("surface_damage/cl_contacts.lua")
ix.util.Include("meta/cl_surface_damage_contact.lua")
ix.util.Include("sv_options.lua")
ix.util.Include("cl_options.lua")

ix.util.Include("grading/sh_colorgrade.lua")
ix.util.Include("meta/sh_colorgrade.lua")
ix.util.Include("meta/cl_colorgrade_session.lua")
ix.util.Include("grading/sv_colorgrade.lua")
ix.util.Include("grading/cl_colorgrade.lua")

ix.util.Include("sh_commands.lua")

ix.util.Include("rift/sh_rift.lua")
ix.util.Include("meta/sh_rift.lua")
ix.util.Include("meta/cl_rift.lua")
ix.util.Include("meta/cl_rift_invasion.lua")
ix.util.Include("rift/sv_rift.lua")
ix.util.Include("rift/cl_rift.lua")

do
	local hasNikNaks = NikNaks != nil or file.Exists("includes/modules/niknaks.lua", "LUA")

	if (!hasNikNaks) then
		for _, addon in ipairs(engine.GetAddons()) do
			if (addon.wsid == "2861839844") then
				hasNikNaks = true
				break
			end
		end
	end

	if (hasNikNaks) then
		pcall(require, "niknaks")
	end
end

ix.util.IncludeDir(PLUGIN.folder.."/shaderlib", true)

ix.util.IncludeDir(PLUGIN.folder.."/effects", true)

ix.util.Include("rift/cl_render.lua")
ix.util.Include("rift/cl_invasion.lua")

ix.util.Include("grading/cl_render.lua")
ix.util.Include("grading/ui/cl_controls.lua")
ix.util.Include("grading/ui/cl_editor.lua")

ix.util.Include("meta/cl_surface_damage_renderer.lua")
ix.util.Include("surface_damage/cl_render.lua")
ix.util.Include("surface_damage/cl_demo.lua")
ix.util.Include("surface_damage/cl_hooks.lua")
