ENT.Type = "anim"
ENT.Spawnable = false
ENT.Purpose = "Le thing for le nextbots"
ENT.isGratuaNextbotWep = true

function ENT:SetupDataTables()
	self:NetworkVar("Entity", 0, "WepOwner")

	if ( SERVER) then
		self:NetworkVarNotify("WepOwner", self.OnWepOwnerChanged)
	end
end
