local glowMaterial = Material("sprites/light_glow02_add")
local glowColor = Color(255, 255, 200, 255)
local sparkAngleOffset = Angle(0, 90, 0)

local LIFE_TIME = 0.2
local SPARK_COUNT = 21
local SPRITE_SIZE = 150

function EFFECT:Init(data)
	self.pos = data:GetOrigin()
	self.dir = data:GetNormal()
	self.lifeTime = LIFE_TIME
	self.dieTime = CurTime() + self.lifeTime

	self:Spark(self.pos, self.dir)
end

function EFFECT:Spark(pos, normal)
	local emitter = ParticleEmitter(pos, false)

	for _ = 1, SPARK_COUNT do
		local spark = emitter:Add("sprites/rico1", pos)
		local velocity = VectorRand() * 200 + normal * 80

		if (spark) then
			spark:SetVelocity(velocity)
			spark:SetAngles(velocity:Angle() + sparkAngleOffset)
			spark:SetDieTime(math.Rand(0.1, 0.2))
			spark:SetStartAlpha(math.Rand(200, 255))
			spark:SetEndAlpha(0)
			spark:SetStartSize(math.Rand(2, 4))
			spark:SetEndSize(0)
			spark:SetRoll(math.Rand(-100, 100))
			spark:SetRollDelta(math.Rand(-100, 100))
			spark:SetAirResistance(0)
		end
	end

	emitter:Finish()
end

function EFFECT:Think()
	if (self.dieTime < CurTime()) then return false end

	return true
end

function EFFECT:Render()
	local scale = (self.dieTime - CurTime()) / self.lifeTime

	render.SetMaterial(glowMaterial)
	render.DrawSprite(self.pos + self.dir, SPRITE_SIZE * scale, SPRITE_SIZE * scale, glowColor)
end
