ix.crew = ix.crew or {}
ix.crew.structures = ix.crew.structures or {}

ix.crew.STRUCTURE_COSTS = {"rawMaterials", "materials", "hqMaterials", "credits"}
ix.crew.STRUCTURE_ROTATION_STEP = 5

function ix.crew.IsFiniteBuilderNumber(value)
	return isnumber(value) and value == value and value > -math.huge and value < math.huge
end

function ix.crew.SanitizeStructureProgress(value, default)
	value = tonumber(value)

	if (!ix.crew.IsFiniteBuilderNumber(value)) then
		return default
	end

	return math.Clamp(value, 0, 1)
end

local DEFAULTS = {
	limit = 1,
	minLevel = 1,
	permission = "manageCrew",
	class = "ix_crew_structure"
}

function ix.crew:ValidateStructure(def)
	if (!istable(def)) then
		return false, "definition must be a table"
	end

	if (def.class != nil and (!isstring(def.class) or def.class == "")) then
		return false, "class must be a non-empty string"
	end

	if (!isstring(def.model) or def.model == "") then
		return false, "model must be a non-empty string"
	end

	if (def.OnUse != nil and !isfunction(def.OnUse)) then
		return false, "OnUse must be a function"
	end

	for _, key in ipairs({"buildTime", "demolishTime"}) do
		if (def[key] != nil and (!ix.crew.IsFiniteBuilderNumber(def[key]) or def[key] <= 0)) then
			return false, key.." must be a finite positive number"
		end
	end

	for _, key in ipairs({"allowWalls", "allowCeilings"}) do
		if (def[key] != nil and !isbool(def[key])) then
			return false, key.." must be a boolean"
		end
	end

	if (def.limit != nil and (!isnumber(def.limit) or def.limit < 1)) then
		return false, "limit must be at least 1"
	end

	if (def.minLevel != nil and (!isnumber(def.minLevel) or def.minLevel < 1)) then
		return false, "minLevel must be at least 1"
	end

	if (def.permission != nil and !ix.crew:IsPermission(def.permission)) then
		return false, "unknown permission: "..tostring(def.permission)
	end

	if (def.cost != nil) then
		if (!istable(def.cost)) then
			return false, "cost must be a table"
		end

		for key, value in pairs(def.cost) do
			if (!table.HasValue(ix.crew.STRUCTURE_COSTS, key)) then
				return false, "unknown cost key: "..tostring(key)
			end

			if (!isnumber(value) or value < 0) then
				return false, "cost."..key.." must be a non-negative number"
			end
		end
	end

	return true
end

function ix.crew:RegisterStructure(id, def)
	if (!isstring(id) or id == "") then
		ErrorNoHalt("[gratua] structure id must be a non-empty string\n")

		return false
	end

	local bValid, err = ix.crew:ValidateStructure(def)
	if (!bValid) then
		ErrorNoHalt("[gratua] structure '"..id.."' rejected: "..tostring(err).."\n")

		return false
	end

	local stored = {}

	for k, v in pairs(def) do
		stored[k] = v
	end

	stored.id = id
	stored.cost = istable(def.cost) and table.Copy(def.cost) or {}

	for key, value in pairs(DEFAULTS) do
		if (stored[key] == nil) then
			stored[key] = value
		end
	end

	ix.crew.structures[id] = stored

	return true
end

function ix.crew:GetStructure(id)
	return ix.crew.structures[id]
end

function ix.crew:GetPlacedStructures(crewData)
	if (!istable(crewData) or !istable(crewData.structures)) then
		return {}
	end

	return crewData.structures
end

function ix.crew:CountStructures(crewData, structureID)
	local count = 0

	for _, placed in pairs(self:GetPlacedStructures(crewData)) do
		if (placed.id == structureID) then
			count = count + 1
		end
	end

	return count
end

