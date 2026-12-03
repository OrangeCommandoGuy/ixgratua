SWEP.gestureWeightShoot = 1
SWEP.gestureWeightBolt = 1
SWEP.gestureWeightReload = 1

SWEP.gestureRateShoot = 1
SWEP.gestureRateBolt = 1
SWEP.gestureRateReload = nil
SWEP.gestureRateMin = 0.25
SWEP.gestureRateMax = 4

function SWEP:GetGestureWeight(weight)
	return math.Clamp(isnumber(weight) and weight or 1, 0, 1)
end

function SWEP:GetGestureRate(animation, explicit, duration)
	if (isnumber(explicit)) then return explicit end
	if (explicit == false or !duration or duration <= 0) then return 1 end

	local owner = self:GetOwner()

	if (!IsValid(owner) or !owner.SelectWeightedSequence) then return 1 end

	local seqID = isstring(animation) and owner:LookupSequence(animation)
		or owner:SelectWeightedSequence(animation)

	if (!seqID or seqID <= 0) then return 1 end

	local animLength = owner:SequenceDuration(seqID)

	if (!animLength or animLength <= 0) then return 1 end

	return math.Clamp(animLength / duration, self.gestureRateMin, self.gestureRateMax)
end
