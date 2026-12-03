ix.medical = ix.medical or {}

ix.medical.DOWN_NONE = 0

ix.medical.ANIM_DOWN = 1
ix.medical.ANIM_STANDUP = 2
ix.medical.ANIM_STARTREVIVE = 3
ix.medical.ANIM_SELFREVIVE = 4

ix.medical.ANIM_SEQUENCE = {
	[ix.medical.ANIM_DOWN] = "laststand_down",
	[ix.medical.ANIM_STANDUP] = "laststand_standup",
	[ix.medical.ANIM_STARTREVIVE] = "laststand_startrevive",
	[ix.medical.ANIM_SELFREVIVE] = "laststand_selfrevive"
}

function ix.medical.GetDownConfig()
	local get = ix.config.Get

	return {
		enabled = get("DownEnabled", true),
		time = get("DownTime", 45),
		gibFraction = get("DownGibFraction", 75),
		speed = get("DownCrawlSpeed", 28),
		reviveTime = get("DownReviveTime", 6),
		reviveRange = get("DownReviveRange", 96),
		reviveHealth = get("DownReviveHealth", 25),
		selfReviveTime = get("DownSelfReviveTime", 4),
		allowWeapons = get("DownAllowWeapons", false)
	}
end

function ix.medical.IsLethalBlow(damage, maxHealth, cfg)
	if (maxHealth <= 0) then
		return true
	end

	return damage >= maxHealth * cfg.gibFraction / 100
end

function ix.medical.IsInReviveRange(distanceSqr, cfg)
	local range = cfg.reviveRange

	return distanceSqr <= range * range
end

function ix.medical.GetDownFraction(deadline, now, cfg)
	if (deadline <= ix.medical.DOWN_NONE or cfg.time <= 0) then
		return 0
	end

	return math.Clamp((deadline - now) / cfg.time, 0, 1)
end

ix.medical.REVIVE_DECAY = 2

function ix.medical.AdvanceRevive(progress, delta, bHolding, duration)
	if (duration <= 0) then
		return 1
	end

	if (bHolding) then
		return math.Clamp(progress + delta / duration, 0, 1)
	end

	return math.Clamp(progress - delta * ix.medical.REVIVE_DECAY / duration, 0, 1)
end
