local playerMeta = FindMetaTable("Player")

function playerMeta:PlayGestureAnimation(animation)
	local sequence = animation
	self:AddVCDSequenceToGestureSlot(GESTURE_SLOT_VCD, sequence, 0, true)

	netstream.Start(self:GetPos(), "ixGestureAnimation", self, animation)
end

function playerMeta:PlayGestureAnimationEx(animation, bAutoStop, slot, weight, cycle, rate)
	slot = slot or GESTURE_SLOT_CUSTOM
	weight = weight or 1
	cycle = cycle or 0
	rate = rate or 1

	local seqID = isstring(animation) and self:LookupSequence(animation) or self:SelectWeightedSequence(animation)
	local seqName = isstring(animation) and animation or self:GetSequenceName(seqID)

	netstream.Start(self:GetPos(), "ixGestureAnimationEx", self, seqName, bAutoStop and true or false, slot, weight, cycle, rate)

	self:ApplyGestureLayer(seqID, bAutoStop, slot, weight, cycle, rate)
end

function playerMeta:SetGestureLayerRate(layer, rate)
	if (self.SetLayerPlaybackRate) then
		self:SetLayerPlaybackRate(layer, rate)
	end

	netstream.Start(self:GetPos(), "ixGestureLayerRate", self, layer, rate)
end

function playerMeta:BroadcastLayerCycle(layer, cycle)
	netstream.Start(self:GetPos(), "ixGestureLayerCycle", self, layer, cycle)
end

netstream.Hook("ixAskForGestureAnimation", function(client, gest)
	if (!isstring(gest) or !client:IsPlayer() or (client.ixGestDelay and client.ixGestDelay > CurTime())) then return end

	local sequence = client:LookupSequence(gest)
	if (!sequence or sequence < 0) then return end

	client:PlayGestureAnimation(sequence)
	client.ixGestDelay = CurTime() + 1
end)
