AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")

include("shared.lua")

function ENT:Initialize()
	self:SetModel(self.Model)
	self:DrawShadow(false)

	self:SetSolid(SOLID_VPHYSICS)
	self:SetMoveType(MOVETYPE_NONE)

	self:PhysicsInit(SOLID_VPHYSICS)

	local phys = self:GetPhysicsObject()

	if (!IsValid(phys)) then
		local mins, maxs = self:GetModelBounds()

		self:SetCollisionBounds(mins, maxs)
		self:PhysicsInitBox(mins, maxs)
		phys = self:GetPhysicsObject()
	end

	if (IsValid(phys)) then
		phys:EnableMotion(false)
	end

	self:NextThink(CurTime() + 0.25)
end

function ENT:Setup(owner, pool, lifetime)
	self.fieldOwner = owner

	self:DropToFloor()

	self:SetMaxPool(pool)
	self:SetPool(pool)
	self:SetLifetime(lifetime)
	self:SetExpiry(CurTime() + lifetime)

	self:EmitSound("ambient/energy/whiteflash.wav", 70, 130, 0.5)
end

function ENT:GetFieldOwner()
	return self.fieldOwner
end

function ENT:Think()
	if (CurTime() >= self:GetExpiry()) then
		self:Collapse()

		return
	end

	self:NextThink(CurTime() + 0.25)

	return true
end

function ENT:Drain(amount)
	local left = self:GetPool() - amount

	self:SetPool(math.max(0, left))

	if (left <= 0) then
		self:Collapse()

		return false
	end

	return true
end

function ENT:Collapse()
	if (self.ixCollapsed) then return end

	self.ixCollapsed = true

	local effect = EffectData()
	effect:SetOrigin(self:GetPos())
	effect:SetAngles(self:GetAngles())
	effect:SetStart(self:GetFieldTint())
	util.Effect("gc_companion_field_break", effect)

	self:EmitSound("ambient/energy/zap9.wav", 76, 105, 0.6)
	self:Remove()
end

function ENT:OnTakeDamage(dmginfo)
	if (self.ixCollapsed) then return end

	self:Drain(dmginfo:GetDamage())
end
