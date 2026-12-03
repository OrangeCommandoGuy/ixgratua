local PLUGIN = PLUGIN

netstream.Hook("ixGC_MG_Start", function(id, context)
	LocalPlayer():StartMiniGame(id, nil, nil, context)
end)

netstream.Hook("ixGC_MG_Fail", function()
	LocalPlayer():FailMiniGame()
end)

netstream.Hook("ixGCMG_Open3D2D", function(id, anchor, context)
	local wep = LocalPlayer():GetActiveWeapon()
	if (IsValid(wep) and wep.Open3D2D) then
		wep:Open3D2D(id, anchor, context)
	end
end)

local function ActiveMG()
	local wep = LocalPlayer():GetActiveWeapon()
	if (IsValid(wep) and wep.mgActive) then
		return wep
	end
end

function PLUGIN:CreateMove(cmd)
	if (ActiveMG()) then
		cmd:ClearMovement()
		cmd:SetButtons(0)
	end
end

function PLUGIN:PlayerButtonDown(client, button)
	if (client != LocalPlayer()) then return end

	local wep = ActiveMG()
	if (!wep) then return end

	if (button == KEY_LSHIFT or button == KEY_RSHIFT) then
		netstream.Start("ixGCMG_Exit")
		wep:EndMinigame()
		return
	end

	if (IsValid(wep.mgDevice)) then
		wep.mgDevice:OnKeyCodePressed(button)
	end
end

function PLUGIN:PlayerButtonUp(client, button)
	if (client != LocalPlayer()) then return end

	local wep = ActiveMG()
	if (wep and IsValid(wep.mgDevice)) then
		wep.mgDevice:OnKeyCodeReleased(button)
	end
end

function PLUGIN:ShouldHide3D2DHUD()
	if (IsValid(ix.gui.minigame)) then
		return true
	end
end

concommand.Add("gratua_minigame", function(_, _, args)
	local id = args[1]

	if (!id or !ix.minigame:Get(id)) then
		MsgN(L("mgGratuaAvailableMinigames"))
		for gameID, data in SortedPairs(ix.minigame.list) do
			MsgN("  "..gameID..(data.name and ("  ("..data.name..")") or ""))
		end
		return
	end

	ix.minigame:Open(id)
end, function(_, stringToComplete)
	local out = {}
	for gameID in SortedPairs(ix.minigame.list) do
		if (gameID:lower():find(string.Trim(stringToComplete):lower(), 1, true)) then
			out[#out + 1] = "gratua_minigame "..gameID
		end
	end
	return out
end)
