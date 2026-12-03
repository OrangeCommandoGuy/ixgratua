local GC = ix.gratua

local FX_RANGE = 1400

local SPARK_HEALTH = 0.6
local SMOKE_HEALTH = 0.3
local SPARK_SLOW = 1.7
local SPARK_FAST = 0.16
local SMOKE_SLOW = 0.45
local SMOKE_FAST = 0.11
local SPARK_JITTER = 5
local SMOKE_TRAIL = 7
local SMOKE_COLOR = Color(52, 46, 44)

local FAULT_POWER = 0.25
local FAULT_SLOW = 1.1
local FAULT_FAST = 0.26
local FAULT_DUTY = 0.4
local FAULT_RISE = 7
local FAULT_SIZE = 10
local FAULT_LIGHT_SIZE = 96
local FAULT_LIGHT_BRIGHT = 1.7
local FAULT_LIGHT_LIFE = 0.12

local DIM_POWER = 0.35
local DIM_FLOOR = 0.3

function ENT:GetHealthFraction()
	return math.Clamp(self:Health() / math.max(1, self.maxHealth or 1), 0, 1)
end

function ENT:GetPowerFraction()
	local power = self.GetPower and self:GetPower() or 0

	return math.Clamp(power / math.max(1, self.maxPower or 1), 0, 1)
end

function ENT:GetChargeGlow()
	return Lerp(math.min(1, self:GetPowerFraction() / DIM_POWER), DIM_FLOOR, 1)
end

function ENT:GetFaultLampPos()
	return self:WorldSpaceCenter() + Vector(0, 0, FAULT_RISE + (self.drawBob or 0))
end

function ENT:IsFaultLit(powerFrac, now)
	if (powerFrac >= FAULT_POWER) then
		return false
	end

	local period = Lerp(1 - powerFrac / FAULT_POWER, FAULT_SLOW, FAULT_FAST)

	return ((now + (self.bobSeed or 0)) % period) / period < FAULT_DUTY
end

function ENT:EmitFaultSparks()
	ix.fx.Sparks(self:WorldSpaceCenter() + VectorRand() * SPARK_JITTER,
		VectorRand():GetNormalized(), GC.colors.hot, {
			count = 5,
			spread = 1,
			speedMin = 25,
			speedMax = 120,
			lifeMin = 0.14,
			lifeMax = 0.45,
			sizeMin = 1,
			sizeMax = 2.4,
			gravity = -320,
			stretch = true
		})
end

function ENT:EmitFaultSmoke()
	local drift = self.smoothVel and -self.smoothVel:GetNormalized() or vector_origin

	ix.fx.Smoke(self:WorldSpaceCenter() + drift * SMOKE_TRAIL, vector_up, {
		count = 1,
		jitter = 3,
		speed = 10,
		lifeMin = 0.7,
		lifeMax = 1.5,
		alpha = 95,
		sizeMin = 4,
		sizeMax = 24,
		rise = 26,
		color = SMOKE_COLOR
	})
end

function ENT:TickDamageFX(now)
	local frac = self:GetHealthFraction()

	if (frac <= 0 or frac >= SPARK_HEALTH) then return end

	if ((self.nextSpark or 0) <= now) then
		self.nextSpark = now + Lerp(1 - frac / SPARK_HEALTH, SPARK_SLOW, SPARK_FAST)
		self:EmitFaultSparks()
	end

	if (frac >= SMOKE_HEALTH) then return end

	if ((self.nextSmoke or 0) <= now) then
		self.nextSmoke = now + Lerp(1 - frac / SMOKE_HEALTH, SMOKE_SLOW, SMOKE_FAST)
		self:EmitFaultSmoke()
	end
end

function ENT:TickCondition(now)
	self.faultLit = self:IsFaultLit(self:GetPowerFraction(), now)

	if (!ix.fx or !ix.fx.Sparks) then return end

	if (EyePos():DistToSqr(self:WorldSpaceCenter()) > FX_RANGE * FX_RANGE) then return end

	if (self.faultLit) then
		ix.fx.Light(ix.fx.EntityLightKey(self:EntIndex(), ix.fx.LIGHT_STATUS),
			self:GetFaultLampPos(), GC.colors.redHot, FAULT_LIGHT_SIZE, FAULT_LIGHT_BRIGHT,
			FAULT_LIGHT_LIFE)
	end

	self:TickDamageFX(now)
end

function ENT:DrawFaultLamp()
	if (!self.faultLit or !ix.fx or !ix.fx.Glow) then return end

	ix.fx.PushAdd()
	ix.fx.Glow(self:GetFaultLampPos(), FAULT_SIZE, GC.colors.redHot)
	ix.fx.PopAdd()
end
