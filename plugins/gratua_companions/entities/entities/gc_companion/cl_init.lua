include("shared.lua")
include("cl_condition.lua")

local BOB_SPEED = 2.2
local BOB_AMOUNT = 1.6
local TILT_SCALE = 0.05
local TILT_MAX = 14

local IDLE_SWAY = 2.4
local IDLE_RATE_A = 0.61
local IDLE_RATE_B = 0.97
local PREDICT_GAIN = 2.2

local TRAIL_SAMPLES = 14
local TRAIL_STEP = 0.025
local TRAIL_WIDTH = 4.5
local TRAIL_FULL_SPEED = 220

function ENT:Initialize()
	self.bobSeed = math.Rand(0, math.pi * 2)
	self.tilt = Angle(0, 0, 0)
	self.lastPos = self:GetPos()
	self.trail = {}
end

function ENT:Think()
	local trackOwner = self:GetCompanionOwner()

	if (IsValid(trackOwner)) then
		trackOwner.ixCompanionEnt = self
	end

	local pos = self:GetPos()
	local velocity = (pos - self.lastPos) / math.max(0.001, FrameTime())
	self.lastPos = pos

	self.smoothVel = self.smoothVel or velocity
	self.smoothVel = LerpVector(math.min(1, FrameTime() * 6), self.smoothVel, velocity)

	local predicted = velocity + (velocity - self.smoothVel) * PREDICT_GAIN

	self:SampleTrail()
	self:TickCondition(CurTime())

	local localVel = WorldToLocal(predicted, angle_zero, vector_origin, self:GetAngles())

	self.tilt.p = Lerp(math.min(1, FrameTime() * 5), self.tilt.p,
		math.Clamp(-localVel.x * TILT_SCALE, -TILT_MAX, TILT_MAX))
	self.tilt.r = Lerp(math.min(1, FrameTime() * 5), self.tilt.r,
		math.Clamp(localVel.y * TILT_SCALE, -TILT_MAX, TILT_MAX))
end

function ENT:Draw()
	local now = CurTime()
	local bob = math.sin(now * BOB_SPEED + self.bobSeed) * BOB_AMOUNT

	local angles = self:GetAngles()
	angles:RotateAroundAxis(angles:Right(), self.tilt.p)
	angles:RotateAroundAxis(angles:Forward(), self.tilt.r)

	local settle = 1 - math.Clamp((self.smoothVel and self.smoothVel:Length() or 0) / 120, 0, 1)
	local sway = angles:Right() * math.sin(now * IDLE_RATE_A + self.bobSeed) * IDLE_SWAY * settle
		+ angles:Forward() * math.sin(now * IDLE_RATE_B + self.bobSeed * 1.7) * IDLE_SWAY * 0.6 * settle

	self.drawBob = bob

	self:SetRenderAngles(angles)
	self:SetRenderOrigin(self:GetPos() + sway + Vector(0, 0, bob))
	self:DrawModel()
	self:SetRenderAngles()
	self:SetRenderOrigin()
end

function ENT:DrawGlow(bob)
	if (!ix.fx or !ix.fx.Glow) then return end

	local center = self:WorldSpaceCenter() + Vector(0, 0, bob)
	local pulse = 0.75 + 0.25 * math.sin(CurTime() * 3 + self.bobSeed)

	ix.fx.PushAdd()
	ix.fx.Glow(center, 26 * pulse * self:GetChargeGlow(), self.glowColor)
	ix.fx.PopAdd()
end

function ENT:DrawTranslucent()
	self:DrawGlow(self.drawBob or 0)

	self:DrawTrail()

	self:DrawFaultLamp()
end

function ENT:SampleTrail()
	local now = CurTime()

	if ((self.trailAt or 0) > now) then return end

	self.trailAt = now + TRAIL_STEP
	self.trail = self.trail or {}

	table.insert(self.trail, 1, self:WorldSpaceCenter() + Vector(0, 0, -4))
	self.trail[TRAIL_SAMPLES + 1] = nil
end

function ENT:DrawTrail()
	local trail = self.trail

	if (!trail or #trail < 3 or !ix.fx or !ix.fx.Ribbon) then return end

	local speed = self.smoothVel and self.smoothVel:Length() or 0
	local strength = math.Clamp(speed / TRAIL_FULL_SPEED, 0, 1)

	if (strength <= 0.08) then return end

	local eye = EyePos()
	local count = #trail
	local left, right = {}, {}

	for i = 1, count do
		local pos = trail[i]
		local other = trail[i + 1] or trail[i - 1]

		if (!other) then break end

		local dir = pos - other

		if (dir:LengthSqr() < 0.01) then
			dir = self:GetForward()
		else
			dir:Normalize()
		end

		local side = dir:Cross(pos - eye)

		if (side:LengthSqr() < 0.01) then
			side = self:GetRight()
		else
			side:Normalize()
		end

		local fade = (1 - (i - 1) / count) * strength
		local half = TRAIL_WIDTH * fade

		left[i] = {inner = pos, outer = pos - side * half, fade = fade}
		right[i] = {inner = pos, outer = pos + side * half, fade = fade}
	end

	if (#left < 2) then return end

	local color = ix.fx.ToColor(self.glowColor, 255)
	local opts = {sheetInner = 90, sheetOuter = 0, mid = 0.5, edge = 0}

	ix.fx.PushAdd()
	ix.fx.Ribbon(left, color, opts)

	ix.fx.Ribbon(right, color, opts)
	ix.fx.PopAdd()
end

function ENT:OnRemove()
	local owner = self:GetCompanionOwner()

	if (IsValid(owner) and owner.ixCompanionEnt == self) then
		owner.ixCompanionEnt = nil
	end
end
