local PLUGIN = PLUGIN

ix.command.Add("WorldPanelUV", {
	description = "@cmdWorldPanelUV",
	adminOnly = true,
	arguments = {bit.bor(ix.type.string, ix.type.optional)},
	OnRun = function(self, client, panelID)
		if (SERVER) then
			return PLUGIN:OpenWorldPanelUV(client, panelID)
		end
	end
})
