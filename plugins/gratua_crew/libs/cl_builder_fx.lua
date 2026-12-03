ix.crew = ix.crew or {}

local ghostScratch = {outline = 0, xray = 0, opacity = 0.55}
local holoScratch = {leak = 0, glitchStrength = 0.08, wireDrift = 0.12, wireGain = 0.6}
local fieldScratch = {radius = 0.44, width = 0.025, softness = 0.02, pulse = 0}
local beamScratch = {}
local BEAM_WIDTH = 3
local WORK_FX_COLOR = Color(223, 62, 50)
local WORK_CHARGE_TIME = 0.22
local WORK_FX_RESET_GAP = 0.25
local WORK_EMISSION_INTERVAL = 0.1
local WORK_CORE_WIDTH = 1
local WORK_MIN_POWER = 0.3
local WORK_MUZZLE_SIZE = 12
local WORK_CONTACT_SIZE = 10
local WORK_LIGHT_SIZE = 48
local WORK_PARTICLE_LIFE = 0.22
local WORK_CONTACT_LIFT = 0.4
local workSparkOptions = {
	count = 2,
	speedMin = 25,
	speedMax = 70,
	lifeMin = 0.08,
	lifeMax = 0.16,
	sizeMin = 0.5,
	sizeMax = 1.2,
	gravity = -80,
	collide = false
}
local down = Vector(0, 0, -1)
local centre = Vector(0, 0, 0)
local scope = {clipCount = 0}
local STUDIO_SKIP = bit.bor(STUDIO_SHADOWDEPTHTEXTURE or 0, STUDIO_SSAODEPTHTEXTURE or 0)
local secondaryPass = false
local viewmodelPass = false
local DrawBuilderBeams
local FIELD_LIFT = 0.5
local FIELD_PADDING = 1.3
local MIN_FIELD_SIZE = 24
local DEMOLITION_BAND = 0.08
local MIN_DEMOLITION_BAND = 2

local function PushPlane(normal, distance)
	render.PushCustomClipPlane(normal, distance)
	scope.clipCount = scope.clipCount + 1
end

local function PopPlane()
	render.PopCustomClipPlane()
	scope.clipCount = scope.clipCount - 1
end

local function DrawConstruction(entity, progress, demolition)
	local shader = ix.shader
	local mins, maxs = entity:OBBMins(), entity:OBBMaxs()
	local up = entity:GetUp()
	local height = math.max(maxs.z - mins.z, 1)
	local seam = mins.z + height * progress
	centre:SetUnpacked((mins.x + maxs.x) * 0.5, (mins.y + maxs.y) * 0.5, seam)
	local seamPos = entity:LocalToWorld(centre)
	local distance = up:Dot(seamPos)
	down:SetUnpacked(-up.x, -up.y, -up.z)
	scope.oldClipping = render.EnableClipping(true)

	if (progress > 0) then
		PushPlane(down, -distance)
		entity:DrawModel()
		PopPlane()
	end

	if (progress < 1) then
		PushPlane(up, distance)

		if (demolition > 0) then
			local band = math.max(height * DEMOLITION_BAND, MIN_DEMOLITION_BAND)
			PushPlane(down, -distance - band)
		end

		local drawn

		if (progress == 0 and demolition == 0 and shader.DrawGhost) then
			drawn = shader.DrawGhost(entity, "valid", ghostScratch)
		elseif (shader.DrawHolo) then
			render.OverrideDepthEnable(true, true)
			render.OverrideColorWriteEnable(true, false)
			entity:DrawModel()
			render.OverrideColorWriteEnable(false, false)
			render.OverrideDepthEnable(false, false)
			drawn = shader.DrawHolo(entity, demolition > 0 and "holo_red" or "holo_blue", holoScratch)
		end

		if (!drawn) then
			entity:DrawModel()
		end

		if (demolition > 0) then
			PopPlane()
		end

		PopPlane()
	end

	render.EnableClipping(scope.oldClipping)
	scope.oldClipping = nil

	if (shader.DrawField) then
		local size = math.max(maxs.x - mins.x, maxs.y - mins.y, MIN_FIELD_SIZE) * FIELD_PADDING
		centre.z = mins.z + FIELD_LIFT
		shader.DrawField(entity:LocalToWorld(centre), up, size, "telegraph", fieldScratch)
		centre.z = seam + FIELD_LIFT
		shader.DrawField(entity:LocalToWorld(centre), up, size, "impact", fieldScratch)
	end
