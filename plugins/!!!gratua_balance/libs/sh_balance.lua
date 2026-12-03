ix.balance = ix.balance or {}

ix.balance.MINUTE_RING = 180
ix.balance.HOUR_RING = 336
ix.balance.WINDOW = 60
ix.balance.SPARK_POINTS = 30
ix.balance.TREND_POINTS = 20
ix.balance.RESERVOIR = 64
ix.balance.WINDOW_DECAY = 0.98
ix.balance.PRUNE_FLOOR = 0.5
ix.balance.MAX_WEAPON_KEYS = 64
ix.balance.MAX_BOT_KEYS = 32
ix.balance.MAX_VENDOR_ITEM_KEYS = 128
ix.balance.MAX_EVENTS = 60
ix.balance.MAX_TABLE_ROWS = 24
ix.balance.MAX_LINT_ROWS = 24
ix.balance.MAX_STACK_WALK = 12
ix.balance.TOP_ROWS = 8

ix.balance.Z95 = 1.96
ix.balance.MAD_SCALE = 0.6745
ix.balance.LIST_WEIGHT = 0.5
ix.balance.MIN_ROLLUP_WEIGHT = 2
ix.balance.ROLLUP_POWER = -1
ix.balance.SCORE_FLOOR = 10
ix.balance.CONFIDENCE_FULL = 2
ix.balance.MIN_CONFIDENCE_WEIGHT = 0.25
ix.balance.BAND_HYSTERESIS = 0.08
ix.balance.TREND_DEADZONE = 0.05
ix.balance.TREND_STRONG = 0.25
ix.balance.HISTOGRAM_BINS = 12
ix.balance.LORENZ_POINTS = 21
ix.balance.STACK_POINTS = 24
ix.balance.HEAT_HOURS = 168

ix.balance.MAX_STEP_FRACTION = 0.25
ix.balance.BAND_TARGET_INSET = 0.1
ix.balance.MIN_ELASTICITY = 0.05
ix.balance.OUTLIER_Z = 2
ix.balance.OUTLIER_MIN_N = 30
ix.balance.MAX_ADVICE = 8
ix.balance.ADVICE_PER_INDICATOR = 2
ix.balance.DEFAULT_DECIMALS = 2
ix.balance.MULT_DEFAULT = 1

ix.balance.MIN_EVENTS = 10
ix.balance.MIN_CHARS = 4
ix.balance.MIN_PRICES = 3
ix.balance.MIN_HITS = 20
ix.balance.MIN_HEAD_HITS = 30
ix.balance.MIN_PLAYER_MINUTES = 30
ix.balance.MIN_BOT_MINUTES = 30
ix.balance.MIN_DOWNS = 5
ix.balance.MIN_DEATHS = 5
ix.balance.MIN_KILLS = 10
ix.balance.MIN_WEAPONS = 3
ix.balance.MIN_CREWS = 2
ix.balance.MIN_XP_BUCKETS = 2
ix.balance.MIN_POPULATION = 1
ix.balance.DEAD_CREDIT_MINUTES = 1440
ix.balance.WEAPON_ROW_MIN_HITS = 30

ix.balance.BEAT_INTERVAL = 15
ix.balance.SWEEP_INTERVAL = 600
ix.balance.FIRST_SWEEP_DELAY = 30
ix.balance.REFRESH_COOLDOWN = 0.5
ix.balance.APPLY_COOLDOWN = 0.2
ix.balance.PROJECT_COOLDOWN = 0.25
ix.balance.HITGROUP_FRESH_WINDOW = 0.15
ix.balance.ENGAGEMENT_GAP = 20
ix.balance.TEMPLATE_DAMAGE = 15
ix.balance.TEMPLATE_RPM = 90
ix.balance.GC_WEAPON_PREFIX = "gc_"
ix.balance.MAX_ITEM_ROWS = 24
ix.balance.HISTORY_TABLE = "ix_balance_history"

ix.balance.VIEW_PRIVILEGE = "Helix - View Balance"
ix.balance.MANAGE_PRIVILEGE = "Helix - Manage Balance"

ix.balance.HELIX_PATH = "gamemodes/helix/"
ix.balance.HELIX_COMMANDS = "core/sh_commands.lua"
ix.balance.OWN_FOLDER = "gratua_balance"

