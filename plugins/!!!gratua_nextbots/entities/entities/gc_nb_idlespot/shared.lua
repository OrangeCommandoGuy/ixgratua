ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "Gratua NB Idle Spot"
ENT.Author = "gratua"
ENT.Category = "Gratua Nextbots"
ENT.Spawnable = true
ENT.AdminOnly = true
ENT.isGratuaNextbotIdleSpot = true

function ENT:SetupDataTables()
	self:NetworkVar("String", 0, "SpotTag")
end