end

local function Cleanup()
	while (scope.clipCount > 0) do
		PopPlane()
	end

	if (scope.oldClipping != nil) then
		render.EnableClipping(scope.oldClipping)
		scope.oldClipping = nil
	end

	render.MaterialOverride()
	render.OverrideColorWriteEnable(false, false)
	render.OverrideDepthEnable(false, false)
	render.OverrideBlend(false)
	render.DepthRange(0, 1)
	render.SetBlend(scope.blend)
	render.SetColorModulation(scope.red, scope.green, scope.blue)
end

local function MainPass(flags)
	return !secondaryPass and !viewmodelPass and !render.GetRenderTarget()
		and bit.band(flags or 0, STUDIO_SKIP) == 0
end

local function TrackPass(depth, _, skybox3D)
	secondaryPass = depth == true or skybox3D == true
	viewmodelPass = false
end

hook.Add("PreDrawOpaqueRenderables", "ixCrewBuilderPass", TrackPass)
hook.Add("PreDrawTranslucentRenderables", "ixCrewBuilderPass", TrackPass)
hook.Add("PreDrawViewModels", "ixCrewBuilderPass", function()
	viewmodelPass = true
end)
hook.Add("PreDrawEffects", "ixCrewBuilderPass", function()
	viewmodelPass = false
	DrawBuilderBeams()
end)
hook.Add("PreRender", "ixCrewBuilderPass", function()
	secondaryPass = false
	viewmodelPass = false
end)

local function DrawWorkBeam(weapon, owner, target)
	local start = weapon:GetBuilderMuzzlePos()
	if (!start) then return false end

	local trace = owner.GetEyeTrace and owner:GetEyeTrace()
	if (!trace or !isvector(trace.HitPos) or trace.Hit == false) then return false end

	local finish = trace.HitPos
	local normal = isvector(trace.HitNormal) and trace.HitNormal or target:GetUp()
	local contact = finish + normal * WORK_CONTACT_LIFT
	local fx = ix.fx

	if (fx and fx.Energy) then
		local now = CurTime()
		if (weapon.ixBuilderFXTarget != target
			or now - (weapon.ixBuilderFXLastDraw or 0) > WORK_FX_RESET_GAP) then
			weapon.ixBuilderFXTarget = target
			weapon.ixBuilderChargeAt = now
			weapon.ixBuilderNextEmission = now
		end

		weapon.ixBuilderFXLastDraw = now
		local charge = math.Clamp((now - weapon.ixBuilderChargeAt) / WORK_CHARGE_TIME, 0, 1)
		local power = WORK_MIN_POWER + (1 - WORK_MIN_POWER) * charge * charge * (3 - 2 * charge)
		fx.Energy(start, finish, WORK_CORE_WIDTH * power, WORK_FX_COLOR)
		fx.Glow(start, WORK_MUZZLE_SIZE * power, WORK_FX_COLOR)
		fx.Glow(contact, WORK_CONTACT_SIZE * power, WORK_FX_COLOR)
		fx.Light(
			fx.EntityLightKey(weapon:EntIndex(), fx.LIGHT_CHARGE),
			start,
			WORK_FX_COLOR,
			WORK_LIGHT_SIZE,
			power,
			WORK_EMISSION_INTERVAL
		)

		if (now >= weapon.ixBuilderNextEmission) then
			weapon.ixBuilderNextEmission = now + WORK_EMISSION_INTERVAL
			fx.ChargeMotes(start, WORK_MUZZLE_SIZE, WORK_FX_COLOR, 3, WORK_PARTICLE_LIFE)
			fx.Sparks(finish, normal, WORK_FX_COLOR, workSparkOptions)

			if (ix.crew.AddBuilderScorch) then
				ix.crew.AddBuilderScorch(finish, normal, trace.Entity)
			end
		end

		return true
	end

	local preset = ix.shader.GetPreset("ghost", weapon:GetDeconstructMode() and "invalid" or "valid")
	beamScratch.ramp = preset and preset.ramp
	beamScratch.length = nil

	return ix.shader.DrawBeam(start, finish, BEAM_WIDTH, "energy", beamScratch)
