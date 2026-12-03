include("shared.lua")

local SPAWN_TIME = 0.7

local BUILD_TIME = 0.9

local CONTACT_BAND = 26

local INSIDE_BAND = 200

local MAX_IMPACTS = 4

local shellScratch = {}
local sliceScratch = {}
local weaveScratch = {}

local function HeatColor(color, damage)
	local heat = damage ^ 1.4

	return Color(
		Lerp(heat, color.r, 255),
		Lerp(heat, color.g, 40),
		Lerp(heat, color.b, 26)), heat
end

local impactScratch = {}
local rampCache = {}

local function TintRamp(color)
	local key = color.r..","..color.g..","..color.b
	local ramp = rampCache[key]

	if (!ramp) then
		ramp = {
			{0, Color(color.r * 0.45, color.g * 0.45, color.b * 0.45, 90)},
			{0.35, Color(color.r * 0.85, color.g * 0.85, color.b * 0.85, 190)},
			{0.72, Color(color.r, color.g, color.b, 235)},
			{1, Color(Lerp(0.4, color.r, 255), Lerp(0.4, color.g, 255),
				Lerp(0.4, color.b, 255), 255)}
		}

		rampCache[key] = ramp
	end

	return ramp
end

function ENT:Initialize()
	self.spawnAt = CurTime()
	self:UpdateBounds()
end

function ENT:UpdateBounds()
	local r = math.max(16, self:GetRadius()) + 8

	self:SetRenderBounds(Vector(-r, -r, -r), Vector(r, r, r))
	self.boundsFor = self:GetRadius()
end

function ENT:Draw()
	local build = math.Clamp((CurTime() - (self.spawnAt or 0)) / BUILD_TIME, 0, 1)

	if (build < 1) then
		render.SetBlend(0.2 + 0.8 * build)
		self:DrawModel()
		render.SetBlend(1)

		return
	end

	self:DrawModel()
end

function ENT:DrawTranslucent()
	if (self.boundsFor != self:GetRadius()) then
		self:UpdateBounds()
	end

	local color = self:GetFieldColor()
	local charge = self:GetPoolFraction()
	local age = CurTime() - (self.spawnAt or 0)
	local build = math.Clamp(age / BUILD_TIME, 0, 1)

	local spawn = math.Clamp((age - BUILD_TIME * 0.75) / SPAWN_TIME, 0, 1)

	self:DrawDome(color, charge, spawn)

	self:DrawEmitter(color, charge)

	self:DrawCore(color, charge, spawn)

	self:DrawCrossers(color)

	if (build < 1) then
		self:DrawWeave(color, build)
	end
end

function ENT:DrawWeave(color, build)
	if (ix.shader and ix.shader.IsReady() and ix.shader.DrawHolo) then
		weaveScratch.color = color
		weaveScratch.glitchRate = 4 + 18 * (1 - build)
		weaveScratch.glitchStrength = 0.6 + 1.8 * (1 - build)
		weaveScratch.flickerDepth = 0.15 + 0.35 * (1 - build)
		weaveScratch.intensity = 1.1 * (1 - build * 0.55)

		ix.shader.DrawHolo(self, "holo_blue", weaveScratch)
	end

	if (ix.fx and ix.fx.WorldRing) then
		ix.fx.PushAdd()
		ix.fx.WorldRing(self:GetPos() + Vector(0, 0, 2),
			Lerp(build, 46, 12), 3,
			ix.fx.ToColor(ix.fx.Hot(color, 0.4), 220 * (1 - build * 0.5)), 24)
		ix.fx.PopAdd()
	end
end

function ENT:DrawCrossers(color)
	if (!ix.shader or !ix.shader.IsReady() or !ix.shader.DrawSlice) then return end

	local centre = self:GetPos()
	local radius = self:GetRadius()
	local dialogues = ix.dialogues

	for _, ent in ipairs(ents.FindInSphere(centre, radius + 48)) do
		if (dialogues and dialogues.IsCameraEntityHidden and dialogues:IsCameraEntityHidden(ent)) then continue end

		if (ent != self and (ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot()
		or ent:GetMoveType() == MOVETYPE_VPHYSICS)) then
			local gap = math.abs(ent:WorldSpaceCenter():Distance(centre) - radius)

			if (gap < 44) then
				sliceScratch.ramp = TintRamp(color)
				sliceScratch.intensity = 1.6

				ix.shader.DrawSlice(ent, centre, radius, nil, sliceScratch)
			end
		end
	end
end

function ENT:DrawEmitter(color, charge)
	if (!ix.fx or !ix.fx.Glow) then return end

	local col, heat = HeatColor(color, 1 - charge)
	local pulse = 0.7 + 0.3 * math.sin(CurTime() * (4 + 9 * heat))

	ix.fx.PushAdd()
	ix.fx.Glow(self:GetEmitterTop(),
		14 * (0.6 + 0.4 * charge + 0.5 * heat) * pulse,
		ix.fx.ToColor(col, 190 + 50 * heat))
	ix.fx.PopAdd()
end

local curvePts = {}

