ix.crew = ix.crew or {}
ix.crew.builderImpacts = ix.crew.builderImpacts or {}
ix.crew.BUILDER_IMPACT_MAX = 16

local IMPACT_LIFE = 0.55
local DISMANTLE_LIFE = 0.75
local MIN_IMPACT_SIZE = 24
local MAX_IMPACT_SIZE = 256
local IMPACT_START_SCALE = 0.25
local IMPACT_EXPANSION = 0.75
local DISMANTLE_CONTRACTION = 0.8
local SPARK_REFERENCE_SIZE = 100
local MIN_SPARK_SCALE = 0.6
local MAX_SPARK_SCALE = 1.6
local IMPACT_COLOR = Color(223, 62, 50)
local drawColor = Color(223, 62, 50)
local glowMaterial = Material("sprites/light_glow02_add")
local GLOW_SCALE = 0.18
local MIN_GLOW_SIZE = 8
local MAX_GLOW_SIZE = 48
local sparkOptions = {
	count = 8,
	speedMin = 45,
	speedMax = 130,
	lifeMin = 0.12,
	lifeMax = 0.28,
	sizeMin = 0.7,
	sizeMax = 1.8,
	gravity = -120,
	drag = 60,
	spread = 0.65,
	collide = false
}
local dismantleSparkOptions = {
	count = 14,
	speedMin = 60,
	speedMax = 170,
	lifeMin = 0.18,
	lifeMax = 0.42,
	sizeMin = 0.9,
	sizeMax = 2.2,
	gravity = -160,
	drag = 70,
	spread = 1,
	collide = false
}
local fieldScratch = {color = drawColor, pulse = 0}
local secondaryPass = false
local viewmodelPass = false

local function PopulateParticles(emitter, impact, options)
	local gravity = Vector(0, 0, options.gravity)

	for _ = 1, options.count do
		local particle = emitter:Add("effects/spark", impact.position)

		if (particle) then
			particle:SetVelocity((impact.normal + VectorRand() * options.spread):GetNormalized()
				* math.Rand(options.speedMin, options.speedMax))
			particle:SetDieTime(math.Rand(options.lifeMin, options.lifeMax))
			particle:SetStartAlpha(IMPACT_COLOR.a)
			particle:SetEndAlpha(0)
			particle:SetStartSize(math.Rand(options.sizeMin, options.sizeMax) * options.scale)
			particle:SetEndSize(0)
			particle:SetColor(IMPACT_COLOR.r, IMPACT_COLOR.g, IMPACT_COLOR.b)
			particle:SetGravity(gravity)
			particle:SetAirResistance(options.drag)
			particle:SetCollide(false)
			particle:SetLighting(false)
		end
	end
end

local function EmitSparks(impact)
	local options = impact.deconstruct and dismantleSparkOptions or sparkOptions
	options.scale = math.Clamp(impact.size / SPARK_REFERENCE_SIZE, MIN_SPARK_SCALE, MAX_SPARK_SCALE)

	if (ix.fx and isfunction(ix.fx.Sparks)) then
		ix.fx.Sparks(impact.position, impact.normal, IMPACT_COLOR, options)

		return
	end

	local emitter = ParticleEmitter(impact.position)
	if (!emitter) then return end

	local ok, err = xpcall(PopulateParticles, debug.traceback, emitter, impact, options)
	emitter:Finish()

	if (!ok) then
		error(err)
	end
end

local function PruneImpacts()
	local impacts = ix.crew.builderImpacts
	local now = CurTime()

	for index = #impacts, 1, -1 do
		if (now - impacts[index].started >= impacts[index].life) then
			table.remove(impacts, index)
		end
	end
end

