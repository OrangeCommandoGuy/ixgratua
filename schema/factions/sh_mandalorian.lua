FACTION.name = "gcMandalorian"
FACTION.description = "gcTheChildrenOfMandaloreAre"
FACTION.color = Color(232, 54, 42)
FACTION.isDefault = true

FACTION.factionImage = "gratua/factions/1.png"
FACTION.selectImage = "gratua/factions/1.png"

FACTION.startAlignment = "neutral"

FACTION.humanVoices = true
FACTION.noBeard = true
FACTION.ReadOptionDisabled = true
FACTION.noAppearances = true
FACTION.noBackground = true

FACTION.armorModel = {
	female = {
		"models/cuun/female_legion01_all_in_one.mdl",
		"models/cuun/female_cena.mdl",
		"models/cuun/female_bars.mdl",
		"models/cuun/female_devuelto.mdl"
	},
	male = {
		"models/cuun/blametest002.mdl",
		"models/cuun/male_z1kko.mdl",
		"models/cuun/male_fless0325.mdl",
		"models/cuun/male_izya.mdl",
		"models/cuun/male_pussycat.mdl"
	}
}

FACTION.baseModels = {
	female = "models/eoj/army_black/jtac_female.mdl",
	male = "models/eoj/army_black/jtac_male.mdl",
	bodygroups = {
		[2] = 1,
		[3] = 1,
		[4] = 1,
		[5] = 6,
		[6] = 1,
		[7] = 1,
		[10] = 2,
		[11] = 1,
		[12] = 1,
		[13] = 1
	}
}

function FACTION:OnCharacterCreated(client, character)
	local inventory = character:GetInventory()
	local background = character:GetBackground()

end

function FACTION:OnTransferred(character)

end

FACTION_MANDALORIAN = FACTION.index
