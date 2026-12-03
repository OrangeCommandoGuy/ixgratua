local AIM_SEGMENTS = 24
local AIM_WIDTH_NEAR = 4
local AIM_WIDTH_FAR = 1.4
local AIM_ALPHA_NEAR = 35
local AIM_ALPHA_FAR = 225

local PULSE_PERIOD = 1.5
local PULSE_WIDTH = 0.16
local PULSE_GAIN = 2.2

local RETICLE_SCALE = 0.1
local RETICLE_NEAR = 22
local RETICLE_GROWTH = 0.018
local RETICLE_ARM = 0.42
local RETICLE_THICK = 26
local CENTRE_MARK = 60
local CHEVRON_LIFT = 1.35
local CHEVRON_SPAN = 90

local ACQUIRE_TIME = 0.3
local ACQUIRE_SWELL = 1.6

local SMOOTH_RATE = 24
local SNAP_DIST = 128

local LABEL_DROP = 30
local LABEL_ALPHA = 225
local UNITS_TO_M = 0.01905
local LABEL_FONT = "GCSmallLabelFont"

local CORNERS = {
	{-1, -1},
	{1, -1},
	{-1, 1},
	{1, 1}
}

local lineMaterial = CreateMaterial("ixGrappleAimLine", "UnlitGeneric", {
	["$basetexture"] = "vgui/white",
	["$vertexcolor"] = 1,
	["$vertexalpha"] = 1,
	["$translucent"] = 1,
	["$nocull"] = 1,
	["$ignorez"] = 0
})

local glowMaterial = Material("sprites/light_glow02_add")

local drawnTarget, drawnFrame, acquiredAt = nil, -1, 0

local function AimState()
	local client = LocalPlayer()

	if (!IsValid(client) or !client:Alive()) then
		drawnTarget = nil

		return nil
	end

	local target = client.ixGrappleAim

	if (!isvector(target)) then
		drawnTarget = nil

		return nil
	end

	if (drawnFrame != FrameNumber()) then
		drawnFrame = FrameNumber()

		if (!drawnTarget or drawnTarget:Distance(target) > SNAP_DIST) then
			drawnTarget = target
			acquiredAt = RealTime()
		else
			drawnTarget = ix.movement.DampVector(drawnTarget, target, SMOOTH_RATE, RealFrameTime())
		end
	end

	return drawnTarget, client, client.ixGrappleAimNormal,
		client.ixGrappleAimLedge == true, client.ixGrappleAimBow or 1
end

local function StateColour(bLedge)
	return bLedge and ix.gratua.colors.amber or ix.gratua.colors.cyan
end

local function SurfaceAngles(normal)
	local angles = normal:Angle()

	angles:RotateAroundAxis(angles:Right(), -90)

	return angles
end

local function DrawCorners(radius, arm, thick, colour, alpha)
	surface.SetDrawColor(colour.r, colour.g, colour.b, alpha)

	for i = 1, #CORNERS do
		local dx, dy = CORNERS[i][1], CORNERS[i][2]

		surface.DrawRect(
			dx > 0 and (radius - arm) or -radius,
			dy > 0 and (radius - thick) or -radius,
			arm,
			thick
		)
		surface.DrawRect(
			dx > 0 and (radius - thick) or -radius,
			dy > 0 and (radius - arm) or -radius,
			thick,
			arm
		)
	end
end

local function DrawChevron(radius, thick, colour, alpha)
	surface.SetDrawColor(colour.r, colour.g, colour.b, alpha)

	local span = CHEVRON_SPAN
	local top = -radius * CHEVRON_LIFT
	local steps = math.floor(span / thick)

	for i = 0, steps do
		local offset = i * thick

		surface.DrawRect(-offset - thick, top + offset, thick, thick)
		surface.DrawRect(offset, top + offset, thick, thick)
	end
end

