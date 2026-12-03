ITEM.name = "Adrenaline"
ITEM.model = Model("models/willardnetworks/skills/adrenaline.mdl")
ITEM.description = "A syringe filled with adrenaline. It provides temporary relief from medium pains."
ITEM.category = "Medical"
ITEM.width = 1
ITEM.height = 1
ITEM.useSound = "items/medshot4.wav"
ITEM.maxStackSize = 3
ITEM.healing = {
	painkillers = 60
}
ITEM.boosts = {
	agility = 4
}
ITEM.drug = {
	["sharpen"] = 5
}

ITEM.selfRevive = true
