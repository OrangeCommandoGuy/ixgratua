ix.gmwait = ix.gmwait or {}
ix.gmwait.active = ix.gmwait.active or false
ix.gmwait.hidden = ix.gmwait.hidden or false
ix.gmwait.DATA_KEY = "ixGMWait"
ix.gmwait.factions = {
	["albekor"] = {
		["profile"] = "gratua/ui_toolkit/gmwait/factions/albekor.png",
		["logo"] = false,
		["music"] = {
			path = "gratua_characters/gmwait_albekor.mp3",
			time = {m = 3, s = 45}
		}
	},
	["default"] = {
		["profile"] = "gratua/mainmenu_character.png",
		["logo"] = true,
		["music"] = {
			path = "gratua_characters/gmwait_default.mp3",
			time = {m = 3, s = 48}
		}
	},
	["allsec"] = {
		["profile"] = "gratua/ui_toolkit/gmwait/factions/allsec.png",
		["logo"] = true,
		["music"] = {
			path = "gratua_characters/gmwait_reigelersquad.mp3",
			time = {m = 5, s = 15}
		}
	},
	["hunter"] = {
		["profile"] = "gratua/ui_toolkit/gmwait/factions/hunter.png",
		["logo"] = true,
		["music"] = {
			path = "gratua_characters/gmwait_hunter_hand.mp3",
			time = {m = 3, s = 15}
		}
	},
	["fpd"] = {
		["profile"] = "gratua/ui_toolkit/gmwait/factions/fpd.png",
		["logo"] = true,
		["music"] = {
			path = "gratua_characters/gmwait_fpd.mp3",
			time = {m = 22, s = 45}
		}
	}
}

local blackClr = Color(8, 8, 8, 255)

function ix.gmwait.GetFactionKey(faction)
	if (isstring(faction) and ix.gmwait.factions[faction]) then
		return faction
	end

	return "default"
end

