ix.medical = ix.medical or {}

ix.medical.SHOCK_DECAY = 2.8
ix.medical.FLASH_DECAY = 1.7
ix.medical.DIR_DECAY = 1.2

ix.medical.SHOCK_GAIN = 3.2
ix.medical.FLASH_GAIN = 2.6

ix.medical.INJURY_START = 0.5
ix.medical.INJURY_FLOOR = 0.05
ix.medical.INJURY_CURVE = 1.6

ix.medical.EXHAUST_START = 0.4
ix.medical.EXHAUST_FLOOR = 0
ix.medical.EXHAUST_CURVE = 1.4

ix.medical.HEART_MIN = 1.1
ix.medical.HEART_MAX = 2.6
ix.medical.BREATH_RATE = 0.55

ix.medical.MAX_ABERRATION = 1
ix.medical.MAX_BLUR = 1
ix.medical.MAX_DESATURATION = 0.8
ix.medical.MAX_DARKNESS = 0.24
ix.medical.MAX_VIGNETTE = 0.72
ix.medical.MAX_WARMTH = 0.3

ix.medical.BLUR_THRESHOLD = 0.2
ix.medical.DIR_BLEND_MAX = 0.55
ix.medical.FX_EPSILON = 0.004

ix.medical.ABERRATION_GAIN = 0.45
ix.medical.BLUR_ADD = 0.3
ix.medical.BLUR_DRAW = 0.75
ix.medical.BLUR_DELAY = 0.008
ix.medical.TRAUMA_GAIN = 1.4
ix.medical.VIGNETTE_ALPHA = 235
ix.medical.VIGNETTE_DEPTH = 0.22
ix.medical.DIRECTIONAL_ALPHA = 235
ix.medical.DIRECTIONAL_DEPTH = 0.2
ix.medical.IMPACT_WINDOW = 0.05

local MIN_IMPACT = 0.25
local FRONT_BIAS = 0.45

function ix.medical.NewVitalsState()
	return {
		shock = 0,
		flash = 0,
		dirX = 0,
		dirY = 0,
		heartPhase = 0,
		breathPhase = 0,
		injury = 0,
		exhaustion = 0
	}
end

function ix.medical.GetRampLevel(fraction, start, floor, curve)
	if (start <= floor) then
		return 0
	end

	local level = math.Clamp((start - fraction) / (start - floor), 0, 1)

	return level ^ (curve or 1)
end

function ix.medical.GetHeartPulse(phase)
	local t = phase % 1

	if (t < 0.11) then
		return math.sin(t / 0.11 * math.pi)
	end

	if (t >= 0.17 and t < 0.29) then
		return math.sin((t - 0.17) / 0.12 * math.pi) * 0.55
	end

	return 0
end

function ix.medical.AddVitalsShock(state, fraction, dirX, dirY)
	local amount = math.Clamp(fraction or 0, 0, 1)

	if (amount <= 0) then
		return 0
	end

	local shock = math.Clamp(amount * ix.medical.SHOCK_GAIN, MIN_IMPACT, 1)
	local flash = math.Clamp(amount * ix.medical.FLASH_GAIN, MIN_IMPACT, 1)

	state.shock = math.min(state.shock + shock, 1)
	state.flash = math.min(state.flash + flash, 1)

	if (dirX and dirY) then
		local length = math.sqrt(dirX * dirX + dirY * dirY)

		if (length > 0) then
			local blend = math.min(shock, ix.medical.DIR_BLEND_MAX)

			state.dirX = state.dirX * (1 - blend) + (dirX / length) * blend
			state.dirY = state.dirY * (1 - blend) + (dirY / length) * blend
		end
	end

	return shock
end

