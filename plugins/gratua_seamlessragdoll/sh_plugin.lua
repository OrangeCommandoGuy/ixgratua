local PLUGIN = PLUGIN

PLUGIN.name = "Seamless Ragdoll Transition"
PLUGIN.author = "willard.network"
PLUGIN.description = "Blends an entity's bones out of their ragdoll's last pose and back onto their animated model when they stand up - staggered root-out, rotation-first and rise-last so get-ups read as a natural recovery instead of a snap. Adds a multi-entity SetRagdolled so nextbots/NPCs can use it too."

ix.config.Add(
	"ragdollTransitionTime",
	0.65,
	"Base duration, in seconds, of the client-side get-up blend when a player stands up from a ragdoll. Automatically shortened when the body is nearly upright. Set to 0 to disable.",
	nil,
	{
		data = {min = 0, max = 3, decimals = 2},
		category = "Ragdolls"
	}
)

ix.util.Include("sh_api.lua")
ix.util.Include("sv_ragdoll.lua")
ix.util.Include("sv_hooks.lua")
ix.util.Include("cl_capture.lua")
ix.util.Include("cl_transition.lua")
