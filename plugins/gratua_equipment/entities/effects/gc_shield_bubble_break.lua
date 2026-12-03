local LIFE = 0.75

local shellScratch = {}
local ringScratch = {}
local rampCache = {}

local function TintRamp(color)
	local key = color.r..","..color.g..","..color.b
	local ramp = rampCache[key]

	if (!ramp) then
		ramp = {
			{0, Color(color.r * 0.2, color.g * 0.2, color.b * 0.2, 0)},
			{0.5, Color(color.r, color.g, color.b, 190)},
			{1, Color(Lerp(0.7, color.r, 255), Lerp(0.7, color.g, 255),
				Lerp(0.7, color.b, 255), 255)}
		}

		rampCache[key] = ramp
	end

	return ramp
end

function EFFECT:Init(data)
	self.Pos = data:GetOrigin()
	self.Radius = math.max(16, data:GetScale())
	self.DieTime = CurTime() + LIFE

	local tint = data:GetStart()
	self.Color = Color(math.Clamp(tint.x * 255, 0, 255),
		math.Clamp(tint.y * 255, 0, 255), math.Clamp(tint.z * 255, 0, 255))

	if (self.SetRenderBounds) then
		local r = self.Radius * 1.4
		self:SetRenderBounds(Vector(-r, -r, -r), Vector(r, r, r))
	end

	sound.Play("ambient/energy/whiteflash.wav", self.Pos, 80, 70, 0.9)
end

function EFFECT:Think()
	return CurTime() < self.DieTime
end

function EFFECT:Render()
	local left = (self.DieTime - CurTime()) / LIFE

	if (left <= 0) then return end

	local out = 1 - left

	if (ix.shader and ix.shader.IsReady() and ix.shader.DrawShell) then
		shellScratch.color = self.Color
		shellScratch.ramp = TintRamp(self.Color)

		shellScratch.charge = left
		shellScratch.overload = 0.35 + 0.65 * out
		shellScratch.bandGain = 0.9 * left
		shellScratch.rimPower = 1.4
		shellScratch.rimBias = 0.18 * left
		shellScratch.intensity = 1.5 * left * left

		ix.shader.DrawShell(self.Pos, self.Radius * (1 + 0.28 * out),
			"shield_break", shellScratch)
	end

	if (!ix.fx or !ix.fx.WorldRing) then return end

	ix.fx.PushAdd()
	ix.fx.WorldRing(self.Pos + Vector(0, 0, 3),
		self.Radius * (0.5 + 0.9 * out), 6 * left,
		ix.fx.ToColor(ix.fx.Hot(self.Color, 0.4), 220 * left), 40)
	ix.fx.PopAdd()
end
