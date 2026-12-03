AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")

include("shared.lua")
include("sv_saber.lua")

local DEFAULT_SABER_RADIUS = 3

function ENT:UpdateSaberEffects()
	if (self.gratuaSaber != true) then return end

	self:SetNetVar(
		"saberEffects",
		{
			axis = self.trailAxis,
			length = self.trailLength,
			radius = self.saberHitRadius or DEFAULT_SABER_RADIUS,
			sounds = istable(self.saberSounds) and self.saberSounds or nil
		}
	)
end

function ENT:Initialize()
	self:SetUseType(SIMPLE_USE)
	self:SetMoveType(MOVETYPE_NONE)
	self:SetSolid(SOLID_NONE)
	self:PhysicsInit(SOLID_NONE)

	self.bMerge = true

	local physObj = self:GetPhysicsObject()

	if (IsValid(physObj)) then
		physObj:EnableMotion(false)
		physObj:Sleep()
	end

	self:UpdateSaberEffects()
end

function ENT:OnWepOwnerChanged(name, oldOwner, newOwner)
	self:SetPos(self:WorldSpaceCenter())
	self:SetOwner(newOwner)
	self:SetParent(newOwner, self.attID or nil)

	if (self.bMerge) then
		self:AddEffects(EF_BONEMERGE)
	end

	newOwner:DeleteOnRemove(self)
	self:UpdateSaberEffects()
end
