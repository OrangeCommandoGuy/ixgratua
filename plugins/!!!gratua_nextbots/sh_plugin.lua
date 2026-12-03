local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Nextbot Base"
PLUGIN.description = "High performance nextbots designed for roleplay sessions."
PLUGIN.author = "Naast & Legaz"

ix.config.Add(
	"nbProficiency",
	2,
	"Default nextbot AI skill when a bot/class sets none: 1 low, 2 average, 3 high.",
	nil,
	{
		data = {min = 1, max = 3, decimals = 0},
		category = "Gra'tua Nextbots"
	}
)

ix.config.Add(
	"nbPerfDynamic",
	true,
	"Scale the per-tick work budgets with the live bot count (the manager's budgetTiers). Off = use the flat budgets below.",
	nil,
	{
		category = "Gra'tua Nextbots"
	}
)

ix.config.Add(
	"nbBehaveBudgetMs",
	2,
	"Flat behaviour-coroutine resume budget (ms/tick) when nbPerfDynamic is off. <= 0 disables the time-slice.",
	nil,
	{
		data = {min = 0, max = 20, decimals = 1},
		category = "Gra'tua Nextbots"
	}
)

ix.config.Add(
	"nbComputeBudgetMs",
	0.4,
	"Flat path A* compute budget (ms/tick) when nbPerfDynamic is off.",
	nil,
	{
		data = {min = 0, max = 20, decimals = 2},
		category = "Gra'tua Nextbots"
	}
)

ix.config.Add(
	"nbScanBudget",
	8,
	"Flat vision-scan budget (scans/tick) when nbPerfDynamic is off.",
	nil,
	{
		data = {min = 0, max = 64, decimals = 0},
		category = "Gra'tua Nextbots"
	}
)

ix.config.Add(
	"nbComputeMaxSlide",
	10,
	"Flat anti-starvation slide (ticks a bot may be denied before being forced through) when nbPerfDynamic is off.",
	nil,
	{
		data = {min = 1, max = 64, decimals = 0},
		category = "Gra'tua Nextbots"
	}
)

ix.config.Add(
	"nbMaxBots",
	48,
	"Global hard cap on live gratua nextbots; every spawn path (commands, directors, zones, squads) refuses above it. 0 disables the cap.",
	nil,
	{
		data = {min = 0, max = 512, decimals = 0},
		category = "Gra'tua Nextbots"
	}
)

ix.config.Add(
	"nbMaxSpawnPerTick",
	3,
	"How many nextbots may be created in a single server tick; the rest of a batch trickles in on later ticks.",
	nil,
	{
		data = {min = 1, max = 32, decimals = 0},
		category = "Gra'tua Nextbots"
	}
)

ix.config.Add(
	"nbGovernor",
	true,
	"Frametime governor: under sustained tick overrun it steps a degradation ladder (shrink AI budgets, widen think strides, pause chain-targeting and zone top-ups, force idle bots dormant, refuse spawns) and steps back up when the tick recovers.",
	nil,
	{
		category = "Gra'tua Nextbots"
	}
)

ix.config.Add(
	"nbShareIntel",
	true,
	"Cross-squad enemy intel: bots post fresh contacts to a faction-shared board, and a same-faction bot near a marked spot goes to investigate. Off = squads only share within themselves.",
	nil,
	{
		category = "Gra'tua Nextbots"
	}
)

ix.config.Add(
	"nbDebug",
	false,
	"Draw the nextbot AI debug overlay over every bot (requires developer 1).",
	nil,
	{
		category = "Gra'tua Nextbots"
	}
)

ix.config.Add("nbDebugPerf", false, "Print the nextbot manager's per-tick budget stats to console once a second.", function(oldValue, newValue)
	if (SERVER and ix.nextbotManager) then
		ix.nextbotManager.profiling = tobool(newValue)
	end
end, {
	category = "Gra'tua Nextbots"
})

ix.util.Include("spatial/sh_classify.lua")
ix.util.IncludeDir(PLUGIN.folder.."/meta", true)

ix.util.IncludeDir(PLUGIN.folder.."/runtime", true)
ix.util.Include("spatial/sv_atlas.lua")
ix.util.IncludeDir(PLUGIN.folder.."/spawning", true)
ix.util.IncludeDir(PLUGIN.folder.."/combat", true)
ix.util.IncludeDir(PLUGIN.folder.."/world", true)
ix.util.IncludeDir(PLUGIN.folder.."/social", true)

ix.util.Include("sv_hooks.lua")
ix.util.Include("cl_hooks.lua")
ix.util.Include("sh_commands.lua")
