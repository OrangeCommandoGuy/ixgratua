ix.crew = ix.crew or {}
ix.crew.recipes = ix.crew.recipes or {}

ix.crew.dbRecipes = ix.crew.dbRecipes or {}
ix.crew.recipeDBIDs = ix.crew.recipeDBIDs or {}
ix.crew.recipeGenerations = ix.crew.recipeGenerations or {}

local RECIPE_AUTHORIZATION_TIMEOUT = 10
local RECIPE_EDITOR_DELAY = 0.5
local RECIPE_EDITOR_MAX_ID_LENGTH = 255
local RECIPE_EDITOR_MAX_NUMBER = 2147483647
local RECIPE_EDITOR_MAX_ITEMS = 256
local RECIPE_EDITOR_STRING_LIMITS = {name = 255, description = 8192, category = 255}

local recipeEditorOwner = {}
ix.crew.recipeEditorOwner = recipeEditorOwner

function ix.crew:CraftRecipe(crew, characterID, recipeID, callback, seal)
	if (!istable(crew) or !crew.CheckRecipeExecution) then return false, "crewNotInCrew" end

	local bCan, reason, def, depot = crew:CheckRecipeExecution(characterID, recipeID, seal)
	if (!bCan) then return false, reason end
	def = table.Copy(def)

	local cost, output = def.cost or {}, def.output or {}

	for itemID, amount in pairs(cost.items or {}) do
		if (amount > 0 and depot:RemoveItem(itemID, amount) != amount) then
			return false, "recipeNoItems"
		end
	end

	for i = 1, #ix.crew.RECIPE_MATERIALS do
		local key = ix.crew.RECIPE_MATERIALS[i]
		local need = tonumber(cost[key]) or 0
		if (need > 0) then
			depot:TakeMaterials(key, need)
		end
	end

	if ((tonumber(cost.credits) or 0) > 0) then
		depot:TakeCredits(cost.credits)
	end

	for i = 1, #ix.crew.RECIPE_MATERIALS do
		local key = ix.crew.RECIPE_MATERIALS[i]
		local gain = tonumber(output[key]) or 0
		if (gain > 0) then
			depot:AddMaterials(key, gain)
		end
	end

	if ((tonumber(output.credits) or 0) > 0) then
		depot:AddCredits(output.credits)
	end

	if (characterID and isfunction(crew.RecordResourceSpend)) then
		crew:RecordResourceSpend(characterID, ix.crew:RecipeResourceCost(def))
	end

	local remaining, bQueued, bFinished, bFailed = 0, false, false, false

	for _, amount in pairs(output.items or {}) do
		if (amount > 0) then
			remaining = remaining + 1
		end
	end

	local function Complete()
		if (!bQueued or bFinished or remaining > 0) then return end

		bFinished = true

		if (!bFailed) then
			if ((def.xpReward or 0) > 0 and isfunction(crew.AddXP)) then
				crew:AddXP(def.xpReward)
			end

			hook.Run("OnCrewRecipeCrafted", crew, def, characterID)
		end

		if (isfunction(callback)) then
			callback(!bFailed, bFailed and "recipeFailed" or nil)
		end
	end

	for itemID, amount in pairs(output.items or {}) do
		if (amount > 0) then
			local bReplied = false

			local function CompleteOutput(created)
				if (bReplied) then return end

				bReplied = true
				bFailed = bFailed or created != amount
				remaining = remaining - 1
				Complete()
			end

			local accepted = depot:AddItem(itemID, amount, nil, CompleteOutput)
			if (accepted != amount) then
				CompleteOutput(0)
			end
		end
	end

	bQueued = true
	Complete()

	return true
end

function ix.crew:RecipeToRow(def)
	return {
		id = def.id,
		name = def.name or def.id,
		description = def.description or "",
		category = def.category or "general",
		minLevel = math.max(1, math.floor(tonumber(def.minLevel) or 1)),
		craftTime = math.max(0, math.floor(tonumber(def.craftTime) or 0)),
		xpReward = math.max(0, math.floor(tonumber(def.xpReward) or 0)),
		sortOrder = math.floor(tonumber(def.sortOrder) or 0),
		enabled = (def.enabled == false) and 0 or 1,
		cost = util.TableToJSON(def.cost or {}),
		output = util.TableToJSON(def.output or {})
	}
end

function ix.crew:RowToRecipe(row)
	return {
		id = row.id,
		name = row.name,
		description = row.description,
		category = row.category,
		minLevel = tonumber(row.minLevel) or 1,
		craftTime = tonumber(row.craftTime) or 0,
		xpReward = tonumber(row.xpReward) or 0,
		sortOrder = tonumber(row.sortOrder) or 0,
		enabled = tonumber(row.enabled) != 0,
		cost = util.JSONToTable(row.cost or "") or {},
		output = util.JSONToTable(row.output or "") or {}
	}
