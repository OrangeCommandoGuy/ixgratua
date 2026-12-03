ix.shield = ix.shield or {}
ix.shield.charging = ix.shield.charging or {}

local CHARGE_COLOR = Color(0, 170, 255)
local GLOW = Material("sprites/light_glow02_add")

local SEGMENTS = 56
local CLIMB_SPEED = 7
local EMIT_INTERVAL = 0.035

local LOOP_SOUND = "everfall/republiccommando/int_gen_bactarays_01.wav"
local LOOP_VOLUME = 0.55
local LOOP_FADE = 0.15
local LOOP_FALLBACK = 1.59

local IDLE_GRACE = 0.35

local loopLength

local function LoopDuration()
	if (loopLength) then return loopLength end

	loopLength = SoundDuration(LOOP_SOUND)

	if (!isnumber(loopLength) or loopLength <= 0.05) then
		loopLength = LOOP_FALLBACK
	end

	return loopLength
end

function ix.shield.ShellRadius(ent)
	if (!IsValid(ent)) then return 40 end

	local mins, maxs = ent:GetCollisionBounds()
	local wide = math.max(maxs.x - mins.x, maxs.y - mins.y) * 0.5
	local tall = (maxs.z - mins.z) * 0.5

	return math.max(28, math.max(wide, tall) + 10)
end

function ix.shield.DrawRing(center, normal, radius, thickness, color, fade, opts)
	if (!ix.fx or !ix.fx.Ribbon or radius <= 0 or fade <= 0.01) then return end

	local ax = normal:Cross(vector_up)

	if (ax:LengthSqr() < 0.001) then
		ax = normal:Cross(Vector(1, 0, 0))
	end

	if (ax:LengthSqr() < 0.001) then return end

	ax:Normalize()

	local ay = normal:Cross(ax)
	ay:Normalize()

	local inner = math.max(0, radius - thickness)
	local samples = {}

	for i = 0, SEGMENTS do
		local a = (i / SEGMENTS) * math.pi * 2
		local dir = ax * math.cos(a) + ay * math.sin(a)

		samples[#samples + 1] = {
			inner = center + dir * inner,
			outer = center + dir * radius,
			fade = fade
		}
	end

	ix.fx.Ribbon(samples, color, opts or {edge = 4})
end

local function ReleaseEntry(entry)
	if (IsValid(entry.model)) then
		entry.model:Remove()
	end

	if (entry.emitter) then
		entry.emitter:Finish()
	end

	local patch = entry.sound

	if (patch) then
		patch:ChangeVolume(0, LOOP_FADE)

		timer.Simple(LOOP_FADE + 0.02, function()
			patch:Stop()
		end)
	end

	entry.model, entry.emitter, entry.sound = nil, nil, nil
end

function ix.shield.BeginCharge(ent)
	if (!IsValid(ent) or ix.shield.charging[ent]) then return end

	local entry = {
		frac = ent:GetShieldFraction(),
		rate = 0,
		pulse = 1,
		nextEmit = 0,
		last = CurTime(),
		idleSince = CurTime()
	}

	if (!ix.shader or !ix.shader.IsReady()) then
		entry.emitter = ParticleEmitter(ent:WorldSpaceCenter(), false)
	end

	entry.sound = CreateSound(ent, LOOP_SOUND)

	if (entry.sound) then
		entry.sound:PlayEx(0, 100)
		entry.sound:ChangeVolume(LOOP_VOLUME, LOOP_FADE)
		entry.loopAt = CurTime() + LoopDuration()
	end

	if (!ix.shader or !ix.shader.IsReady()) then
		entry.model = ClientsideModel(ent:GetModel(), RENDERMODE_TRANSCOLOR)

		if (IsValid(entry.model)) then
			entry.model:SetMaterial("models/alyx/emptool_glow")
			entry.model:SetColor(Color(CHARGE_COLOR.r, CHARGE_COLOR.g, CHARGE_COLOR.b, 0))
			entry.model:SetParent(ent, 0)
			entry.model:SetMoveType(MOVETYPE_NONE)
			entry.model:SetLocalPos(vector_origin)
			entry.model:SetLocalAngles(angle_zero)
			entry.model:AddEffects(EF_BONEMERGE)
		end
	end

	ix.shield.charging[ent] = entry
end

function ix.shield.EndCharge(ent)
	local entry = ix.shield.charging[ent]
	if (!entry) then return end

	ReleaseEntry(entry)
	ix.shield.charging[ent] = nil
end

local function RingAt(ent, frac)
	local mins, maxs = ent:GetCollisionBounds()
	local height = maxs.z - mins.z
	local radius = math.max(30, math.max(maxs.x - mins.x, maxs.y - mins.y) * 0.5 + 18)
	local center = ent:GetPos() + Vector(0, 0, mins.z + height * (0.08 + 0.84 * frac))

	return center, radius, height
end

