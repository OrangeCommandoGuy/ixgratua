local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Hand Wheel"
PLUGIN.author = "Naast"
PLUGIN.description = "First-person gauntlet radial projected in 3D2D, with an eyes-attachment camera cut."

if (CLIENT) then
	function PLUGIN:GetHookCallPriority(hookName)
		if (hookName == "CalcView") then
			return 3000
		end
	end

	function PLUGIN:CalcView(client, pos, angles, fov)
		if (ix.handWheel and ix.handWheel:IsActive()) then
			return ix.handWheel:GetView(client, pos, angles, fov)
		end
	end

	function PLUGIN:ShouldHide3D2DHUD()
		if (ix.handWheel and ix.handWheel:IsActive()) then
			return true
		end
	end

	function PLUGIN:PlayerButtonDown(client, button)
		if (!IsFirstTimePredicted()) then return end
		if (!ix.handWheel) then return end
		if (ix.gratua.IsInputBlocked() and !ix.handWheel:IsOpen()) then return end

		ix.handWheel:OnButtonDown(button)
	end
end
