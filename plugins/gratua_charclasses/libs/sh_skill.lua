ix.skill = ix.skill or {}
ix.skill.list = ix.skill.list or {}
ix.skill.byAttribute = ix.skill.byAttribute or {}

ix.skill.ATTRIBUTES = {
	fis = {id = "fis", ru = "dlgvAttrFis",     aur = "PHYSIQUE",  color = "red",    order = 1},
	mot = {id = "mot", ru = "dlgvAttrMot",  aur = "MOTORICS",  color = "amber",  order = 2},
	psy = {id = "psy", ru = "dlgvAttrPsy",    aur = "PSYCHE",    color = "purple", order = 3},
	int = {id = "int", ru = "classIntellect", aur = "INTELLECT", color = "cyan",   order = 4}
}

ix.skill.ATTR_ORDER = {"fis", "mot", "psy", "int"}

ix.skill.D2 = {
	[2] = 1,
	[3] = 2,
	[4] = 3,
	[5] = 4,
	[6] = 5,
	[7] = 6,
	[8] = 5,
	[9] = 4,
	[10] = 3,
	[11] = 2,
	[12] = 1
}

function ix.skill.Odds(target, modifier)
	local need = math.ceil((tonumber(target) or 0) - (tonumber(modifier) or 0))
	local count = 0

	for sum = 2, 12 do
		if (sum >= need) then
			count = count + ix.skill.D2[sum]
		end
	end

	return math.floor(math.Clamp(count / 36, 1 / 36, 35 / 36) * 100 + 0.5)
end

function ix.skill.AssistBonus(assistAttr, checkAttr)
	return (assistAttr == checkAttr) and 2 or 1
end

function ix.skill.Resolve(d1, d2, modifier, target)
	d1 = math.Clamp(math.floor(tonumber(d1) or 1), 1, 6)
	d2 = math.Clamp(math.floor(tonumber(d2) or 1), 1, 6)

	local sum = d1 + d2
	local total = sum + (tonumber(modifier) or 0)
	local crit = (d1 == 6 and d2 == 6)
	local botch = (d1 == 1 and d2 == 1)
	local ok = crit or (!botch and total >= (tonumber(target) or 0))

	return {
		d1 = d1,
		d2 = d2,
		sum = sum,
		total = total,
		crit = crit,
		botch = botch,
		ok = ok
	}
end

function ix.skill.RollDice()
	return math.random(1, 6), math.random(1, 6)
end

ix.skill.DIFFICULTY = {
	{min = 0,  ru = "classTrivial", aur = "TRIVIAL"},
	{min = 7,  ru = "classEasy",      aur = "EASY"},
	{min = 9,  ru = "classMedium",     aur = "MEDIUM"},
	{min = 11, ru = "classHard",     aur = "HARD"},
	{min = 13, ru = "classFormidable",      aur = "FORMIDABLE"},
	{min = 15, ru = "classHeroic", aur = "HEROIC"}
}

function ix.skill.Difficulty(target)
	target = tonumber(target) or 0

	local band = ix.skill.DIFFICULTY[1]

	for _, b in ipairs(ix.skill.DIFFICULTY) do
		if (target >= b.min) then
			band = b
		end
	end

	return band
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

function ix.skill.ValidateCreation(levels, points, cap)
	local spent = 0

	for skillID, level in pairs(levels) do
		local skill = ix.skill.Get(skillID)
		if (!skill) then
			return false, "skillUnknown", tostring(skillID)
		end

		level = tonumber(level)

		if (!level or level != math.floor(level)) then
			return false, "unknownError"
		end

		if (level < skill.startingLevel or level > math.min(cap, skill.maxLevel)) then
			return false, "skillLevelInvalid", skill:GetName()
		end

		spent = spent + (level - skill.startingLevel)
	end

	if (spent > points) then
		return false, "skillOverBudget", points
	end

	return true
end

ix.char.RegisterVar("skillLevels", {
	default = {},
	field = "skillLevels",
	fieldType = ix.type.text,
	bNoDisplay = true,
	OnSet = function(self, levels)
		local client = self:GetPlayer()
		if (!IsValid(client)) then return end

		self.vars.skillLevels = levels
		NetworkVarToOwner(self, "skillLevels")
	end,
	OnGet = function(self, default)
		return self.vars.skillLevels or default or {}
	end,
	OnValidate = function(self, value, data, client)
		if (value == nil) then return end

		if (!istable(value)) then
			return false, "unknownError"
		end

		local ok, errKey, errArg = ix.skill.ValidateCreation(
			value,
			ix.config.Get("skillCreationPoints", 8),
			ix.config.Get("skillCreationCap", 4)
		)

		if (!ok) then
			return false, errKey, errArg
		end
	end,
	OnAdjust = function(self, client, data, value, newData)
		if (!istable(value)) then return end

		local levels = {}

		for skillID, level in pairs(value) do
			levels[skillID] = math.floor(tonumber(level) or 0)
		end

		newData.skillLevels = levels
	end
})

if (SERVER and ix.db and ix.db.AddToSchema) then
	ix.db.AddToSchema("ix_characters", "skillLevels", ix.type.text)
end

function ix.skill.Get(uniqueID)
	return ix.skill.list[uniqueID]
end

function ix.skill.GetByAttribute(attribute)
	return ix.skill.byAttribute[attribute] or {}
end

function ix.skill.RegisterSkill(uniqueID, attribute, path)
	if (!isstring(uniqueID) or uniqueID == "") then
		ErrorNoHalt("[skills] Attempted to register a skill without a valid uniqueID\n")
		return
	end

	if (!ix.skill.ATTRIBUTES[attribute]) then
		ErrorNoHalt("[skills] Skill '"..uniqueID.."' has unknown attribute '"..tostring(attribute).."'\n")
		return
	end

	SKILL = ix.skill.list[uniqueID] or setmetatable({}, ix.meta.skill)
	SKILL.uniqueID = uniqueID
	SKILL.attribute = attribute

	if (path) then
		ix.util.Include(path)
	end

	SKILL.name = SKILL.name or "Unknown"
	SKILL.aur = SKILL.aur or ""
	SKILL.description = SKILL.description or ""
	SKILL.startingLevel = SKILL.startingLevel or 0
	SKILL.maxLevel = SKILL.maxLevel or 20
	SKILL.icon = SKILL.icon or ""

	ix.skill.byAttribute[attribute] = ix.skill.byAttribute[attribute] or {}
	ix.skill.byAttribute[attribute][uniqueID] = SKILL
	ix.skill.list[uniqueID] = SKILL

	SKILL = nil
end

function ix.skill.LoadSkill(path, attribute)
	local uniqueID = path:match("sh_([_%w]+)%.lua")
	if (uniqueID) then
		ix.skill.RegisterSkill(uniqueID, attribute, path)
	end
end

function ix.skill.LoadSkillsFromDir(directory)
	local _, attrDirs = file.Find(directory.."/*", "LUA")

	for _, attribute in ipairs(attrDirs) do
		for _, fileName in ipairs(file.Find(directory.."/"..attribute.."/*.lua", "LUA")) do
			ix.skill.LoadSkill(directory.."/"..attribute.."/"..fileName, attribute)
		end
	end
end
