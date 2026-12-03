local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Balance"
PLUGIN.author = "Naast"
PLUGIN.description = "Balance and economy observatory: passive collectors, health indicators with "..
	"plain verdicts, tuners over ix.config applied at a few seams, an advisor, and the /Balance panel."

local CATEGORY = "Balance"
local MULT = {min = 0.1, max = 5, decimals = 2}
local SHARE = {min = 0, max = 5, decimals = 2}

ix.config.Add("defaultMoney", 0, "Credits a freshly created character starts with.", nil, {
	data = {min = 0, max = 100000, decimals = 0},
	category = CATEGORY
})

ix.config.Add("economyPrice", 1, "Multiplier on every vendor buy price (what players pay).", nil, {
	data = MULT,
	category = CATEGORY
})

ix.config.Add("economySell", 1, "Multiplier on what vendors pay players for items.", nil, {
	data = {min = 0, max = 3, decimals = 2},
	category = CATEGORY
})

ix.config.Add("economyQuestMoney", 1, "Multiplier on credits granted by quest rewards.", nil, {
	data = SHARE,
	category = CATEGORY
})

ix.config.Add(
	"economyQuestSplitParty",
	false,
	"Split a quest's money reward between party members instead of minting it once per member.",
	nil,
	{
		category = CATEGORY
	}
)

ix.config.Add("economyDialogueMoney", 1, "Multiplier on credits granted by dialogue options.", nil, {
	data = SHARE,
	category = CATEGORY
})

ix.config.Add(
	"combatPlayerDamageTaken",
	1,
	"Multiplier on all damage players take, applied before shields and armour.",
	nil,
	{
		data = MULT,
		category = CATEGORY
	}
)

ix.config.Add("combatBotDamage", 1, "Extra multiplier on damage nextbots deal to players.", nil, {
	data = MULT,
	category = CATEGORY
})

ix.config.Add("combatDamageToBots", 1, "Multiplier on damage players deal to nextbots.", nil, {
	data = MULT,
	category = CATEGORY
})

ix.config.Add("combatBotHealth", 1, "Multiplier on nextbot max health at spawn.", nil, {
	data = MULT,
	category = CATEGORY
})

ix.config.Add("combatHealing", 1, "Multiplier on every medical heal tick.", nil, {
	data = SHARE,
	category = CATEGORY
})

ix.config.Add("progressionCrewXP", 1, "Multiplier on all crew XP gains.", nil, {
	data = MULT,
	category = CATEGORY
})

ix.config.Add("balanceProfile", false, "Time the balance collectors with SysTime and show the cost in the panel.", function(_, value)
	ix.balance.profiling = tobool(value)
end, {
	category = CATEGORY
})

ix.config.Add(
	"balanceHistoryDays",
	14,
	"Days of hourly balance history kept in the database (0 disables writes).",
	nil,
	{
		data = {min = 0, max = 60, decimals = 0},
		category = CATEGORY
	}
)

if (SERVER) then
	ix.log.AddType("balanceTunerSet", function(client, id, from, to)
		return string.format("%s set balance tuner %s: %s -> %s", client:Name(), tostring(id), tostring(from), tostring(to))
	end)

	ix.log.AddType("balanceLint", function(client, id, count)
		return string.format("balance lint %s reports %s entries", tostring(id), tostring(count))
	end)
end

ix.util.IncludeDir(PLUGIN.folder.."/stats", true)
ix.util.IncludeDir(PLUGIN.folder.."/core", true)
ix.util.IncludeDir(PLUGIN.folder.."/collect", true)
ix.util.IncludeDir(PLUGIN.folder.."/runtime", true)
ix.util.IncludeDir(PLUGIN.folder.."/panel", true)

ix.util.Include("sv_plugin.lua")
ix.util.Include("sv_hooks.lua")
ix.util.Include("sh_commands.lua")
