ix.loading = ix.loading or {}
ix.loading.active = ix.loading.active or {}

function ix.loading.Start(client, opts)
	if (!IsValid(client)) then return end

	if (isstring(opts)) then
		opts = {accent = opts}
	end
	opts = istable(opts) and opts or {}
	opts.session = opts.session or ix.config.Get("loadingSession", "ORDO · 07")

	ix.loading.active[client] = "loading"
	netstream.Start(client, "ixLoadStart", opts)
end

function ix.loading.Finish(client)
	if (ix.loading.active[client] != "loading") then return end

	ix.loading.active[client] = "ready"
	netstream.Start(client, "ixLoadFinish")
end

function ix.loading.IsActive(client)
	return ix.loading.active[client] != nil
end

netstream.Hook("ixLoadDone", function(client)
	if (ix.loading.active[client] != "ready") then return end

	ix.loading.active[client] = nil
	hook.Run("PlayerLoadingDone", client)
end)

hook.Add("PlayerDisconnected", "ixLoadingCleanup", function(client)
	ix.loading.active[client] = nil
end)
