local PLUGIN = PLUGIN

function PLUGIN:CameraForceADS(client)
	local pnl = ix.gui and ix.gui.comlink

	return IsValid(pnl) and !pnl.observer and true or false
end
