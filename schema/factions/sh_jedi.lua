FACTION.name = "gcJedi"
FACTION.description = "gcAMemberOfTheNow"
FACTION.color = Color(47, 195, 214)
FACTION.isDefault = true

FACTION.factionImage = "gratua/factions/3.png"
FACTION.selectImage = "gratua/factions/3.png"

FACTION.startAlignment = "light"

FACTION.humanVoices = true
FACTION.noBeard = true
FACTION.ReadOptionDisabled = true
FACTION.noAppearances = true
FACTION.noBackground = true

FACTION.models = {
	female = {
		"models/cuun/legaz.mdl"
	},
	male = {
		"models/cuun/citizens/male_pussycat.mdl"
	}
}

function FACTION:OnCharacterCreated(client, character)
	local inventory = character:GetInventory()
	local background = character:GetBackground()
end

function FACTION:OnTransferred(character)

end

FACTION_JEDI = FACTION.index
