function SWEP:CanAfford(move)
	local owner = self:GetOwner()
	if (!IsValid(owner) or !owner.GetLocalVar) then return true end

	return owner:GetLocalVar("stm", 0) >= (move.stamina or 0)
end

function SWEP:PayFor(move)
	if (!SERVER) then return end

	local owner = self:GetOwner()
	if (IsValid(owner) and owner.ConsumeStamina) then
		owner:ConsumeStamina(move.stamina or 0)
	end
end

function SWEP:RefundOnHit()
	if (!SERVER) then return end

	local owner = self:GetOwner()
	if (IsValid(owner) and owner.RestoreStamina) then
		owner:RestoreStamina(self.hitStaminaReturn)
	end
end
