ix.vendor = ix.vendor or {}
ix.vendor.types = ix.vendor.types or {}
ix.vendor.stored = ix.vendor.stored or {}

ix.vendor.MODE_BOTH = 1
ix.vendor.MODE_SELL = 2
ix.vendor.MODE_BUY = 3

ix.vendor.CLONE_PREFIX = "vendor_"
ix.vendor.DEFAULT_MODEL = "models/humans/group01/male_02.mdl"

ix.vendor.MODEL_PATH_MAX = 160

ix.vendor.NAME_MAX = 64
ix.vendor.DESC_MAX = 256
ix.vendor.DIALOGUE_ID_MAX = 96
ix.vendor.MAX_ITEMS = 128

function ix.vendor.ClampSellScale(scale)
	return math.Clamp(tonumber(scale) or 0.5, 0, 2)
end

function ix.vendor.RollRange(value, fallback)
	if (istable(value)) then
		local minValue = tonumber(value.min) or tonumber(value[1]) or fallback or 0
		local maxValue = tonumber(value.max) or tonumber(value[2]) or minValue

		return math.random(math.Round(math.min(minValue, maxValue)), math.Round(math.max(minValue, maxValue)))
	end

	return tonumber(value) or fallback
end

function ix.vendor.GetModeName(mode)
	if (mode == ix.vendor.MODE_SELL) then
		return L("vendorModeSell")
	elseif (mode == ix.vendor.MODE_BUY) then
		return L("vendorModeBuy")
	end

	return L("vendorModeBoth")
end

