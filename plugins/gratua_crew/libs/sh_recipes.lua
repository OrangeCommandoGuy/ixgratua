CAMI.RegisterPrivilege({
	Name = "Helix - Manage Crew Recipes",
	MinAccess = "admin"
})

ix.crew = ix.crew or {}
ix.crew.recipes = ix.crew.recipes or {}

ix.crew.RECIPE_MATERIALS = {"rawMaterials", "materials", "hqMaterials"}
ix.crew.MATERIAL_MODELS = {
	rawMaterials = "models/niksacokica/debris/debris_droid_parts_hk51_arm.mdl",
	materials = "models/niksacokica/containers/con_crate_crystal_cylinder_closed.mdl",
	hqMaterials = "models/drugs/deathstick.mdl"
}
ix.crew.FABRICATOR_WIDTH = 1040
ix.crew.FABRICATOR_HEIGHT = 600
ix.crew.FABRICATOR_SLOTS = 4
ix.crew.FABRICATOR_VISIBLE_LAYERS = 4

local MATERIAL_PORTIONS = 4
local ITEM_KEY_PREFIX = "Item:"

ix.crew.RECIPE_FIELDS = {
	{key = "name", type = "string"},
	{key = "description", type = "string"},
	{key = "category", type = "string"},
	{key = "minLevel", type = "number"},
	{key = "craftTime", type = "number"},
	{key = "xpReward", type = "number"},
	{key = "sortOrder", type = "number"},
	{key = "enabled", type = "bool"}
}

local function IsFiniteNumber(value)
	return isnumber(value) and value == value and value > -math.huge and value < math.huge
end

local function ValidateSide(side)
	if (side == nil) then
		return true
	end

	if (!istable(side)) then
		return false
	end

	for i = 1, #ix.crew.RECIPE_MATERIALS do
		local v = side[ ix.crew.RECIPE_MATERIALS[i] ]
		if (v != nil and (!IsFiniteNumber(v) or v < 0)) then
			return false
		end
	end

	if (side.credits != nil and (!IsFiniteNumber(side.credits) or side.credits < 0)) then
		return false
	end

	if (side.items != nil) then
		if (!istable(side.items)) then
			return false
		end

		for itemID, amount in pairs(side.items) do
			if (!isstring(itemID) or !IsFiniteNumber(amount) or amount < 0 or amount != math.floor(amount)) then
				return false
			end

			local definition = ix.item and ix.item.list and ix.item.list[itemID]
			if (!definition or definition.isBag) then
				return false
			end
		end
	end

	return true
end

local function OptString(v)
	return v == nil or isstring(v)
end

local function OptNumber(v, floor)
	return v == nil or (IsFiniteNumber(v) and v >= (floor or 0))
end

function ix.crew:ValidateRecipe(def)
	if (!istable(def)) then
		return false, "recipeInvalid"
	end

	if (!OptString(def.name) or !OptString(def.description) or !OptString(def.category)) then
		return false, "recipeInvalid"
	end

	if (!OptNumber(def.minLevel, 1) or !OptNumber(def.craftTime, 0) or !OptNumber(def.xpReward, 0)) then
		return false, "recipeInvalid"
	end

	if (def.sortOrder != nil and !IsFiniteNumber(def.sortOrder)) then
		return false, "recipeInvalid"
	end

	if (def.enabled != nil and type(def.enabled) != "boolean") then
		return false, "recipeInvalid"
	end

	if (!ValidateSide(def.cost) or !ValidateSide(def.output)) then
		return false, "recipeInvalid"
	end

	return true
end

function ix.crew:RegisterRecipe(id, def)
	if (!isstring(id) or id == "") then
		return false
	end

	local bValid = ix.crew:ValidateRecipe(def)
	if (!bValid) then
		return false
	end

	def.id = id
	def.cost = def.cost or {}
	def.output = def.output or {}
	def.minLevel = math.max(1, math.floor(tonumber(def.minLevel) or 1))
	def.name = isstring(def.name) and def.name or id
	def.description = isstring(def.description) and def.description or ""
	def.category = isstring(def.category) and def.category or "general"
	def.craftTime = math.max(0, math.floor(tonumber(def.craftTime) or 0))
	def.xpReward = math.max(0, math.floor(tonumber(def.xpReward) or 0))
	def.sortOrder = math.floor(tonumber(def.sortOrder) or 0)
	def.enabled = def.enabled != false

	setmetatable(def, ix.meta.crewRecipe)
	ix.crew.recipes[id] = def

	return def
