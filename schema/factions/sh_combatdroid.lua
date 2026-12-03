FACTION.name = "gcHkDroid"
FACTION.description = "gcUnlikeEarlierUnitsOfThe"
FACTION.color = Color(244, 163, 42)
FACTION.isDefault = true

FACTION.factionImage = "gratua/factions/2.png"
FACTION.selectImage = "gratua/factions/2.png"

FACTION.startAlignment = "dark"

FACTION.humanVoices = false
FACTION.noBeard = true
FACTION.ReadOptionDisabled = true
FACTION.noAppearances = true
FACTION.noBackground = true
FACTION.noGender = true
FACTION.noNeeds = true
FACTION.noGas = true
FACTION.noGenetics = true
FACTION.allLanguages = true
FACTION.noGenDesc = true

FACTION.models = {
	"models/arson/kotor/droids/hk_swtor_odd.mdl"
}

function FACTION:GetDefaultName(client)
	return "HK-55", true
end

function FACTION:OnCharacterCreated(client, character)
	local inventory = character:GetInventory()

end

function FACTION:OnTransferred(character)

end

FACTION_COMBATDROID = FACTION.index
