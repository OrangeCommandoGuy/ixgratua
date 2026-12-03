local BURST = {
	life = 0.25,
	color = Color(255, 190, 110),
	glowSize = 112,
	lightRadius = 144,
	lightBrightness = 3,
	bounds = 64,
	flames = 8,
	flameMaterials = 5,
	flameSpeed = 110,
	flameLifeMin = 0.12,
	flameLifeMax = 0.25,
	flameSizeMin = 12,
	flameSizeMax = 20,
	flameEndSize = 30,
	flameDrag = 180,
	flameRise = Vector(0, 0, 45),
	roll = 180,
	rollDelta = 4,
	alpha = 255,
	sound = "ambient/explosions/explode_9.wav",
	soundLevel = 75,
	soundPitch = 125,
	soundVolume = 0.65
}

local SPARKS = {
	count = 14,
	spread = 2,
	speedMin = 90,
	speedMax = 230,
	lifeMin = 0.15,
	lifeMax = 0.45,
	sizeMin = 1,
	sizeMax = 2,
	gravity = -260,
	drag = 70,
	stretch = true
}

local SMOKE = {
	count = 7,
	color = Color(45, 42, 38),
	jitter = 8,
	speed = 25,
	lifeMin = 0.5,
	lifeMax = 1.2,
	alpha = 145,
	sizeMin = 10,
	sizeMax = 38,
	rise = 25
}

local boundsMin = Vector(-BURST.bounds, -BURST.bounds, -BURST.bounds)
local boundsMax = Vector(BURST.bounds, BURST.bounds, BURST.bounds)

function EFFECT:Init(data)
	self.Pos = data:GetOrigin()
	self.DieTime = CurTime() + BURST.life
	self:SetRenderBounds(boundsMin, boundsMax)

	sound.Play(BURST.sound, self.Pos, BURST.soundLevel, BURST.soundPitch, BURST.soundVolume)

	if (ix.fx) then
		ix.fx.Sparks(self.Pos, vector_up, BURST.color, SPARKS)

		ix.fx.Smoke(self.Pos, vector_up, SMOKE)

		ix.fx.Light(ix.fx.NextLightKey(), self.Pos, BURST.color,
			BURST.lightRadius, BURST.lightBrightness, BURST.life)
	end

	local emitter = ParticleEmitter(self.Pos)
	if (!emitter) then return end

	for _ = 1, BURST.flames do
		local particle = emitter:Add("particles/flamelet"..math.random(1, BURST.flameMaterials), self.Pos)
		if (particle) then
			particle:SetVelocity(VectorRand() * BURST.flameSpeed)
			particle:SetDieTime(math.Rand(BURST.flameLifeMin, BURST.flameLifeMax))
			particle:SetStartAlpha(BURST.alpha)
			particle:SetEndAlpha(0)
			particle:SetStartSize(math.Rand(BURST.flameSizeMin, BURST.flameSizeMax))
			particle:SetEndSize(BURST.flameEndSize)
			particle:SetRoll(math.Rand(-BURST.roll, BURST.roll))
			particle:SetRollDelta(math.Rand(-BURST.rollDelta, BURST.rollDelta))
			particle:SetColor(BURST.alpha, BURST.alpha, BURST.alpha)
			particle:SetGravity(BURST.flameRise)
			particle:SetAirResistance(BURST.flameDrag)
			particle:SetCollide(false)
			particle:SetLighting(false)
		end
	end

	emitter:Finish()
end

function EFFECT:Think()
	return CurTime() < self.DieTime
end

function EFFECT:Render()
	local left = math.Clamp((self.DieTime - CurTime()) / BURST.life, 0, 1)
	if (left <= 0 or !ix.fx) then return end

	ix.fx.Glow(self.Pos, BURST.glowSize * left, BURST.color)
end
