AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")

include("shared.lua")

ENT.spotModel = "models/hunter/blocks/cube025x025x025.mdl"
ENT.defaultTag = "post"

function ENT:Initialize()
	self:SetModel(self.spotModel)
	self:PhysicsInit(SOLID_VPHYSICS)
	self:SetMoveType(MOVETYPE_VPHYSICS)
	self:SetSolid(SOLID_VPHYSICS)
	self:DrawShadow(false)

	local phys = self:GetPhysicsObject()
	if (IsValid(phys)) then
		phys:EnableMotion(false)
		phys:Sleep()
	end

	if (self:GetSpotTag() == "") then
		self:SetSpotTag(self.defaultTag)
	end

	ix.nbIdleSpot.Register(self)
end

function ENT:OnRemove()
	ix.nbIdleSpot.Unregister(self)
end

function ENT:Claim(bot)
	self.claimedBy = bot
end

function ENT:Release()
	self.claimedBy = nil
end

function ENT:IsFree()
	return !IsValid(self.claimedBy)
end
