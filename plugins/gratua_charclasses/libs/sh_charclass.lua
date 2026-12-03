ix.charclass = ix.charclass or {}
ix.charclass.list = ix.charclass.list or {}
ix.charclass.abilityList = ix.charclass.abilityList or {}

ix.charclass.coroutines = ix.charclass.coroutines or {}

ix.charclass.slots = {"first", "second", "ultimate"}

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

ix.char.RegisterVar("charClass", {
	default = "",
	field = "charClass",
	fieldType = ix.type.string,
	OnSet = function(self, classID)
		local class = ix.charclass.list[classID]
		if (!class) then
			ErrorNoHalt("[charclasses] Tried to set unknown class '"..tostring(classID).."'\n")
			return
		end

		local client = self:GetPlayer()
		if (!IsValid(client)) then return end

		self.vars.charClass = classID
		NetworkVarToOwner(self, "charClass")

		for _, slot in ipairs(ix.charclass.slots) do
			local abilityID = class[slot.."Ability"]
			if (abilityID) then
				self:SetAbilitySlot(slot, abilityID)
			end
		end

		if (ix.charstat.ApplyPassives) then
			ix.charstat.ApplyPassives(client)
		end
	end,
	OnGet = function(self, default)
		return self.vars.charClass
	end,
	OnValidate = function(self, value, data, client)
		if (value != nil and !isstring(value)) then
			return false, "unknownError"
		end
	end
})

ix.char.RegisterVar("abilitySlots", {
	default = {},
	field = "abilitySlots",
	fieldType = ix.type.text,
	OnSet = function(self, slots)
		local client = self:GetPlayer()
		if (!IsValid(client)) then return end

		self.vars.abilitySlots = slots
		NetworkVarToOwner(self, "abilitySlots")

		netstream.Start(client, "ixCharHUDUpdate")
	end,
	OnGet = function(self, default)
		return self.vars.abilitySlots
	end
})

function ix.charclass.RegisterClass(uniqueID, path)
	if (!isstring(uniqueID) or uniqueID == "") then
		ErrorNoHalt("[charclasses] Attempted to register a class without a valid uniqueID\n")
		return
	end

	CHARCLASS = ix.charclass.list[uniqueID] or setmetatable({}, ix.meta.charClass)
	CHARCLASS.uniqueID = uniqueID

	if (path) then
		CHARCLASS.name, CHARCLASS.description, CHARCLASS.icon = nil, nil, nil
		CHARCLASS.nameKey, CHARCLASS.descriptionKey = nil, nil
		CHARCLASS.firstAbility, CHARCLASS.secondAbility, CHARCLASS.ultimateAbility = nil, nil, nil
		CHARCLASS.modifiers, CHARCLASS.innateTraits, CHARCLASS.movement = nil, nil, nil

		ix.util.Include(path)
	end

	if (!isstring(CHARCLASS.icon)) then
		ErrorNoHalt("[charclasses] Class '"..uniqueID.."' has an invalid icon\n")
		CHARCLASS = nil
		return
	end

	CHARCLASS.modifiers = ix.charstat.NormalizeBlock(rawget(CHARCLASS, "modifiers"))
	CHARCLASS.innateTraits = istable(rawget(CHARCLASS, "innateTraits")) and CHARCLASS.innateTraits or {}
	CHARCLASS.movement = istable(rawget(CHARCLASS, "movement")) and CHARCLASS.movement or {}

	ix.charclass.abilityList[uniqueID] = ix.charclass.abilityList[uniqueID] or {}
	ix.charclass.list[uniqueID] = CHARCLASS

	CHARCLASS = nil
end

function ix.charclass.RegisterAbility(uniqueID, class, path)
	if (!isstring(uniqueID) or uniqueID == "") then
		ErrorNoHalt("[charclasses] Attempted to register an ability without a valid uniqueID\n")
		return
	end

	local classAbilities = ix.charclass.abilityList[class]
	if (!classAbilities) then
		ErrorNoHalt("[charclasses] Ability '"..uniqueID.."' belongs to unknown class '"..tostring(class).."'\n")
		return
	end

	ABILITY = classAbilities[uniqueID] or setmetatable({}, ix.meta.ability)
	ABILITY.uniqueID = uniqueID
	ABILITY.class = class

	if (path) then
		ix.util.Include(path)
	end

	ABILITY.name = ABILITY.name or "Unknown"
	ABILITY.description = ABILITY.description or "No desc"
	ABILITY.useItem = ABILITY.useItem or false
	ABILITY.cooldown = ABILITY.cooldown or 5
	ABILITY.gestureSequence = ABILITY.gestureSequence or ""
	ABILITY.activateSound = ABILITY.activateSound or ""
	ABILITY.reloadSound = ABILITY.reloadSound or ""
	ABILITY.cancelSound = ABILITY.cancelSound or ""
	ABILITY.icon = ABILITY.icon or "hfgjvs/jedi/lockedutility.png"
	ABILITY.bUltimate = ABILITY.bUltimate or false

	for eventName, callback in pairs(ABILITY.hooks) do
		hook.Add(eventName, "ixAbility."..class.."."..uniqueID, callback)
	end

	classAbilities[uniqueID] = ABILITY
	ABILITY = nil
end

function ix.charclass.ReduceCooldowns(client, amount)
	local character = IsValid(client) and client.GetCharacter and client:GetCharacter()
	if (!character) then return 0 end

	local class = character:GetCharClass()
	local reduced = 0

	for _, abilityID in pairs(character:GetAbilitySlots() or {}) do
		local ability = ix.charclass.GetAbility(class, abilityID)
		if (ability and ability:ReduceCooldown(client, amount)) then
			reduced = reduced + 1
		end
	end

	return reduced
end

function ix.charclass.GetAbility(class, id)
	local abilities = ix.charclass.abilityList[class]
	return abilities and abilities[id] or nil
end

function ix.charclass.GetAbilityTable(class)
	return ix.charclass.abilityList[class]
end

function ix.charclass.LoadClass(path)
	local uniqueID = path:match("sh_([_%w]+)%.lua")

	if (uniqueID) then
		ix.charclass.RegisterClass(uniqueID, path)
	end
end

function ix.charclass.LoadClassesFromDir(directory)
	for _, fileName in ipairs(file.Find(directory.."/*.lua", "LUA")) do
		ix.charclass.LoadClass(directory.."/"..fileName)
	end
end

function ix.charclass.LoadAbility(path, class)
	local uniqueID = path:match("sh_([_%w]+)%.lua")

	if (uniqueID) then
		ix.charclass.RegisterAbility(uniqueID, class, path)
	end
end

function ix.charclass.LoadAbilitiesFromDir(directory)
	local _, classDirs = file.Find(directory.."/*", "LUA")

	for _, class in ipairs(classDirs) do
		for _, fileName in ipairs(file.Find(directory.."/"..class.."/*.lua", "LUA")) do
			ix.charclass.LoadAbility(directory.."/"..class.."/"..fileName, class)
		end
	end
end
