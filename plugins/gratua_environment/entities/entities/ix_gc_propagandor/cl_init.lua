local include = include
local CreateMaterial = CreateMaterial
local Color = Color
local SoundDuration = SoundDuration
local DynamicLight = DynamicLight
local ix = ix
include("shared.lua")

local CurTime = CurTime
local EyePos = EyePos
local IsValid = IsValid
local Vector = Vector
local Lerp = Lerp
local math = math
local mesh = mesh
local render = render

local sin = math.sin
local floor = math.floor

local MAT_SHELL = CreateMaterial("ixHoloProjectionShell", "UnlitGeneric", {
	["$basetexture"] = "color/white",
	["$translucent"] = "1",
	["$vertexcolor"] = "1",
	["$vertexalpha"] = "1",
	["$nolod"] = "1"
})

local MAT_GLOW = "sprites/light_glow02_add"

local coneColor = Color(255, 48, 48)
local coreColor = Color(255, 168, 150)
local glowColor = Color(255, 64, 64)

local RING_SEGMENTS = 12
local CONE_RINGS = 8
local SCAN_RINGS = 2
local MAX_RINGS = 12

local NOISE_RATE = 14
local NOISE_WRAP = 1024
local BAND_DENSITY = 26
local BAND_SPEED = 1.7

local ring = {}

for i = 0, RING_SEGMENTS do
	local angle = i * math.pi * 2 / RING_SEGMENTS

	ring[i] = {math.cos(angle), sin(angle)}
end

local levels = {}
local levelNoise = {}
local levelAlpha = {}
local levelFraction = {}

for i = 0, MAX_RINGS do
	levels[i] = {}
	levelNoise[i] = {}
end

local function EdgeFade(fraction, fadeIn, fadeOut)
	return math.Clamp(math.min(fraction / fadeIn, (1 - fraction) / fadeOut), 0, 1)
end

local function Hash(a, b)
	local value = sin(a * 12.9898 + b * 78.233) * 43758.5453

	return value - floor(value)
end

ENT.RenderGroup = RENDERGROUP_BOTH

ENT.ambience = {"hfg/ambience/cp_08_lp.wav"}

ENT.holoFadeIn = 0.12
ENT.holoFadeOut = 0.3
ENT.holoConeAlpha = 22
ENT.holoScanAlpha = 70
ENT.holoScanCount = 2
ENT.holoScanSpeed = 0.28
ENT.holoScanThickness = 0.15
ENT.holoScanSwell = 1.06
ENT.holoNoiseDepth = 0.45
ENT.holoBandDepth = 0.35
ENT.holoBlurLayers = 12
ENT.holoBlurSpread = 0.02
ENT.holoBlurRings = 3
ENT.holoMaxDistance = 3000
ENT.holoBaseRadius = 0.18
ENT.holoTopRadius = 0.6

