local ix = ix
local math = math
local Angle = Angle
local IsValid = IsValid
local LocalPlayer = LocalPlayer
local FrameTime = FrameTime
local FrameNumber = FrameNumber
local pairs = pairs

ix.camera = ix.camera or {}

local PROFILES = {
	electricity = {sustain = 0.45, freq = 2.3},
	stun        = {burst = 0.55, sustain = 0.22, freq = 1.2},
	impact      = {burst = 0.6}
}

local SHAKE = ix.meta.cameraShake or {}
SHAKE.__index = SHAKE
SHAKE.decay = 1.6
SHAKE.maxPitch = 3.0
SHAKE.maxYaw = 3.5
SHAKE.maxRoll = 4.5
SHAKE.baseFreq = 22

function SHAKE:New()
	return setmetatable({
		trauma = 0,
		sustain = 0,
		freqTarget = 1,
		phase = 0,
		ang = Angle(),
		lastFrame = -1,
		seen = {}
	}, self)
end

function SHAKE:AddTrauma(amount)
	self.trauma = math.Clamp(self.trauma + (amount or 0), 0, 1)
end

local function Noise(t, seed)
	return math.sin(t * seed) * 0.6 + math.sin(t * seed * 2.17 + 1.3) * 0.4
end

function SHAKE:Poll()
	local ply = LocalPlayer()

	self.sustain = 0
	self.freqTarget = 1

	if (!IsValid(ply)) then
		self.seen = {}
		return
	end

	local applied = ply.ixAppliedStatusEffects
	local seen = self.seen

	if (applied) then
		for id, eff in pairs(applied) do
			local profile = PROFILES[id]

			if (profile) then
				local stacks = math.min(eff.currentStack or 1, 5)
				local scale = 0.6 + 0.4 * (stacks / 5)

				if (profile.sustain and profile.sustain * scale > self.sustain) then
					self.sustain = profile.sustain * scale
					self.freqTarget = profile.freq or 1
				end

				if (profile.burst and (!seen[id] or stacks > seen[id])) then
					self:AddTrauma(profile.burst * scale)
				end

				seen[id] = stacks
			end
		end
	end

	for id in pairs(seen) do
		if (!applied or !applied[id]) then
			seen[id] = nil
		end
	end
end

function SHAKE:Frame()
	local fn = FrameNumber()

	if (self.lastFrame == fn) then
		return self.ang
	end

	self.lastFrame = fn

	local dt = FrameTime()
	self:Poll()

	self.phase = self.phase + dt * self.baseFreq * self.freqTarget
	self.trauma = math.max(self.trauma - self.decay * dt, self.sustain)

	local shake = self.trauma * self.trauma
	local p = self.phase
	local a = self.ang
	a.p = self.maxPitch * shake * Noise(p, 1.0)
	a.y = self.maxYaw   * shake * Noise(p, 1.7)
	a.r = self.maxRoll  * shake * Noise(p, 2.3)

	return a
end

ix.meta.cameraShake = SHAKE