local function DrawCurvedBeam(from, ctrl, tip, width, col)
	local n = 14

	for i = 0, n do
		local f = i / n
		local a = LerpVector(f, from, ctrl)
		local b = LerpVector(f, ctrl, tip)

		curvePts[i + 1] = LerpVector(f, a, b)
	end

	render.SetMaterial(ix.fx.mat.laser)
	render.StartBeam(n + 1)

	for i = 0, n do
		local f = i / n

		render.AddBeam(curvePts[i + 1], width * (1 - f * 0.6), f * 3, col)
	end

	render.EndBeam()

	render.SetMaterial(ix.fx.mat.glow)
	render.StartBeam(n + 1)

	for i = 0, n do
		local f = i / n

		render.AddBeam(curvePts[i + 1], width * 2.2 * (1 - f * 0.5), f,
			ColorAlpha(col, col.a * 0.30))
	end

	render.EndBeam()
end

function ENT:DrawCore(color, charge, spawn)
	if (spawn <= 0) then return end
	if (!ix.fx or !ix.fx.Energy or !ix.fx.mat) then return end

	local damage = 1 - charge
	local col, heat = HeatColor(color, damage)
	local alpha = 200 + 55 * heat

	local from = self:GetEmitterTop()
	local centre = self:GetPos()
	local radius = self:GetRadius()
	local t = CurTime()

	local spin = t * (10 + 55 * damage)
	local sway = 1 + 2.0 * damage

	ix.fx.PushAdd()

	for k = 1, 5 do
		local phase = k * 2.39996
		local az = math.rad(spin + k * 72
			+ 7 * sway * math.sin(t * (1.7 + 0.31 * k) + phase))
		local el = math.rad(math.min(74 + 5 * sway * math.sin(t * (1.1 + 0.23 * k) + phase * 2), 86))
		local cosEl = math.cos(el)

		local dir = Vector(math.cos(az), math.sin(az), 0)
		local tip = centre + Vector(
			dir.x * cosEl,
			dir.y * cosEl,
			math.sin(el)) * radius

		tip = from + (tip - from) * spawn

		local ctrl = from + dir * (radius * 0.30) + Vector(0, 0, radius * 0.52)

		local flick = 0.72 + 0.28 * math.sin(t * (7 + 16 * damage) + phase * 3)

		DrawCurvedBeam(from, ctrl, tip, (1.1 + 0.6 * charge) * flick,
			ix.fx.ToColor(col, alpha * flick))
	end

	ix.fx.Energy(from, LerpVector(spawn, from, self:GetApex()),
		1.5 + 1.1 * charge, ix.fx.ToColor(col, 220))

	ix.fx.PopAdd()
end

function ENT:GatherImpacts()
	table.Empty(impactScratch)

	local hits = ix.shader.shellImpacts and ix.shader.shellImpacts[self]

	if (hits) then
		for i = 1, math.min(#hits, MAX_IMPACTS) do
			impactScratch[#impactScratch + 1] = hits[i]
		end
	end

	return impactScratch
end

function ENT:DrawDome(color, charge, spawn)
	if (!ix.shader or !ix.shader.IsReady() or !ix.shader.DrawShell) then
		return self:DrawDomeFallback(color, charge)
	end

	local rt = render.GetRenderTarget()

	if (rt) then
		local name = rt:GetName()

		if (name:find("water", 1, true) or name:find("Camera", 1, true)) then
			return
		end
	end

	local centre = self:GetPos()
	local radius = self:GetRadius()

	shellScratch.color = color
	shellScratch.ramp = TintRamp(color)
	shellScratch.charge = charge
	shellScratch.impacts = self:GatherImpacts()
	shellScratch.contours = nil

	local left = self:GetExpiry() - CurTime()
	local warn = (left > 0 and left < 4) and (1 - left / 4) or 0
	local flicker = 1 - 0.18 * warn * (0.5 + 0.5 * math.sin(CurTime() * 16))

	local eyeDist = EyePos():Distance(centre)
	local inside = math.Clamp((radius + INSIDE_BAND * 0.5 - eyeDist) / INSIDE_BAND, 0, 1)

	inside = inside * inside * (3 - 2 * inside)

	shellScratch.rimPower = 3.2
	shellScratch.rimBias = 0.12
	shellScratch.bandScale = 3.2
	shellScratch.bandGain = 0.9
	shellScratch.intensity = Lerp(inside, 1.25, 1.45) * flicker

	shellScratch.refract = Lerp(inside, 0.85, 1.1)
	shellScratch.chroma = 0.75

	shellScratch.sweep = 1 - spawn
	shellScratch.sweepDir = 1

	shellScratch.overload = math.max(math.Clamp((1 - charge) * 1.5 - 0.5, 0, 1), warn * 0.35)

	ix.shader.DrawShell(self, radius, "shield_idle", shellScratch)
end

function ENT:DrawDomeFallback(color, charge)
	if (!ix.fx or !ix.fx.WorldRing) then return end

	ix.fx.PushAdd()
	ix.fx.WorldRing(self:GetPos() + Vector(0, 0, 2), self:GetRadius(), 3,
		ix.fx.ToColor(color, 60 + 120 * charge), 32)
	ix.fx.PopAdd()
end