end

function ix.crew:GetRecipe(id)
	return id and ix.crew.recipes[id] or nil
end

function ix.crew:GetRecipes()
	return ix.crew.recipes
end

function ix.crew:GetFabricatorRecipes()
	local plans = {}

	for _, def in pairs(ix.crew.recipes) do
		if (def.enabled) then
			plans[#plans + 1] = def
		end
	end

	table.sort(plans, function(a, b)
		if (a.sortOrder != b.sortOrder) then return a.sortOrder < b.sortOrder end
		return a.id < b.id
	end)

	return plans
end

function ix.crew:GetFabricatorParts(side)
	local parts = {}
	side = side or {}

	for _, kind in ipairs(ix.crew.RECIPE_MATERIALS) do
		local amount = side[kind]
		if (amount and amount > 0) then
			parts[#parts + 1] = {key = kind, kind = kind, amount = amount}
		end
	end

	if (side.credits and side.credits > 0) then
		parts[#parts + 1] = {key = "credits", kind = "credits", amount = side.credits}
	end

	local ids = {}

	for id, amount in pairs(side.items or {}) do
		if (amount > 0) then
			ids[#ids + 1] = id
		end
	end

	table.sort(ids)

	for _, id in ipairs(ids) do
		parts[#parts + 1] = {key = ITEM_KEY_PREFIX..id, kind = "item", id = id, amount = side.items[id]}
	end

	return parts
end

function ix.crew.GetFabricatorWireKey(key)
	if (key:sub(1, #ITEM_KEY_PREFIX) == ITEM_KEY_PREFIX) then
		return ITEM_KEY_PREFIX..util.SHA256(key)
	end

	return key
end

function ix.crew.GetFabricatorPortion(part)
	return part.id and 1 or math.max(1, math.ceil(part.amount / MATERIAL_PORTIONS))
end

function ix.crew.IsFabricatorMatReady(parts, staged)
	for _, part in ipairs(parts) do
		if (staged[part.key] != part.amount) then return false end
	end

	return true
end

function ix.crew:RecipeResourceCost(def)
	if (!istable(def) or !istable(def.cost)) then
		return 0
	end

	local cost = def.cost
	local total = tonumber(cost.credits) or 0

	for i = 1, #ix.crew.RECIPE_MATERIALS do
		total = total + (tonumber(cost[ ix.crew.RECIPE_MATERIALS[i] ]) or 0)
	end

	return total
end

local function NetItemCount(depot, def)
	local count = ix.crew:GetDepotItemCount(depot)
	local cost, output = def.cost or {}, def.output or {}

	for _, amount in pairs(cost.items or {}) do
		count = count - amount
	end

	for _, amount in pairs(output.items or {}) do
		count = count + amount
	end

	return count
end

function ix.crew:CanCraft(crew, recipeID)
	local def = ix.crew:GetRecipe(recipeID)
	if (!def) then
		return false, "recipeUnknown"
	end

	local bValid, reason = ix.crew:ValidateRecipe(def)
	if (!bValid) then
		return false, reason
	end

	if (def.enabled == false) then
		return false, "recipeDisabled"
	end

	if (!istable(crew)) then
		return false, "crewNotInCrew"
	end

	if ((tonumber(crew.level) or 1) < (def.minLevel or 1)) then
		return false, "recipeLevelLocked"
	end

	local depot = ix.crew.depotList[crew.id]
	if (!depot) then
		return false, "recipeNoDepot"
	end

	if (!depot.ready) then
		return false, "depotSyncing"
	end

	local cost = def.cost or {}

	for i = 1, #ix.crew.RECIPE_MATERIALS do
		local key = ix.crew.RECIPE_MATERIALS[i]
		local need = tonumber(cost[key]) or 0
		if (need > 0 and (tonumber(depot[key]) or 0) < need) then
			return false, "recipeNoResources"
		end
	end

	if ((tonumber(cost.credits) or 0) > 0 and (tonumber(depot.credits) or 0) < cost.credits) then
		return false, "recipeNoCredits"
	end

	for itemID, amount in pairs(cost.items or {}) do
		if (amount > 0 and ix.crew:GetDepotItemCountByID(depot, itemID) < amount) then
			return false, "recipeNoItems"
		end
	end

	if (NetItemCount(depot, def) > ix.config.Get("crewItemCapacity", 100)) then
		return false, "recipeDepotFull"
	end

	return true
end
