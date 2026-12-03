ITEM.name = "First Aid Kit"
ITEM.model = Model("models/willardnetworks/skills/medkit.mdl")
ITEM.description = "A small red bag with a decent and immediate response to health issues."
ITEM.category = "Medical"
ITEM.width = 3
ITEM.height = 2
ITEM.useSound = "items/medshot4.wav"
ITEM.maxStackSize = 3
ITEM.healing = {
	bandage = 50,
	disinfectant = 10,
	painkillers = 25
}
ITEM.junk = "comp_stitched_cloth"

ITEM.colorAppendix = {["blue"] = "You need another piece of stitched cloth to split this stack."}

ITEM.selfRevive = true