function ix.medical.AdvanceVitals(state, ctx)
	local dt = math.max(ctx.dt or 0, 0)

	state.shock = math.max(state.shock - ix.medical.SHOCK_DECAY * dt, 0)
	state.flash = math.max(state.flash - ix.medical.FLASH_DECAY * dt, 0)

	local dirFade = math.max(1 - ix.medical.DIR_DECAY * dt, 0)

	state.dirX = state.dirX * dirFade
	state.dirY = state.dirY * dirFade

	local injury, exhaustion = 0, 0

	if (!ctx.bSuppressed) then
		injury = ix.medical.GetRampLevel(ctx.healthFraction or 1,
			ix.medical.INJURY_START, ix.medical.INJURY_FLOOR, ix.medical.INJURY_CURVE)
		exhaustion = ix.medical.GetRampLevel(ctx.staminaFraction or 1,
			ix.medical.EXHAUST_START, ix.medical.EXHAUST_FLOOR, ix.medical.EXHAUST_CURVE)
	end

	state.injury = injury
	state.exhaustion = exhaustion

	local heartRate = ix.medical.HEART_MIN + (ix.medical.HEART_MAX - ix.medical.HEART_MIN) * injury

	state.heartPhase = (state.heartPhase + dt * heartRate) % 1
	state.breathPhase = (state.breathPhase + dt * ix.medical.BREATH_RATE) % 1

	return state
end

function ix.medical.ResolveVitalsFX(state, out, scale)
	out = out or {}
	scale = math.Clamp(scale or 1, 0, 1)

	local shock = state.shock * scale
	local flash = state.flash * scale
	local injury = state.injury * scale
	local exhaustion = state.exhaustion * scale
	local heart = ix.medical.GetHeartPulse(state.heartPhase) * injury
	local breath = (0.5 + 0.5 * math.sin(state.breathPhase * math.pi * 2)) * exhaustion
	local threshold = ix.medical.BLUR_THRESHOLD
	local blur = shock * shock

	out.shock = shock
	out.heart = heart
	out.breath = breath

	out.aberration = math.min(shock ^ 1.2 + heart * 0.06, ix.medical.MAX_ABERRATION)
	out.blur = blur > threshold
		and math.min((blur - threshold) / (1 - threshold), ix.medical.MAX_BLUR) or 0
	out.desaturation = math.min(injury * 0.7 + exhaustion * 0.15, ix.medical.MAX_DESATURATION)
	out.darkness = math.min(injury * 0.22 + breath * 0.05, ix.medical.MAX_DARKNESS)
	out.warmth = math.min(flash * 0.3 + injury * 0.05, ix.medical.MAX_WARMTH)
	out.vignette = math.min(injury * 0.5 + exhaustion * 0.22 * (0.6 + 0.4 * breath)
		+ flash * 0.55 + heart * 0.1, ix.medical.MAX_VIGNETTE)

	local length = math.sqrt(state.dirX * state.dirX + state.dirY * state.dirY)

	out.directional = flash * math.min(length, 1)
	out.dirX = state.dirX
	out.dirY = state.dirY

	return out
end

function ix.medical.IsVitalsFXIdle(fx)
	local epsilon = ix.medical.FX_EPSILON

	return fx.aberration <= epsilon and fx.blur <= epsilon and fx.desaturation <= epsilon
		and fx.darkness <= epsilon and fx.warmth <= epsilon and fx.vignette <= epsilon
		and fx.directional <= epsilon
end

function ix.medical.GetEdgeWeights(dirX, dirY, out)
	out = out or {}

	local length = math.sqrt(dirX * dirX + dirY * dirY)

	if (length <= 0) then
		out.left, out.right, out.top, out.bottom = 0, 0, 0, 0

		return out
	end

	local x, y = dirX / length, dirY / length

	out.right = math.max(x, 0)
	out.left = math.max(-x, 0)
	out.top = math.max(y, 0) * FRONT_BIAS
	out.bottom = math.max(-y, 0)

	return out
end

function ix.medical.GetVitalsBearing(viewYaw, worldX, worldY)
	local length = math.sqrt(worldX * worldX + worldY * worldY)

	if (length <= 0) then
		return nil
	end

	local x, y = worldX / length, worldY / length
	local radians = math.rad(viewYaw)
	local cos, sin = math.cos(radians), math.sin(radians)

	return x * sin - y * cos, x * cos + y * sin
end
