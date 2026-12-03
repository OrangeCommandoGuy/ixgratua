local PLUGIN = PLUGIN

PLUGIN.name = "Gra'tua Crews"
PLUGIN.description = "Crew progression: shared XP/levels, a resource depot with per-level capacity, drop-pod deliveries and field resource deconstruction."
PLUGIN.author = "Naast"

MAX_CREW_LEVEL = 50

ix.config.Add("crewBuilderRange", 200, "Maximum builder work range, in Source units.", nil, {
	data = {min = 50, max = 500},
	category = "Crews"
})

ix.config.Add("crewBuildTime", 8, "Seconds of held builder work to complete a crew blueprint.", nil, {
	data = {min = 1, max = 120},
	category = "Crews"
})

ix.config.Add("crewDemolishTime", 4, "Seconds of held builder work to demolish a crew structure.", nil, {
	data = {min = 1, max = 120},
	category = "Crews"
})

ix.config.Add(
	"crewMobileBaseRadius",
	500,
	"Build radius around a crew's mobile operating base, in Source units.",
	nil,
	{
		data = {min = 100, max = 2000},
		category = "Crews"
	}
)

ix.config.Add("crewBaseRawMaterialCapacity", 500, "Base depot capacity for raw scrap at crew level 1.", nil, {
	data = {min = 10, max = 5000},
	category = "Crews"
})

ix.config.Add("crewRMPerLevel", 25, "Extra raw scrap depot capacity gained per crew level.", nil, {
	data = {min = 0, max = 100},
	category = "Crews"
})

ix.config.Add(
	"crewBaseMaterialCapacity",
	200,
	"Base depot capacity for refined materials at crew level 1.",
	nil,
	{
		data = {min = 10, max = 1000},
		category = "Crews"
	}
)

ix.config.Add("crewMPerLevel", 15, "Extra refined material depot capacity gained per crew level.", nil, {
	data = {min = 0, max = 75},
	category = "Crews"
})

ix.config.Add(
	"crewBaseHQMaterialCapacity",
	50,
	"Base depot capacity for high-grade parts at crew level 1.",
	nil,
	{
		data = {min = 10, max = 250},
		category = "Crews"
	}
)

ix.config.Add("crewHQMPerLevel", 5, "Extra high-grade part depot capacity gained per crew level.", nil, {
	data = {min = 0, max = 25},
	category = "Crews"
})

ix.config.Add("crewItemCapacity", 100, "Maximum number of stored items in a crew depot.", nil, {
	data = {min = 10, max = 500},
	category = "Crews"
})

ix.config.Add(
	"crewXPBase",
	500,
	"XP required for the crew's first level. Lower speeds up early progress; higher slows it down.",
	nil,
	{
		data = {min = 100, max = 4000},
		category = "Crews"
	}
)

ix.config.Add(
	"crewXPScaling",
	1.3,
	"Per-level XP growth multiplier (XP_lvl = base * scaling^(lvl-1)). Above 1.4 the grind gets harsh, below 1.2 too easy.",
	nil,
	{
		data = {min = 1.0, max = 2.0, decimals = 1},
		category = "Crews"
	}
)

ix.config.Add("crewXPQuestMult", 1.0, "Multiplier for XP awarded from quests/missions.", nil, {
	data = {min = 0.5, max = 3.0, decimals = 1},
	category = "Crews"
})

ix.config.Add(
	"crewResourceDropMult",
	1.0,
	"Multiplier for the amount of resources gained from deconstruction.",
	nil,
	{
		data = {min = 0.5, max = 3.0, decimals = 1},
		category = "Crews"
	}
)

ix.config.Add(
	"crewDecayRate",
	0.05,
	"Fraction of stored materials lost each decay tick (0 disables decay).",
	nil,
	{
		data = {min = 0.0, max = 0.2, decimals = 2},
		category = "Crews"
	}
)

ix.config.Add("crewDecayInterval", 3600, "Seconds between passive material-decay ticks.", function()
	if (SERVER and ix.crew and ix.crew.ScheduleDecay) then
		ix.crew:ScheduleDecay()
	end
end, {
	data = {min = 60, max = 86400},
	category = "Crews"
})

ix.config.Add(
	"crewSupportPointsMax",
	10,
	"Maximum orbital-support points a crew can have available at once.",
	nil,
	{
		data = {min = 1, max = 50},
		category = "Crews"
	}
)

ix.config.Add(
	"crewSupportEnabled",
	true,
	"Allow crews to call orbital support at all. Off greys out the Support tab and refuses every call.",
	nil,
	{
		category = "Crews"
	}
)

ix.config.Add(
	"crewAllowCreation",
	true,
	"Allow players to found new crews with /CrewCreate. Turn off to lock the roster to admin-made crews and the base crew.",
	nil,
	{
		category = "Crews"
	}
)

