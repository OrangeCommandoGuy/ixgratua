local DEPOT = ix.meta.depot
local MAX_CART_ITEMS = 500

function DEPOT:ValidateDeliveryCart(cart)
	if (!istable(cart)) then return false, "depotInvalidRequest" end
	if (!self.ready or !self:GetInventory()) then return false, "depotSyncing" end

	local ids, seen = {}, {}

	for token, quantity in pairs(cart) do
		if (#ids >= MAX_CART_ITEMS or quantity != 1) then return false, "depotInvalidRequest" end

		if (isstring(token) and (!token:match("^[1-9]%d*$") or #token > 10)) then
			return false, "depotInvalidRequest"
		end

		if (!isstring(token) and !isnumber(token)) then return false, "depotInvalidRequest" end

		local id = tonumber(token)

		if (!id or id <= 0 or id >= math.huge or id != math.floor(id) or seen[id]) then
			return false, "depotInvalidRequest"
		end

		if (!self:HasItem(id, 1)) then return false, "crewItemMissing" end

		seen[id] = true
		ids[#ids + 1] = id
	end

	if (#ids == 0) then return false, "depotInvalidRequest" end

	table.sort(ids)

	return true, nil, ids
end

function DEPOT:CanDeliverTo(client, character, crew, amount)
	if (!IsValid(client) or !client:IsPlayer() or !client:Alive()
		or !rawequal(client:GetCharacter(), character) or !rawequal(self:GetCrew(), crew)
		or !rawequal(character:HasCrew(true), crew) or !crew:GetMember(character:GetID())) then
		return false, "depotAccessDenied"
	end

	if (!crew:MemberHasPermission(character:GetID(), "manageItems")) then
		return false, "crewNoPermission"
	end

	if (!crew:CanSpendResources(character:GetID(), amount)) then return false, "crewQuotaExceeded" end

	return true
end

function DEPOT:DeliverToInventory(inventory, client, character, crew, cart, entity)
	local allowed, reason, ids = self:ValidateDeliveryCart(cart)
	if (!allowed) then return 0, reason end

	allowed, reason = self:CanDeliverTo(client, character, crew, #ids)
	if (!allowed) then return 0, reason end

	local transferred = 0

	for _, id in ipairs(ids) do
		if (entity and !IsValid(entity)) then break end

		allowed, reason = self:CanDeliverTo(client, character, crew, 1)
		if (!allowed) then break end

		local count
		count, reason = self:WithdrawToInventory(inventory, id, 1, client)

		if (count > 0) then
			transferred = transferred + count
			crew:RecordResourceSpend(character:GetID(), count)
			ix.log.Add(client, "crewDepotTransfer", "delivery", id, count, crew:GetID())
		end
	end

	return transferred, reason
end
