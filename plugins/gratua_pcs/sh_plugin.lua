local PLUGIN = PLUGIN

PLUGIN.name = "Plot Character System"
PLUGIN.description = "It is what it is."
PLUGIN.author = "Naast"

ix.util.Include("cl_hooks.lua")
ix.util.Include("sv_hooks.lua")

ix.command.Add("StartPCS", {
	description = "Start a P-C-S session.",
	adminOnly = true,
	arguments = {
		ix.type.string
	},
	OnRun = function(self, client, session)
		if (ix.pcs.currentSession) then
			return client:NotifyLocalized("A PCS session is already active.")
		end

		if (!ix.pcs.sessions[session]) then
			return client:NotifyLocalized("Wrong session ID.")
		end

		client:NotifyLocalized("You've started a PCS session.")
		ix.pcs:StartSession(session)
	end
})

ix.command.Add("EndPCS", {
	description = "End a P-C-S session.",
	adminOnly = true,
	OnRun = function(self, client)
		if (!ix.pcs.currentSession) then
			return client:NotifyLocalized("PCS isn't active.")
		end

		client:NotifyLocalized("You've ended a PCS session.")
		ix.pcs:EndSession()
	end
})

ix.pcs:LoadSessions(PLUGIN.folder.."/sessions")
