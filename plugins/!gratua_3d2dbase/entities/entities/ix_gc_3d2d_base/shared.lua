ENT.Type = "anim"

ENT.PrintName = "3D2D Base"
ENT.Author = "Naast"
ENT.Category = "[Gra'tua Cuun] 3D2D"

ENT.Spawnable		= true
ENT.AdminOnly		= true
ENT.PhysgunDisable = true
ENT.PhysgunAllowAdmin = true
ENT.AutomaticFrameAdvance = true
ENT.useRange = 200
ENT.model = "models/kingpommes/starwars/misc/misc_panel_1.mdl"
ENT.startingShot = 1
ENT.b3D2D = true

function ENT:Initialize()
	self:SetModel(self.model)

	self:PhysicsInit(SOLID_VPHYSICS)
	self:SetSolid(SOLID_VPHYSICS)

	if (SERVER) then
		self:SetUseType(SIMPLE_USE)
		self:SetCurrentShot(self.startingShot)
	else
		timer.Simple(0, function()
			if (IsValid(self) and self.OnShotUpdate) then
				self:OnShotUpdate("CurrentShot", nil, self:GetCurrentShot())
			end
		end)
	end

	local physObj = self:GetPhysicsObject()

	if (IsValid(physObj)) then
		physObj:EnableMotion(false)
	end

	if (self.OnInitialize) then
		self:OnInitialize()
	end
end

function ENT:SetupDataTables()
	self:NetworkVar("Entity", 0, "User")
	self:NetworkVar("Int", 1, "CurrentShot")

	if (CLIENT) then
		self:NetworkVarNotify("CurrentShot", self.OnShotUpdate)
	end

	if (self.OnSetupDataTables) then
		self:OnSetupDataTables()
	end
end
