ENT.tacticScores = {
	REFLEX = 1000,
	POINTBLANK = 900,
	LUNGE = 400,
	CRITICAL = 90,
	URGENT = 70,
	HIGH = 55,
	MODERATE = 40,
	LOW = 30,
	BASELINE = 20,
	STEP = 3
}

ENT.whiffTacticScale = {
	engage = 1.4,
	flank = 1.3,
	push = 1.25,
	takeCover = 1.2,
	ambush = 0.6,
	suppress = 0.5,
	sniperPost = 0.5
}

local S = ENT.tacticScores

local BONUS_PUNISH = 30
local BONUS_STALE = 25
local BONUS_CLOSE = 25
local CAUTION_RELOADING = 0.5

local HEALTH_HURT = 0.35
local HEALTH_CRITICAL = 0.2
local HEALTH_CONFIDENT = 0.5
local HEALTH_RUSH = 0.4

local RANGE_POINTBLANK = 200
local RANGE_BAIT_MIN = 250
local RANGE_BAIT_MAX = 900
local RANGE_ADVANCE_MIN = 150
local RANGE_PUSH_MAX = 700
local RANGE_PUNISH_MAX = 900
local RANGE_AMBUSH_MIN = 1200

ENT.combatTactics = {
	evade = {
		score = function(bot, enemy, ctx) return ctx.danger and S.REFLEX or 0 end,
		run = function(bot, enemy)
			bot:ReleaseRole()

			return bot:DoEvade(enemy)
		end
	},
	takeCover = {
		score = function(bot, enemy, ctx)
			local s = 0

			if (ctx.allyJustDied) then
				s = S.MODERATE
			end

			if (ctx.enemyIntense) then
				s = math.max(s, S.MODERATE)
			end

			if (ctx.health < HEALTH_HURT) then
				s = math.max(s, S.HIGH)
			end

			if (ctx.range < RANGE_POINTBLANK) then
				s = math.max(s, S.HIGH)
			end

			if (ctx.underFire and !ctx.los) then
				s = math.max(s, S.HIGH)
			end

			if (ctx.flanked) then
				s = math.max(s, S.HIGH)
			end

			return s * (ctx.enemyReloading and CAUTION_RELOADING or 1)
		end,
		run = function(bot, enemy)
			bot:ReleaseRole()

			if (bot:HealthFraction() < HEALTH_HURT) then
				bot:CallForHelp(enemy)
			end

			return bot:DoTakeCover(enemy)
		end
	},
	coverRetreat = {
		score = function(bot, enemy, ctx)
			if (!ctx.rescueAlly or ctx.health < HEALTH_CONFIDENT) then return 0 end
			if (!bot:CanClaimRole("rescue", bot.rescueMaxHelpers, bot.commsRange)) then return 0 end

			return S.CRITICAL - S.STEP
		end,
		run = function(bot, enemy)
			bot:ClaimRole("rescue", bot.rescueMaxHelpers, bot.commsRange, bot.rescueTime)

			local action = bot.nbAction
			local result = bot:DoCoverRetreat(enemy)
			bot:ReleaseRole(action)

			return result
		end
	},
	retreat = {
		score = function(bot, enemy, ctx)
			if (ctx.beingRescued) then return S.CRITICAL end
			if (ctx.health >= HEALTH_HURT) then return 0 end
			if (ctx.health >= HEALTH_CRITICAL and ctx.squadSize > 1) then return 0 end

			return S.URGENT * (ctx.enemyReloading and CAUTION_RELOADING or 1)
		end,
		run = function(bot, enemy)
			bot:ReleaseRole()

			return bot:DoRetreat(enemy)
		end
	},
	fakeRetreat = {
		score = function(bot, enemy, ctx)
			return (ctx.baitReady and ctx.underFire and ctx.los and !ctx.flanked
				and ctx.health > HEALTH_CONFIDENT and ctx.squadSize > 1
				and ctx.range > RANGE_BAIT_MIN and ctx.range < RANGE_BAIT_MAX
				and bot:CanClaimRole("bait", 1, bot.commsRange)) and S.MODERATE or 0
		end,
		run = function(bot, enemy)
			bot:ClaimRole("bait", 1, bot.commsRange, 20)

			return bot:DoFakeRetreat(enemy)
		end
	},
	coverAlly = {
		score = function(bot, enemy, ctx)
			return (ctx.health > 0.6 and ctx.woundedAlly and ctx.wantsCoverAlly
				and bot:CanClaimRole("cover", 1, bot.commsRange)) and S.URGENT or 0
		end,
		run = function(bot, enemy)
			bot:ClaimRole("cover", 1, bot.commsRange, 4)

			return bot:DoCoverAlly(enemy)
		end
	},
	flank = {
		score = function(bot, enemy, ctx)
			return (ctx.range > RANGE_ADVANCE_MIN and ctx.wantsAdvance
				and bot:CanClaimRole("advance", ctx.maxAdvancers, bot.commsRange)) and S.MODERATE or 0
		end,
		run = function(bot, enemy)
			bot:ClaimRole("advance", bot:GetMaxAdvancers(), bot.commsRange, 4)

			return bot:DoFlank(enemy)
		end
	},
	push = {
		score = function(bot, enemy, ctx)
			if (ctx.enemyReloading and ctx.range < RANGE_PUNISH_MAX and ctx.health > HEALTH_RUSH) then
				return S.CRITICAL
			end

			return (ctx.range > RANGE_ADVANCE_MIN and ctx.range < RANGE_PUSH_MAX and ctx.wantsAdvance
				and bot:CanClaimRole("advance", ctx.maxAdvancers, bot.commsRange))
				and S.MODERATE - S.STEP or 0
		end,
		run = function(bot, enemy)
			bot:ClaimRole("advance", bot:GetMaxAdvancers(), bot.commsRange, 4)

			return bot:DoPush(enemy)
		end
	},
	suppress = {
		score = function(bot, enemy, ctx)
			if (ctx.beyondReach) then return 0 end
			if (!ctx.los and !ctx.recentContact) then return 0 end
			if (ctx.allyAdvancing) then return S.LOW + S.STEP end
			if (ctx.farOut) then return S.BASELINE - S.STEP * 2 end

			return ctx.enemyIntense and S.BASELINE - S.STEP or S.LOW
		end,
		run = function(bot, enemy)
			bot:ReleaseRole()

			return bot:DoSuppress(enemy)
		end
	},
	ambush = {
		score = function(bot, enemy, ctx)
			return (!ctx.los and ctx.range > RANGE_AMBUSH_MIN and !ctx.staleContact) and S.LOW or 0
		end,
		run = function(bot, enemy)
			bot:ReleaseRole()

			return bot:DoAmbush(enemy)
		end
	},
	engage = {
		score = function(bot, enemy, ctx)
			return S.BASELINE
				+ (ctx.enemyReloading and ctx.health > HEALTH_RUSH and BONUS_PUNISH or 0)
				+ (ctx.staleContact and BONUS_STALE or 0)
				+ (ctx.farOut and ctx.los and BONUS_CLOSE or 0)
		end,
		run = function(bot, enemy)
			bot:ReleaseRole()

			return bot:DoEngage(enemy)
		end
	}
}
