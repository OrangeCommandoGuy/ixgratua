ix.quest = ix.quest or {}

local function ItemCount(character, uniqueID)
	if (!isfunction(character.GetInventory)) then
		return 0
	end

	local inventory = character:GetInventory()
	if (!inventory or !isfunction(inventory.GetItems)) then
		return 0
	end

	local count = 0

	for _, item in pairs(inventory:GetItems()) do
		if (item.uniqueID == uniqueID) then
			count = count + 1
		end
	end

	return count
end

local function FactionUniqueID(character)
	if (!isfunction(character.GetFaction) or !ix.faction) then
		return
	end

	local faction = ix.faction.indices and ix.faction.indices[character:GetFaction()]

	return faction and faction.uniqueID
end

ix.quest.conditions = {
	questFinished = {
		name = "questQuestFinished",
		arguments = {{key = "quest", type = "quest", name = "questQuest2"}},
		Eval = function(self, cond, character, ctx) return character:HasFinishedQuest(cond.quest) end
	},
	questActive = {
		name = "questQuestActive",
		arguments = {{key = "quest", type = "quest", name = "questQuest2"}},
		Eval = function(self, cond, character, ctx) return character:HasActiveQuest(cond.quest) end
	},
	questNotActive = {
		name = "questQuestNotActive",
		arguments = {{key = "quest", type = "quest", name = "questQuest2"}},
		Eval = function(self, cond, character, ctx) return !character:HasActiveQuest(cond.quest) end
	},
	flag = {
		name = "questFlagIsSet",
		arguments = {{key = "flag", type = "flag", name = "questFlag"}},
		Eval = function(self, cond, character, ctx)
			local has = self:GetFlag(character, cond.flag, ctx) and true or false

			return has == (cond.value != false)
		end
	},
	faction = {
		name = "questPlayerFaction",
		arguments = {{key = "faction", type = "faction", name = "gcStepFaction"}},
		Eval = function(self, cond, character, ctx) return FactionUniqueID(character) == cond.faction end
	},
	crewLevel = {
		name = "questCrewLevel",
		arguments = {{key = "min", type = "number", name = "questMinimum", default = 1}},
		Eval = function(self, cond, character, ctx)
			local crew = isfunction(character.HasCrew) and character:HasCrew(true)

			return crew and isfunction(crew.GetLevel) and crew:GetLevel() >= (tonumber(cond.min) or 0) or false
		end
	},
	hasItem = {
		name = "questHasItem",
		arguments = {{key = "item", type = "item", name = "questItemId"}, {
			key = "count",
			type = "number",
			name = "questCount",
			default = 1
		}},
		Eval = function(self, cond, character, ctx) return ItemCount(character, cond.item) >= (tonumber(cond.count) or 1) end
	},
	var = {
		name = "questQuestVariable",
		arguments = {
			{key = "var", type = "var", name = "questVariable2"},
			{key = "op", type = "op", name = "questComparison", default = "=="},
			{key = "value", type = "string", name = "questValue"}
		},
		Eval = function(self, cond, character, ctx)
			local current = ctx and istable(ctx.vars) and ctx.vars[cond.var]

			return ix.quest:CompareValues(current, cond.op, cond.value)
		end
	},
	flagValue = {
		name = "questFlagValue",
		arguments = {
			{key = "flag", type = "flag", name = "questFlag"},
			{key = "op", type = "op", name = "questComparison", default = "=="},
			{key = "value", type = "string", name = "questValue"}
		},
		Eval = function(self, cond, character, ctx)
			return ix.quest:CompareValues(self:GetFlag(character, cond.flag, ctx), cond.op, cond.value)
		end
	},
	randomChance = {
		name = "questRandomChance",
		arguments = {{key = "percent", type = "number", name = "questChance", default = 50}},
		Eval = function(self, cond, character, ctx)
			local percent = tonumber(cond.percent) or 0
			if (percent >= 100) then return true end
			if (percent <= 0) then return false end

			return math.random(100) <= percent
		end
	},
	healthPct = {
		name = "questHealthCompare",
		arguments = {
			{key = "op", type = "op", name = "questComparison", default = ">="},
			{key = "value", type = "number", name = "questPercent", default = 50}
		},
		Eval = function(self, cond, character, ctx)
			local ply = isfunction(character.GetPlayer) and character:GetPlayer()
			if (!IsValid(ply)) then return false end
			local max = ply:GetMaxHealth()

			return ix.quest:CompareValues((max > 0) and (ply:Health() / max * 100) or 0, cond.op, cond.value)
		end
	},
	nearPos = {
		name = "questNearAPoint",
		arguments = {
			{key = "x", type = "number", name = "X"},
			{key = "y", type = "number", name = "Y"},
			{key = "z", type = "number", name = "Z"},
			{key = "radius", type = "number", name = "questRadius", default = 256}
		},
		Eval = function(self, cond, character, ctx)
			local ply = isfunction(character.GetPlayer) and character:GetPlayer()
			if (!IsValid(ply)) then return false end
			local pos = Vector(tonumber(cond.x) or 0, tonumber(cond.y) or 0, tonumber(cond.z) or 0)

			return ply:GetPos():Distance(pos) <= (tonumber(cond.radius) or 256)
		end
	}
}

function ix.quest:GetConditionSchema()
	local out = {}

	for id, data in pairs(self.conditions) do
		out[id] = {id = id, name = data.name or id, arguments = data.arguments or {}}
	end

	return out
end

ix.quest.conditionTypes = ix.quest.conditions

local warnedUnknownCondition = {}

function ix.quest:EvalCondition(cond, character, ctx)
	if (!istable(cond) or !cond.type) then
		return true
	end

	local entry = self.conditions[cond.type]
	if (!entry) then
		if (!warnedUnknownCondition[cond.type]) then
			warnedUnknownCondition[cond.type] = true
			ErrorNoHalt("[ixQuest] unknown condition type '"..tostring(cond.type).."' — failing closed.\n")
		end

		return false
	end

	return entry.Eval(self, cond, character, ctx) and true or false
end

function ix.quest:EvalConditions(conditions, character, ctx)
	if (!istable(conditions)) then
		return true
	end

	for _, cond in ipairs(conditions) do
		if (!self:EvalCondition(cond, character, ctx)) then
			return false
		end
	end

	return true
end

function ix.quest:GetFlag(character, flag, ctx)
	if (ctx and istable(ctx.vars) and ctx.vars[flag] != nil) then
		return ctx.vars[flag]
	end

	return character:GetQuestFlag(flag)
end
