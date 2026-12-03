ix.crew = ix.crew or {}
ix.crew.recipes = ix.crew.recipes or {}

netstream.Hook("ixCrewRecipes", function(recipes)
	if (!istable(recipes)) then return end
	for _, def in pairs(recipes) do
		setmetatable(def, ix.meta.crewRecipe)
	end

	ix.crew.recipes = recipes
end)
