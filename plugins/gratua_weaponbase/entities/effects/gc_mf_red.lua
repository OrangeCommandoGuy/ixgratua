EFFECT.Life = 0.16

function EFFECT:Init(data)
	self.weapon = data:GetEntity()

	if (IsValid(self.weapon) and self.weapon.worldModelKick) then
		self.weapon.wmKick = 1
	end

	self.att = data:GetAttachment()
	self.pos = data:GetOrigin()
	self.normal = data:GetNormal()
	if (self.normal:LengthSqr() < 0.01) then
		self.normal = Vector(1, 0, 0)
	end

	self.color = ix.fx.SafeColor(data:GetStart(), Color(245, 60, 35))

	local scale = data:GetScale()
	self.scale = (scale and scale > 0) and scale or 1

	self.born = CurTime()
	self.life = self.Life + 0.03 * self.scale

	local emitter = ParticleEmitter(self.pos, false)
	if (emitter) then
		for i = 0, 10 do
			local p = emitter:Add("effects/muzzleflash"..math.random(1, 4), self.pos + self.normal * i * 0.6)
			if (p) then
				p:SetVelocity(self.normal * 360)
				p:SetDieTime(math.Rand(0.03, 0.07))
				p:SetStartAlpha(235)
				p:SetEndAlpha(0)
				p:SetStartSize(math.max(15 * self.scale - i * 0.6, 1))
				p:SetEndSize(0)
				p:SetRoll(math.Rand(0, 360))
				p:SetColor(self.color.r, self.color.g, self.color.b)
				p:SetLighting(false)
				p:SetCollide(false)
			end
		end

		emitter:Finish()
	end

	ix.fx.Sparks(self.pos, self.normal, self.color, {
		count = math.Round(5 * self.scale),
		spread = 0.35,
		scale = self.scale,
		speedMin = 220,
		speedMax = 520,
		lifeMin = 0.05,
		lifeMax = 0.16,
		sizeMin = 1.5,
		sizeMax = 3,
		gravity = -60,
		drag = 30,
		collide = false,
		stretch = true
	})

	ix.fx.Smoke(self.pos + self.normal * 8, self.normal, {
		count = 1,
		alpha = 60,
		sizeMin = 4,
		sizeMax = 16 * self.scale,
		lifeMin = 0.3,
		lifeMax = 0.55,
		speed = 40,
		color = Color(60, 60, 60)
	})

	if (IsValid(self.weapon)) then
		ix.fx.Light(
			ix.fx.EntityLightKey(self.weapon:EntIndex(), ix.fx.LIGHT_MUZZLE),
			self.pos,
			self.color,
			256 * self.scale,
			6,
			self.life
		)
	end
end

function EFFECT:Think()
	return CurTime() < self.born + self.life
end

function EFFECT:Render()
	local frac = 1 - (CurTime() - self.born) / self.life
	if (frac <= 0) then return end

	local pos = self.pos

	if (IsValid(self.weapon)) then
		if (self.att and self.att > 0) then
			local a = self.weapon:GetAttachment(self.att)
			if (a and a.Pos) then
				pos = a.Pos
			end
		elseif (self.weapon.guns and ix.wepModel and ix.wepModel.GetOffhandMuzzle) then
			local off = ix.wepModel.GetOffhandMuzzle(self.weapon)
			if (off) then
				pos = off
			end
		end
	end

	local s = self.scale

	local hot = frac * frac
	local soft = math.sqrt(frac)
	local col = ColorAlpha(self.color, 255 * hot)
	local wht = Color(255, 255, 255, 255 * hot)
	local ease = ix.fx.OutCubic(1 - frac)

	ix.fx.PushAdd()
	ix.fx.Energy(pos, pos + self.normal * (36 * frac * s), 7 * frac * s + 2, col)

	ix.fx.Glow(pos, (52 * soft + 6) * s, ColorAlpha(self.color, 255 * soft))
	ix.fx.Glow(pos, (24 * frac + 3) * s, wht)

	render.SetMaterial(ix.fx.mat.glow)
	render.DrawSprite(pos, (30 + 90 * ease) * s, (30 + 90 * ease) * s, ColorAlpha(self.color, 150 * soft * frac))

	if (s > 1.05) then
		ix.fx.Glow(pos, (60 + 70 * ease) * s, ColorAlpha(self.color, 90 * soft))
	end

	ix.fx.PopAdd()
end
