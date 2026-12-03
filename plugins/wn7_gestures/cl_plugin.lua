netstream.Hook("ixGestureAnimation", function(client, sequence)
	if (!IsValid(client)) then return end

	client:AddVCDSequenceToGestureSlot(GESTURE_SLOT_VCD, sequence, 0, true)
end)

netstream.Hook("ixGestureAnimationEx", function(client, sequence, autostop, slot, weight, cycle, rate)
	if (!IsValid(client)) then return end

	client:ApplyGestureLayer(client:LookupSequence(sequence), autostop, slot, weight, cycle, rate)
end)

netstream.Hook("ixGestureLayerCycle", function(client, layer, cycle)
	if (!IsValid(client)) then return end

	client:SetLayerCycle(layer, cycle)
end)

netstream.Hook("ixGestureLayerRate", function(client, layer, rate)
	if (!IsValid(client)) then return end

	if (client.SetLayerPlaybackRate) then
		client:SetLayerPlaybackRate(layer, rate)
	end
end)

netstream.Hook("ixGestureWeightTween", function(client, weight, time, slot, easing, delay)
	if (!IsValid(client)) then return end

	client:AddGestureWeightTween(weight, slot, time, easing, nil, delay)
end)

netstream.Hook("ixOpenHandSignalMenu", function()
	if (IsValid(ix.gui.handsignalMenu)) then
		ix.gui.handsignalMenu:Remove()
	end

	vgui.Create("ixGestureWheel")
end)
