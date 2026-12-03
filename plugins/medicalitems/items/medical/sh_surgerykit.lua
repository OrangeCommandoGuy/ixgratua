ITEM.name = "Surgical Kit"
ITEM.model = Model("models/willardnetworks/skills/surgicalkit.mdl")
ITEM.description = "A red pouch that unfolds to reveal an assortment of surgical tools. Used by medical professionals for immediate aid."
ITEM.category = "Medical"
ITEM.maxStackSize = 3
ITEM.width = 2
ITEM.height = 2
ITEM.useSound = "items/medshot4.wav"
ITEM.healing = {
	bandage = 65,
	disinfectant = 20,
	painkillers = 35
}
ITEM.junk = "comp_stitched_cloth"

ITEM.colorAppendix = {["blue"] = "You need another piece of stitched cloth to split this stack."}

ITEM.selfRevive = true