end

function ix.crew.DrawBuilderBeam(weapon, flags)
	local shader = ix.shader
	local canShade = shader and shader.IsReady and shader.IsReady() and shader.DrawBeam and shader.GetPreset
	local canDrawFX = ix.fx and ix.fx.Energy

	if (!IsValid(weapon) or !MainPass(flags) or (!canShade and !canDrawFX)
		or weapon:GetClass() != "gc_builder_tool") then
		return false
	end

	local target = weapon:GetWorkTarget()
	local owner = weapon:GetOwner()

	if (!IsValid(target) or !IsValid(owner) or !target.GetBuilderWorker
		or target:GetBuilderWorker() != owner or owner:GetActiveWeapon() != weapon) then
		weapon.ixBuilderFXTarget = nil
		weapon.ixBuilderChargeAt = nil
		weapon.ixBuilderNextEmission = nil

		return false
	end

	if (weapon.ixBuilderBeamFrame == FrameNumber()) then return false end

	scope.blend = render.GetBlend()
	scope.red, scope.green, scope.blue = render.GetColorModulation()
	local ok, drawn = xpcall(DrawWorkBeam, debug.traceback, weapon, owner, target)
	Cleanup()

	if (!ok) then
		ErrorNoHalt("[gratua] builder beam: "..tostring(drawn).."\n")

		return false
	end

	if (drawn) then
		weapon.ixBuilderBeamFrame = FrameNumber()
	end

	return drawn == true
end

DrawBuilderBeams = function()
	if (!MainPass()) then return end

	for _, owner in player.Iterator() do
		local weapon = owner:GetActiveWeapon()
		if (IsValid(weapon) and weapon:GetClass() == "gc_builder_tool") then
			ix.crew.DrawBuilderBeam(weapon)
		end
	end
end

function ix.crew.DrawBuilderState(entity, flags)
	if (!entity.GetBlueprint or !entity.GetConstructionProgress or !entity.GetDemolitionProgress) then
		return false
	end

	local blueprint = entity:GetBlueprint()
	if (!MainPass(flags)) then
		return blueprint or entity:GetDemolitionProgress() > 0
			or entity.ixBuilderVisualConstruction != nil and entity.ixBuilderVisualConstruction < 1
			or entity.ixBuilderVisualDemolition != nil and entity.ixBuilderVisualDemolition > 0
	end

	local construction, demolition = entity:GetBuilderVisualProgress()

	if (!blueprint and construction >= 1 and demolition == 0) then
		return false
	end

	local shader = ix.shader
	if (!shader or !shader.IsReady or !shader.IsReady()) then
		entity:DrawModel()

		return true
	end

	local progress = construction * (1 - demolition)
	local preset = shader.GetPreset and shader.GetPreset("ghost", demolition > 0 and "invalid" or "valid")
	local ramp = preset and preset.ramp
	ghostScratch.ramp = ramp
	holoScratch.ramp = ramp
	holoScratch.intensity = demolition > 0 and 1 - demolition * 0.5 or 0.85
	holoScratch.noiseAmount = demolition > 0 and 0.3 + demolition * 0.6 or 0.12
	holoScratch.glitchStrength = demolition > 0 and 0.6 + demolition or 0.08
	fieldScratch.ramp = ramp
	scope.blend = render.GetBlend()
	scope.red, scope.green, scope.blue = render.GetColorModulation()
	local ok, err = xpcall(DrawConstruction, debug.traceback, entity, progress, demolition)
	Cleanup()

	if (!ok) then
		ErrorNoHalt("[gratua] builder FX: "..tostring(err).."\n")
		pcall(entity.DrawModel, entity)
	end

	return true
end
