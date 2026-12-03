ix.crew = ix.crew or {}

local MENU_INTERVAL = 0.25

local function ActiveBuilder(client)
	if (!IsValid(client) or !client:Alive() or !client:GetCharacter()) then return end

	local weapon = client:GetActiveWeapon()
	if (IsValid(weapon) and weapon:GetClass() == "gc_builder_tool") then return weapon end
end

netstream.Hook("ixCrewBuilderToggle", function(client)
	local weapon = ActiveBuilder(client)
	if (weapon and client:IsWepRaised()) then
		weapon:SwitchBuilderMode()
	end
end)

netstream.Hook("ixCrewBuilderMenu", function(client, open)
	if (!isbool(open)) then return end

	local weapon = ActiveBuilder(client)
	if (!weapon) then return end

	if (!open) then
		client.ixBuilderMenu = nil

		return
	end

	local now = CurTime()
	if (now < (client.ixBuilderMenuAt or 0)) then return end

	client.ixBuilderMenuAt = now + MENU_INTERVAL
	client.ixBuilderMenu = true
	weapon:StopBuilding()
	weapon:CancelBuilderPlacement()
end)

local function ClearBuilder(client)
	client.ixBuilderMenu = nil
	client.ixBuilderMenuAt = nil
	local weapon = client:GetActiveWeapon()
	if (IsValid(weapon) and weapon:GetClass() == "gc_builder_tool") then
		weapon:StopBuilding()
	end
end

hook.Add("PlayerDeath", "ixCrewBuilderCleanup", ClearBuilder)
hook.Add("PlayerDisconnected", "ixCrewBuilderCleanup", ClearBuilder)
hook.Add("PlayerLoadedCharacter", "ixCrewBuilderCleanup", ClearBuilder)

hook.Add("PlayerSwitchWeapon", "ixCrewBuilderLock", function(client)
	if (client.ixBuilderMenu) then return true end
end)
