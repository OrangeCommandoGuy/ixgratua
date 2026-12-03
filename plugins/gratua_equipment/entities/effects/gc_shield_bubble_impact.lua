local LIFE = 0.32

local lastImpact = 0
local ringScratch = {}

function EFFECT:Init(data)
	self.Ent = data:GetEntity()
	self.Pos = data:GetOrigin()
	self.DieTime = CurTime() + LIFE

	local normal = self.Pos - (IsValid(self.Ent) and self.Ent:GetPos() or self.Pos)

	if (normal:LengthSqr() < 1) then
		normal = Vector(0, 0, 1)
	else
		normal:Normalize()
	end

	self.Normal = normal
	self.Color = (IsValid(self.Ent) and self.Ent.GetFieldColor)
		and self.Ent:GetFieldColor() or Color(120, 200, 255)

	if (IsValid(self.Ent) and ix.shader and ix.shader.IsReady()) then
		ix.shader.ShellImpact(self.Ent, self.Pos)
	end

	if (self.SetRenderBounds) then
		self:SetRenderBounds(Vector(-64, -64, -64), Vector(64, 64, 64))
	end

	local time = CurTime()
	local volume = math.Clamp(time - lastImpact, 0.4, 1) ^ 2
	lastImpact = time

	sound.Play("lvs/shield_deflect.ogg", self.Pos, 72, math.random(105, 118), volume)
end

function EFFECT:Think()
	return CurTime() < self.DieTime
end

function EFFECT:Render()
	local left = (self.DieTime - CurTime()) / LIFE

	if (left <= 0) then return end

	local grow = 1 - left

	if (ix.shader and ix.shader.IsReady() and ix.shader.DrawField) then
		ringScratch.color = ix.fx.ToColor(ix.fx.Hot(self.Color, 0.5), 255 * left)
		ringScratch.radius = 0.18 + 0.26 * grow
		ringScratch.width = 0.16 * left
		ringScratch.softness = 0.06
		ringScratch.fillMode = 0
		ringScratch.falloff = 2

		ix.fx.PushAdd()
		ix.shader.DrawField(self.Pos + self.Normal * 1.5, self.Normal,
			34 + 46 * grow, nil, ringScratch)
		ix.fx.PopAdd()

		return
	end

	if (!ix.fx or !ix.fx.Glow) then return end

	ix.fx.PushAdd()
	ix.fx.Glow(self.Pos, 26 * left, ix.fx.ToColor(self.Color, 200 * left))
	ix.fx.PopAdd()
end