function ENT:AmbienceThink()
	self.currentSound = self.currentSound or self.ambience[math.random(1, #self.ambience)]

	if (!self.ambNext) then
		local duration = SoundDuration(self.currentSound)
		self:EmitSound(self.currentSound, nil, 100, 0.1)
		self.ambNext = CurTime() + duration - 0.025
	elseif (CurTime() > self.ambNext) then
		self.currentSound = nil
		self.ambNext = nil
	end
end

function ENT:Think()
	self:AmbienceThink()
	self:UpdateProjectionBounds()
	self:ProjectionLight()
end

function ENT:UpdateProjectionBounds()
	local target = self:GetProjection()

	if (!IsValid(target) or self.boundsTarget == target) then
		return
	end

	self.boundsTarget = target

	local mins, maxs = target:GetModelRenderBounds()
	local scale = target:GetModelScale()
	local top = self:WorldToLocal(target:GetPos()).z + maxs.z * scale
	local reach = math.max(maxs.x - mins.x, maxs.y - mins.y) * scale * (1 + self.holoBlurLayers * self.holoBlurSpread)

	self:SetRenderBounds(Vector(-reach, -reach, 0), Vector(reach, reach, math.max(top, 1)))
end

function ENT:IsProjectionVisible(origin)
	local maxDistance = self.holoMaxDistance

	return origin:DistToSqr(EyePos()) <= maxDistance * maxDistance
end

local projectionFrame = {}

function ENT:UpdateProjectionFrame()
	local target = self:GetProjection()

	if (!IsValid(target)) then
		return nil
	end

	local mins, maxs = self:GetModelRenderBounds()
	local up = self:GetUp()
	local origin = self:LocalToWorld(Vector(0, 0, maxs.z))

	local targetMins, targetMaxs = target:GetModelRenderBounds()
	local scale = target:GetModelScale()
	local height = (target:GetPos() + up * (targetMaxs.z * scale) - origin):Dot(up)

	if (height <= 1) then
		return nil
	end

	projectionFrame.origin = origin
	projectionFrame.up = up
	projectionFrame.right = self:GetRight()
	projectionFrame.forward = self:GetForward()
	projectionFrame.height = height
	projectionFrame.baseRadius = math.max(maxs.x - mins.x, maxs.y - mins.y) * self.holoBaseRadius
	projectionFrame.topRadius = math.max(targetMaxs.x - targetMins.x, targetMaxs.y - targetMins.y) * scale * self.holoTopRadius

	return projectionFrame
end

function ENT:GetProjectionIntensity()
	local time = CurTime()
	local value = 0.62 + 0.1 * sin(time * 2.3) + 0.05 * sin(time * 11.7)

	if (self:GetSpeaking()) then
		value = value + 0.22 + 0.08 * sin(time * 17.3)
	end

	return math.Clamp(value, 0, 1)
end

local function BuildLevel(out, center, right, forward, radius)
	for i = 0, RING_SEGMENTS do
		local offset = ring[i]

		out[i] = center + right * (offset[1] * radius) + forward * (offset[2] * radius)
	end
end

local function EmitLevelQuads(low, high, lowFraction, highFraction, lowAlpha, highAlpha, lowNoise, highNoise)
	local lowR = Lerp(lowFraction, coreColor.r, coneColor.r)
	local lowG = Lerp(lowFraction, coreColor.g, coneColor.g)
	local lowB = Lerp(lowFraction, coreColor.b, coneColor.b)
	local highR = Lerp(highFraction, coreColor.r, coneColor.r)
	local highG = Lerp(highFraction, coreColor.g, coneColor.g)
	local highB = Lerp(highFraction, coreColor.b, coneColor.b)

	for i = 0, RING_SEGMENTS - 1 do
		local low1, low2 = low[i], low[i + 1]
		local high1, high2 = high[i], high[i + 1]
		local lowA1, lowA2 = lowAlpha * lowNoise[i], lowAlpha * lowNoise[i + 1]
		local highA1, highA2 = highAlpha * highNoise[i], highAlpha * highNoise[i + 1]

		mesh.Position(low1)
		mesh.Color(lowR, lowG, lowB, lowA1)
		mesh.AdvanceVertex()

		mesh.Position(low2)
		mesh.Color(lowR, lowG, lowB, lowA2)
		mesh.AdvanceVertex()

		mesh.Position(high2)
		mesh.Color(highR, highG, highB, highA2)
		mesh.AdvanceVertex()

		mesh.Position(high1)
		mesh.Color(highR, highG, highB, highA1)
		mesh.AdvanceVertex()

		mesh.Position(high1)
		mesh.Color(highR, highG, highB, highA1)
		mesh.AdvanceVertex()

		mesh.Position(high2)
		mesh.Color(highR, highG, highB, highA2)
		mesh.AdvanceVertex()

		mesh.Position(low2)
		mesh.Color(lowR, lowG, lowB, lowA2)
		mesh.AdvanceVertex()

		mesh.Position(low1)
		mesh.Color(lowR, lowG, lowB, lowA1)
		mesh.AdvanceVertex()
	end
end

function ENT:BuildLevelNoise(out, fraction, time, scale)
	local tick = floor(time * NOISE_RATE) % NOISE_WRAP
	local band = 1 - self.holoBandDepth * scale * (0.5 + 0.5 * sin(fraction * BAND_DENSITY - time * BAND_SPEED))
	local depth = self.holoNoiseDepth * scale

	for i = 0, RING_SEGMENTS do
		out[i] = band * (1 - depth * Hash(i + fraction * 37, tick))
	end
end

function ENT:DrawProjectionShell(frame, lowFraction, highFraction, rings, swell, headAlpha, tailAlpha, noiseScale)
	local origin = frame.origin
	local up = frame.up
	local right = frame.right
	local forward = frame.forward
	local height = frame.height
	local fadeIn = self.holoFadeIn
	local fadeOut = self.holoFadeOut
	local span = highFraction - lowFraction
	local time = CurTime()

	for level = 0, rings do
		local step = level / rings
		local fraction = lowFraction + span * step
		local radius = Lerp(fraction, frame.baseRadius, frame.topRadius) * swell

		BuildLevel(levels[level], origin + up * (fraction * height), right, forward, radius)
		self:BuildLevelNoise(levelNoise[level], fraction, time, noiseScale)

		levelFraction[level] = fraction
		levelAlpha[level] = Lerp(step, tailAlpha, headAlpha) * EdgeFade(fraction, fadeIn, fadeOut)
	end

	mesh.Begin(MATERIAL_QUADS, rings * RING_SEGMENTS * 2)
	for level = 1, rings do
		EmitLevelQuads(
			levels[level - 1],
			levels[level],
			levelFraction[level - 1],
			levelFraction[level],
			levelAlpha[level - 1],
			levelAlpha[level],
			levelNoise[level - 1],
			levelNoise[level]
		)
	end
	mesh.End()
end

function ENT:DrawProjectionCone(frame, intensity)
	local alpha = self.holoConeAlpha * intensity

	self:DrawProjectionShell(frame, 0, 1, CONE_RINGS, 1, alpha, alpha, 1)

	for layer = 1, self.holoBlurLayers - 1 do
		local swell = 1 + layer * self.holoBlurSpread
		local falloff = alpha / (1 + layer * 1.8)

		self:DrawProjectionShell(frame, 0, 1, self.holoBlurRings, swell, falloff, falloff, 0.35)
	end
end

function ENT:DrawProjectionScan(frame, intensity)
	local count = self.holoScanCount
	local thickness = self.holoScanThickness
	local time = CurTime() * self.holoScanSpeed

	for i = 1, count do
		local head = (time + i / count) % 1
		local alpha = self.holoScanAlpha * intensity * sin(head * math.pi)

		self:DrawProjectionShell(frame, math.max(head - thickness, 0), head, SCAN_RINGS, self.holoScanSwell, alpha, 0, 1)
	end
end

function ENT:ProjectionLight()
	local target = self:GetProjection()

	if (!IsValid(target) or !self:IsProjectionVisible(target:GetPos())) then
		return
	end

	local dlight = DynamicLight(self:EntIndex())

	if (!dlight) then
		return
	end

	dlight.pos = target:GetPos() + self:GetUp() * 32
	dlight.r = 255
	dlight.g = 40
	dlight.b = 40
	dlight.brightness = self:GetSpeaking() and 2.4 or 1.6
	dlight.decay = 1000
	dlight.size = 320
	dlight.dietime = CurTime() + 0.3
end

function ENT:Draw()
	self:DrawModel()
end

function ENT:DrawTranslucent()
	local dialogues = ix.dialogues
	if (dialogues and dialogues.IsCameraEntityHidden and dialogues:IsCameraEntityHidden(self:GetProjection())) then
		return
	end

	local frame = self:UpdateProjectionFrame()

	if (!frame or !self:IsProjectionVisible(frame.origin)) then
		return
	end

	local intensity = self:GetProjectionIntensity()

	render.OverrideBlend(true, BLEND_SRC_ALPHA, BLEND_ONE, BLENDFUNC_ADD)
	render.SetMaterial(MAT_SHELL)
	self:DrawProjectionCone(frame, intensity)

	self:DrawProjectionScan(frame, intensity)

	local baseSize = frame.baseRadius * 7 * intensity
	glowColor.a = 255 * intensity
	render.SetMaterial(ix.util.GetMaterial(MAT_GLOW))
	render.DrawSprite(frame.origin, baseSize, baseSize, glowColor)
	render.OverrideBlend(false)
end
