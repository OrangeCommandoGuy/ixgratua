ITEM.name = "Bottle of Disinfectant"
ITEM.model = Model("models/props_junk/glassjug01.mdl")
ITEM.description = "A bottle of disinfectant, used to cleanse wounds of bacteria."
ITEM.category = "Medical"
ITEM.width = 1
ITEM.height = 1
ITEM.maxStackSize = 6
ITEM.healing = {
	disinfectant = 4
}
ITEM.junk = "comp_plastic"

ITEM.colorAppendix = {["blue"] = "You need another plastic bottle to split this stack."}
