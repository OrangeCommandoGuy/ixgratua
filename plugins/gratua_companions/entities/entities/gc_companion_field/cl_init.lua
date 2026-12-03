include("shared.lua")

local SPAWN_TIME = 0.5

local BUILD_TIME = 1.1

local holoScratch = {}

function ENT:Initialize()
	self.spawnAt = CurTime()

	local mins, maxs = self:GetModelBounds()
	local pad = Vector(12, 12, 12)

	self:SetRenderBounds(mins - pad, maxs + pad)
end

function ENT:Draw()
	if (ix.shader and ix.shader.IsReady() and ix.shader.DrawHolo) then
		return
	end

	render.SetBlend(0.45)
	self:DrawModel()
	render.SetBlend(1)
end

function ENT:DrawTranslucent()
	if (!ix.shader or !ix.shader.IsReady() or !ix.shader.DrawHolo) then
		return
	end

	local charge = self:GetPoolFraction()
	local age = CurTime() - (self.spawnAt or 0)
	local spawn = math.Clamp(age / SPAWN_TIME, 0, 1)
	local build = math.Clamp(age / BUILD_TIME, 0, 1)
	local weave = 1 - build

	holoScratch.color = self:GetFieldColor()

	local strain = 1 - charge

	holoScratch.glitchRate = 1.2 + 7 * strain + 16 * weave
	holoScratch.glitchStrength = 0.35 + 1.4 * strain + 1.6 * weave
	holoScratch.flickerDepth = 0.08 + 0.32 * strain + 0.3 * weave
	holoScratch.scanStrength = 0.3 + 0.25 * strain + 0.4 * weave

	holoScratch.intensity = spawn * (0.55 + 0.45 * self:GetTimeFraction())
		* (0.35 + 0.65 * build)

	ix.shader.DrawHolo(self, "holo_blue", holoScratch)

	if (build < 1 and ix.fx and ix.fx.WorldRing) then
		local mins, maxs = self:GetModelBounds()
		local planeZ = Lerp(build, mins.z, maxs.z)

		ix.fx.PushAdd()
		ix.fx.WorldRing(self:GetPos() + Vector(0, 0, planeZ),
			84 * (0.6 + 0.4 * build), 3,
			ix.fx.ToColor(ix.fx.Hot(self:GetFieldColor(), 0.45),
				235 * (1 - build * build)), 28)
		ix.fx.PopAdd()
	end
end
