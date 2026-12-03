ix.lvs = ix.lvs or {}

ix.lvs.clientOptions = {
	{
		key = "lvsMouseAim",
		cvar = "lvs_mouseaim",
		kind = "bool",
		default = false
	},
	{
		key = "lvsMouseAimPerType",
		cvar = "lvs_mouseaim_type",
		kind = "bool",
		default = true
	},

	{
		key = "lvsSensitivityX",
		cvar = "lvs_sensitivity_x",
		kind = "number",
		default = 1,
		min = 0,
		max = 10,
		decimals = 3
	},
	{
		key = "lvsSensitivityY",
		cvar = "lvs_sensitivity_y",
		kind = "number",
		default = 1,
		min = -10,
		max = 10,
		decimals = 3
	},
	{
		key = "lvsReturnDelta",
		cvar = "lvs_return_delta",
		kind = "number",
		default = 2,
		min = 0,
		max = 10,
		decimals = 3
	},
	{
		key = "lvsCameraFocus",
		cvar = "lvs_camerafocus",
		kind = "number",
		default = 0,
		min = -1,
		max = 1,
		decimals = 2
	},
	{
		key = "lvsVolume",
		cvar = "lvs_volume",
		kind = "number",
		default = 0.5,
		min = 0,
		max = 1,
		decimals = 2
	},

	{
		key = "lvsSpeedUnit",
		cvar = "lvs_speedunit",
		kind = "speedunit",
		default = "km/h"
	},

	{
		key = "lvsShowIdentifier",
		cvar = "lvs_show_identifier",
		kind = "bool",
		default = true
	},
	{
		key = "lvsHitMarker",
		cvar = "lvs_hitmarker",
		kind = "bool",
		default = true
	},
	{
		key = "lvsHudEditor",
		cvar = "lvs_edit_hud",
		kind = "bool",
		default = true
	},
	{
		key = "lvsShowDoorInfo",
		cvar = "lvs_show_doorinfo",
		kind = "bool",
		default = true
	}
}

ix.lvs.forcedClientCvars = {
	"lvs_show_traileffects",
	"lvs_show_effects",
	"lvs_show_physicseffects",
	"lvs_bullet_nearmiss"
}

ix.lvs.serverConfigs = {
	{
		key = "lvsDefaultTeam",
		cvar = "lvs_default_teams",
		kind = "number",
		default = 0,
		min = 0,
		max = 3,
		decimals = 0,
		description = "Default AI-team assigned to players."
	},
	{
		key = "lvsFuelScale",
		cvar = "lvs_fuelscale",
		kind = "number",
		default = 1,
		min = 0,
		max = 10,
		decimals = 2,
		description = "Fuel tank size multiplier for all LVS vehicles."
	},

	{
		key = "lvsFreezeTeams",
		cvar = "lvs_freeze_teams",
		kind = "bool",
		default = false,
		description = "Lock player AI-teams instead of auto-switching them."
	},
	{
		key = "lvsTeamPassenger",
		cvar = "lvs_teampassenger",
		kind = "bool",
		default = false,
		description = "Only players of a matching AI-team may enter a vehicle."
	},
	{
		key = "lvsAIIgnoreNPCs",
		cvar = "lvs_ai_ignorenpcs",
		kind = "bool",
		default = false,
		description = "LVS vehicle AI ignores NPCs."
	},
	{
		key = "lvsAIIgnorePlayers",
		cvar = "lvs_ai_ignoreplayers",
		kind = "bool",
		default = false,
		description = "LVS vehicle AI ignores players."
	},
	{
		key = "lvsForceDirectInput",
		cvar = "lvs_force_directinput",
		kind = "bool",
		default = false,
		description = "Force direct input and disable mouse-aim for everyone."
	},
	{
		key = "lvsForceHideIndicator",
		cvar = "lvs_force_forceindicator",
		kind = "bool",
		default = false,
		description = "Hide the vehicle team identifier for everyone."
	}
}

function ix.lvs.IsAvailable()
	return istable(LVS) and isfunction(LVS.AddKey)
end

function ix.lvs.SilenceUpdateChecks()
	if (!ix.lvs.IsAvailable() or !isfunction(LVS.CheckUpdates)) then return end

	function LVS:CheckUpdates()
	end
end

function ix.lvs.CamelizeCommand(cmd)
	local raw = string.gsub(tostring(cmd or ""), "^lvs_", "")

	raw = string.gsub(raw, "_(%w)", string.upper)
	raw = string.gsub(raw, "%W", "")

	if (raw == "") then return end

	return "lvsKey"..string.upper(string.sub(raw, 1, 1))..string.sub(raw, 2)
end

function ix.lvs.CategoryKey(category)
	local raw = string.gsub(tostring(category or ""), "^LVS%-", "")

	raw = string.gsub(raw, "%W", "")

	if (raw == "") then
		raw = "Misc"
	end

	return "lvsKeys"..raw
end

function ix.lvs.CollectBindEntries(registered)
	local entries = {}

	for _, data in pairs(registered or {}) do
		if (!istable(data) or !isstring(data.cmd)) then continue end

		local key = ix.lvs.CamelizeCommand(data.cmd)

		if (!key) then continue end

		entries[#entries + 1] = {
			key = key,
			cmd = data.cmd,
			category = ix.lvs.CategoryKey(data.category),
			rawCategory = tostring(data.category or "Misc"),
			printname = tostring(data.printname or data.cmd),
			default = tonumber(data.default) or 0
		}
	end

	table.sort(entries, function(a, b)
		if (a.category != b.category) then
			return a.category < b.category
		end

		return a.cmd < b.cmd
	end)

	return entries
end

function ix.lvs.CaptureHudHooks(eventTable)
	local captured = {}

	for name, callback in pairs(eventTable or {}) do
		if (!isstring(name) or !isfunction(callback)) then continue end

		if (!string.find(string.lower(name), "lvs", 1, true)) then continue end

		captured[#captured + 1] = {name = name, callback = callback}
	end

	table.sort(captured, function(a, b)
		return a.name < b.name
	end)

	return captured
end

function ix.lvs.GetSpeedUnits()
	local units = {}

	if (istable(LVS) and istable(LVS.SPEEDUNITS)) then
		for unit in pairs(LVS.SPEEDUNITS) do
			units[unit] = unit
		end
	else
		units["u/s"] = "u/s"
		units["mph"] = "mph"
		units["km/h"] = "km/h"
	end

	return units
end

function ix.lvs.FormatConVarValue(value)
	if (isbool(value)) then
		return value and "1" or "0"
	end

	return tostring(value)
end

if (SERVER) then
	function ix.lvs.ApplyServerConfig(item, value)
		if (!GetConVar(item.cvar)) then return end

		RunConsoleCommand(item.cvar, ix.lvs.FormatConVarValue(value))
	end

	function ix.lvs.ApplyServerConfigs()
		for _, item in ipairs(ix.lvs.serverConfigs) do
			ix.lvs.ApplyServerConfig(item, ix.config.Get(item.key, item.default))
		end
	end
end

function ix.lvs.SetupConfigs()
	if (ix.lvs.bConfigsRegistered or !ix.lvs.IsAvailable()) then return end

	for _, item in ipairs(ix.lvs.serverConfigs) do
		local data = {category = "lvsVehicles"}

		if (item.kind == "number") then
			data.min = item.min
			data.max = item.max
			data.decimals = item.decimals
		end

		ix.config.Add(item.key, item.default, item.description, function(_, value)
			if (SERVER) then
				ix.lvs.ApplyServerConfig(item, value)
			end
		end, data)
	end

	ix.lvs.bConfigsRegistered = true
end
