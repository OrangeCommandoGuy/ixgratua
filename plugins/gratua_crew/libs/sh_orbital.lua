ix.crew = ix.crew or {}
ix.crew.orbital = ix.crew.orbital or {}

ix.crew.orbitalOrder = {
	{
		id = "supplydrop",
		glyph = "drop",
		name = "@orbitalSupplyDrop",
		aur = "SUPPLY DROP",
		desc = "@orbitalSupplyDropDesc",
		cost = 2,
		cooldown = 90,
		minLevel = 1,
		leaderOnly = false,
		accent = "green"
	},
	{
		id = "turret",
		glyph = "turret",
		name = "@orbitalTurret",
		aur = "AUTO-TURRET",
		desc = "@orbitalTurretDesc",
		cost = 2,
		cooldown = 150,
		minLevel = 2,
		leaderOnly = false,
		accent = "cyan"
	},
	{
		id = "reinforcements",
		glyph = "reinforce",
		name = "@orbitalReinforcements",
		aur = "REINFORCEMENTS",
		desc = "@orbitalReinforcementsDesc",
		cost = 3,
		cooldown = 120,
		minLevel = 3,
		leaderOnly = false,
		accent = "cyan"
	},
	{
		id = "strafing",
		glyph = "strafe",
		name = "@orbitalStrafing",
		aur = "STRAFING RUN",
		desc = "@orbitalStrafingDesc",
		cost = 3,
		cooldown = 150,
		minLevel = 4,
		leaderOnly = false,
		accent = "amber"
	},
	{
		id = "orbitalstrike",
		glyph = "strike",
		name = "@orbitalStrike",
		aur = "ORBITAL STRIKE",
		desc = "@orbitalStrikeDesc",
		cost = 4,
		cooldown = 180,
		minLevel = 5,
		leaderOnly = true,
		accent = "red"
	},
	{
		id = "extraction",
		glyph = "evac",
		name = "@orbitalExtraction",
		aur = "EXTRACTION",
		desc = "@orbitalExtractionDesc",
		cost = 5,
		cooldown = 240,
		minLevel = 6,
		leaderOnly = true,
		accent = "red"
	}
}

for i = 1, #ix.crew.orbitalOrder do
	local def = ix.crew.orbitalOrder[i]
	ix.crew.orbital[def.id] = def
end

function ix.crew:GetOrbitalType(id)
	return id and ix.crew.orbital[id] or nil
end

function ix.crew:GetMaxSupportPoints()
	return ix.config.Get("crewSupportPointsMax", 10)
end

function ix.crew:GetOrbitalCooldown(crew, id)
	local cooldowns = crew and crew.orbitalCooldowns
	local ready = cooldowns and tonumber(cooldowns[id])
	if (!ready) then
		return 0
	end

	return math.max(0, ready - CurTime())
end

function ix.crew:GetSupportPointsUsed(crew)
	local used = 0
	local cooldowns = crew and crew.orbitalCooldowns

	if (cooldowns) then
		for id, ready in pairs(cooldowns) do
			if (tonumber(ready) and tonumber(ready) > CurTime()) then
				local def = ix.crew:GetOrbitalType(id)
				used = used + (def and def.cost or 0)
			end
		end
	end

	return used
end

function ix.crew:GetSupportPoints(crew)
	return math.max(0, ix.crew:GetMaxSupportPoints() - ix.crew:GetSupportPointsUsed(crew))
end

local function IsCrewLeader(crew, characterID)
	if (isfunction(crew.IsLeader)) then
		return crew:IsLeader(characterID)
	end

	local member = crew.members and (crew.members[characterID] or crew.members[tostring(characterID)])

	return member != nil and member.rank == "leader"
end

function ix.crew:IsSupportAvailable()
	local bAllowed, reason = hook.Run("CrewSupportAvailable")

	if (bAllowed == false) then
		return false, reason or "orbitalDisabled"
	end

	return true
end

hook.Add("CrewSupportAvailable", "ixCrewSupportConfig", function()
	if (!ix.config.Get("crewSupportEnabled", true)) then
		return false, "orbitalDisabled"
	end
end)

hook.Add("CrewSupportAvailable", "ixCrewSupportHub", function()
	if (ix.spaceFlights and isfunction(ix.spaceFlights.IsHubMap) and ix.spaceFlights.IsHubMap()) then
		return false, "orbitalNotHere"
	end
end)

function ix.crew:CanCallOrbital(character, id)
	local bAvailable, unavailableReason = ix.crew:IsSupportAvailable()
	if (!bAvailable) then
		return false, unavailableReason
	end

	local def = ix.crew:GetOrbitalType(id)
	if (!def) then
		return false, "orbitalUnknown"
	end

	local crewID = character and character.GetCrew and character:GetCrew()
	local crew = crewID and ix.crew.list[crewID]
	if (!crew) then
		return false, "crewNotInCrew"
	end

	if (def.leaderOnly and !IsCrewLeader(crew, character:GetID())) then
		return false, "orbitalLeaderOnly"
	end

	if (!self:DataMemberHasPermission(crew, character:GetID(), "callSupport")) then
		return false, "crewNoPermission"
	end

	if ((tonumber(crew.level) or 1) < (def.minLevel or 1)) then
		return false, "orbitalLevelLocked"
	end

	if (ix.crew:GetOrbitalCooldown(crew, id) > 0) then
		return false, "orbitalCooldown"
	end

	if (ix.crew:GetSupportPoints(crew) < (def.cost or 0)) then
		return false, "orbitalNoPoints"
	end

	return true
end
