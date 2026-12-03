local PLUGIN = PLUGIN

function PLUGIN:RegisterSaveEnts()
	ix.lvs.SetupSaveEnts()
end

function PLUGIN:InitPostEntity()
	if (!ix.lvs.IsAvailable()) then return end

	self:SetupQuietVehicleHooks()
	ix.lvs.ApplyServerConfigs()
	ix.lvs.SweepSaveEnts()
end

function PLUGIN:OnReloaded()
	if (!ix.lvs.IsAvailable()) then return end

	self:SetupQuietVehicleHooks()
end

function PLUGIN:SetupQuietVehicleHooks()
	local enterHooks = hook.GetTable()["PlayerEnteredVehicle"]

	if (istable(enterHooks) and enterHooks["!!!!lvs_player_enter"] != nil) then
		hook.Remove("PlayerEnteredVehicle", "!!!!lvs_player_enter")
		self.bQuietEnter = true
	end

	local meta = FindMetaTable("Player")

	if (isfunction(meta.lvsSetAITeam) and isfunction(meta.lvsGetAITeam)) then
		function meta:lvsSetAITeam(nTeam)
			nTeam = nTeam or LVS.PlayerDefaultTeam

			if (self:lvsGetAITeam() != nTeam) then
				self:NotifyLocalized("lvsTeamUpdated", tostring(LVS.TEAMS[nTeam] or nTeam))
			end

			self:SetNWInt("lvsAITeam", nTeam)
		end
	end
end

function PLUGIN:PlayerEnteredVehicle(client, pod)
	if (!self.bQuietEnter or !ix.lvs.IsAvailable()) then return end
	if (!isfunction(client.lvsGetVehicle)) then return end

	local vehicle = client:lvsGetVehicle()

	if (IsValid(vehicle)) then
		net.Start("lvs_player_enterexit")
			net.WriteBool(true)
			net.WriteEntity(vehicle)
			net.WriteEntity(pod)
		net.Send(client)

		client._lvsIsInVehicle = true

		if (istable(vehicle.PlayerBoneManipulate)) then
			local index = pod:lvsGetPodIndex()

			if (vehicle.PlayerBoneManipulate[index]) then
				client._lvsStopBoneManipOnExit = true
				client:lvsStartBoneManip()
			end
		end

		if (LVS.FreezeTeams) then
			local nTeam = client:lvsGetAITeam()

			if (vehicle:GetAITEAM() != nTeam) then
				vehicle:SetAITEAM(nTeam)
				client:NotifyLocalized("lvsVehicleTeamUpdated", tostring(LVS.TEAMS[nTeam] or nTeam))
			end
		end
	end

	if (!pod.HidePlayer) then return end

	client:SetNoDraw(true)

	if (pac) then
		pac.TogglePartDrawing(client, 0)
	end
end
