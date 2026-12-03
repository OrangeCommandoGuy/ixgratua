local smokeMaterials = {
	"particle/smokesprites_0001",
	"particle/smokesprites_0002",
	"particle/smokesprites_0003",
	"particle/smokesprites_0004",
	"particle/smokesprites_0005",
	"particle/smokesprites_0006",
	"particle/smokesprites_0007",
	"particle/smokesprites_0008",
	"particle/smokesprites_0009",
	"particle/smokesprites_0010",
	"particle/smokesprites_0011",
	"particle/smokesprites_0012",
	"particle/smokesprites_0013",
	"particle/smokesprites_0014",
	"particle/smokesprites_0015",
	"particle/smokesprites_0016"
}

local glowMaterial = Material("sprites/light_glow02_add")
local glowColor = Color(255, 150, 50, 255)
local smokeGravity = Vector(0, 0, 200)
local sparkGravity = Vector(0, 0, -600)
local sparkAngleOffset = Angle(0, 90, 0)

local LIFE_TIME = 0.2
local SMOKE_COUNT = 11
local SMOKE_ALPHA = 3
local SMOKE_SIZE_SCALE = 0.25
local SPARK_COUNT = 21
local SPRITE_SIZE = 150

function EFFECT:Init(data)
	self.pos = data:GetOrigin()
	self.dir = data:GetNormal()
	self.lifeTime = LIFE_TIME
	self.dieTime = CurTime() + self.lifeTime

	self:Spark(self.pos, self.dir)
	self:Smoke(self.pos, self.dir)
end

function EFFECT:Smoke(pos, _)
	local emitter = ParticleEmitter(pos, false)

	for _ = 1, SMOKE_COUNT do
		local smoke = emitter:Add(smokeMaterials[math.random(1, #smokeMaterials)], pos)
		local velocity = VectorRand() * math.Rand(200, 600)

		if (smoke) then
			smoke:SetVelocity(velocity)
			smoke:SetDieTime(math.Rand(0.5, 1.5))
			smoke:SetAirResistance(1000)
			smoke:SetStartAlpha(SMOKE_ALPHA)
			smoke:SetStartSize(0 * SMOKE_SIZE_SCALE)
			smoke:SetEndSize(math.Rand(50, 120) * SMOKE_SIZE_SCALE)
			smoke:SetRoll(math.Rand(-1, 1))
			smoke:SetColor(40, 40, 40)
			smoke:SetGravity(smokeGravity)
			smoke:SetCollide(false)
		end
	end

	emitter:Finish()
end

function EFFECT:Spark(pos, normal)
	local emitter = ParticleEmitter(pos, false)

	for _ = 1, SPARK_COUNT do
		local spark = emitter:Add("sprites/light_glow02_add", pos)
		local velocity = VectorRand() * 100 + normal * 40

		if (spark) then
			spark:SetVelocity(velocity)
			spark:SetAngles(velocity:Angle() + sparkAngleOffset)
			spark:SetDieTime(math.Rand(2, 4))
			spark:SetStartAlpha(math.Rand(200, 255))
			spark:SetEndAlpha(0)
			spark:SetStartSize(math.Rand(2, 4))
			spark:SetEndSize(0)
			spark:SetRoll(math.Rand(-100, 100))
			spark:SetRollDelta(math.Rand(-100, 100))
			spark:SetColor(255, 100, 0)
			spark:SetGravity(sparkGravity)
			spark:SetAirResistance(0)
			spark:SetCollide(true)
			spark:SetBounce(0.5)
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