local function Motes(entry, center, radius)
	if (!entry.emitter) then return end

	for _ = 1, math.min(1 + math.floor(entry.rate * 6), 4) do
		local ang = math.Rand(0, 360)
		local dir = Vector(math.cos(math.rad(ang)), math.sin(math.rad(ang)), 0)

		local particle = entry.emitter:Add("sprites/rico1", center + dir * radius * math.Rand(0.92, 1.12))
		if (!particle) then continue end

		particle:SetVelocity(-dir * math.Rand(38, 82) + Vector(0, 0, math.Rand(6, 26)))
		particle:SetDieTime(math.Rand(0.22, 0.45))
		particle:SetStartAlpha(math.Rand(170, 255))
		particle:SetEndAlpha(0)
		particle:SetStartSize(math.Rand(3, 6))
		particle:SetEndSize(0)
		particle:SetColor(CHARGE_COLOR.r, CHARGE_COLOR.g, CHARGE_COLOR.b)
		particle:SetAirResistance(55)
		particle:SetGravity(vector_origin)
	end
end

local function Advance(ent, entry, now)
	local dt = math.max(now - entry.last, 0)
	entry.last = now

	local target = ent:GetShieldFraction()
	local previous = entry.frac

	if (target < previous) then
		entry.frac = target
	else
		entry.frac = Lerp(math.Clamp(dt * CLIMB_SPEED, 0, 1), previous, target)
	end

	entry.rate = dt > 0 and math.Clamp((entry.frac - previous) / dt, 0, 1) or 0
	entry.pulse = 0.78 + 0.22 * math.sin(now * 7)

	if (entry.emitter and now >= entry.nextEmit) then
		entry.nextEmit = now + EMIT_INTERVAL
		Motes(entry, RingAt(ent, entry.frac))
	end

	if (IsValid(entry.model)) then
		entry.model:SetColor(Color(
			CHARGE_COLOR.r,
			CHARGE_COLOR.g,
			CHARGE_COLOR.b,
			math.Clamp((30 + 95 * entry.frac) * entry.pulse, 0, 255)
		))
	end
end

local wardScratch = {}

local function Draw(ent, entry)
	local pulse = entry.pulse

	if (ix.shader and ix.shader.IsReady()) then
		wardScratch.charge = entry.frac
		wardScratch.intensity = 0.8 + 0.3 * pulse
		wardScratch.flow = 1.2 + math.min(entry.rate * 3, 2)

		if (ix.shader.DrawWard(ent, "shield_charge", wardScratch)) then return end
	end

	local center, radius, height = RingAt(ent, entry.frac)

	render.SetMaterial(GLOW)
	render.DrawSprite(
		ent:WorldSpaceCenter(),
		60 * pulse,
		60 * pulse,
		Color(CHARGE_COLOR.r, CHARGE_COLOR.g, CHARGE_COLOR.b, 40 + 60 * entry.frac)
	)

	ix.shield.DrawRing(
		center - Vector(0, 0, height * 0.055),
		vector_up,
		radius * 0.86,
		radius * 0.2,
		CHARGE_COLOR,
		0.3 * pulse,
		{edge = 2, sheetOuter = 80}
	)

	ix.shield.DrawRing(
		center,
		vector_up,
		radius,
		radius * 0.3,
		CHARGE_COLOR,
		(0.7 + 0.3 * math.min(1, entry.rate * 4)) * pulse,
		{edge = 5, sheetOuter = 190}
	)
end

local lastFrame = -1

hook.Add("PostDrawTranslucentRenderables", "ixShieldCharge", function(bDepth, bSky)
	if (bDepth or bSky or !ix.shield or !ix.fx) then return end

	local now = CurTime()
	local frame = FrameNumber()
	local bAdvance = frame != lastFrame
	lastFrame = frame

	for ent, entry in pairs(ix.shield.charging) do
		if (!IsValid(ent)) then
			ix.shield.EndCharge(ent)
			continue
		end

		if (ix.shield.IsCharging(ent)) then
			entry.idleSince = nil
		else
			entry.idleSince = entry.idleSince or now

			if ((now - entry.idleSince) > IDLE_GRACE) then
				ix.shield.EndCharge(ent)
				continue
			end
		end

		if (bAdvance) then
			Advance(ent, entry, now)
		end

		local dialogues = ix.dialogues
		if (!dialogues or !dialogues.IsCameraEntityHidden or !dialogues:IsCameraEntityHidden(ent)) then
			Draw(ent, entry)
		end
	end
end)

hook.Add("Think", "ixShieldChargeLoop", function()
	local now = CurTime()

	for _, entry in pairs(ix.shield.charging) do
		if (entry.sound and entry.loopAt and now >= entry.loopAt) then
			entry.sound:Stop()
			entry.sound:PlayEx(LOOP_VOLUME, 100)
			entry.loopAt = now + LoopDuration()
		end
	end
end)

timer.Create("ixShieldChargeReconcile", 0.5, 0, function()
	if (!ix.shield or !ix.shield.IsCharging) then return end

	for _, client in ipairs(player.GetAll()) do
		if (ix.shield.IsCharging(client)) then
			ix.shield.BeginCharge(client)
		elseif (ix.shield.charging[client]) then
			ix.shield.EndCharge(client)
		end
	end
end)
