netstream.Hook("ixTrOpen", function(payload)
	if (IsValid(ix.gui.transfer)) then
		ix.gui.transfer:Remove()
	end

	local panel = vgui.Create("ixTravelTransfer")
	panel:Setup(payload)
end)

netstream.Hook("ixTrState", function(state)
	if (IsValid(ix.gui.transfer)) then
		ix.gui.transfer:SetState(state)
	end
end)

netstream.Hook("ixTrAbort", function(reason)
	if (IsValid(ix.gui.transfer)) then
		ix.gui.transfer:OnAbort(reason)
	end
end)

netstream.Hook("ixTrJump", function()
	if (IsValid(ix.gui.transfer)) then
		ix.gui.transfer:Flash()
	end
end)

netstream.Hook("ixTrClose", function()
	if (IsValid(ix.gui.transfer)) then
		ix.gui.transfer:Close()
	end
end)
