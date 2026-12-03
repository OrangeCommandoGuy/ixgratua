ix.crew:RegisterRecipe("refine_scrap", {
	name = "@recipeRefineScrap",
	description = "@recipeRefineScrapDesc",
	category = "refine",
	minLevel = 1,
	craftTime = 5,
	xpReward = 10,
	sortOrder = 1,
	cost = {rawMaterials = 50},
	output = {materials = 10}
})

ix.crew:RegisterRecipe("refine_materials", {
	name = "@recipeRefineMaterials",
	description = "@recipeRefineMaterialsDesc",
	category = "refine",
	minLevel = 3,
	craftTime = 8,
	xpReward = 20,
	sortOrder = 2,
	cost = {materials = 30},
	output = {hqMaterials = 5}
})
