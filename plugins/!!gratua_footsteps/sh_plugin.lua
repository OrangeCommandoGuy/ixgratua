local PLUGIN = PLUGIN

PLUGIN.name = "Footsteps"
PLUGIN.author = "Naast"
PLUGIN.description = "Animation-driven footstep timing and the sound-set registry every other plugin steps through."

ix.util.IncludeDir(PLUGIN.folder.."/sets", true)
ix.util.Include("sv_footsteps.lua")
ix.util.Include("cl_footsteps.lua")

ix.config.Add(
	ix.footstep.CONFIG_ENABLED,
	true,
	"Drive footsteps from foot bone animation instead of the engine's step timer.",
	nil,
	{category = "Footsteps"}
)

ix.config.Add(
	ix.footstep.CONFIG_PLANT,
	5.3,
	"Height above the player origin, in units, at which a foot counts as planted.",
	nil,
	{
		data = {min = 0, max = 32, decimals = 1},
		category = "Footsteps"
	}
)

ix.config.Add(
	ix.footstep.CONFIG_RAISE,
	9,
	"Height a foot must clear before it may fire another step. Raised above the plant height when lower.",
	nil,
	{
		data = {min = 0, max = 64, decimals = 1},
		category = "Footsteps"
	}
)

ix.config.Add(
	ix.footstep.CONFIG_DELAY,
	0.2,
	"Minimum seconds between two steps from the same foot.",
	nil,
	{
		data = {min = 0, max = 2, decimals = 2},
		category = "Footsteps"
	}
)

function PLUGIN:PlayerFootstep(client)
	if (ix.config.Get(ix.footstep.CONFIG_ENABLED, true)) then
		return true
	end
end

function PLUGIN:PlayerStepSoundTime(client)
	if (ix.config.Get(ix.footstep.CONFIG_ENABLED, true)) then
		return ix.footstep.ENGINE_MUTE_MS
	end
end

ix.command.Add("FootstepSets", {
	description = "List every registered footstep sound set.",
	adminOnly = true,
	OnRun = function(self, client)
		local ids = {}

		for id in pairs(ix.footstep.sets) do
			ids[#ids + 1] = id
		end

		table.sort(ids)

		return "@fsSetList", table.concat(ids, ", ")
	end
})

ix.command.Add("FootstepSet", {
	description = "Override a player's footstep sound set. Pass \"default\" to clear the override.",
	adminOnly = true,
	arguments = {ix.type.player, ix.type.string},
	OnRun = function(self, client, target, id)
		if (id == "default") then
			ix.footstep.SetOverride(target, nil)
			ix.footstep.Refresh(target)

			return "@fsOverrideCleared", target:GetName()
		end

		if (!ix.footstep.GetSet(id)) then
			return "@fsUnknownSet", id
		end

		ix.footstep.SetOverride(target, id)
		ix.footstep.Refresh(target)

		return "@fsOverrideSet", target:GetName(), id
	end
})