ix.balance.DOMAINS = {"economy", "combat", "progression"}
ix.balance.SOURCES = {
	"vendor",
	"quest",
	"dialogue",
	"creation",
	"admin",
	"crew",
	"command",
	"helix",
	"other"
}
ix.balance.SOURCE_FOLDERS = {
	gratua_vendor = "vendor",
	gratua_quests = "quest",
	gratua_dialogues = "dialogue",
	gratua_pcs = "creation",
	gratua_storyadmin = "admin",
	gratua_crew = "crew"
}

ix.balance.TUNER_KINDS = {number = true, bool = true}
ix.balance.TUNER_DOMAINS = {
	economy = true,
	combat = true,
	progression = true,
	ops = true
}
ix.balance.PENDING_KINDS = {"firstHit", "preHP", "downedBy", "downedByKey", "downed"}
ix.balance.RESERVOIRS = {
	"killTimeBots",
	"killTimePlayers",
	"hitDamagePlayers",
	"hitDamageBots",
	"partySize",
	"vendorPrices"
}
ix.balance.DEPOT_FIELDS = {
	rawMaterials = "depotRaw",
	materials = "depotMat",
	hqMaterials = "depotHQ"
}

ix.balance.HOOK_PRIORITY = {
	CalculatePlayerDamage = 2001,
	EntityTakeDamage = 2001,
	HandlePlayerDeath = 2000
}

ix.balance.BANDS = {
	ecoFaucetSinkRatio = {0.8, 1.3},
	ecoVelocity = {0.02, 0.3},
	ecoGini = {0.2, 0.6},
	ecoAffordability = {0.05, 0.5},
	ecoHoursToAfford = {0.25, 3},
	ecoNegativeBalances = {0, 0},
	crewDepotFill = {0.2, 0.9},
	crewDecayShare = {0, 0.3},
	cmbAbsorbShare = {0.3, 0.7},
	cmbBotAbsorbShare = {0.2, 0.6},
	cmbPlayerDeathsHr = {0.3, 2},
	cmbPlayerDownsHr = {0.5, 4},
	cmbDownToDeath = {0.2, 0.6},
	cmbReviveRate = {0.4, 0.8},
	cmbBotKillsHr = {3, 30},
	cmbKD = {3, 15},
	cmbKillTimeBots = {2, 8},
	cmbKillTimePlayers = {3, 12},
	cmbHeadshotShare = {0.1, 0.4},
	cmbSustain = {0.3, 1},
	cmbBotLethality = {0.05, 0.5},
	prgTimeToNextLevel = {1, 8},
	prgLevelSpread = {0, 10},
	EMPTY = {0, 0}
}

ix.balance.HEADLINE_INDICATORS = {
"ecoFaucetSinkRatio",
	"ecoSupplyOnline",
	"ecoHoursToAfford",
"cmbPlayerDeathsHr",
	"cmbKillTimeBots",
	"cmbSustain",
"prgTimeToNextLevel",
	"cmbBotLethality",
	"ecoGini"
}

ix.balance.SOURCE_FIELDS = {}
ix.balance.FIELDS = {"t", "moneyIn", "moneyOut", "moneyEvents"}

