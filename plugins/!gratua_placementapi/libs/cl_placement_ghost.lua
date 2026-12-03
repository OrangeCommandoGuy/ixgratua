ix.placement = ix.placement or {}

local STUDIO_SKIP = bit.bor(STUDIO_SHADOWDEPTHTEXTURE or 0, STUDIO_SSAODEPTHTEXTURE or 0)

local FOOT_WIDTH = 1.5
local DROP_MIN_SQR = 4 * 4
local PULSE_RATE = 6

local VALID_COLOR = Color(47, 195, 214)
local INVALID_COLOR = Color(223, 62, 50)

local ghostScratch = {}
local beamScratch = {}

local function Beam(from, to, color)
	beamScratch.length = nil
	beamScratch.color = color

	ix.shader.DrawBeam(from, to, FOOT_WIDTH, "laser", beamScratch)
end

local function DrawFootprint(ghost, state, color)
	local mins, maxs = ghost:OBBMins(), ghost:OBBMaxs()
	local z = mins.z

	local a = ghost:LocalToWorld(Vector(mins.x, mins.y, z))
	local b = ghost:LocalToWorld(Vector(maxs.x, mins.y, z))
	local c = ghost:LocalToWorld(Vector(maxs.x, maxs.y, z))
	local d = ghost:LocalToWorld(Vector(mins.x, maxs.y, z))

	Beam(a, b, color)
	Beam(b, c, color)
	Beam(c, d, color)
	Beam(d, a, color)

	local hitPos = state.hitPos
	if (!hitPos) then
		return
	end

	local base = ghost:LocalToWorld(Vector((mins.x + maxs.x) * 0.5, (mins.y + maxs.y) * 0.5, z))

	if (base:DistToSqr(hitPos) > DROP_MIN_SQR) then
		Beam(base, hitPos, color)
	end
end

local function RenderGhost(self, flags)
	if (bit.band(flags or 0, STUDIO_SKIP) != 0) then
		return
	end

	local session, state = ix.placement.GetSession()

	if (!session or !state or !ix.shader or !ix.shader.IsReady() or !ix.shader.DrawGhost) then
		self:DrawModel()
		return
	end

	local bValid = state.bValid != false

	ghostScratch.flash = bValid and 0 or 0.5 + 0.5 * math.sin(CurTime() * PULSE_RATE)

	if (!ix.shader.DrawGhost(self, bValid and "valid" or "invalid", ghostScratch)) then
		self:DrawModel()
		return
	end

	DrawFootprint(self, state, bValid and VALID_COLOR or INVALID_COLOR)
end

function ix.placement.DressGhost(ghost)
	ghost.RenderOverride = RenderGhost
	ghost:DrawShadow(false)
end
