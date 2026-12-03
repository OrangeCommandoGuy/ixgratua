ix.command.Add("ARGPreview", {
	description = "@cmdARGPreview",
	OnCheckAccess = function(_, client)
		if (SERVER) then return ix.arg.HasPreviewAccess(client) end

		return ix.arg.CanDiscoverPreview(client)
	end,
	OnRun = function(_, client)
		if (SERVER) then return ix.arg.TogglePreview(client) end
	end
})

ix.command.Add("ARGMonitor", {
	description = "@cmdARGMonitor",
	arguments = ix.type.text + ix.type.optional,
	OnCheckAccess = function(_, client)
		if (SERVER) then return ix.arg.HasPreviewAccess(client) end

		return ix.arg.CanDiscoverPreview(client)
	end,
	OnRun = function(_, client, name)
		if (SERVER) then return ix.arg.OpenMonitor(client, name) end
	end
})