ix.config.Add(
	"crewMaxCrews",
	16,
	"Maximum number of player-founded crews that can exist at once (the base crew does not count).",
	nil,
	{
		data = {min = 0, max = 128},
		category = "Crews"
	}
)

ix.config.Add("crewMaxMembers", 8, "Maximum members in a player-founded crew.", nil, {
	data = {min = 2, max = 64},
	category = "Crews"
})

ix.config.Add(
	"crewDefaultResourceQuota",
	250,
	"Resource 'points' a rank-and-file member may spend per quota window before a leader-set cap stops them (0 stops all spending; raise rank limits to lift it).",
	nil,
	{
		data = {min = 0, max = 10000},
		category = "Crews"
	}
)

ix.config.Add(
	"crewResourceQuotaInterval",
	86400,
	"Seconds between resets of each member's resource-spend quota.",
	function()
		if (SERVER and ix.crew and ix.crew.ScheduleQuotaReset) then
			ix.crew:ScheduleQuotaReset()
		end
	end,
	{
		data = {min = 60, max = 604800},
		category = "Crews"
	}
)

ix.char.RegisterVar("crew", {
	default = "none",
	field = "crew",
	fieldType = ix.type.string,
	isLocal = false,
	bNoDisplay = true,
	OnSet = function(character, value)
		local client = character:GetPlayer()
		local key = "crew"
		local oldVar = character.vars[key]
		local oldCrew = ix.crew.list[oldVar]

		if (value == nil or value == "" or value == "none") then
			value = "none"
		end

		local crew = ix.crew.list[value]

		if (oldCrew) then
			oldCrew:RemoveMember(character, client)
		end

		character.vars[key] = value
		net.Start("ixCharacterVarChanged")
			net.WriteUInt(character:GetID(), 32)
			net.WriteString(key)
			net.WriteType(value)
		net.Broadcast()

		if (crew) then
			crew:AddMember(character, client)
		end

		hook.Run("CharacterVarChanged", character, key, oldVar, value)
	end
})

ix.util.IncludeDir(PLUGIN.folder.."/meta", true)
ix.util.Include(PLUGIN.folder.."/meta/recipe/sh_definition.lua")
ix.util.Include(PLUGIN.folder.."/recipes/sh_catalogue.lua")

ix.util.Include("cl_hooks.lua")
ix.util.Include("cl_plugin.lua")
ix.util.Include("sv_plugin.lua")
ix.util.Include("persistence/sv_structures.lua")

ix.crew:RegisterStructure("craftingStation", {
	name = "structureCraftingStation",
	description = "structureCraftingStationDesc",
	class = "ix_crafting_station",
	model = "models/niksacokica/furniture/furn_mandalorian_weapons_maintenance_station_base.mdl",
	limit = 1,
	minLevel = 1,
	permission = "manageCrew",
	cost = {materials = 40, rawMaterials = 120}
})

ix.crew:RegisterStructure("depot", {
	name = "structureDepot",
	description = "structureDepotDesc",
	class = "ix_crew_depot",
	model = "models/niksacokica/tech/tech_armory_locker.mdl"
})

ix.crew:RegisterStructure("mobileBase", {
	name = "structureMobileBase",
	description = "structureMobileBaseDesc",
	class = "ix_crew_mobile_base",
	model = "models/niksacokica/tech/tech_bounty_board_kiosk_pickup.mdl"
})

ix.crew:RegisterStructure("bountyPicker", {
	name = "structureBountyPicker",
	description = "structureBountyPickerDesc",
	class = "ix_crew_bounty_picker",
	model = "models/niksacokica/vendor/vendor_bounty_terminals_pickup.mdl"
})

ix.crew:RegisterStructure("bountyDropoff", {
	name = "structureBountyDropoff",
	description = "structureBountyDropoffDesc",
	class = "ix_crew_bounty_dropoff",
	model = "models/niksacokica/vendor/vendor_bounty_terminals_dropoff.mdl"
})

ix.crew:RegisterStructure("barDispenser", {
	name = "structureBarDispenser",
	description = "structureBarDispenserDesc",
	class = "ix_crew_bar_dispenser",
	model = "models/reizer_props/88th_cantina_bar/cantina_bar.mdl"
})

ix.crew:RegisterStructure("gearStation", {
	name = "structureGearStation",
	description = "structureGearStationDesc",
	class = "ix_crew_gear_station",
	model = "models/niksacokica/furniture/furn_mandalorian_jetpack_station.mdl"
})

function PLUGIN:InitializedPlugins()
	ix.inventory.Register("droppod", 11, 10)
	ix.inventory.Register("crewMOB", 4, 3)
	ix.inventory.Register("crewDepot", 1, 1)

	if (isfunction(ix.crew.RegisterStructurePlacements)) then
		ix.crew:RegisterStructurePlacements()
	end
end
