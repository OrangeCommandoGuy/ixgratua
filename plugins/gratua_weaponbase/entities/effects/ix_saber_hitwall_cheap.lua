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
local defaultColor = Vector(255, 100, 0)
local sparkGravity = Vector(0, 0, -600)
local sparkAngleOffset = Angle(0, 90, 0)

local LIFE_TIME = 0.2
local SMOKE_COUNT = 3
local SMOKE_ALPHA = 3
local SMOKE_SIZE_SCALE = 0.25
local SPARK_COUNT = 4
local SPRITE_SIZE = 12

function EFFECT:Init(data)
	self.pos = data:GetOrigin()
	self.color = data:GetStart() or defaultColor
	self.mat = glowMaterial
	self.lifeTime = LIFE_TIME
	self.dieTime = CurTime() + self.lifeTime

	local pos = self.pos
	local normal = data:GetNormal()
	local emitter = ParticleEmitter(pos, false)

	for _ = 1, SMOKE_COUNT do
		local smoke = emitter:Add(smokeMaterials[math.random(1, #smokeMaterials)], pos)
		local velocity = VectorRand() * 100 + normal * 40

		if (smoke) then
			smoke:SetVelocity(velocity)
			smoke:SetDieTime(0.5)
			smoke:SetAirResistance(1000)
			smoke:SetStartAlpha(SMOKE_ALPHA)
			smoke:SetStartSize(2 * SMOKE_SIZE_SCALE)
			smoke:SetEndSize(6 * SMOKE_SIZE_SCALE)
			smoke:SetRoll(math.Rand(-1, 1))
			smoke:SetColor(40, 40, 40)
			smoke:SetGravity(normal * 10)
			smoke:SetCollide(false)
		end
	end

	for _ = 1, SPARK_COUNT do
		local spark = emitter:Add("sprites/rico1", pos)
		local velocity = VectorRand() * 100 + normal * 40

		if (spark) then
			spark:SetVelocity(velocity)
			spark:SetAngles(velocity:Angle() + sparkAngleOffset)
			spark:SetDieTime(0.5)
			spark:SetStartAlpha(math.Rand(200, 255))
			spark:SetEndAlpha(0)
			spark:SetStartSize(1)
			spark:SetEndSize(0.25)
			spark:SetRoll(math.Rand(-100, 100))
			spark:SetRollDelta(math.Rand(-100, 100))
			spark:SetCollide(true)
			spark:SetBounce(0.5)
			spark:SetAirResistance(0)
			spark:SetColor(255, 150, 0)
			spark:SetGravity(sparkGravity)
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
	render.DrawSprite(self.pos, SPRITE_SIZE, SPRITE_SIZE, Color(255 * scale, 100 * scale, 0, 255))
end