function ix.gmwait.GetFactionList()
	local keys = {}

	for key in pairs(ix.gmwait.factions) do
		keys[#keys + 1] = key
	end

	table.sort(keys)

	return keys
end

function ix.gmwait.GetFactionNames()
	return table.concat(ix.gmwait.GetFactionList(), ", ")
end

function ix.gmwait:Start(faction)
	faction = ix.gmwait.GetFactionKey(faction)

	local bChanged = ix.gmwait.active != faction
	ix.gmwait.active = faction

	if (CLIENT) then
		if (bChanged) then
			ix.gmwait.hidden = false
		end

		ix.gmwait.Refresh()
		return
	end

	if (bChanged) then
		ix.gmwait.ClearHidden()
	end

	ix.gmwait.Save()
	netstream.Start(false, "ixGMWaitStart", faction)
end

function ix.gmwait:Stop()
	ix.gmwait.active = false

	if (CLIENT) then
		ix.gmwait.Refresh()
		ix.gmwait.hidden = false
		return
	end

	ix.gmwait.ClearHidden()
	ix.gmwait.Save()
	netstream.Start(false, "ixGMWaitEnd")
end

if (SERVER) then
	function ix.gmwait.Save()
		ix.data.Set(ix.gmwait.DATA_KEY, ix.gmwait.active or false, false, true)
	end

	function ix.gmwait.Restore()
		local faction = ix.data.Get(ix.gmwait.DATA_KEY, false, false, true)

		ix.gmwait.active = isstring(faction) and ix.gmwait.GetFactionKey(faction) or false
	end

	function ix.gmwait.Sync(client, bForce)
		if (!IsValid(client)) then return end

		if (!ix.gmwait.active) then
			if (!bForce) then return end

			return netstream.Start(client, "ixGMWaitEnd")
		end

		netstream.Start(client, "ixGMWaitStart", ix.gmwait.active)
	end

	function ix.gmwait.SetPlayerHidden(client, bHidden)
		if (!IsValid(client)) then return end

		client.ixGMWaitHidden = bHidden and true or nil
	end

	function ix.gmwait.TogglePlayerHidden(client)
		if (!IsValid(client)) then return false end

		local bHidden = !client.ixGMWaitHidden

		ix.gmwait.SetPlayerHidden(client, bHidden)
		netstream.Start(client, "ixGMWaitSetHidden", bHidden)

		return bHidden
	end

	function ix.gmwait.GetAudience()
		local watching, hidden = 0, 0

		for _, client in ipairs(player.GetAll()) do
			if (client.ixGMWaitHidden) then
				hidden = hidden + 1
			elseif (client:GetCharacter()) then
				watching = watching + 1
			end
		end

		return watching, hidden
	end

	function ix.gmwait.ClearHidden()
		for _, client in ipairs(player.GetAll()) do
			client.ixGMWaitHidden = nil
		end
	end

	function ix.gmwait.IsFrozen(client)
		if (!ix.gmwait.active or !IsValid(client)) then return false end

		return !client.ixGMWaitHidden
	end
else
	function ix.gmwait.IsFrozen()
		if (!ix.gmwait.active) then return false end

		return !ix.gmwait.hidden
	end

	function ix.gmwait.RequestState()
		local client = LocalPlayer()

		if (!IsValid(client) or !client.GetCharacter or !client:GetCharacter()) then
			return false
		end

		netstream.Start("ixGMWaitRequest")

		return true
	end

	function ix.gmwait.CanShow()
		if (!ix.gmwait.active or ix.gmwait.hidden) then return false end

		local client = LocalPlayer()

		if (!IsValid(client) or !client.GetCharacter or !client:GetCharacter()) then
			return false
		end

		if (IsValid(ix.gui.characterMenu) or IsValid(ix.gui.gratuaCharMenu)) then
			return false
		end

		return !IsValid(ix.gui.loading) and !IsValid(ix.gui.gratuaLoading)
	end

	function ix.gmwait.Open()
		if (ix.gmwait.opening) then return end

		local panel = ix.gui.gmwait

		if (IsValid(panel)) then
			if (!panel.bClosing) then return end

			panel:Remove()
		end

		ix.gmwait.opening = true

		LocalPlayer():ScreenFade(SCREENFADE.IN, blackClr, 0.1, 2)

		timer.Simple(1, function()
			ix.gmwait.opening = false

			if (!ix.gmwait.CanShow() or IsValid(ix.gui.gmwait)) then return end

			local key = ix.gmwait.active
			local data = ix.gmwait.factions[key]
			local path = data.profile
			local logoPath = data.logo and path:gsub("(%.png)$", "_logo%1") or false

			local waitMenu = vgui.Create("ixGMWait")
			waitMenu:Build(key, path, logoPath, data.music)
		end)
	end

	function ix.gmwait.CloseScreen(bInstant)
		local panel = ix.gui.gmwait

		if (!IsValid(panel) or panel.bClosing) then return end

		panel:Close(bInstant)
	end

	function ix.gmwait.Refresh()
		if (!ix.gmwait.CanShow()) then
			return ix.gmwait.CloseScreen(ix.gmwait.active != false)
		end

		local panel = ix.gui.gmwait

		if (IsValid(panel) and !panel.bClosing) then
			if (panel.factionKey == ix.gmwait.active) then return end

			panel:Close(true)
		end

		ix.gmwait.Open()
	end

	function ix.gmwait.ApplyHidden(bHidden)
		bHidden = bHidden and true or false

		if (ix.gmwait.hidden == bHidden) then return false end

		ix.gmwait.hidden = bHidden

		ix.gmwait.Refresh()
		ix.util.NotifyLocalized(bHidden and "gmwaitHidden" or "gmwaitShown")

		return true
	end

	function ix.gmwait.SetHidden(bHidden)
		if (!ix.gmwait.ApplyHidden(bHidden)) then return end

		netstream.Start("ixGMWaitHide", ix.gmwait.hidden)
	end

	function ix.gmwait.ToggleHidden()
		ix.gmwait.SetHidden(!ix.gmwait.hidden)
	end
end
