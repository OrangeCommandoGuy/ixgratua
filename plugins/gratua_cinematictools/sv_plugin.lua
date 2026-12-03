local PLUGIN = PLUGIN

function PLUGIN:LoadData()
	local n = ix.cinematic.store.Load()
	if (n > 0) then
		MsgN("[cinematic] loaded "..n.." saved scene(s)")
	end

	ix.cinematic.LoadAnimGenders()
end

function PLUGIN:Think()
	for k, v in pairs(ix.cinematic.sceneCoroutines) do
		if ( coroutine.status(v) == "dead") then
			ix.cinematic.sceneCoroutines[k] = nil
			Msg(self.name, " Warning: one of the stored scene coroutines has finished executing\n")

			continue
		end

		local ok, message = coroutine.resume(v)
		if ( ok == false) then
			ix.cinematic.sceneCoroutines[k] = nil
			ErrorNoHalt(self.name, " Error: ", message, "\n")
		end
	end
end

function PLUGIN:SetupPlayerVisibility(client, viewEntity)
	local cinemaster = client.ixCinemaster
	if (!cinemaster or !IsValid(client)) then return end

	for _, pos in ipairs(cinemaster:GetPVSPositions()) do
		AddOriginToPVS(pos)
	end

	local scene = client.ixScene
	if (scene and scene.entitiesById) then
		for _, ent in pairs(scene.entitiesById) do
			if (IsValid(ent)) then
				AddOriginToPVS(ent:GetPos())
			end
		end
	end
end
