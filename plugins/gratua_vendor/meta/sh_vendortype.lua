local VENDORTYPE = ix.meta.vendorType or {}
VENDORTYPE.__index = VENDORTYPE
VENDORTYPE.id = ""
VENDORTYPE.name = ""
VENDORTYPE.description = ""
VENDORTYPE.class = "static"
VENDORTYPE.animation = ""
VENDORTYPE.nbFaction = ""
VENDORTYPE.dialogueID = ""
VENDORTYPE.bCloneDialogue = false
VENDORTYPE.bDestroyDialogue = false
VENDORTYPE.sellScale = 0.5
VENDORTYPE.restockTime = 0

function VENDORTYPE:New(typeID, def)
	return setmetatable(ix.vendor.NormalizeType(typeID, def), self)
end

function VENDORTYPE:__tostring()
	return "VENDORTYPE-"..(self.id != "" and self.id or "unnamed")
end

function VENDORTYPE:GetID()
	return self.id
end

function VENDORTYPE:GetName()
	return self.name
end

function VENDORTYPE:IsNextbot()
	return self.class != "static"
end

function VENDORTYPE:PickName(takenNames)
	local names = self.names

	if (!names or #names == 0) then
		return self.name
	end

	if (istable(takenNames)) then
		local free = {}

		for _, name in ipairs(names) do
			if (!takenNames[name]) then
				free[#free + 1] = name
			end
		end

		if (#free > 0) then
			return free[math.random(#free)]
		end
	end

	return names[math.random(#names)]
end

function VENDORTYPE:PickModel()
	local models = self.models

	if (models and #models > 0) then
		return models[math.random(#models)]
	end

	return ix.vendor.DEFAULT_MODEL
end

function VENDORTYPE:Roll(takenNames)
	local items = {}
	local pool = self.pool or {}
	local picks = #pool

	if (self.picks != nil) then
		picks = math.Clamp(ix.vendor.RollRange(self.picks, #pool) or #pool, 0, #pool)
	end

	local order = {}
	for i = 1, #pool do
		order[i] = i
	end

	for i = #order, 2, -1 do
		local j = math.random(i)
		order[i], order[j] = order[j], order[i]
	end

	local taken = 0
	for _, index in ipairs(order) do
		if (taken >= picks) then break end

		local entry = pool[index]
		if (math.random() <= entry.chance) then
			local maxStock = entry.maxStock != nil and ix.vendor.RollRange(entry.maxStock) or nil

			items[entry.uniqueID] = {
				mode = entry.mode,
				price = entry.price != nil and ix.vendor.RollRange(entry.price) or nil,
				sellPrice = entry.sellPrice != nil and ix.vendor.RollRange(entry.sellPrice) or nil,
				stock = maxStock != nil and math.min(ix.vendor.RollRange(entry.stock, maxStock) or maxStock, maxStock) or nil,
				maxStock = maxStock
			}

			taken = taken + 1
		end
	end

	return {
		name = self:PickName(takenNames),
		description = self.description,
		typeID = self.id,
		animation = self.animation,
		dialogueID = self.dialogueID,
		bDestroyDialogue = self.bDestroyDialogue,
		money = self.money != nil and ix.vendor.RollRange(self.money) or nil,
		sellScale = self.sellScale,
		restockTime = self.restockTime,
		items = items,
		factions = table.Copy(self.factions or {}),
		classes = table.Copy(self.classes or {})
	}
end

ix.meta.vendorType = VENDORTYPE