local function DrawReticle(target, normal, bLedge, dist)
	local colour = StateColour(bLedge)
	local angles = SurfaceAngles(normal)
	local radius = (RETICLE_NEAR + dist * RETICLE_GROWTH) / RETICLE_SCALE
	local flare = math.Clamp(1 - (RealTime() - acquiredAt) / ACQUIRE_TIME, 0, 1)

	cam.Start3D2D(target + normal, angles, RETICLE_SCALE)
	cam.IgnoreZ(true)

	DrawCorners(radius, radius * RETICLE_ARM, RETICLE_THICK, colour, 235)

	surface.SetDrawColor(colour.r, colour.g, colour.b, bLedge and 235 or 120)
	surface.DrawRect(-CENTRE_MARK * 0.5, -RETICLE_THICK * 0.5, CENTRE_MARK, RETICLE_THICK)
	surface.DrawRect(-RETICLE_THICK * 0.5, -CENTRE_MARK * 0.5, RETICLE_THICK, CENTRE_MARK)

	if (bLedge) then
		DrawChevron(radius, RETICLE_THICK, colour, 200)
	end

	if (flare > 0) then
		local swell = radius * (1 + ACQUIRE_SWELL * (1 - flare))

		DrawCorners(swell, swell * RETICLE_ARM, RETICLE_THICK, colour, 235 * flare)
	end

	cam.IgnoreZ(false)
	cam.End3D2D()
end

local function DrawAimLine(from, target, bow, colour)
	local phase = (RealTime() % PULSE_PERIOD) / PULSE_PERIOD

	render.SetMaterial(lineMaterial)
	render.StartBeam(AIM_SEGMENTS + 1)

	for i = 0, AIM_SEGMENTS do
		local fraction = i / AIM_SEGMENTS
		local width = Lerp(fraction, AIM_WIDTH_NEAR, AIM_WIDTH_FAR)
		local alpha = Lerp(fraction, AIM_ALPHA_NEAR, AIM_ALPHA_FAR)
		local band = 1 - math.Clamp(math.abs(fraction - phase) / PULSE_WIDTH, 0, 1)

		if (band > 0) then
			width = width * (1 + band * PULSE_GAIN)
			alpha = math.min(255, alpha + band * 110)
		end

		render.AddBeam(
			ix.movement.GrappleArc(from, target, fraction, bow),
			width,
			fraction,
			Color(colour.r, colour.g, colour.b, alpha)
		)
	end

	render.EndBeam()
end

hook.Add("PostDrawTranslucentRenderables", "ix.gratuaMovement.grappleAim", function(bDepth, bSkybox)
	if (bSkybox) then return end

	local target, client, normal, bLedge, bow = AimState()

	if (!target) then return end

	local colour = StateColour(bLedge)

	DrawAimLine(client:EyePos(), target, bow, colour)

	if (!isvector(normal) or normal:LengthSqr() <= 0) then return end

	DrawReticle(target, normal, bLedge, client:EyePos():Distance(target))

	render.SetMaterial(glowMaterial)
	render.DrawSprite(target + normal * 2, 18, 18, Color(colour.r, colour.g, colour.b, 90))
end)

hook.Add("HUDPaint", "ix.gratuaMovement.grappleAim", function()
	local target, client, _, bLedge = AimState()

	if (!target) then return end

	local screen = target:ToScreen()

	if (!screen.visible) then return end

	local colour = StateColour(bLedge)
	local dist = client:EyePos():Distance(target)
	local text = string.format("%.1f", dist * UNITS_TO_M)..L("gcMetreSuffix")
	local y = screen.y + ix.gratua.Scale(LABEL_DROP)

	draw.SimpleText(
		text,
		LABEL_FONT,
		screen.x + 1,
		y + 1,
		Color(0, 0, 0, 190),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)
	draw.SimpleText(
		text,
		LABEL_FONT,
		screen.x,
		y,
		Color(colour.r, colour.g, colour.b, LABEL_ALPHA),
		TEXT_ALIGN_CENTER,
		TEXT_ALIGN_TOP
	)
end)