end

function ix.crew:SaveRecipeRow(def)
	local row = ix.crew:RecipeToRow(def)
	local query

	if (ix.crew.recipeDBIDs[def.id]) then
		query = mysql:Update("ix_crew_recipes")
		query:Where("id", def.id)

		for column, value in pairs(row) do
			if (column != "id") then
				query:Update(column, value)
			end
		end
	else
		query = mysql:Insert("ix_crew_recipes")

		for column, value in pairs(row) do
			query:Insert(column, value)
		end

		ix.crew.recipeDBIDs[def.id] = true
	end

	query:Execute()
end

function ix.crew:LoadRecipes()
	local query = mysql:Select("ix_crew_recipes")
	query:Callback(function(result)
		if (istable(result)) then
			for _, row in ipairs(result) do
				local def = ix.crew:RowToRecipe(row)
				ix.crew:RegisterRecipe(def.id, def)
				ix.crew.dbRecipes[def.id] = ix.crew.recipes[def.id]
				ix.crew.recipeDBIDs[def.id] = true
			end
		end

		ix.crew:SyncRecipes()
	end)
	query:Execute()
end

function ix.crew:SyncRecipes(target)
	netstream.Start(target or player.GetAll(), "ixCrewRecipes", ix.crew.recipes)
end

function ix.crew:StoreRecipe(id, def)
	if (!isstring(id) or id == "" or !istable(def)) then
		return false, "recipeInvalid"
	end

	local bValid, reason = ix.crew:ValidateRecipe(def)
	if (!bValid) then
		return false, reason
	end

	ix.crew:RegisterRecipe(id, table.Copy(def))
	ix.crew.recipeGenerations[id] = (ix.crew.recipeGenerations[id] or 0) + 1
	ix.crew.dbRecipes[id] = ix.crew.recipes[id]
	ix.crew:SaveRecipeRow(ix.crew.recipes[id])
	ix.crew:SyncRecipes()

	return true
end

function ix.crew:DeleteRecipe(id)
	ix.crew.recipeGenerations[id] = (ix.crew.recipeGenerations[id] or 0) + 1
	ix.crew.recipes[id] = nil
	ix.crew.dbRecipes[id] = nil

	if (ix.crew.recipeDBIDs[id]) then
		ix.crew.recipeDBIDs[id] = nil

		local query = mysql:Delete("ix_crew_recipes")
		query:Where("id", id)
		query:Execute()
	end

	ix.crew:SyncRecipes()
end

local function SendRecipeEditor(client)
	local items = {}
	if (ix.item and istable(ix.item.list)) then
		for id, item in pairs(ix.item.list) do
			items[id] = item.name or id
		end
	end

	netstream.Start(client, "ixCrewRecipeEditorOpen", {
		recipes = ix.crew.dbRecipes,
		fields = ix.crew.RECIPE_FIELDS,
		materials = ix.crew.RECIPE_MATERIALS,
		items = items
	})
end

local function RecipeEditorIDIsValid(id)
	return isstring(id) and #id > 0 and #id <= RECIPE_EDITOR_MAX_ID_LENGTH and !id:find("%c")
end

