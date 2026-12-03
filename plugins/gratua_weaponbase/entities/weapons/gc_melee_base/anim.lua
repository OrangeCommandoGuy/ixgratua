local ATTACK_SLOT = GESTURE_SLOT_ATTACK_AND_RELOAD

function SWEP:PlayAttackAnim(move)
	if (!SERVER) then return end

	local owner = self:GetOwner()
	if (!IsValid(owner) or !owner.PlayGestureAnimationEx) then return end

	local anim = move.anim
	if (!anim or anim == "") then return end

	local seqID = owner:LookupSequence(anim)
	if (!seqID or seqID <= 0) then return end

	local animDur = owner:SequenceDuration(seqID)
	local total = move.windup + move.active + move.recovery
	local rate = (animDur > 0 and total > 0) and math.Clamp(animDur / total, 0.5, 4) or 1
	self.lastAnimRate = rate

	owner:PlayGestureAnimationEx(anim, true, ATTACK_SLOT, 1, 0, rate)
end

function SWEP:StopAttackAnim()
	if (!SERVER) then return end

	local owner = self:GetOwner()
	if (!IsValid(owner) or !owner.AddGestureWeightTween) then return end

	owner:AddGestureWeightTween(0, ATTACK_SLOT, 0.12, "outQuad")
end

function SWEP:ApplyHitstop(duration)
	if (!SERVER) then return end

	local owner = self:GetOwner()
	if (!IsValid(owner) or !owner.SetGestureLayerRate) then return end

	owner:SetGestureLayerRate(ATTACK_SLOT, 0)

	local rate = self.lastAnimRate or 1
	timer.Create("ixMeleeHitstop"..self:EntIndex(), duration, 1, function()
		if (IsValid(owner) and owner.SetGestureLayerRate) then
			owner:SetGestureLayerRate(ATTACK_SLOT, rate)
		end
	end)
end
