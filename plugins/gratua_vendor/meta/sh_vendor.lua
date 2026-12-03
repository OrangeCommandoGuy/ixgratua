local VENDOR = ix.meta.vendor or {}
VENDOR.__index = VENDOR
VENDOR.name = ""
VENDOR.description = ""
VENDOR.typeID = ""
VENDOR.animation = ""
VENDOR.dialogueID = ""
VENDOR.bDestroyDialogue = false
VENDOR.money = nil
VENDOR.sellScale = 0.5
VENDOR.restockTime = 0
VENDOR.nextRestock = 0

function VENDOR:New(data)
	data = istable(data) and data or {}

	local vendor = setmetatable({
		name = tostring(data.name or ""),
		description = tostring(data.description or ""),
		typeID = tostring(data.typeID or ""),
		animation = tostring(data.animation or ""),
		dialogueID = tostring(data.dialogueID or ""),
		bDestroyDialogue = data.bDestroyDialogue == true,
		money = tonumber(data.money),
		sellScale = ix.vendor.ClampSellScale(data.sellScale),
		restockTime = math.max(0, tonumber(data.restockTime) or 0),
		items = {},
		factions = {},
		classes = {}
	}, self)

	vendor.nextRestock = vendor.restockTime > 0 and (CurTime() + (tonumber(data.restockIn) or vendor.restockTime)) or 0

	for uniqueID, entry in pairs(istable(data.items) and data.items or {}) do
		if (isstring(uniqueID) and istable(entry)) then
			vendor.items[uniqueID] = {
				mode = math.Clamp(math.Round(tonumber(entry.mode) or ix.vendor.MODE_BOTH), 1, 3),
				price = tonumber(entry.price),
				sellPrice = tonumber(entry.sellPrice),
				stock = tonumber(entry.stock),
				maxStock = tonumber(entry.maxStock)
			}
		end
	end

	for _, factionID in ipairs(istable(data.factions) and data.factions or {}) do
		vendor.factions[tostring(factionID)] = true
	end

	for _, classID in ipairs(istable(data.classes) and data.classes or {}) do
		vendor.classes[tostring(classID)] = true
	end

	return vendor
end

function VENDOR:__tostring()
	return "VENDOR-"..(self.name != "" and self.name or "unnamed")
end

function VENDOR:GetEntity()
	return self.entity
end

function VENDOR:SetEntity(entity)
	self.entity = entity
end

function VENDOR:GetName()
	return self.name
end

function VENDOR:GetDescription()
	return self.description
end

function VENDOR:GetTypeID()
	return self.typeID
end

function VENDOR:GetAnimation()
	return self.animation
end

function VENDOR:GetDialogueID()
	return self.dialogueID
end

function VENDOR:ShouldDestroyDialogue()
	return self.bDestroyDialogue == true
end

function VENDOR:GetItems()
	return self.items
end

function VENDOR:GetItem(uniqueID)
	return self.items[uniqueID]
end

function VENDOR:GetMoney()
	return self.money
end

function VENDOR:HasMoney(amount)
	if (!self.money) then
		return true
	end

	return self.money >= amount
end

function VENDOR:AdjustMoney(delta)
	if (!self.money) then return end

	self.money = math.max(0, self.money + delta)
end

function VENDOR:GetSellScale()
	return ix.vendor.ClampSellScale(self.sellScale)
end

function VENDOR:GetPrice(uniqueID, bSellingToVendor)
	local itemTable = ix.item.list[uniqueID]
	if (!itemTable) then
		return 0
	end

	local entry = self.items[uniqueID]
	local price = (entry and entry.price) or tonumber(itemTable.price) or 0

	if (bSellingToVendor) then
		if (entry and entry.sellPrice) then
			return math.max(0, math.Round(entry.sellPrice * ix.balance.Mult("economySell")))
		end

		return math.max(0, math.Round(price * self:GetSellScale() * ix.balance.Mult("economySell")))
	end

	return math.max(0, math.Round(price * ix.balance.Mult("economyPrice")))
end

function VENDOR:GetStock(uniqueID)
	local entry = self.items[uniqueID]
	if (!entry or !entry.maxStock) then
		return nil
	end

	return entry.stock or 0, entry.maxStock
end

function VENDOR:SetStock(uniqueID, value)
	local entry = self.items[uniqueID]
	if (!entry or !entry.maxStock) then return end

	entry.stock = math.Clamp(value, 0, entry.maxStock)
end

function VENDOR:AdjustStock(uniqueID, delta)
	local entry = self.items[uniqueID]
	if (!entry or !entry.maxStock) then return end

	entry.stock = math.Clamp((entry.stock or 0) + delta, 0, entry.maxStock)
end

function VENDOR:CanSellToPlayer(uniqueID)
	local entry = self.items[uniqueID]
	if (!entry) then
		return false
	end

	if (entry.mode != ix.vendor.MODE_BOTH and entry.mode != ix.vendor.MODE_SELL) then
		return false
	end

	if (entry.maxStock and (entry.stock or 0) < 1) then
		return false
	end

	return true
end

function VENDOR:CanBuyFromPlayer(uniqueID)
	local entry = self.items[uniqueID]
	if (!entry) then
		return false
	end

	return entry.mode == ix.vendor.MODE_BOTH or entry.mode == ix.vendor.MODE_BUY
end

function VENDOR:CanAccess(client)
	local character = IsValid(client) and client:GetCharacter()
	if (!character) then
		return false
	end

	if (self.factions and next(self.factions) != nil) then
		local bAllowed = false

		for factionID in pairs(self.factions) do
			local faction = ix.faction.Get and ix.faction.Get(factionID)

			if (faction and character:GetFaction() == faction.index) then
				bAllowed = true
				break
			end
		end

		if (!bAllowed) then
			return false
		end
	end

	if (self.classes and next(self.classes) != nil) then
		local classID = character.GetCharClass and character:GetCharClass()

		if (!classID or !self.classes[classID]) then
			return false
		end
	end

	return true
end

function VENDOR:NeedsRestock()
	return self.restockTime > 0 and CurTime() >= self.nextRestock
end

function VENDOR:ResetRestockTimer()
	self.nextRestock = self.restockTime > 0 and (CurTime() + self.restockTime) or 0
end

function VENDOR:Restock()
	self.nextRestock = CurTime() + self.restockTime

	local bChanged = false

	for _, entry in pairs(self.items) do
		if (entry.maxStock and (entry.stock or 0) < entry.maxStock) then
			entry.stock = entry.maxStock
			bChanged = true
		end
	end

	return bChanged
end

function VENDOR:Serialize()
	local items = {}

	for uniqueID, entry in pairs(self.items) do
		items[uniqueID] = {
			mode = entry.mode,
			price = entry.price,
			sellPrice = entry.sellPrice,
			stock = entry.stock,
			maxStock = entry.maxStock
		}
	end

	local factions = {}
	for factionID in pairs(self.factions or {}) do
		factions[#factions + 1] = factionID
	end

	local classes = {}
	for classID in pairs(self.classes or {}) do
		classes[#classes + 1] = classID
	end

	return {
		name = self.name,
		description = self.description,
		typeID = self.typeID,
		animation = self.animation,
		dialogueID = self.dialogueID,
		bDestroyDialogue = self.bDestroyDialogue or nil,
		money = self.money,
		sellScale = self.sellScale,
		restockTime = self.restockTime,
		restockIn = self.restockTime > 0 and math.max(0, math.Round(self.nextRestock - CurTime())) or nil,
		items = items,
		factions = factions,
		classes = classes
	}
end

ix.meta.vendor = VENDOR
