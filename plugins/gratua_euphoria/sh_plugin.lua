local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Euphoria"
PLUGIN.author = "Naast"
PLUGIN.description = "Physics-flavoured procedural animation: a client-side cosmetic rig (secondary motion, breathing, foot IK, look-at, pose blending, hit reactions) that makes living characters read as alive. Layers on the existing animations instead of replacing them."

ix.config.Add(
	"euphoriaEnabled",
	true,
	"Master switch for the Euphoria procedural animation system.",
	nil,
	{
		category = "Euphoria"
	}
)

ix.config.Add(
	"euphoriaLODDistance",
	2048,
	"Distance, in units, within which a character gets the full procedural rig. Beyond it the rig is cheapened, then skipped.",
	nil,
	{
		data = {min = 256, max = 8192, decimals = 0},
		category = "Euphoria"
	}
)

ix.config.Add(
	"euphoriaSecondaryMotion",
	true,
	"Spring-driven secondary motion: the spine, neck and head lag and settle as a character accelerates and turns.",
	nil,
	{
		category = "Euphoria"
	}
)

ix.config.Add(
	"euphoriaBreathing",
	true,
	"Breathing: a slow, subtle chest and spine swell so even an idle character keeps reading as alive.",
	nil,
	{
		category = "Euphoria"
	}
)

ix.config.Add(
	"euphoriaFootIK",
	true,
	"Foot IK: plants feet onto the ground beneath them so they stop clipping through steps and slopes while standing.",
	nil,
	{
		category = "Euphoria"
	}
)

ix.config.Add(
	"euphoriaLookAt",
	true,
	"Look-at: leads the neck and head a little toward where a character is aiming, on top of the base animation.",
	nil,
	{
		category = "Euphoria"
	}
)

ix.config.Add(
	"euphoriaHitReactions",
	true,
	"Hit reactions: the torso flinches away from incoming damage and settles back.",
	nil,
	{
		category = "Euphoria"
	}
)

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.IncludeDir(PLUGIN.folder.."/libs", true)

ix.euphoria.LoadModifiers(PLUGIN.folder.."/modifiers")

ix.util.Include("cl_footik.lua")
ix.util.Include("sv_plugin.lua")
ix.util.Include("cl_plugin.lua")
ix.util.Include("cl_debug.lua")
