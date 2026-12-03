function PLUGIN:PlayerButtonDown(client, btn)
	local character = client:GetCharacter()

	if (!character) then return end

	if (client.ixQTE and btn == client.ixQTE) then
		client.ixQTEResult = true

		local timerID = "ixQTE_"..client:SteamID()
		if (timer.Exists(timerID)) then
			timer.Adjust(timerID, timer.TimeLeft(timerID) - timer.TimeLeft(timerID))
		end
	elseif (client.ixQTE and btn != client.ixQTE) then
		netstream.Start(client, "ixRemoveQTE")

		local timerID = "ixQTE_"..client:SteamID()
		if (timer.Exists(timerID)) then
			timer.Adjust(timerID, timer.TimeLeft(timerID) - timer.TimeLeft(timerID))
		end
	end

	local trace = client:GetEyeTrace()
	local ent = trace.Entity

	if (btn == KEY_E and ent:IsNextBot()) then
		local dist = ent:GetRangeTo(client)
		local checkAng = (client:GetPos() - ent:GetPos()):Angle()
		local angDif = math.AngleDifference(ent:GetAngles().y, checkAng.y)

		if (math.abs(angDif) < 90 or dist > 96) then return end

		client:SetAbsVelocity(-client:GetVelocity())
		client:Takedown(ent)
	end
end
