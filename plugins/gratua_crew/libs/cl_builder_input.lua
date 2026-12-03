hook.Add("CreateMove", "ixCrewBuilderInput", function(cmd)
	local client = LocalPlayer()
	if (!IsValid(client)) then return end

	local weapon = client:GetActiveWeapon()
	if (!IsValid(weapon) or weapon:GetClass() != "gc_builder_tool") then return end

	if (weapon.requireRelease) then
		cmd:RemoveKey(IN_ATTACK)
	end

	if (!IsValid(ix.gui.builderMenu)) then return end

	cmd:RemoveKey(IN_ATTACK)
	cmd:RemoveKey(IN_ATTACK2)
	if (client:IsWepRaised()) then
		cmd:RemoveKey(IN_RELOAD)
	end

	cmd:SelectWeapon(weapon)
end)

hook.Add("PlayerSwitchWeapon", "ixCrewBuilderInput", function(client)
	if (client == LocalPlayer() and IsValid(ix.gui.builderMenu)) then return true end
end)
