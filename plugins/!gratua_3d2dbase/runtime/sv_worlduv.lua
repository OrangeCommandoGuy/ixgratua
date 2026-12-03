local PLUGIN = PLUGIN
PLUGIN.MAX_UV_PANEL_ID = 128

function PLUGIN:OpenWorldPanelUV(client, panelID)
	if (!IsValid(client) or !client:IsAdmin()) then return "@gcRTUVNoAccess" end
	if (panelID != nil and (!isstring(panelID) or #panelID == 0 or #panelID > self.MAX_UV_PANEL_ID)) then
		return "@gcRTUVInvalidPanelID"
	end

	local entity = client:Get3D2DInteraction()
	if (!IsValid(entity)) then
		entity = client:GetEyeTrace().Entity
	end

	if (!IsValid(entity)) then return "@gcRTUVNoTarget" end

	local class = entity:GetClass()
	if (class != "ix_gc_3d2d_base" and !scripted_ents.IsBasedOn(class, "ix_gc_3d2d_base")) then
		return "@gcRTUVNoTarget"
	end

	netstream.Start(client, "ixWorldPanelUVEditor", entity, panelID or false)

	return true
end
