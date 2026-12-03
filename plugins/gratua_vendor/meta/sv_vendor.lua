local ix = ix
local VENDOR = ix.meta.vendor

local function FindSellableItem(inventory, uniqueID)
	for _, item in pairs(inventory:GetItems()) do
		if (item.uniqueID == uniqueID and !item:GetData("equip", false)) then
			return item
		end
	end
end

function VENDOR:Save()
	ix.vendor.SaveEntity(self.entity)
end

function VENDOR:SetupNextbot()
	local bot = self.entity
	if (!bot) then return end

	bot.isFriendlyToPlayers = true
	bot.targetsNPCs = false

	if (self.name != "" and bot.SetNetVar) then
		bot:SetNetVar("ixNextbotName", self.name)
	end

	if (bot.SetOrder) then
		bot:SetOrder({type = "hold"})
	end
end

function VENDOR:AssignDialogue()
	if (!ix.dialogues) then return end

	local entity = self.entity
	if (!entity) then return end

	local defID = self.dialogueID

	if (defID != "" and ix.dialogues:Has(defID)) then
		ix.dialogues:AssignEntity(entity, defID)
	elseif (entity:GetNetVar("ixDialogue")) then
		ix.dialogues:AssignEntity(entity, nil)
	end
end

function VENDOR:BuildSaveData(data)
	local entity = self.entity
	if (!entity) then return data end

	data.vendor = self:Serialize()
	data.vendorModel = entity:GetModel()

	if (entity:GetClass() == "gc_vendor") then
		data.actor = entity.ixConfig
	end

	if (ix.vendor.IsNextbot(entity)) then
		if (isfunction(entity.GetUnitClass)) then
			data.vendorUnitClass = entity:GetUnitClass()
		end

		if (isfunction(entity.GetFaction)) then
			data.vendorNbFaction = entity:GetFaction()
		end
	end

	return data
end

function VENDOR:BuildEditPayload()
	local entity = self.entity
	if (!entity) then return end

	local payload = self:Serialize()
	payload.kind = "vendor"
	payload.bActor = ix.actor and ix.actor.IsActor(entity) or false
	payload.types = ix.vendor.GetTypeIDs()
	payload.dialogues = ix.vendor.GetDialogueIDs()

	return payload
end

function VENDOR:GetReceivers()
	local entity = self.entity

	return entity and entity.ixVendorReceivers or {}
end

function VENDOR:IsReceiver(client)
	local receivers = self:GetReceivers()

	return istable(receivers) and receivers[client] == true
end

function VENDOR:BuildSnapshot(client)
	local items = {}

	for uniqueID, entry in pairs(self.items) do
		if (ix.item.list[uniqueID]) then
			items[uniqueID] = {
				mode = entry.mode,
				price = self:GetPrice(uniqueID, false),
				sell = self:GetPrice(uniqueID, true),
				stock = entry.maxStock and (entry.stock or 0) or nil,
				maxStock = entry.maxStock
			}
		end
	end

	return {
		name = self.name,
		description = self.description,
		money = self.money,
		sellScale = self:GetSellScale(),
		items = items,
		bEdit = ix.vendor.CanManage(client)
	}
end

function VENDOR:IsAvailable()
	local entity = self.entity
	if (!IsValid(entity)) then return false end

	return !entity.CanActorInteract or entity:CanActorInteract()
end

function VENDOR:OpenFor(client)
	local entity = self.entity
	if (!self:IsAvailable() or !IsValid(client)) then return end

	if (!self:CanAccess(client)) then
		client:NotifyLocalized("vendorNoAccess")
		return
	end

	entity.ixVendorReceivers = entity.ixVendorReceivers or {}
	entity.ixVendorReceivers[client] = true

	if (ix.vendor.IsNextbot(entity) and entity.NbSetHold) then
		entity:NbSetHold("vendor", client)
	end

	netstream.Start(client, "ixVendorOpen", entity:EntIndex(), self:BuildSnapshot(client))
end

