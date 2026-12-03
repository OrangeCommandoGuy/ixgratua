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

local decalMaterial = Material(util.DecalMaterial("FadingScorch"))
local glowMaterial = Material("sprites/light_glow02_add")
local scorchGlowMaterial = Material("particle/particle_glow_05_addnofog")
local defaultColor = Vector(255, 100, 0)
local decalColor = Color(255, 255, 255, 255)
local sparkGravity = Vector(0, 0, -600)
local sparkAngleOffset = Angle(0, 90, 0)
local scorchAngleOffset = Angle(90, 0, 0)

local LIFE_TIME = 0.6
local SMOKE_ALPHA = 3
local SMOKE_SIZE_SCALE = 0.25
local TRACE_DISTANCE = 5
local DECAL_ROTATION_MAX = 360
local SHADER_SURFACE_CONTACT = 1
local GLOW_NORMAL_OFFSET = 0.5
local GLOW_DRAW_SCALE = 0.1
local GLOW_SIZE = 300
local GLOW_FADE_MULTIPLIER = 2

function EFFECT:Init(data)
	self.pos = data:GetOrigin()
	self.color = data:GetStart() or defaultColor
	self.mat = glowMaterial
	self.lifeTime = LIFE_TIME
	self.dieTime = CurTime() + self.lifeTime

	local pos = self.pos
	local normal = data:GetNormal()
	local emitter = ParticleEmitter(pos, false)
	local trace = util.TraceLine({
		start = pos + normal * TRACE_DISTANCE,
		endpos = pos - normal * TRACE_DISTANCE,
		filter = function(entity)
			if (entity.GetOwningEnt) then return false end

			return true
		end
	})

	if (trace.Hit and !trace.HitNonWorld) then
		self.renderGlow = {
			pos = trace.HitPos,
			normal = trace.HitNormal,
			angle = trace.HitNormal:Angle() + scorchAngleOffset,
			randomAng = math.random(0, DECAL_ROTATION_MAX)
		}

		local decalWidth = math.Rand(0.3, 0.6)
		local decalHeight = math.Rand(0.3, 0.6)

		if (data:GetFlags() != SHADER_SURFACE_CONTACT) then
			util.DecalEx(
				decalMaterial,
				trace.Entity,
				trace.HitPos + trace.HitNormal,
				trace.HitNormal,
				decalColor,
				decalWidth,
				decalHeight
			)
		end
	end

	if (!trace.Hit) then return end

	local smoke = emitter:Add(smokeMaterials[math.random(1, #smokeMaterials)], pos)
	local smokeVelocity = VectorRand() * 100 + normal * 40

	if (smoke) then
		smoke:SetVelocity(smokeVelocity)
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

	local spark = emitter:Add("sprites/rico1", pos)
	local sparkVelocity = VectorRand() * 100 + normal * 40

	if (spark) then
		spark:SetVelocity(sparkVelocity)
		spark:SetAngles(sparkVelocity:Angle() + sparkAngleOffset)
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

	emitter:Finish()
end

function EFFECT:Think()
	if (self.dieTime < CurTime()) then return false end

	return true
end

function EFFECT:Render()
	local glow = self.renderGlow
	if (!glow) then return end

	local elapsed = 1 - (self.dieTime - CurTime()) / self.lifeTime
	local scale = math.max(math.min(GLOW_FADE_MULTIPLIER - elapsed * GLOW_FADE_MULTIPLIER, 1), 0)

	cam.Start3D2D(glow.pos + glow.normal * GLOW_NORMAL_OFFSET, glow.angle, GLOW_DRAW_SCALE)
		surface.SetMaterial(scorchGlowMaterial)
		surface.SetDrawColor(255, 93 + 60 * scale, 60 * scale, 200 * scale)
		surface.DrawTexturedRectRotated(0, 0, GLOW_SIZE, GLOW_SIZE, glow.randomAng)
	cam.End3D2D()
end