function ix.vendor.IsValidModelPath(value)
	if (!isstring(value) or value == "") then return false end
	if (#value > ix.vendor.MODEL_PATH_MAX) then return false end

	return value:sub(1, 7) == "models/" and value:sub(-4) == ".mdl"
end

function ix.vendor.ModelPathIssue(value)
	if (value == nil or value == "") then return true end
	if (ix.vendor.IsValidModelPath(value)) then return true end

	if (#tostring(value) > ix.vendor.MODEL_PATH_MAX) then
		return false, L("vendorPathLongerThanSCharacters", ix.vendor.MODEL_PATH_MAX)
	end

	return false, L("vendorThePathMustStartWith")
end

function ix.vendor.IsNextbotClass(class)
	return scripted_ents.IsBasedOn(class, "nb_core")
end

function ix.vendor.GetNextbotClasses()
	local out = {}

	for class in pairs(list.Get("NPC")) do
		if (ix.vendor.IsNextbotClass(class)) then
			out[#out + 1] = class
		end
	end

	table.sort(out)

	return out
end

function ix.vendor.GetEntity(entity)
	if (!IsValid(entity)) then
		return nil
	end

	return entity.ixVendor
end

function ix.vendor.New(data)
	return ix.meta.vendor:New(data)
end

function ix.vendor.NormalizeType(typeID, def)
	def = istable(def) and def or {}

	local names = {}
	for _, name in ipairs(istable(def.names) and def.names or {}) do
		if (isstring(name) and name != "") then
			names[#names + 1] = name
		end
	end

	if (#names == 0 and isstring(def.name) and def.name != "") then
		names[1] = def.name
	end

	local models = {}
	for _, model in ipairs(istable(def.models) and def.models or {}) do
		if (isstring(model) and model != "") then
			models[#models + 1] = model
		end
	end

	if (#models == 0 and isstring(def.model) and def.model != "") then
		models[1] = def.model
	end

	local pool = {}
	for _, entry in ipairs(istable(def.pool) and def.pool or {}) do
		if (istable(entry) and isstring(entry.uniqueID)) then
			pool[#pool + 1] = {
				uniqueID = entry.uniqueID,
				chance = math.Clamp(tonumber(entry.chance) or 1, 0, 1),
				mode = math.Clamp(math.Round(tonumber(entry.mode) or ix.vendor.MODE_BOTH), 1, 3),
				price = entry.price,
				sellPrice = entry.sellPrice,
				stock = entry.stock,
				maxStock = entry.maxStock
			}
		end
	end

	return {
		id = typeID,
		name = names[1] or typeID,
		names = names,
		description = tostring(def.description or ""),
		class = tostring(def.class or "static"),
		models = models,
		skin = tonumber(def.skin),
		animation = tostring(def.animation or ""),
		nbFaction = tostring(def.nbFaction or ""),
		dialogueID = tostring(def.dialogueID or ""),
		bCloneDialogue = def.bCloneDialogue == true,
		bDestroyDialogue = def.bDestroyDialogue == true,
		money = def.money,
		sellScale = ix.vendor.ClampSellScale(def.sellScale),
		restockTime = math.max(0, tonumber(def.restockTime) or 0),
		picks = def.picks,
		pool = pool,
		factions = istable(def.factions) and def.factions or {},
		classes = istable(def.classes) and def.classes or {}
	}
end

function ix.vendor.TypeIssues(def)
	local issues = {}
	if (!istable(def)) then return issues end

	local function Add(severity, text)
		issues[#issues + 1] = {severity = severity, text = text}
	end

	local names = istable(def.names) and def.names or {}
	if (#names == 0 and (!isstring(def.name) or def.name == "")) then
		Add("warn", L("vendorNoNamesTheNpcWill"))
	end

	local class = tostring(def.class or "static")
	if (class != "static" and !ix.vendor.IsNextbotClass(class)) then
		Add("error", L("vendorClassSIsNeitherStatic", class))
	end

	local dialogueID = tostring(def.dialogueID or "")
	if (dialogueID != "" and ix.dialogues and !ix.dialogues:Has(dialogueID)) then
		Add("warn", L("vendorDialogueSIsNotRegistered", dialogueID))
	end

	local pool = istable(def.pool) and def.pool or {}
	if (#pool == 0) then
		Add("warn", L("vendorEmptyPoolTheVendorHas"))
	end

	for i, entry in ipairs(pool) do
		if (!istable(entry) or !isstring(entry.uniqueID) or entry.uniqueID == "") then
			Add("error", L("vendorEntrySNoItemSpecified", i))
		elseif (ix.item and istable(ix.item.list) and !ix.item.list[entry.uniqueID]) then
			Add("error", L("vendorEntrySItemSDoes", i, entry.uniqueID))
		elseif (tonumber(entry.chance) == 0) then
			Add("warn", L("vendorEntrySChance0It", i))
		end
	end

	return issues
end

function ix.vendor.VendorIssues(data)
	local issues = {}
	if (!istable(data)) then return issues end

	local function Add(severity, field, text)
		issues[#issues + 1] = {severity = severity, field = field, text = text}
	end

	local name = tostring(data.name or "")
	if (name == "") then
		Add("warn", "name", L("vendorUnnamedTheVendorWillShow"))
	elseif (ix.gratua.TextLength(name) > ix.vendor.NAME_MAX) then
		Add("warn", "name", L("vendorNameLongerThanSCharacters", ix.vendor.NAME_MAX))
	end

	if (ix.gratua.TextLength(data.description) > ix.vendor.DESC_MAX) then
		Add("warn", "description", L("vendorDescriptionLongerThanSCharacters", ix.vendor.DESC_MAX))
	end

	local bModelOk, modelMsg = ix.vendor.ModelPathIssue(data.model)
	if (!bModelOk) then
		Add("error", "model", L("vendorModelSWillNotApply", tostring(modelMsg)))
	end

	local dialogueID = tostring(data.dialogueID or "")
	if (dialogueID != "" and ix.dialogues and !ix.dialogues:Has(dialogueID)) then
		Add("error", "dialogueID", L("vendorDialogueSIsNotRegistered2", dialogueID))
	end

	local items = istable(data.items) and data.items or {}
	local count = 0

	for uniqueID, entry in pairs(items) do
		count = count + 1

		if (!isstring(uniqueID) or !istable(entry)) then
			Add("error", "items", L("vendorEntrySBrokenRecordIt", tostring(uniqueID)))
		elseif (ix.item and istable(ix.item.list) and !ix.item.list[uniqueID]) then
			Add("error", "items", L("vendorItemSDoesNotExist", uniqueID))
		end
	end

	if (count == 0) then
		Add("warn", "items", L("vendorEmptyStockTheVendorHas"))
	elseif (count > ix.vendor.MAX_ITEMS) then
		Add("error", "items", L("vendorSEntriesWithALimit", count, ix.vendor.MAX_ITEMS))
	end

	return issues
end

function ix.vendor.RegisterType(typeID, def)
	if (!isstring(typeID) or typeID == "") then
		ErrorNoHalt("[ixVendor] attempted to register a vendor type with an invalid id\n")
		return
	end

	local vendorType = ix.meta.vendorType:New(typeID, def)
	ix.vendor.types[typeID] = vendorType

	return vendorType
end

function ix.vendor.GetType(typeID)
	return ix.vendor.types[typeID]
end

function ix.vendor.EachType(callback)
	for typeID, vendorType in pairs(ix.vendor.types) do
		callback(typeID, vendorType)
	end
end

function ix.vendor.GetTypeIDs()
	local out = {}

	ix.vendor.EachType(function(typeID)
		out[#out + 1] = typeID
	end)

	table.sort(out)

	return out
end

function ix.vendor.PickName(vendorType, takenNames)
	return vendorType:PickName(takenNames)
end

function ix.vendor.RollFromType(typeID, takenNames)
	local vendorType = ix.vendor.GetType(typeID)
	if (!vendorType) then
		return nil
	end

	if (!istable(takenNames) and ix.vendor.GetTakenNames) then
		takenNames = ix.vendor.GetTakenNames()
	end

	return vendorType:Roll(takenNames)
end
