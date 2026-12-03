local PLUGIN = PLUGIN

function PLUGIN:PlayerButtonDown(client, key)
	if (key != PLUGIN.TOGGLE_KEY) then return end
	if (!client:Alive()) then return end
	if (!client:GetCharacter()) then return end
	if (client:GetMoveType() == MOVETYPE_NOCLIP) then return end

	if (client.bIxFlashlightOn) then
		client:RemoveFlashlight()
	else
		client:CreateFlashlight()
	end
end

function PLUGIN:Think()
	for client, proj in pairs(PLUGIN.flashlights) do
		if (!IsValid(client) or !IsValid(proj)) then
			if (IsValid(proj)) then
				proj:Remove()
			end

			PLUGIN.flashlights[client] = nil
			continue
		end

		local eyePos = client:EyePos()
		local eyeAng = client:EyeAngles()

		if (client.ixFlashlightPos == eyePos and client.ixFlashlightAng == eyeAng) then
			continue
		end

		client.ixFlashlightPos = eyePos
		client.ixFlashlightAng = eyeAng

		client:UpdateFlashlight()
	end
end

function PLUGIN:PlayerDeath(client)
	client:RemoveFlashlight(true)
end

function PLUGIN:PlayerDisconnected(client)
	client:RemoveFlashlight(true)
end
