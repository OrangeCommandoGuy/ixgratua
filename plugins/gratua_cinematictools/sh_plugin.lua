PLUGIN.name = "Gra'tua Cinematic Tools"
PLUGIN.author = "Naast / apathyisdeath"
PLUGIN.description = "In-game cinematic editor and scene runtime."

ix.util.IncludeDir(PLUGIN.folder.."/core", true)
ix.util.IncludeDir(PLUGIN.folder.."/play", true)
ix.util.IncludeDir(PLUGIN.folder.."/fx", true)
ix.util.IncludeDir(PLUGIN.folder.."/edit", true)
ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.IncludeDir(PLUGIN.folder.."/derma/editor", true)
ix.util.Include("derma/workspace/cl_lanes.lua")
ix.util.Include("derma/workspace/cl_viewport.lua")
ix.util.Include("derma/workspace/cl_workspace.lua")
ix.util.Include("derma/workspace/cl_workspace_chrome.lua")
ix.util.Include("derma/workspace/cl_workspace_inspector.lua")
ix.util.Include("derma/workspace/cl_workspace_composer.lua")
ix.util.Include("derma/workspace/cl_workspace_details.lua")
ix.util.Include("derma/workspace/cl_workspace_lights.lua")
ix.util.Include("derma/workspace/cl_workspace_actorlinks.lua")
ix.util.Include("derma/workspace/cl_workspace_actions.lua")
ix.util.Include("derma/workspace/cl_workspace_groups.lua")
ix.util.Include("derma/workspace/cl_workspace_gizmos.lua")
ix.util.Include("derma/workspace/cl_workspace_assets.lua")
ix.util.Include("derma/workspace/cl_workspace_pose.lua")
ix.util.Include("derma/workspace/cl_curves.lua")
ix.util.Include("sv_workspace.lua")
ix.util.Include("sh_commands.lua")
ix.util.Include("cl_workspace.lua")

ix.util.Include("cl_plugin.lua")
ix.util.Include("sv_plugin.lua")

if (SERVER) then
	ix.cinematic.LoadScenes(PLUGIN.folder.."/scenes")
end

function PLUGIN:PlayerMovementRestricted(client)
	if (client:GetScene()) then
		return true
	end
end

ix.cinematic.LoadCinematicActions(PLUGIN.folder.."/cinematic_actions")
