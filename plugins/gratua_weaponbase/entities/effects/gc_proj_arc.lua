local ARC = Color(150, 210, 255)

function EFFECT:Init(data)
	self.from = data:GetStart()
	self.to = data:GetOrigin()
	self.born = CurTime()
	self.life = 0.14
	self.nextJitter = 0

	if (self.SetRenderBoundsWS) then
		self:SetRenderBoundsWS(self.from, self.to)
	end

	ix.fx.Light(ix.fx.NextLightKey(), self.from, ARC, 160, 3, 0.12)
	ix.fx.Light(ix.fx.NextLightKey(), self.to, ARC, 180, 3, 0.12)
end

function EFFECT:Think()
	return CurTime() < self.born + self.life
end

function EFFECT:Render()
	local frac = 1 - (CurTime() - self.born) / self.life
	if (frac <= 0) then return end

	local col = ColorAlpha(ARC, 255 * frac)
	local dist = self.from:Distance(self.to)
	local segs = math.Clamp(math.floor(dist / 48), 5, 14)

	ix.fx.PushAdd()

	local pts = ix.fx.Arc(self.from, self.to, col, 5 * frac + 1, segs, 18)

	for i = 2, #pts - 1 do
		if (math.random() < 0.35) then
			local base = pts[i]
			local tip = base + VectorRand() * math.Rand(20, 48)
			ix.fx.Arc(base, tip, ColorAlpha(ARC, 150 * frac), 3 * frac + 1, 4, 12)
		end
	end

	ix.fx.Glow(self.from, 26 * frac, col)

	ix.fx.Glow(self.to, 30 * frac, col)
	ix.fx.Glow(self.to, 14 * frac, Color(255, 255, 255, 255 * frac))

	ix.fx.PopAdd()
end
