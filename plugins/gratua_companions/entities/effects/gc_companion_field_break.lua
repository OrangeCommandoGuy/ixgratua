local LIFE = 0.8
local MODEL = "models/niksacokica/neu/neu_fence_barrier.mdl"

local holoScratch = {}
local ringScratch = {}

function EFFECT:Init(data)
	self.Pos = data:GetOrigin()
	self.Ang = data:GetAngles()
	self.DieTime = CurTime() + LIFE

	local tint = data:GetStart()
	self.Color = Color(math.Clamp(tint.x * 255, 0, 255),
		math.Clamp(tint.y * 255, 0, 255), math.Clamp(tint.z * 255, 0, 255))

	self.Model = ClientsideModel(MODEL, RENDERGROUP_TRANSLUCENT)

	if (IsValid(self.Model)) then
		self.Model:SetPos(self.Pos)
		self.Model:SetAngles(self.Ang)
		self.Model:SetNoDraw(true)

		local mins, maxs = self.Model:GetModelBounds()
		self.Bottom = mins.z
		self.Height = math.max(8, maxs.z - mins.z)
	else
		self.Bottom, self.Height = 0, 45
	end

	if (self.SetRenderBounds) then
		self:SetRenderBounds(Vector(-90, -90, -20), Vector(90, 90, 80))
	end

	sound.Play("ambient/energy/whiteflash.wav", self.Pos, 74, 85, 0.8)
end

function EFFECT:Think()
	if (CurTime() < self.DieTime) then
		return true
	end

	if (IsValid(self.Model)) then
		self.Model:Remove()
	end

	return false
end

function EFFECT:Render()
	local left = (self.DieTime - CurTime()) / LIFE

	if (left <= 0 or !IsValid(self.Model)) then return end

	local gone = 1 - left

	if (ix.shader and ix.shader.IsReady() and ix.shader.DrawHolo) then
		holoScratch.color = self.Color

		holoScratch.intensity = 1.15 * left
		holoScratch.glitchRate = 3 + 22 * gone
		holoScratch.glitchStrength = 0.6 + 2.6 * gone
		holoScratch.flickerDepth = 0.15 + 0.55 * gone
		holoScratch.scanStrength = 0.9
		holoScratch.scanDensity = 2.5 + 5 * gone
		holoScratch.fringe = 0.3 + 0.5 * gone

		self.Model:SetupBones()
		ix.shader.DrawHolo(self.Model, "holo_blue", holoScratch)
	end

	if (!ix.fx or !ix.fx.WorldRing) then return end

	local planeZ = self.Bottom + self.Height * left

	ix.fx.PushAdd()
	ix.fx.WorldRing(self.Pos + Vector(0, 0, planeZ), 84 * (0.6 + 0.4 * left), 3,
		ix.fx.ToColor(ix.fx.Hot(self.Color, 0.45), 235 * left), 28)
	ix.fx.PopAdd()
end
