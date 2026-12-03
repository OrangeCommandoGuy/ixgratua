ix.trait = ix.trait or {}
ix.trait.list = ix.trait.list or {}
ix.trait.byCategory = ix.trait.byCategory or {}
ix.trait.triggers = ix.trait.triggers or {}
ix.trait.methods = ix.trait.methods or {}
ix.trait.methodUsed = ix.trait.methodUsed or {}

local function CharacterOf(client)
	if (!IsValid(client) or !client.GetCharacter) then
		return nil
	end

	return client:GetCharacter()
end

function ix.trait.AddTrigger(eventName, method, playerArg)
	playerArg = playerArg or 1
	ix.trait.methods[method] = true
	ix.trait.triggers[#ix.trait.triggers + 1] = {event = eventName, method = method}

	hook.Add(eventName, "ixTraitTrigger."..eventName.."."..method, function(...)
		if (!ix.trait.methodUsed[method]) then return end

		local client

		if (isfunction(playerArg)) then
			client = playerArg(...)
		else
			client = select(playerArg, ...)
		end

		local character = CharacterOf(client)
		if (!character) then return end

		for traitID in pairs(character:GetTraits()) do
			local trait = ix.trait.list[traitID]
			local callback = trait and trait[method]
			if (callback) then
				callback(trait, character, client, ...)
			end
		end
	end)
end

function ix.trait.AddQuery(method)
	ix.trait.methods[method] = true
end

function ix.trait.QueryAny(client, method, ...)
	if (!ix.trait.methodUsed[method]) then return false end

	local character = CharacterOf(client)
	if (!character) then return false end

	for traitID in pairs(character:GetTraits()) do
		local trait = ix.trait.list[traitID]
		local callback = trait and trait[method]

		if (callback and callback(trait, character, client, ...) == true) then
			return true
		end
	end

	return false
end

function ix.trait.QueryScale(client, method, ...)
	if (!ix.trait.methodUsed[method]) then return 1 end

	local character = CharacterOf(client)
	if (!character) then return 1 end

	local scale = 1

	for traitID in pairs(character:GetTraits()) do
		local trait = ix.trait.list[traitID]
		local callback = trait and trait[method]
		if (callback) then
			scale = scale * (tonumber(callback(trait, character, client, ...)) or 1)
		end
	end

	return scale
end

local function NetworkVarToOwner(character, key)
	local client = character:GetPlayer()
	if (IsValid(client)) then
		net.Start("ixCharacterVarChanged")
		net.WriteUInt(character:GetID(), 32)
		net.WriteString(key)
		net.WriteType(character.vars[key])
		net.Send(client)
	end
end

ix.char.RegisterVar("traitData", {
	default = {},
	field = "traitData",
	fieldType = ix.type.text,
	bNoDisplay = true,
	OnSet = function(self, traits)
		local client = self:GetPlayer()
		if (!IsValid(client)) then return end

		self.vars.traitData = traits
		NetworkVarToOwner(self, "traitData")
	end,
	OnGet = function(self, default)
		return self.vars.traitData or default or {}
	end,
	OnValidate = function(self, value, data, client)
		if (value == nil) then return end

		if (!istable(value)) then
			return false, "unknownError"
		end

		local ids = {}

		for _, traitID in ipairs(value) do
			if (!isstring(traitID)) then
				return false, "unknownError"
			end

			ids[#ids + 1] = traitID
		end

		local levels = istable(data.skillLevels) and data.skillLevels or {}
		local factionTable = ix.faction and ix.faction.Get and ix.faction.Get(data.faction)

		local ok, errKey, errArg = ix.trait.ValidateSelection(ids, {
			bCreation = true,
			points = ix.config.Get("traitCreationPoints", 3),
			maxCount = ix.config.Get("traitCreationMax", 5),
			class = data.charClass,
			faction = factionTable and factionTable.uniqueID or nil,
			have = {},
			GetSkillLevel = function(skillID)
				local level = tonumber(levels[skillID])
				if (level != nil) then
					return level
				end

				local skill = ix.skill.Get(skillID)
				return skill and skill.startingLevel or 0
			end
		})

		if (!ok) then
			return false, errKey, errArg
		end

		local stored = {}

		for _, traitID in ipairs(ids) do
			stored[traitID] = {src = "creation", at = os.time()}
		end

		return stored
	end
})

if (SERVER and ix.db and ix.db.AddToSchema) then
	ix.db.AddToSchema("ix_characters", "traitData", ix.type.text)
end

function ix.trait.Get(uniqueID)
	return ix.trait.list[uniqueID]
end

function ix.trait.GetByCategory(category)
	return ix.trait.byCategory[category] or {}
end

function ix.trait.RegisterTrait(uniqueID, category, path)
	if (!isstring(uniqueID) or uniqueID == "") then
		ErrorNoHalt("[traits] Attempted to register a trait without a valid uniqueID\n")
		return
	end

	TRAIT = ix.trait.list[uniqueID] or setmetatable({}, ix.meta.trait)
	TRAIT.uniqueID = uniqueID
	TRAIT.category = category

	if (path) then
		TRAIT.name, TRAIT.description, TRAIT.icon = nil, nil, nil
		TRAIT.nameKey, TRAIT.descriptionKey = nil, nil
		TRAIT.cost, TRAIT.bCreation = nil, nil
		TRAIT.requirements, TRAIT.excludes = nil, nil
		TRAIT.modifiers, TRAIT.movement = nil, nil

		for method in pairs(ix.trait.methods) do
			TRAIT[method] = nil
		end

		ix.util.Include(path)
	end

	TRAIT.name = TRAIT.name or "Unknown"
	TRAIT.description = TRAIT.description or ""
	TRAIT.icon = TRAIT.icon or ""
	TRAIT.cost = tonumber(TRAIT.cost) or 1
	TRAIT.bCreation = TRAIT.bCreation == true
	TRAIT.requirements = istable(rawget(TRAIT, "requirements")) and TRAIT.requirements or {}
	TRAIT.excludes = istable(rawget(TRAIT, "excludes")) and TRAIT.excludes or {}
	TRAIT.movement = istable(rawget(TRAIT, "movement")) and TRAIT.movement or {}
	TRAIT.modifiers = ix.charstat.NormalizeBlock(TRAIT.modifiers)

	for method in pairs(ix.trait.methods) do
		if (rawget(TRAIT, method)) then
			ix.trait.methodUsed[method] = true
		end
	end

	ix.trait.byCategory[category] = ix.trait.byCategory[category] or {}
	ix.trait.byCategory[category][uniqueID] = TRAIT
	ix.trait.list[uniqueID] = TRAIT

	TRAIT = nil
end

function ix.trait.LoadTrait(path, category)
	local uniqueID = path:match("sh_([_%w]+)%.lua")

	if (uniqueID) then
		ix.trait.RegisterTrait(uniqueID, category, path)
	end
end

function ix.trait.LoadTraitsFromDir(directory)
	local _, categoryDirs = file.Find(directory.."/*", "LUA")

	for _, category in ipairs(categoryDirs) do
		for _, fileName in ipairs(file.Find(directory.."/"..category.."/*.lua", "LUA")) do
			ix.trait.LoadTrait(directory.."/"..category.."/"..fileName, category)
		end
	end
end

function ix.trait.CheckRequirements(trait, ctx, chosen)
	chosen = chosen or {}
	local have = ctx.have or {}

	for _, otherID in ipairs(trait.excludes) do
		if (chosen[otherID] or have[otherID]) then
			local other = ix.trait.list[otherID]
			return false, "traitExcluded", other and other:GetName() or otherID
		end
	end

	for traitID, other in pairs(ix.trait.list) do
		if ((chosen[traitID] or have[traitID]) and traitID != trait.uniqueID
			and table.HasValue(other.excludes, trait.uniqueID)) then
			return false, "traitExcluded", other:GetName()
		end
	end

	local req = trait.requirements

	for _, requiredID in ipairs(req.traits or {}) do
		if (!chosen[requiredID] and !have[requiredID]) then
			local required = ix.trait.list[requiredID]
			return false, "traitMissingTrait", required and required:GetName() or requiredID
		end
	end

	for skillID, minLevel in pairs(req.skills or {}) do
		local level = ctx.GetSkillLevel and ctx.GetSkillLevel(skillID) or 0

		if (level < minLevel) then
			local skill = ix.skill.Get(skillID)
			return false, "traitMissingSkill", skill and skill:GetName() or skillID
		end
	end

	if (istable(req.classes) and #req.classes > 0 and !table.HasValue(req.classes, ctx.class)) then
		return false, "traitWrongClass", trait:GetName()
	end

	if (istable(req.factions) and #req.factions > 0 and !table.HasValue(req.factions, ctx.faction)) then
		return false, "traitWrongFaction", trait:GetName()
	end

	return true
end

function ix.trait.ValidateSelection(ids, ctx)
	ctx = ctx or {}
	local have = ctx.have or {}
	local chosen = {}
	local ordered = {}
	local totalCost = 0

	for _, traitID in ipairs(ids or {}) do
		if (chosen[traitID]) then continue end

		local trait = ix.trait.list[traitID]
		if (!trait) then
			return false, "traitUnknown", tostring(traitID)
		end

		if (have[traitID]) then
			return false, "traitAlreadyOwned", trait:GetName()
		end

		if (ctx.bCreation and !trait.bCreation) then
			return false, "traitNotCreation", trait:GetName()
		end

		chosen[traitID] = true
		ordered[#ordered + 1] = trait
		totalCost = totalCost + trait.cost
	end

	for _, trait in ipairs(ordered) do
		local ok, errKey, errArg = ix.trait.CheckRequirements(trait, ctx, chosen)
		if (!ok) then
			return false, errKey, errArg
		end
	end

	if (ctx.bCreation) then
		if (ctx.maxCount and #ordered > ctx.maxCount) then
			return false, "traitTooMany", ctx.maxCount
		end

		if (ctx.points and totalCost > ctx.points) then
			return false, "traitOverBudget", ctx.points
		end
	end

	return true
end

function ix.trait.BuildCharacterContext(character, bCreation)
	local have = {}

	for traitID in pairs(character:GetTraits() or {}) do
		have[traitID] = true
	end

	local class = character:GetCharClass()
	local factionTable = ix.faction and ix.faction.Get and ix.faction.Get(character:GetFaction())

	return {
		bCreation = bCreation == true,
		class = (class != "" and class) or nil,
		faction = factionTable and factionTable.uniqueID or nil,
		have = have,
		GetSkillLevel = function(skillID)
			return character:GetSkillLevel(skillID)
		end
	}
end

function ix.trait.CanGrant(character, traitID)
	local trait = ix.trait.list[traitID]
	if (!trait) then
		return false, "traitUnknown", tostring(traitID)
	end

	local ctx = ix.trait.BuildCharacterContext(character)

	if (ctx.have[traitID]) then
		return false, "traitAlreadyOwned", trait:GetName()
	end

	return ix.trait.CheckRequirements(trait, ctx)
end

ix.trait.AddTrigger("MeleeHit", "OnMeleeHit")
ix.trait.AddTrigger("MeleePostureBreak", "OnPostureBreak")
ix.trait.AddTrigger("MeleeSlam", "OnMeleeSlam")
ix.trait.AddTrigger("ProjectileHitGroup", "OnProjectileHitGroup")
ix.trait.AddTrigger("PostEntityTakeDamage", "OnTakeDamage")
ix.trait.AddTrigger("PostEntityTakeDamage", "OnDealtDamage", function(_, damage)
	return damage and damage.GetAttacker and damage:GetAttacker()
end)
ix.trait.AddTrigger("OnPlayerDowned", "OnDowned")
ix.trait.AddTrigger("OnPlayerRevived", "OnRevived")
ix.trait.AddTrigger("PlayerFootstepEmitted", "OnFootstep")

ix.trait.AddQuery("IsImmuneToStatus")
ix.trait.AddQuery("ResistsPostureBreak")
