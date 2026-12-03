ix.medical = ix.medical or {}

ix.medical.HEALING_PRECISION = 5

ix.medical.TIMER_DELAY = ix.medical.TIMER_DELAY or 5

ix.medical.NO_BLEEDOUT = -1

local function Round(value)
	return math.Round(value, ix.medical.HEALING_PRECISION)
end

local function Truncate(value)
	return value >= 0 and math.floor(value) or math.ceil(value)
end

function ix.medical.NewHealingData()
	return {
		bandage = 0,
		disinfectant = 0,
		painkillers = 0,
		painkillersDuration = 0,
		healingAmount = 0,
		fakeHealth = 0
	}
end

function ix.medical.IsHealingActive(healing)
	if (!healing or !healing.bandage) then
		return false
	end

	return healing.bandage > 0 or healing.disinfectant > 0 or healing.painkillers > 0
		or healing.fakeHealth > 0 or healing.healingAmount != 0
end

function ix.medical.GetConfig()
	local get = ix.config.Get

	return {
		regenTime = get("HealthRegenTime", 6),
		regenRate = get("HealingRegenRate", 5),
		boostFactor = get("HealingRegenBoostFactor", 2),
		painkillerRate = get("HealingPainkillerRate", 30),
		painkillerDuration = get("HealingPainkillerDuration", 15),
		painkillerDecay = get("HealingPainkillerDecayRate", 10)
	}
end

function ix.medical.GetPassiveHealing(ticks, maxHealth, bDisinfected, cfg)
	if (cfg.regenTime <= 0) then
		return 0
	end

	local factor = bDisinfected and cfg.boostFactor * 5 or 1

	return ticks * factor * maxHealth / (cfg.regenTime * 3600)
end

function ix.medical.AdvanceHealing(healing, ctx)
	local cfg = ctx.cfg
	local ticks = ctx.ticks
	local health, maxHealth = ctx.health, ctx.maxHealth
	local bMaxHealth = health >= maxHealth
	local events = {}

	if (healing.bandage > 0) then
		local amount = ticks * cfg.regenRate / 60

		if (healing.disinfectant > 0) then
			amount = amount * cfg.boostFactor
			healing.disinfectant = math.max(healing.disinfectant - ticks, 0)
		end

		if (healing.bandage > amount) then
			healing.healingAmount = Round(healing.healingAmount + amount)
			healing.bandage = Round(healing.bandage - amount)
		else
			healing.healingAmount = Round(healing.healingAmount + healing.bandage)
			healing.bandage = 0
		end
	elseif (healing.disinfectant > 0) then
		healing.disinfectant = math.max(healing.disinfectant - ticks * 2, 0)
	end

	if (healing.painkillers > 0) then
		local fake = ticks * cfg.painkillerRate / 60
		local spend = math.min(fake, healing.painkillers)

		if (!bMaxHealth) then
			healing.fakeHealth = Round(healing.fakeHealth + spend)
			healing.healingAmount = Round(healing.healingAmount + spend)
		end

		healing.painkillers = Round(healing.painkillers - spend)
	end

	if (healing.painkillersDuration > 0) then
		healing.painkillersDuration = math.max(healing.painkillersDuration - ticks, 0)
	end

	if (bMaxHealth) then
		if (healing.fakeHealth > 0 and healing.healingAmount > 0) then
			local settled = math.min(healing.fakeHealth, healing.healingAmount)

			healing.fakeHealth = healing.fakeHealth - settled
			healing.healingAmount = healing.healingAmount - settled
		end

		if (healing.fakeHealth - healing.healingAmount < 1) then
			events[#events + 1] = "fullyHealed"

			return 0, events
		end
	end

	if (healing.painkillersDuration == 0 and healing.fakeHealth > 0) then
		local decay = math.min(ticks * cfg.painkillerDecay / 60, healing.fakeHealth)

		healing.healingAmount = Round(healing.healingAmount - decay)
		healing.fakeHealth = Round(healing.fakeHealth - decay)
	end

	local delta = 0

	if ((!bMaxHealth and healing.healingAmount >= 1) or healing.healingAmount <= -1) then
		delta = math.min(Truncate(healing.healingAmount), maxHealth - health)
		healing.healingAmount = healing.healingAmount - delta
	end

	if (health + delta <= 0) then
		events[#events + 1] = "noHealth"
	elseif (healing.fakeHealth - (health + delta) > maxHealth * 1.1) then
		events[#events + 1] = "overdose"
	end

	return delta, events
end

function ix.medical.GetInjuredKey(bAlive, health, maxHealth, healing, bleedout)
	if (!bAlive) then
		return "injDead", 0
	end

	local fake = healing and healing.fakeHealth or 0
	local bandage = healing and healing.bandage or 0
	local disinfectant = healing and healing.disinfectant or 0
	local fraction = math.Clamp((health - fake) / maxHealth, 0, 1)

	if (bleedout > 0) then
		return "bleedingOut", fraction - 0.1
	end

	if (bandage > 0) then
		if (bandage + (health - fake) >= maxHealth) then
			return disinfectant > 0 and "allBandagedDis" or "allBandaged",
				fraction + (disinfectant > 0 and 0.3 or 0.2)
		end

		return disinfectant > 0 and "someBandagedDis" or "someBandaged",
			fraction + (disinfectant > 0 and 0.1 or 0)
	end

	if (fraction < 0.2) then
		return "injNearDeath", fraction
	elseif (fraction < 0.4) then
		return "injCrit", fraction
	elseif (fraction < 0.6) then
		return "injMaj", fraction
	elseif (fraction < 0.8) then
		return "injLittle", fraction
	end

	return nil, fraction
end

function ix.medical.GetInjuredColor(fraction)
	return Color(
		math.Clamp(255 * 2 * (1 - fraction), 0, 255),
		math.Clamp(255 * 2 * fraction, 0, 255),
		0
	)
end

function ix.medical.GetWakeupHealth(maxHealth)
	return math.ceil(maxHealth * ix.config.Get("WakeupTreshold", 33) / 100)
end
