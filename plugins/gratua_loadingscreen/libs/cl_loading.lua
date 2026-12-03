netstream.Hook("ixLoadStart", function(opts)
	if (IsValid(ix.gui.loading)) then
		ix.gui.loading:Remove()
	end

	local panel = vgui.Create("ixLoadingScreen")
	panel:Build(opts)
end)

netstream.Hook("ixLoadFinish", function()
	if (IsValid(ix.gui.loading)) then
		ix.gui.loading:SetReady()
	end
end)