function ix.crew:GetOldestStructure(crewData, structureID)
	local oldestUID, oldestAt

	for uid, placed in pairs(self:GetPlacedStructures(crewData)) do
		if (placed.id == structureID) then
			local at = tonumber(placed.placedAt) or 0

			if (!oldestAt or at < oldestAt) then
				oldestUID, oldestAt = uid, at
			end
		end
	end

	return oldestUID
end

function ix.crew:StructureAffordable(depot, def)
	if (!istable(depot) or !istable(def)) then
		return false
	end

	for key, amount in pairs(def.cost or {}) do
		if ((tonumber(depot[key]) or 0) < amount) then
			return false
		end
	end

	return true
end

function ix.crew:CanPlaceStructure(crewData, depot, characterID, structureID)
	local def = self:GetStructure(structureID)

	if (!def) then
		return false, "structureUnknown"
	end

	if (!istable(crewData)) then
		return false, "crewNotInCrew"
	end

	if ((tonumber(crewData.level) or 1) < def.minLevel) then
		return false, "structureLevelLocked"
	end

	if (!self:DataMemberHasPermission(crewData, characterID, def.permission)) then
		return false, "crewNoPermission"
	end

	if (!self:StructureAffordable(depot, def)) then
		return false, "structureCannotAfford"
	end

	return true
end

function ix.crew:GetMobileBase(crewData)
	if (!istable(crewData)) then
		return
	end

	if (CLIENT) then
		for _, entity in ipairs(ents.FindByClass("ix_crew_mobile_base")) do
			if (IsValid(entity) and entity:GetOwnerCrew() == crewData.id
				and entity:IsConstructed() and entity:GetDemolitionProgress() <= 0) then
				return entity
			end
		end

		return
	end

	for uid, placed in pairs(crewData.structures or {}) do
		if (placed.id == "mobileBase") then
			local entity = self.structureEntities and self.structureEntities[uid]

			if (IsValid(entity)
				and entity:GetClass() == "ix_crew_mobile_base"
				and entity:GetOwnerCrew() == crewData.id
				and entity:IsConstructed() and entity:GetDemolitionProgress() <= 0) then
				return entity
			end
		end
	end
end

function ix.crew:CanPlaceStructureAt(crewData, structureID, pos)
	if (!istable(crewData)) then
		return false, "crewNotInCrew"
	end

	if (structureID == "mobileBase") then
		return true
	end

	local mobileBase = self:GetMobileBase(crewData)
	if (!IsValid(mobileBase)) then
		return false, "structureNeedsMobileBase"
	end

	if (pos != nil and (!isvector(pos) or !mobileBase:ContainsStructurePosition(pos))) then
		return false, "structureOutsideMobileBase"
	end

	return true
end

function ix.crew:RegisterStructurePlacements()
	if (!ix.placement) then
		return
	end

	for id, def in pairs(ix.crew.structures) do
		ix.placement.Register("crewStructure:"..id, {
			inputProfile = "builder",
			class = def.class,
			model = def.model,
			name = def.name,
			maxDistance = def.maxDistance or 400,
			rotationStep = ix.crew.STRUCTURE_ROTATION_STEP,
			allowWalls = def.allowWalls,
			allowCeilings = def.allowCeilings,
			capabilities = {rotate = true, snap = true, collision = true, axis = true},
			CanStart = function(client)
				return ix.crew:ValidateStructurePlacement(client, id)
			end,
			OnValidate = function(client, pos)
				return ix.crew:ValidateStructurePlacement(client, id, pos)
			end,
			OnGhostThink = function(ghost, state)
				local client = LocalPlayer()
				local crew = IsValid(client) and client:GetCharacter() and client:HasCrew(true)
				local bAllowed, reason = ix.crew:CanPlaceStructureAt(crew, id, ghost:GetPos())

				if (!bAllowed) then
					state.bValid = false
					state.invalidReason = reason
				end
			end,
			OnPlace = function(client, pos, ang)
				local entity, reason = ix.crew:PlaceStructure(client, pos, ang, id)

				if (!entity and reason) then
					client:NotifyLocalized(reason)
				end

				return entity
			end
		})
	end
end