local function SnapshotRecipeEditorPayload(id, def)
	if (!RecipeEditorIDIsValid(id) or !istable(def) or (def.id != nil and def.id != id)) then return end

	local clean = {}
	local fields = {id = true, cost = true, output = true}

	for _, field in ipairs(ix.crew.RECIPE_FIELDS) do
		local key, value = field.key, def[field.key]
		fields[key] = true

		if (value != nil) then
			if (field.type == "string") then
				if (!isstring(value) or #value > RECIPE_EDITOR_STRING_LIMITS[key]) then return end
			elseif (field.type == "number") then
				if (!isnumber(value) or math.abs(value) > RECIPE_EDITOR_MAX_NUMBER) then return end
			elseif (type(value) != "boolean") then
				return
			end

			clean[key] = value
		end
	end

	for key in pairs(def) do
		if (!fields[key]) then return end
	end

	for _, key in ipairs({"cost", "output"}) do
		local side = def[key]
		if (side == nil) then continue end
		if (!istable(side)) then return end

		local resources = {credits = true}

		for _, material in ipairs(ix.crew.RECIPE_MATERIALS) do
			resources[material] = true
		end

		local cleanSide = {}

		for resource, value in pairs(side) do
			if (resource == "items") then
				if (!istable(value)) then return end

				local items, count = {}, 0

				for itemID, amount in pairs(value) do
					count = count + 1

					if (count > RECIPE_EDITOR_MAX_ITEMS or !RecipeEditorIDIsValid(itemID)
						or !isnumber(amount) or amount > RECIPE_EDITOR_MAX_NUMBER) then return end

					items[itemID] = amount
				end

				cleanSide.items = items
			elseif (resources[resource] and isnumber(value) and value <= RECIPE_EDITOR_MAX_NUMBER) then
				cleanSide[resource] = value
			else
				return
			end
		end

		clean[key] = cleanSide
	end

	if (!ix.crew:ValidateRecipe(clean)) then return end

	return clean
end

local function RecipeEditorPayloadIsEqual(left, right)
	if (type(left) != type(right)) then return false end
	if (!istable(left)) then return left == right end

	for key, value in pairs(left) do
		if (!RecipeEditorPayloadIsEqual(value, right[key])) then return false end
	end

	for key in pairs(right) do
		if (left[key] == nil) then return false end
	end

	return true
end

local function RecipeEditorTargetIsCurrent(id, existing, snapshot, generation)
	if ((ix.crew.recipeGenerations[id] or 0) != generation) then return false end
	if (!rawequal(ix.crew:GetRecipe(id), existing)) then return false end
	if (!existing) then return true end

	return snapshot != nil and RecipeEditorPayloadIsEqual(snapshot, existing)
end

local function AuthorizeRecipeEditor(client, callback)
	if (!IsValid(client) or !client:IsPlayer()) then return end

	local now = CurTime()
	local pending = client.ixCrewRecipeAuthorization
	if ((client.ixNextCrewRecipeEditor or 0) > now
		or (pending and rawequal(pending.owner, recipeEditorOwner) and pending.deadline >= now)) then return end

	local request = {deadline = now + RECIPE_AUTHORIZATION_TIMEOUT, owner = recipeEditorOwner}
	client.ixCrewRecipeAuthorization = request
	client.ixNextCrewRecipeEditor = now + RECIPE_EDITOR_DELAY

	local character = client:GetCharacter()
	local characterID = character and character:GetID()
	local crew = client:HasCrew(true)
	local steamID, group = client:SteamID64(), client:GetUserGroup()
	local bAnswered = false

	CAMI.PlayerHasAccess(client, "Helix - Manage Crew Recipes", function(allowed)
		if (bAnswered) then return end

		bAnswered = true

		if (!IsValid(client) or !rawequal(ix.crew.recipeEditorOwner, recipeEditorOwner)
			or !rawequal(client.ixCrewRecipeAuthorization, request)) then return end

		client.ixCrewRecipeAuthorization = nil

		if (CurTime() > request.deadline or !client:IsPlayer() or client:SteamID64() != steamID
			or client:GetUserGroup() != group or !rawequal(client:GetCharacter(), character)
			or (character and character:GetID() != characterID) or !rawequal(client:HasCrew(true), crew)) then
			return
		end

		callback(allowed == true)
	end)
end

function ix.crew:GrantRecipeEditor(client)
	AuthorizeRecipeEditor(client, function(allowed)
		if (!allowed) then
			return client:NotifyLocalized("crewNoPermission")
		end

		SendRecipeEditor(client)
	end)
end

netstream.Hook("ixCrewRecipeEditorRequest", function(client)
	ix.crew:GrantRecipeEditor(client)
end)

netstream.Hook("ixCrewRecipeEditorSave", function(client, id, def)
	def = SnapshotRecipeEditorPayload(id, def)
	if (!def) then return end

	local existing = ix.crew:GetRecipe(id)
	local snapshot = existing and table.Copy(existing)
	local generation = ix.crew.recipeGenerations[id] or 0

	AuthorizeRecipeEditor(client, function(allowed)
		if (!allowed or !RecipeEditorTargetIsCurrent(id, existing, snapshot, generation)) then return end

		local bOk, reason = ix.crew:StoreRecipe(id, def)
		netstream.Start(client, "ixCrewRecipeEditorResult", bOk, bOk and id or reason)
	end)
end)

netstream.Hook("ixCrewRecipeEditorDelete", function(client, id)
	if (!RecipeEditorIDIsValid(id)) then return end

	local existing = ix.crew:GetRecipe(id)
	local snapshot = existing and table.Copy(existing)
	local generation = ix.crew.recipeGenerations[id] or 0

	AuthorizeRecipeEditor(client, function(allowed)
		if (!allowed or !RecipeEditorTargetIsCurrent(id, existing, snapshot, generation)) then return end

		ix.crew:DeleteRecipe(id)
		netstream.Start(client, "ixCrewRecipeEditorResult", true, id)
	end)
end)

hook.Add("PlayerLoadedCharacter", "ixCrewSyncRecipes", function(client)
	client.ixCrewRecipeAuthorization = nil
	ix.crew:SyncRecipes(client)
end)

hook.Add("PlayerDisconnected", "ixCrewRecipeEditorDisconnected", function(client)
	client.ixCrewRecipeAuthorization = nil
end)
