netstream.Hook("ixWorldPanelUVEditor", function(entity, panelID)
	local editor = ix.worldPanel.OpenUVEditor(entity, panelID or nil)
	if (!IsValid(editor)) then
		ix.util.Notify(L("gcRTUVUnavailable"))
	end
end)

concommand.Add("ix_worldpanel_uv", function(_, _, arguments)
	ix.command.Send("WorldPanelUV", arguments[1])
end)
