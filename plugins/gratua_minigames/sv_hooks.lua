local PLUGIN = PLUGIN

function PLUGIN:OnMinigameStarted(client, id, context)
	local wep = client:GetActiveWeapon()
	if (!IsValid(wep) or !wep.EnterToolSequence) then return end

	local mg = ix.minigame:Get(id)
	wep:EnterToolSequence((mg and mg:ResolveTimeRestriction(context) or 60) + 2)
end

function PLUGIN:GetMultitoolMinigame(client, target, weapon)
	if (!IsValid(target) or !target.bCuttable or !isfunction(target.BuildCutGame)) then
		return
	end

	return target:BuildCutGame()
end

local function ResolveTool(client)
	local wep = client:GetActiveWeapon()
	if (!IsValid(wep)) then return end

	if (wep.LeaveToolSequence) then
		wep:LeaveToolSequence()
	end

	if (wep.StopCut) then
		wep:StopCut()
	end
end

function PLUGIN:OnMinigameWon(client, id, result)
	ResolveTool(client)
end

function PLUGIN:OnMinigameFailed(client, id)
	ResolveTool(client)
end

netstream.Hook("ixGC_MG_Success", function(client, result)
	if (!client:HasMiniGame()) then
		return
	end

	client:WinMiniGame(ix.minigame:SanitizeResult(result))
end)

netstream.Hook("ixGC_MG_Fail", function(client)
	if (!client:HasMiniGame()) then
		return
	end

	client:FailMiniGame()
end)

netstream.Hook("ixGCMG_Exit", function(client)
	if (!client:HasMiniGame()) then
		return
	end

	ix.minigame:Resolve(client, false)
end)