for _, source in ipairs(ix.balance.SOURCES) do
	local capital = source:sub(1, 1):upper()..source:sub(2)
	local faucet, sink = "faucet"..capital, "sink"..capital

	ix.balance.FIELDS[#ix.balance.FIELDS + 1] = faucet
	ix.balance.FIELDS[#ix.balance.FIELDS + 1] = sink
	ix.balance.SOURCE_FIELDS[source] = {faucet = faucet, sink = sink}
end

for _, field in ipairs({
"vendorBuys",
	"vendorSells",
	"questRewards",
	"depotRaw",
	"depotMat",
	"depotHQ",
	"depotCredits",
"depotDecayLost",
	"recipesCrafted",
	"minigameWins",
"dmgInPlayers",
	"fleshPlayers",
	"lethalHits",
	"dmgInBots",
	"fleshBots",
	"botArmourAbsorbed",
"botArmourBreaks",
	"weakpointHits",
	"hitsOnPlayers",
	"hitsOnBots",
	"headHitsPlayers",
	"headHitsBots",
"meleeHits",
	"playerDowns",
	"playerRevives",
	"playerBleedouts",
	"playerDeaths",
	"downDeaths",
"botKills",
	"npcKills",
	"botCausedDowns",
	"botCausedDeaths",
	"healingHP",
"crewXPGained",
	"crewLevelUps",
	"questsCompleted",
"playersOnline",
	"botsAlive",
	"supplyOnline",
	"supplyTotal",
"hookCalls",
	"hookSeconds",
	"snapshotBytes"
}) do
	ix.balance.FIELDS[#ix.balance.FIELDS + 1] = field
end

ix.balance.FIELD_INDEX = {}

for index, field in ipairs(ix.balance.FIELDS) do
	ix.balance.FIELD_INDEX[field] = index
end

ix.balance.HEADLINE = {
"moneyIn",
	"moneyOut",
	"moneyEvents",
	"vendorBuys",
	"vendorSells",
	"questRewards",
"dmgInPlayers",
	"fleshPlayers",
	"dmgInBots",
	"fleshBots",
	"hitsOnPlayers",
	"hitsOnBots",
"playerDowns",
	"playerRevives",
	"playerDeaths",
	"downDeaths",
	"botKills",
	"botCausedDowns",
"botCausedDeaths",
	"healingHP",
	"crewXPGained",
	"crewLevelUps",
	"questsCompleted",
"playersOnline",
	"botsAlive",
	"hookSeconds"
}

ix.balance.HEADLINE_LAST = {"supplyOnline", "supplyTotal"}

local MULT_MIN, MULT_MAX = 0.1, 5

local function PartySplitFactor(current, candidate, context)
	local party = math.max(1, tonumber(context.meanParty) or 1)

	if (candidate == true and current != true) then
		return 1 / party
	elseif (candidate != true and current == true) then
		return party
	end

	return 1
end

ix.balance.NEW_TUNERS = {
	{
id = "economyStartMoney",
		config = "defaultMoney",
		domain = "economy",
		group = "money",
kind = "number",
		default = 0,
		min = 0,
		max = 100000,
		decimals = 0,
		step = 50,
		format = "money",
		moves = {
			ecoSupplyOnline = {dir = 1, elasticity = 1},
			ecoGini = {dir = -1, elasticity = 0.5}
		}
	},
	{
id = "economyPrice",
		config = "economyPrice",
		domain = "economy",
		group = "money",
kind = "number",
		default = 1,
		min = MULT_MIN,
		max = MULT_MAX,
		decimals = 2,
		step = 0.05,
		format = "mult",
		moves = {
			ecoHoursToAfford = {dir = 1, elasticity = 1},
			ecoAffordability = {dir = 1, elasticity = 1},
			ecoFaucetSinkRatio = {dir = -1, elasticity = 1},
			ecoVelocity = {dir = 1, elasticity = 0.5}
		},
		flows = {sinkVendor = 1}
	},
	{
id = "economySell",
		config = "economySell",
		domain = "economy",
		group = "money",
kind = "number",
		default = 1,
		min = 0,
		max = 3,
		decimals = 2,
		step = 0.05,
		format = "mult",
		moves = {
			ecoFaucetSinkRatio = {dir = 1, elasticity = 1},
			ecoIncomePerPlayerHour = {dir = 1, elasticity = 0.7},
			ecoHoursToAfford = {dir = -1, elasticity = 0.7}
		},
		flows = {faucetVendor = 1}
	},
	{
id = "economyQuestMoney",
		config = "economyQuestMoney",
		domain = "economy",
		group = "money",
kind = "number",
		default = 1,
		min = 0,
		max = MULT_MAX,
		decimals = 2,
		step = 0.05,
		format = "mult",
		moves = {
			ecoFaucetSinkRatio = {dir = 1, elasticity = 1},
			ecoIncomePerPlayerHour = {dir = 1, elasticity = 1},
			ecoHoursToAfford = {dir = -1, elasticity = 1}
		},
		flows = {faucetQuest = 1}
	},
	{
id = "economyQuestSplitParty",
		config = "economyQuestSplitParty",
		domain = "economy",
		group = "money",
kind = "bool",
		default = false,
		moves = {ecoFaucetSinkRatio = {dir = -1, elasticity = 1}},
		flows = {faucetQuest = PartySplitFactor}
	},
	{
id = "economyDialogueMoney",
		config = "economyDialogueMoney",
		domain = "economy",
		group = "money",
kind = "number",
		default = 1,
		min = 0,
		max = MULT_MAX,
		decimals = 2,
		step = 0.05,
		format = "mult",
		moves = {ecoFaucetSinkRatio = {dir = 1, elasticity = 0.5}},
		flows = {faucetDialogue = 1}
	},
	{
id = "combatPlayerDamageTaken",
		config = "combatPlayerDamageTaken",
		domain = "combat",
		group = "damage",
kind = "number",
		default = 1,
		min = MULT_MIN,
		max = MULT_MAX,
		decimals = 2,
		step = 0.05,
		format = "mult",
		moves = {
			cmbPlayerDeathsHr = {dir = 1, elasticity = 1.5},
			cmbPlayerDownsHr = {dir = 1, elasticity = 1.3},
			cmbKillTimePlayers = {dir = -1, elasticity = 1},
			cmbKD = {dir = -1, elasticity = 1},
			cmbDmgToPlayersHr = {dir = 1, elasticity = 1}
		}
	},
	{
id = "combatBotDamage",
		config = "combatBotDamage",
		domain = "combat",
		group = "damage",
kind = "number",
		default = 1,
		min = MULT_MIN,
		max = MULT_MAX,
		decimals = 2,
		step = 0.05,
		format = "mult",
		moves = {
			cmbBotLethality = {dir = 1, elasticity = 1.5},
			cmbPlayerDownsHr = {dir = 1, elasticity = 1.3},
			cmbPlayerDeathsHr = {dir = 1, elasticity = 1.2},
			cmbKillTimePlayers = {dir = -1, elasticity = 1}
		}
	},
	{
id = "combatDamageToBots",
		config = "combatDamageToBots",
		domain = "combat",
		group = "damage",
kind = "number",
		default = 1,
		min = MULT_MIN,
		max = MULT_MAX,
		decimals = 2,
		step = 0.05,
		format = "mult",
		moves = {
			cmbKillTimeBots = {dir = -1, elasticity = 1},
			cmbBotKillsHr = {dir = 1, elasticity = 1},
			cmbBotAbsorbShare = {dir = -1, elasticity = 0.3},
			cmbDmgToBotsHr = {dir = 1, elasticity = 1}
		}
	},
	{
id = "combatBotHealth",
		config = "combatBotHealth",
		domain = "combat",
		group = "bots",
kind = "number",
		default = 1,
		min = MULT_MIN,
		max = MULT_MAX,
		decimals = 2,
		step = 0.05,
		format = "mult",
		moves = {
			cmbKillTimeBots = {dir = 1, elasticity = 1},
			cmbKD = {dir = -1, elasticity = 1},
			cmbBotKillsHr = {dir = -1, elasticity = 0.8}
		}
	},
	{
id = "combatHealing",
		config = "combatHealing",
		domain = "combat",
		group = "medical",
kind = "number",
		default = 1,
		min = 0,
		max = MULT_MAX,
		decimals = 2,
		step = 0.05,
		format = "mult",
		moves = {
			cmbSustain = {dir = 1, elasticity = 1},
			cmbDownToDeath = {dir = -1, elasticity = 0.7}
		}
	},
	{
id = "progressionCrewXP",
		config = "progressionCrewXP",
		domain = "progression",
		group = "xp",
kind = "number",
		default = 1,
		min = MULT_MIN,
		max = MULT_MAX,
		decimals = 2,
		step = 0.05,
		format = "mult",
		moves = {
			prgTimeToNextLevel = {dir = -1, elasticity = 1},
			prgCrewXPHr = {dir = 1, elasticity = 1}
		}
	},
	{
id = "balanceProfile",
		config = "balanceProfile",
		domain = "ops",
		group = "ops",
kind = "bool",
		default = false
	},
	{
id = "balanceHistoryDays",
		config = "balanceHistoryDays",
		domain = "ops",
		group = "ops",
kind = "number",
		default = 14,
		min = 0,
		max = 60,
		decimals = 0,
		step = 1
	}
}

ix.balance.ADOPTED_TUNERS = {
	{
		id = "crewResourceDropMult",
		config = "crewResourceDropMult",
		domain = "economy",
		group = "crew",
		format = "mult",
		moves = {crewDepotFill = {dir = 1, elasticity = 1}}
	},
	{
		id = "crewDecayRate",
		config = "crewDecayRate",
		domain = "economy",
		group = "crew",
		moves = {crewDecayShare = {dir = 1, elasticity = 1}}
	},
	{
		id = "crewDecayInterval",
		config = "crewDecayInterval",
		domain = "economy",
		group = "crew",
		format = "duration",
		moves = {crewDecayShare = {dir = -1, elasticity = 1}}
	},
	{
		id = "crewDefaultResourceQuota",
		config = "crewDefaultResourceQuota",
		domain = "economy",
		group = "crew"
	},
	{
		id = "crewResourceQuotaInterval",
		config = "crewResourceQuotaInterval",
		domain = "economy",
		group = "crew",
		format = "duration"
	},
	{
		id = "crewBaseRawMaterialCapacity",
		config = "crewBaseRawMaterialCapacity",
		domain = "economy",
		group = "crew",
		moves = {crewDepotFill = {dir = -1, elasticity = 1}}
	},
	{
		id = "crewRMPerLevel",
		config = "crewRMPerLevel",
		domain = "economy",
		group = "crew"
	},
	{
		id = "crewBaseMaterialCapacity",
		config = "crewBaseMaterialCapacity",
		domain = "economy",
		group = "crew",
		moves = {crewDepotFill = {dir = -1, elasticity = 1}}
	},
	{
		id = "crewMPerLevel",
		config = "crewMPerLevel",
		domain = "economy",
		group = "crew"
	},
	{
		id = "crewBaseHQMaterialCapacity",
		config = "crewBaseHQMaterialCapacity",
		domain = "economy",
		group = "crew",
		moves = {crewDepotFill = {dir = -1, elasticity = 1}}
	},
	{
		id = "crewHQMPerLevel",
		config = "crewHQMPerLevel",
		domain = "economy",
		group = "crew"
	},
	{
		id = "crewItemCapacity",
		config = "crewItemCapacity",
		domain = "economy",
		group = "crew"
	},
	{
		id = "vendorUseRange",
		config = "vendorUseRange",
		domain = "economy",
		group = "vendor"
	},
	{
		id = "vendorSpawnInterval",
		config = "vendorSpawnInterval",
		domain = "economy",
		group = "vendor",
		format = "duration"
	},

	{
		id = "HealingRegenRate",
		config = "HealingRegenRate",
		domain = "combat",
		group = "medical",
		moves = {cmbSustain = {dir = 1, elasticity = 1}}
	},
	{
		id = "HealingRegenBoostFactor",
		config = "HealingRegenBoostFactor",
		domain = "combat",
		group = "medical",
		moves = {cmbSustain = {dir = 1, elasticity = 0.5}}
	},
	{
		id = "HealingPainkillerRate",
		config = "HealingPainkillerRate",
		domain = "combat",
		group = "medical"
	},
	{
		id = "HealingPainkillerDuration",
		config = "HealingPainkillerDuration",
		domain = "combat",
		group = "medical"
	},
	{
		id = "HealingPainkillerDecayRate",
		config = "HealingPainkillerDecayRate",
		domain = "combat",
		group = "medical"
	},
	{
		id = "HealthRegenTime",
		config = "HealthRegenTime",
		domain = "combat",
		group = "medical",
		moves = {cmbSustain = {dir = -1, elasticity = 0.5}}
	},
	{
		id = "BleedoutTime",
		config = "BleedoutTime",
		domain = "combat",
		group = "medical",
		moves = {cmbDownToDeath = {dir = -1, elasticity = 0.5}}
	},
	{
		id = "WakeupTreshold",
		config = "WakeupTreshold",
		domain = "combat",
		group = "medical"
	},
	{
		id = "DownEnabled",
		config = "DownEnabled",
		domain = "combat",
		group = "medical"
	},
	{
		id = "DownTime",
		config = "DownTime",
		domain = "combat",
		group = "medical",
		format = "duration",
		moves = {
			cmbReviveRate = {dir = 1, elasticity = 0.7},
			cmbDownToDeath = {dir = -1, elasticity = 0.7}
		}
	},
	{
		id = "DownGibFraction",
		config = "DownGibFraction",
		domain = "combat",
		group = "medical",
		moves = {
			cmbPlayerDeathsHr = {dir = -1, elasticity = 1},
			cmbDownToDeath = {dir = -1, elasticity = 1}
		}
	},
	{
		id = "DownReviveTime",
		config = "DownReviveTime",
		domain = "combat",
		group = "medical",
		format = "duration",
		moves = {cmbReviveRate = {dir = -1, elasticity = 0.7}}
	},
	{
		id = "DownReviveRange",
		config = "DownReviveRange",
		domain = "combat",
		group = "medical"
	},
	{
		id = "DownReviveHealth",
		config = "DownReviveHealth",
		domain = "combat",
		group = "medical",
		moves = {cmbDownToDeath = {dir = -1, elasticity = 0.5}}
	},
	{
		id = "DownSelfReviveTime",
		config = "DownSelfReviveTime",
		domain = "combat",
		group = "medical",
		format = "duration"
	},

	{
		id = "shieldMax",
		config = "shieldMax",
		domain = "combat",
		group = "shield",
		moves = {
			cmbAbsorbShare = {dir = 1, elasticity = 1},
			cmbSustain = {dir = 1, elasticity = 0.3}
		}
	},
	{
		id = "shieldRegen",
		config = "shieldRegen",
		domain = "combat",
		group = "shield",
		moves = {cmbAbsorbShare = {dir = 1, elasticity = 0.5}}
	},
	{
		id = "shieldRegenDelay",
		config = "shieldRegenDelay",
		domain = "combat",
		group = "shield",
		format = "duration",
		moves = {cmbAbsorbShare = {dir = -1, elasticity = 0.3}}
	},

	{
		id = "staminaMax",
		config = "staminaMax",
		domain = "combat",
		group = "stamina"
	},
	{
		id = "staminaRegen",
		config = "staminaRegen",
		domain = "combat",
		group = "stamina"
	},
	{
		id = "staminaRegenDelay",
		config = "staminaRegenDelay",
		domain = "combat",
		group = "stamina",
		format = "duration"
	},

	{
		id = "nbProficiency",
		config = "nbProficiency",
		domain = "combat",
		group = "bots",
		moves = {
			cmbBotLethality = {dir = 1, elasticity = 1.5},
			cmbPlayerDownsHr = {dir = 1, elasticity = 1}
		}
	},
	{
		id = "nbMaxBots",
		config = "nbMaxBots",
		domain = "combat",
		group = "bots",
		moves = {cmbBotKillsHr = {dir = 1, elasticity = 1}}
	},
	{
		id = "nbMaxSpawnPerTick",
		config = "nbMaxSpawnPerTick",
		domain = "combat",
		group = "bots"
	},

	{
		id = "crewXPBase",
		config = "crewXPBase",
		domain = "progression",
		group = "xp",
		moves = {prgTimeToNextLevel = {dir = 1, elasticity = 1}}
	},
	{
		id = "crewXPScaling",
		config = "crewXPScaling",
		domain = "progression",
		group = "xp",
		moves = {
			prgTimeToNextLevel = {dir = 1, elasticity = 2},
			prgLevelSpread = {dir = 1, elasticity = 2}
		}
	},
	{
		id = "crewXPQuestMult",
		config = "crewXPQuestMult",
		domain = "progression",
		group = "xp",
		format = "mult",
		moves = {
			prgTimeToNextLevel = {dir = -1, elasticity = 1},
			prgCrewXPHr = {dir = 1, elasticity = 1}
		}
	},
	{
		id = "crewSupportPointsMax",
		config = "crewSupportPointsMax",
		domain = "progression",
		group = "xp"
	},
	{
		id = "traitCreationPoints",
		config = "traitCreationPoints",
		domain = "progression",
		group = "creation"
	},
	{
		id = "traitCreationMax",
		config = "traitCreationMax",
		domain = "progression",
		group = "creation"
	},
	{
		id = "skillCreationPoints",
		config = "skillCreationPoints",
		domain = "progression",
		group = "creation"
	},
	{
		id = "skillCreationCap",
		config = "skillCreationCap",
		domain = "progression",
		group = "creation"
	}
}

ix.balance.indicators = ix.balance.indicators or {}
ix.balance.indicatorOrder = ix.balance.indicatorOrder or {}
ix.balance.tuners = ix.balance.tuners or {}
ix.balance.tunerOrder = ix.balance.tunerOrder or {}
ix.balance.MISSING_KEYS = ix.balance.MISSING_KEYS or {}
ix.balance.crewStock = ix.balance.crewStock or {}
ix.balance.crewCredits = ix.balance.crewCredits or {}
ix.balance.dbHours = ix.balance.dbHours or {}
ix.balance.pending = ix.balance.pending or {}
ix.balance.profiling = ix.balance.profiling or false

local warned = {}

function ix.balance.Mult(id)
	local def = ix.balance.tuners[id]

	if (!def or def.kind != "number") then
		if (!warned[id]) then
			warned[id] = true
			ErrorNoHalt("[gratua_balance] unknown multiplier tuner '"..tostring(id).."', using 1\n")
		end

		return ix.balance.MULT_DEFAULT
	end

	local value = tonumber(ix.config.Get(def.config, def.default))

	if (!value or value != value) then
		return def.default
	end

	return value
end

function ix.balance.PartyShare(count)
	count = math.floor(tonumber(count) or 1)

	if (count > 1 and ix.config.Get("economyQuestSplitParty", false) == true) then
		return 1 / count
	end

	return 1
end
