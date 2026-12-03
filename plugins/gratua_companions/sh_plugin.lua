local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Companions"
PLUGIN.author = "Naast"
PLUGIN.description = "Deployable droid companions carried as a Hands-slot item and commanded from a bindable order overlay."

ix.config.Add(
	"companionRebuildTime",
	300,
	"Seconds a destroyed companion spends rebuilding before it can be unfolded again.",
	nil,
	{
		data = {min = 30, max = 7200},
		category = "companions"
	}
)

ix.config.Add("companionLeashRange", 1400, "Distance past which a companion recalls to its owner instead of pathing.", nil, {
	data = {min = 400, max = 8000},
	category = "companions"
})

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.IncludeDir(PLUGIN.folder.."/modules", true)
ix.util.IncludeDir(PLUGIN.folder.."/orders", true)
