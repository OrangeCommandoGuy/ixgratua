local PLUGIN = PLUGIN

PLUGIN.name = "GM Waiting Screen"
PLUGIN.description = "It is what it is."
PLUGIN.author = "Naast"

local SYNC_HOOK_PRIORITY = 10000

function PLUGIN:GetHookCallPriority(hookName)
	if (hookName == "PlayerLoadedCharacter") then
		return SYNC_HOOK_PRIORITY
	end
end

ix.util.Include("cl_hooks.lua")
ix.util.Include("sv_hooks.lua")

function PLUGIN:PlayerMovementRestricted(client)
	if (ix.gmwait.IsFrozen(client)) then
		return true
	end
end

ix.command.Add("GMWait", {
	description = "Raise the intermission screen for everyone. Defaults to the generic screen.",
	adminOnly = true,
	arguments = {
		bit.bor(ix.type.string, ix.type.optional)
	},
	OnRun = function(self, client, faction)
		if (faction and faction != "" and !ix.gmwait.factions[faction]) then
			return client:NotifyLocalized("gmwaitBadFaction", faction, ix.gmwait.GetFactionNames())
		end

		ix.gmwait:Start(faction)

		client:NotifyLocalized("gmwaitStarted", ix.gmwait.active)
	end
})

ix.command.Add("GMWaitStop", {
	description = "Drop the intermission screen for everyone.",
	adminOnly = true,
	OnRun = function(self, client)
		if (!ix.gmwait.active) then
			return client:NotifyLocalized("gmwaitInactive")
		end

		ix.gmwait:Stop()

		client:NotifyLocalized("gmwaitStopped")
	end
})

ix.command.Add("GMWaitFactions", {
	description = "List the intermission screens you can raise.",
	adminOnly = true,
	OnRun = function(self, client)
		client:NotifyLocalized("gmwaitFactionList", ix.gmwait.GetFactionNames())
	end
})

ix.command.Add("GMWaitStatus", {
	description = "Report which intermission is up and who is seeing it.",
	adminOnly = true,
	OnRun = function(self, client)
		if (!ix.gmwait.active) then
			return client:NotifyLocalized("gmwaitStatusDown")
		end

		local watching, hidden = ix.gmwait.GetAudience()

		client:NotifyLocalized("gmwaitStatusUp", ix.gmwait.active, watching, hidden)
	end
})

ix.command.Add("GMWaitHide", {
	description = "Hide or restore the intermission screen for yourself only. Same as pressing ].",
	adminOnly = true,
	OnRun = function(self, client)
		if (!ix.gmwait.active) then
			return client:NotifyLocalized("gmwaitInactive")
		end

		ix.gmwait.TogglePlayerHidden(client)
	end
})
