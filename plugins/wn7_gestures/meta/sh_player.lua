local playerMeta = FindMetaTable("Player")

function playerMeta:InvalidateGestureSlot(slot)
	self.ixGestureGenerations = self.ixGestureGenerations or {}
	self.ixGestureGenerations[slot] = (self.ixGestureGenerations[slot] or 0) + 1

	if (self.ixNativeGestureSlots) then self.ixNativeGestureSlots[slot] = nil end
end

function playerMeta:RelinquishGestureSlot(slot, layer, model)
	self.ixNativeGestureSlots = self.ixNativeGestureSlots or {}
	self.ixNativeGestureSlots[slot] = {
		layer = layer,
		model = model,
		generations = self.ixGestureGenerations,
		generation = self.ixGestureGenerations and self.ixGestureGenerations[slot]
	}
end

function playerMeta:HasNativeGestureSlot(slot)
	local slots = self.ixNativeGestureSlots
	local receipt = slots and slots[slot]
	if (!receipt) then return false end

	local active = self:GetModel() == receipt.model and self:IsValidLayer(receipt.layer)

	if (self.ixNativeGestureSlots != slots or slots[slot] != receipt) then return true end
	if (active and self.ixGestureGenerations == receipt.generations
		and (!receipt.generations or receipt.generations[slot] == receipt.generation)
		and !(self.ixCustomWeights and self.ixCustomWeights[slot] != nil)) then return true end

	slots[slot] = nil

	return false
end

function playerMeta:AddTween(id, time, sub, target, easing, callback, delay)
	self.tweens = self.tweens or {}
	self.tweens[id] = {t = ix.tween.new(time, sub, target, easing), callback = callback, delay = delay}
end

function playerMeta:ApplyGestureLayer(seqID, autostop, slot, weight, cycle, rate)
	slot = slot or GESTURE_SLOT_CUSTOM
	self:InvalidateGestureSlot(slot)
	weight = weight or 1
	cycle = cycle or 0
	rate = rate or 1
	autostop = autostop and true or false

	self.ixCustomWeights = self.ixCustomWeights or {}
	self.ixCustomWeights[slot] = weight

	if (self.tweens) then
		self.tweens["gestureWeight_"..tostring(slot)] = nil
	end

	if (self.ixGestureTeardown) then
		self.ixGestureTeardown[slot] = nil
	end

	if (weight <= 0) then
		self.ixAppliedWeights = self.ixAppliedWeights or {}
		self.ixAppliedWeights[slot] = weight
	end

	self.ixGestureState = self.ixGestureState or {}

	if (autostop) then
		local dur = (self.SequenceDuration and self:SequenceDuration(seqID) or 0) / (rate != 0 and rate or 1)
		self.ixGestureState[slot] = {oneShot = true, start = CurTime(), dur = dur}
	else
		self.ixGestureState[slot] = nil
	end

	self:AnimSetGestureWeight(slot, weight)
	self:AddVCDSequenceToGestureSlot(slot, seqID, cycle, autostop)
	self:SetLayerCycle(slot, cycle)

	if (self.SetLayerPlaybackRate) then
		self:SetLayerPlaybackRate(slot, rate)
	end
end

function playerMeta:FinishGestureFade(slot)
	if (self.ixGestureState) then
		self.ixGestureState[slot] = nil
	end

	if (self.ixCustomWeights) then
		self.ixCustomWeights[slot] = 0
	end

	self.ixGestureTeardown = self.ixGestureTeardown or {}
	self.ixGestureTeardown[slot] = true
end

function playerMeta:AddGestureWeightTween(weight, slot, time, easing, callback, delay)
	self:InvalidateGestureSlot(slot)

	if (!self.ixCustomWeights) then
		self.ixCustomWeights = {}
	end

	self.ixCustomWeights[slot] = self.ixCustomWeights[slot] or self:GetLayerWeight(slot) or 0

	self:AddTween("gestureWeight_"..tostring(slot), time, self.ixCustomWeights, {[slot] = weight}, easing, function()
		if (weight <= 0) then
			self:FinishGestureFade(slot)
		else
			self.ixCustomWeights[slot] = weight
		end

		if (callback) then
			callback(self)
		end
	end, delay)

	if (SERVER) then
		netstream.Start(nil, "ixGestureWeightTween", self, weight, time, slot, easing, delay or 0)
	end
end

function playerMeta:DoGesture(sequence, autostop)
	self:AddVCDSequenceToGestureSlot(GESTURE_SLOT_VCD, self:LookupSequence(sequence), 0, autostop)
end

function playerMeta:PlayGestureAnimation(sequence)

end
