ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "GC Projectile"
ENT.Author = "gratua"
ENT.Spawnable = false
ENT.isGCProjectile = true

ENT.RenderGroup = RENDERGROUP_BOTH

ENT.projModel = "models/hunter/misc/sphere025x025.mdl"

ENT.FX_BOLT = 0
ENT.FX_ORB = 1
ENT.FX_ROCKET = 2
ENT.FX_ARC = 3
ENT.FX_THROWN = 4

function ENT:SetupDataTables()
	self:NetworkVar("Vector", 0, "BoltColor")
	self:NetworkVar("Int", 0, "FXStyle")
	self:NetworkVar("Float", 0, "BoltScale")
end
