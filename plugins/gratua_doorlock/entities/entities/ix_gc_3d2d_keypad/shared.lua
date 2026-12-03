ENT.Base = "ix_gc_3d2d_base"
ENT.Type = "anim"

ENT.PrintName = "Keypad"
ENT.Author = "Naast"
ENT.Category = "[Gra'tua Cuun] Interactables"

ENT.Spawnable		= true
ENT.AdminOnly		= true
ENT.PhysgunDisable = true
ENT.PhysgunAllowAdmin = true
ENT.AutomaticFrameAdvance = true
ENT.model = "models/kingpommes/starwars/misc/misc_panel_1.mdl"
ENT.startingShot = 1
ENT.bKeypad = true

function ENT:OnInitialize()
	if (SERVER) then
		self:InitializeDoorlock()
	end
end

function ENT:OnSetupDataTables()
	self:NetworkVar("Bool", 2, "Locked")
	self:NetworkVar("Bool", 3, "AllowHacking")
	self:NetworkVar("Int", 4, "SecurityLevel")
end
