ix.codex = ix.codex or {}

netstream.Hook("ixCodexSync", function(payload)
	if (!istable(payload) or !istable(payload.entries)) then return end

	for id in pairs(ix.codex.GetAll()) do
		ix.codex.Remove(id)
	end

	for id, data in pairs(payload.entries) do
		if (!isstring(id) or !istable(data) or data.id != id) then continue end

		data.persistent = false
		ix.codex.Register(id, data)
	end

	hook.Run("CodexUpdated")
end)

netstream.Hook("ixCodexEntry", function(data)
	if (!istable(data) or !isstring(data.id)) then return end

	data.persistent = false
	ix.codex.Register(data.id, data)

	hook.Run("CodexUpdated")
end)

netstream.Hook("ixCodexRemove", function(id)
	if (!isstring(id)) then return end

	ix.codex.Remove(id)
	hook.Run("CodexUpdated")
end)

function ix.codex.CanEdit()
	local client = LocalPlayer()
	return IsValid(client) and client:IsAdmin() and CAMI.PlayerHasAccess(client, "Helix - Manage Codex", nil)
end

function ix.codex.RequestEditor()
	if (ix.command and ix.command.Send) then
		ix.command.Send("CodexEditor")
	else
		RunConsoleCommand("ix", "CodexEditor")
	end
end
