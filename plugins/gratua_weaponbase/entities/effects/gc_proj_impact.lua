function EFFECT:Init(data)
	self.pos = data:GetOrigin()
	self.normal = data:GetNormal()
	if (self.normal:LengthSqr() < 0.01) then
		self.normal = Vector(0, 0, 1)
	end

	self.color = ix.fx.SafeColor(data:GetStart())
	local scale = data:GetScale()
	self.scale = (scale and scale > 0) and scale or 1

	self.born = CurTime()
	self.life = 0.22

	local s = self.scale
	local p = self.pos + self.normal * 2

	ix.fx.Sparks(p, self.normal, self.color, {
		count = math.Round(8 * s),
		spread = 0.85,
		scale = s,
		speedMin = 110,
		speedMax = 320,
		lifeMin = 0.1,
		lifeMax = 0.4,
		sizeMin = 1.5,
		sizeMax = 3.5 * s,
		gravity = -360,
		drag = 70,
		collide = true,
		bounce = 0.3,
		stretch = true
	})

	ix.fx.Sparks(p, self.normal, ix.fx.Hot(self.color, 0.3), {
		count = math.Round(4 * s),
		spread = 1,
		scale = s,
		speedMin = 30,
		speedMax = 110,
		lifeMin = 0.25,
		lifeMax = 0.6,
		sizeMin = 2,
		sizeMax = 4 * s,
		gravity = -120,
		drag = 110,
		collide = true,
		bounce = 0.2
	})

	ix.fx.Smoke(p, self.normal, {
		count = math.Round(2 * s),
		alpha = 70,
		sizeMin = 5,
		sizeMax = 22 * s,
		lifeMin = 0.3,
		lifeMax = 0.7,
		speed = 35,
		color = Color(50, 50, 50)
	})

	util.Decal("fadingscorch", p + self.normal * 8, p - self.normal * 8)

	ix.fx.Light(ix.fx.NextLightKey(), p, self.color, 180 * s, 4, 0.14)
end

function EFFECT:Think()
	return CurTime() < self.born + self.life
end

function EFFECT:Render()
	local frac = 1 - (CurTime() - self.born) / self.life
	if (frac <= 0) then return end

	local s = self.scale
	local p = self.pos + self.normal * 2
	local ease = ix.fx.OutCubic(1 - frac)
	local col = ColorAlpha(self.color, 255 * frac)

	ix.fx.PushAdd()
	render.SetMaterial(ix.fx.mat.glow)
	render.DrawSprite(p, (20 + 70 * ease) * s, (20 + 70 * ease) * s, ColorAlpha(self.color, 170 * frac * frac))

	ix.fx.Glow(p, (40 * frac + 6) * s, col)
	ix.fx.Glow(p, (18 * frac + 3) * s, Color(255, 255, 255, 255 * frac))

	if (frac > 0.6) then
		local lf = (frac - 0.6) / 0.4
		render.SetMaterial(ix.fx.mat.spark)
		for i = 1, 4 do
			local a = (i / 4) * math.pi * 2
			local dir = self.normal:Angle()
			dir:RotateAroundAxis(self.normal, math.deg(a))
			local out = dir:Up()
			render.DrawBeam(p, p + out * 34 * s * lf, 4 * lf + 1, 0, 1, ColorAlpha(self.color, 255 * lf))
		end
	end

	ix.fx.PopAdd()
end
