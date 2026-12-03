function ENT:Think()
	self:SetNextClientThink(CurTime())
	return true
end

function ENT:Draw()
	if (self:GetNoDraw()) then
		return
	end

	self:DrawShadow(true)
	self:DrawModel()

	if (!self:GetNetVar("saberEffects")) then return end

	local stored = weapons.GetStored("gc_saber_base")
	if (stored and stored.UpdateSaberContactFX) then
		stored.UpdateSaberContactFX(self, self)
	end
end
