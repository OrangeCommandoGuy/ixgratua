local client = FindMetaTable("Player")

function client:HasMiniGame()
	return self:GetNetVar("ixMinigame", false)
end

function client:StartMiniGame(id, successC, failC, context)
	if (SERVER) then
		if (!ix.minigame:Start(self, id, successC, failC, context)) then
			return
		end

		netstream.Start(self, "ixGC_MG_Start", id, context)
	else
		local wep = self:GetActiveWeapon()
		if (IsValid(wep) and wep.Open3D2D) then
			wep:Open3D2D(id, nil, context)
		else
			ix.minigame:Open(id, context)
		end
	end
end

function client:WinMiniGame(result)
	if (SERVER) then
		ix.minigame:Resolve(self, true, result)
	else
		if (IsValid(ix.gui.minigame)) then
			ix.gui.minigame:Success()
		end
	end
end

function client:FailMiniGame()
	if (SERVER) then
		ix.minigame:Resolve(self, false)
	else
		if (IsValid(ix.gui.minigame) and !ix.gui.minigame.bFailed) then
			ix.gui.minigame:Fail()
		end
	end
end
