local function Context(client)
	if ((client.ixWepCustomNext or 0) > CurTime()) then return end

	client.ixWepCustomNext = CurTime() + 0.15

	local character = client:GetCharacter()

	if (!character) then return end

	local swep, weaponItem = ix.wepItems.GetEquipped(client)

	if (!swep or !weaponItem) then return end

	return character, swep, weaponItem
end

local function OwnedItem(character, itemID)
	local item = ix.item.instances[tonumber(itemID) or 0]

	if (!item or item.invID != character:GetInventory():GetID()) then return end

	return item
end

netstream.Hook("ixWepCustomInstall", function(client, itemID)
	local character, _, weaponItem = Context(client)

	if (!character) then return end

	local attachment = OwnedItem(character, itemID)

	if (!attachment or attachment.base != "base_gcattachment") then return end

	local ok, fault = ix.wepItems.InstallAttachment(client, weaponItem, attachment)

	if (!ok and fault) then
		client:NotifyLocalized(fault)
	end
end)

netstream.Hook("ixWepCustomUninstall", function(client, slot)
	local character, _, weaponItem = Context(client)

	if (!character or !ix.wepItems.IsSlot(slot)) then return end

	local ok, fault = ix.wepItems.UninstallAttachment(client, weaponItem, slot)

	if (!ok and fault) then
		client:NotifyLocalized(fault)
	end
end)

netstream.Hook("ixWepCustomMag", function(client, itemID)
	local character, _, weaponItem = Context(client)

	if (!character) then return end

	local mag = OwnedItem(character, itemID)

	if (!mag or mag.base != "base_gcmag") then return end

	local ok, fault = ix.wepItems.InsertMag(client, weaponItem, mag)

	if (!ok and fault) then
		client:NotifyLocalized(fault)
	end
end)

netstream.Hook("ixAmmoSplit", function(client, itemID, share)
	if ((client.ixAmmoSplitNext or 0) > CurTime()) then return end

	client.ixAmmoSplitNext = CurTime() + 0.15

	local character = client:GetCharacter()

	if (!character or !isnumber(share)) then return end

	local cell = OwnedItem(character, itemID)

	if (!cell or cell.base != "base_gcammo") then return end

	local charge = cell:GetCharge()
	local amount = math.Clamp(charge * math.Clamp(math.floor(share), 1, 99) / 100, 0.01, math.max(0, charge - 0.01))

	ix.wepItems.SplitCell(client, cell, amount)
end)

netstream.Hook("ixWepCustomEject", function(client)
	local character, swep = Context(client)

	if (!character) then return end

	local ok, fault = ix.wepItems.EjectMag(client, swep)

	if (!ok and fault) then
		client:NotifyLocalized(fault)
	end
end)
