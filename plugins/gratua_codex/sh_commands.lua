local PLUGIN = PLUGIN

ix.command.Add("CodexEditor", {
	description = "@cmdCodexEditor",
	adminOnly = true,
	privilege = "Manage Codex",
	OnRun = function(self, client)
		if (SERVER) then
			ix.codex.GrantEditor(client)
		end
	end
})

ix.command.Add("CodexUnlock", {
	description = "@cmdCodexUnlock",
	adminOnly = true,
	privilege = "Manage Codex",
	arguments = {ix.type.player, ix.type.string},
	OnRun = function(self, client, target, entryID)
		if (SERVER) then
			PLUGIN:UnlockCodexPlayer(client, target, entryID)
		end
	end
})

ix.command.Add("CodexUnlockRadius", {
	description = "@cmdCodexUnlockRadius",
	adminOnly = true,
	privilege = "Manage Codex",
	arguments = {ix.type.string, bit.bor(ix.type.number, ix.type.optional)},
	OnRun = function(self, client, entryID, radius)
		if (SERVER) then
			PLUGIN:UnlockCodexRadius(client, entryID, radius or ix.codex.DEFAULT_UNLOCK_RADIUS)
		end
	end
})
