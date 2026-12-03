AddCSLuaFile()

ENT.Base = "ix_crew_structure"
ENT.Type = "anim"
ENT.PrintName = "Crew Fabricator"
ENT.Author = "Naast"
ENT.Category = "[Gra'tua Cuun] Crews"
ENT.Spawnable = true
ENT.AdminOnly = true

ENT.CrewStructureID = "craftingStation"
ENT.NameKey = "structureCraftingStation"
ENT.DescriptionKey = "structureCraftingStationDesc"
ENT.Model = "models/niksacokica/furniture/furn_mandalorian_weapons_maintenance_station_base.mdl"
ENT.startingShot = 1

function ENT:SetupDataTables()
	scripted_ents.GetStored("ix_crew_structure").t.SetupDataTables(self)
	self:NetworkVar("Int", 2, "FabricatorRevision")
end
