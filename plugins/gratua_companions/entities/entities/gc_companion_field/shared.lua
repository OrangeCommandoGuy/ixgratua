ENT.Type = "anim"
ENT.PrintName = "Companion Cover"

ENT.RenderGroup = RENDERGROUP_BOTH
ENT.Author = "Naast"
ENT.Spawnable = false
ENT.AdminSpawnable = false

ENT.Model = "models/niksacokica/neu/neu_fence_barrier.mdl"

function ENT:SetupDataTables()
	self:NetworkVar("Int", 0, "Pool")
	self:NetworkVar("Int", 1, "MaxPool")
	self:NetworkVar("Float", 0, "Expiry")
	self:NetworkVar("Float", 1, "Lifetime")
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
