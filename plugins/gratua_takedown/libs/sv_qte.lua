ix.qte = ix.qte or {}
ix.qte.list = ix.qte.list or {}

function ix.qte:Perform(client, time, callbackSuccess, callbackFailure)
	if (!client or client.ixQTE) then return end

	local key
	local randKeys = {
		KEY_C,
		KEY_G,
		KEY_T,
		KEY_J,
		KEY_B
	}
	key = randKeys[math.random(1, #randKeys)]
	client.ixQTE = key

	netstream.Start(client, "ixCreateQTE", client.ixQTE, time)

	timer.Create("ixQTE_"..client:SteamID(), time, 1, function()
		if (!IsValid(client)) then return end
		client.ixQTE = nil
		if (!client.ixQTEResult) then
			if (callbackFailure) then
				callbackFailure()
			end
		else
			if (callbackSuccess) then
				callbackSuccess()
			end
			client.ixQTEResult = nil
		end
	end)
end