local function DrawImpact(impact)
	if (!impact.emitted) then
		impact.emitted = true
		EmitSparks(impact)
	end

	local progress = math.Clamp((CurTime() - impact.started) / impact.life, 0, 1)
	drawColor.a = IMPACT_COLOR.a * (1 - progress)
	local scale = impact.deconstruct and 1 - DISMANTLE_CONTRACTION * progress
		or IMPACT_START_SCALE + IMPACT_EXPANSION * progress
	local size = impact.size * scale
	local shader = ix.shader
	local drawn = shader and isfunction(shader.IsReady) and shader.IsReady()
		and isfunction(shader.DrawField)
		and shader.DrawField(impact.position, impact.normal, size, "impact", fieldScratch)

	if (!drawn) then
		render.OverrideDepthEnable(true, false)
		render.SetMaterial(glowMaterial)
		render.DrawQuadEasy(impact.position, impact.normal, size, size, drawColor, 0)
	end

	local glowSize = math.Clamp(impact.size * GLOW_SCALE, MIN_GLOW_SIZE, MAX_GLOW_SIZE)

	local canGlow = ix.fx and isfunction(ix.fx.Glow)
		and (!shader or isfunction(shader.IsReady)
			and (!shader.IsReady() or isfunction(shader.DrawField)))

	if (canGlow) then
		ix.fx.Glow(impact.position, glowSize, drawColor)
	else
		render.SetMaterial(glowMaterial)
		render.DrawSprite(impact.position, glowSize, glowSize, drawColor)
	end
end

hook.Add("Think", "ixCrewBuilderImpact", function()
	PruneImpacts()
end)

local function TrackPass(depth, skybox, skybox3D)
	secondaryPass = depth == true or skybox == true or skybox3D == true
end

hook.Add("PreDrawOpaqueRenderables", "ixCrewBuilderImpact", TrackPass)
hook.Add("PreDrawTranslucentRenderables", "ixCrewBuilderImpact", TrackPass)
hook.Add("PreDrawViewModels", "ixCrewBuilderImpact", function()
	viewmodelPass = true
end)
hook.Add("PreDrawEffects", "ixCrewBuilderImpact", function()
	viewmodelPass = false
end)
hook.Add("PreRender", "ixCrewBuilderImpact", function()
	secondaryPass = false
	viewmodelPass = false
end)

hook.Add("PostDrawTranslucentRenderables", "ixCrewBuilderImpact", function(depth, skybox, skybox3D)
	if (depth or skybox or skybox3D or secondaryPass or viewmodelPass or render.GetRenderTarget()) then return end

	PruneImpacts()
	local impacts = ix.crew.builderImpacts
	local frame = FrameNumber()
	local blend = render.GetBlend()
	local red, green, blue = render.GetColorModulation()

	for index = #impacts, 1, -1 do
		local impact = impacts[index]

		if (impact.frame != frame) then
			impact.frame = frame
			local ok, err = xpcall(DrawImpact, debug.traceback, impact)
			render.OverrideDepthEnable(false, false)
			render.OverrideBlend(false)
			render.SetBlend(blend)
			render.SetColorModulation(red, green, blue)

			if (!ok) then
				table.remove(impacts, index)
				ErrorNoHalt("[gratua] builder impact: "..tostring(err).."\n")
			end
		end
	end
end)

local function IsFiniteNumber(value)
	return isnumber(value) and value == value and value > -math.huge and value < math.huge
end

local function IsFiniteVector(value)
	return isvector(value) and IsFiniteNumber(value.x) and IsFiniteNumber(value.y) and IsFiniteNumber(value.z)
end

hook.Add("PostCleanupMap", "ixCrewBuilderImpact", function()
	ix.crew.builderImpacts = {}
end)

netstream.Hook("ixCrewBuilderImpact", function(position, normal, size, bDeconstruct)
	if (!IsFiniteVector(position) or !IsFiniteVector(normal) or !IsFiniteNumber(size)
		or !isbool(bDeconstruct) or !IsFiniteNumber(normal:LengthSqr()) or normal:LengthSqr() <= 0) then
		return
	end

	PruneImpacts()
	local impacts = ix.crew.builderImpacts

	while (#impacts >= ix.crew.BUILDER_IMPACT_MAX) do
		table.remove(impacts, 1)
	end

	ix.crew.builderImpacts[#ix.crew.builderImpacts + 1] = {
		position = Vector(position.x, position.y, position.z),
		normal = normal:GetNormalized(),
		size = math.Clamp(size, MIN_IMPACT_SIZE, MAX_IMPACT_SIZE),
		deconstruct = bDeconstruct,
		life = bDeconstruct and DISMANTLE_LIFE or IMPACT_LIFE,
		started = CurTime()
	}
end)
