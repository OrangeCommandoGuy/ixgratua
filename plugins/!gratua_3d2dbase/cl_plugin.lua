local PLUGIN = PLUGIN

function PLUGIN:CatchCamPos()
	local camPlugin = ix.plugin.Get("gratua_camera")
	if (!camPlugin) then return end

	return camPlugin:GetLerpedOrigin()
end

function PLUGIN:CatchCamAng()
	local camPlugin = ix.plugin.Get("gratua_camera")
	if (!camPlugin) then return end

	return camPlugin:GetLerpedAngle()
end

function PLUGIN:CatchCamFOV()
	local camPlugin = ix.plugin.Get("gratua_camera")
	if (!camPlugin) then return end

	return camPlugin:GetActualFOV()
end

function PLUGIN:SetCamPos(pos)
	local camPlugin = ix.plugin.Get("gratua_camera")
	if (!camPlugin) then return end

	return camPlugin:SetLerpedOrigin(pos)
end

function PLUGIN:SetCamAng(angles)
	local camPlugin = ix.plugin.Get("gratua_camera")
	if (!camPlugin) then return end

	return camPlugin:SetLerpedAngles(angles)
end

function PLUGIN:SetCamFOV(fov)
	local camPlugin = ix.plugin.Get("gratua_camera")
	if (!camPlugin) then return end

	return camPlugin:SetLerpedFOV(fov)
end
