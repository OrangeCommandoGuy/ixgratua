ENT.Type = "anim"
ENT.PrintName = "Shield Bubble"
ENT.Author = "Naast"
ENT.Spawnable = false
ENT.AdminSpawnable = false

ENT.RenderGroup = RENDERGROUP_BOTH

ENT.Model = "models/niksacokica/tech/tech_homing_beacon.mdl"
ENT.emitterLift = 1.8
ENT.emitterMins = Vector(-5.3, -5.3, -1.8)
ENT.emitterMaxs = Vector(5.3, 5.3, 1.8)

ENT.defaultRadius = 120
ENT.emitterHealth = 150

function ENT:SetupDataTables()
	self:NetworkVar("Int", 0, "Pool")
	self:NetworkVar("Int", 1, "MaxPool")
	self:NetworkVar("Float", 0, "Radius")
	self:NetworkVar("Float", 1, "Expiry")
	self:NetworkVar("Float", 2, "Lifetime")
	self:NetworkVar("Vector", 0, "FieldTint")
end

function ENT:SetFieldColor(color)
	self:SetFieldTint(Vector(color.r / 255, color.g / 255, color.b / 255))
end

function ENT:GetFieldColor()
	local tint = self:GetFieldTint()

	return Color(tint.x * 255, tint.y * 255, tint.z * 255)
end

function ENT:GetPoolFraction()
	local maximum = self:GetMaxPool()

	if (maximum <= 0) then
		return 0
	end

	return math.Clamp(self:GetPool() / maximum, 0, 1)
end

function ENT:GetTimeFraction()
	local left = self:GetExpiry() - CurTime()

	return math.Clamp(left / math.max(1, self:GetLifetime()), 0, 1)
end

function ENT:Covers(pos)
	local radius = self:GetRadius()

	return pos:DistToSqr(self:GetPos()) <= radius * radius
end

function ENT:GetApex()
	return self:GetPos() + self:GetUp() * math.max(8, self:GetRadius())
end

function ENT:GetEmitterTop()
	return self:GetPos() + self:GetUp() * self.emitterLift
end