function VENDOR:CloseFor(client, bNoNet)
	local entity = self.entity
	if (!entity) then return end

	if (istable(entity.ixVendorReceivers)) then
		entity.ixVendorReceivers[client] = nil

		if (next(entity.ixVendorReceivers) == nil and ix.vendor.IsNextbot(entity) and entity.NbClearHold) then
			entity:NbClearHold("vendor")
		end
	end

	if (!bNoNet and IsValid(client)) then
		netstream.Start(client, "ixVendorClose", entity:EntIndex())
	end
end

function VENDOR:CloseAll()
	for client in pairs(self:GetReceivers()) do
		self:CloseFor(client)
	end
end

function VENDOR:Sync(delta)
	local entity = self.entity
	if (!entity) then return end

	for client in pairs(self:GetReceivers()) do
		if (IsValid(client)) then
			netstream.Start(client, "ixVendorSync", entity:EntIndex(), delta)
		end
	end
end

function VENDOR:Refresh()
	local entity = self.entity
	if (!entity) then return end

	if (!self:IsAvailable()) then
		self:CloseAll()
		return
	end

	for client in pairs(self:GetReceivers()) do
		if (IsValid(client)) then
			netstream.Start(client, "ixVendorOpen", entity:EntIndex(), self:BuildSnapshot(client))
		end
	end
end

function VENDOR:Delete()
	local entity = self.entity
	if (!entity) then return end

	if (self:ShouldDestroyDialogue()) then
		ix.vendor.DestroyDialogue(self.dialogueID)
	end

	if (ix.vendor.IsNextbot(entity)) then
		ix.vendor.Detach(entity)
	end

	entity:Remove()
end

function VENDOR:BuyFrom(client, uniqueID, itemTable)
	if (!self:CanBuyFromPlayer(uniqueID)) then
		client:NotifyLocalized("vendorNotBuying")
		return false
	end

	local character = client:GetCharacter()
	local item = FindSellableItem(character:GetInventory(), uniqueID)

	if (!item) then
		client:NotifyLocalized("vendorNoItem")
		return false
	end

	local price = self:GetPrice(uniqueID, true)

	if (!self:HasMoney(price)) then
		client:NotifyLocalized("vendorNoMoney")
		return false
	end

	item:Remove()
	character:GiveMoney(price)

	self:AdjustMoney(-price)
	self:AdjustStock(uniqueID, 1)

	ix.log.Add(client, "vendorSell", itemTable:GetName(), price, self:GetName())
	return true
end

function VENDOR:SellTo(client, uniqueID, itemTable)
	if (!self:CanSellToPlayer(uniqueID)) then
		client:NotifyLocalized("vendorNotSelling")
		return false
	end

	local character = client:GetCharacter()
	local price = self:GetPrice(uniqueID, false)

	if (!character:HasMoney(price)) then
		client:NotifyLocalized("vendorCantAfford")
		return false
	end

	local added, fault = character:GetInventory():Add(uniqueID)

	if (added == false) then
		client:NotifyLocalized(fault or "noFit")
		return false
	end

	character:TakeMoney(price)

	self:AdjustMoney(price)
	self:AdjustStock(uniqueID, -1)

	ix.log.Add(client, "vendorBuy", itemTable:GetName(), price, self:GetName())
	return true
end

function VENDOR:Trade(client, uniqueID, bSelling)
	local entity = self.entity
	if (!self:IsAvailable() or !IsValid(client)) then return end
	if (!self:IsReceiver(client)) then return end
	if (client:GetPos():DistToSqr(entity:GetPos()) > ix.vendor.GetUseRangeSqr(true)) then return end

	local character = client:GetCharacter()
	local itemTable = ix.item.list[uniqueID]
	if (!character or !itemTable) then return end

	if (!self:CanAccess(client)) then return end
	if (hook.Run("CanPlayerTradeWithVendor", client, entity, uniqueID, bSelling) == false) then return end

	local bTraded

	if (bSelling) then
		bTraded = self:BuyFrom(client, uniqueID, itemTable)
	else
		bTraded = self:SellTo(client, uniqueID, itemTable)
	end

	if (!bTraded) then return end

	hook.Run("OnCharacterTradedVendor", client, entity, uniqueID, bSelling)
	self:Save()

	local entry = self.items[uniqueID]
	self:Sync({
		money = self.money or -1,
		uniqueID = uniqueID,
		stock = entry and entry.maxStock and (entry.stock or 0) or nil
	})
end

