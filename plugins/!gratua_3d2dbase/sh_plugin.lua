local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua 3D2D entities"
PLUGIN.author = "Naast"
PLUGIN.description = "World-space panels on 3D2D planes or entity submaterials with focus and interaction handling."

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)

ix.util.Include("cl_plugin.lua")
ix.util.Include("cl_hooks.lua")
ix.util.IncludeDir(PLUGIN.folder.."/runtime", true)
ix.util.Include("sh_commands.lua")

if (SERVER) then
	function PLUGIN:PlayerButtonDown(client, btn)
		local interactable = client:Get3D2DInteraction()
		if (!interactable or !IsValid(interactable)) then return end

		if (btn == KEY_LSHIFT) then
			client:Set3D2DInteraction(nil)

			if (IsValid(interactable)) then
				interactable:SetUser(nil)
			end
		end
	end

	netstream.Hook("ix3D2DStopInteraction", function(client)
		local interactable = client:Get3D2DInteraction()

		client:Set3D2DInteraction(nil)

		if (IsValid(interactable)) then
			interactable:SetUser(nil)
		end
	end)
else
	function PLUGIN:PlayerButtonDown(client, btn)
		self:WorldPanelButtonDown(client, btn)

		local interactable = client:Get3D2DInteraction()
		if (!interactable or !IsValid(interactable)) then return end

		if (!IsFirstTimePredicted()) then
			return
		end

		if (btn == KEY_LALT) then
			local currentShot = interactable:GetCurrentShot()
			local nextShot = interactable.shots[currentShot + 1] and currentShot + 1 or 1

			interactable:SetCurrentShot(nextShot)
		end
	end
end

function PLUGIN:PlayerMovementRestricted(client)
	if (IsValid(client:Get3D2DInteraction())) then
		return true
	end
end

function PLUGIN:PlayerSwitchWeapon(client)
	if (IsValid(client:Get3D2DInteraction())) then
		return true
	end

	if (CLIENT and client == LocalPlayer() and ix.worldPanel.GetFocused()) then
		return true
	end
end
