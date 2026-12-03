ENT.Base = "ix_crew_structure"
ENT.Type = "anim"
ENT.PrintName = "Crew Container"
ENT.Spawnable = false
ENT.AdminOnly = true

function ENT:SetupDataTables()
	scripted_ents.GetStored("ix_crew_structure").t.SetupDataTables(self)
	self:NetworkVar("Bool", 0, "Open")
end
