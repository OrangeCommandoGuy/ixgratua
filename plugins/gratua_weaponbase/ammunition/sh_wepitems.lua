ix.wepItems = ix.wepItems or {}

ix.wepItems.slots = {"optic", "barrel", "magazine", "finish"}

function ix.wepItems.Fold(attachments, lookup)
	local mods = {
		damageMul = 1,
		rpmMul = 1,
		spreadMul = 1,
		recoilMul = 1,
		reloadTimeMul = 1
	}

	for _, uniqueID in pairs(attachments or {}) do
		local def = lookup(uniqueID)
		local tbl = def and def.modifiers

		if (tbl) then
			for key, value in pairs(tbl) do
				if (mods[key]) then
					mods[key] = mods[key] * value
				end
			end
		end
	end

	return mods
end

function ix.wepItems.BestMag(candidates, caliber)
	local best

	for i = 1, #candidates do
		local entry = candidates[i]

		if (entry.caliber == caliber and (!best or entry.count > best.count)) then
			best = entry
		end
	end

	return best
end

function ix.wepItems.LookupDef(uniqueID)
	return ix.item and ix.item.list and ix.item.list[uniqueID] or nil
end

function ix.wepItems.IsSlot(slot)
	for _, known in ipairs(ix.wepItems.slots) do
		if (known == slot) then return true end
	end

	return false
end

if (CLIENT) then
	function ix.wepItems.FindWeaponItem(client, wep)
		local character = client.GetCharacter and client:GetCharacter()
		local inventory = character and character:GetInventory()

		if (!inventory) then return nil end

		for _, item in pairs(inventory:GetItems()) do
			if (item.isGCWeapon and item:GetData("equip") and item.class == wep:GetClass()) then
				return item
			end
		end
	end

	function ix.wepItems.LiveComposition(client, wep)
		local item = ix.wepItems.FindWeaponItem(client, wep)
		local mag = item and item:GetData("mag")

		if (!mag or !mag.comp or !ix.magcomp.IsValid(mag.comp)) then return nil, item end

		local comp = ix.magcomp.Copy(mag.comp)
		ix.magcomp.Drain(comp, math.max(0, ix.magcomp.Count(comp) - wep:Clip1()))

		return comp, item
	end
end

if (SERVER) then
	function ix.wepItems.GetEquipped(client)
		for _, swep in ipairs(client:GetWeapons()) do
			local item = swep.ixItem

			if (item and item.isGCWeapon) then
				return swep, item
			end
		end
	end

	function ix.wepItems.MagCandidates(inventory, caliber, capFor)
		local candidates = {}

		for _, item in pairs(inventory:GetItems()) do
			if (item.base == "base_gcmag") then
				local comp = item:GetComp()
				local stored = ix.magcomp.Count(comp)

				candidates[#candidates + 1] = {
					key = item,
					caliber = item.caliber or "blaster",
					count = capFor and math.min(stored, capFor(item)) or stored,
					stored = stored
				}
			end
		end

		return candidates
	end

	function ix.wepItems.ReturnRounds(client, byKind, capacity)
		if (!byKind or !IsValid(client)) then return end

		local cap = math.max(1, capacity or 1)
		local character = client.GetCharacter and client:GetCharacter()

		for kind, count in pairs(byKind) do
			if (count > 0) then
				local uniqueID = "cell"..kind
				local data = {charge = count / cap}

				if (!character or character:GetInventory():Add(uniqueID, 1, data) == false) then
					ix.item.Spawn(uniqueID, client:GetPos() + client:GetForward() * 12, nil, angle_zero, data)
				end
			end
		end
	end

	function ix.wepItems.CombineCells(target, source)
		if (!target or !source or target == source) then return false, "wepItemBadCombine" end
		if (target.base != "base_gcammo" or source.base != "base_gcammo") then
			return false, "wepItemBadCombine"
		end
		if (target.ammoType != source.ammoType) then return false, "wepItemBadCombine" end

		local space = target:GetMaxCharge() - target:GetCharge()

		if (space < 0.005) then return false, "wepItemCellFull" end

		local moved = math.min(space, source:GetCharge())

		if (moved < 0.005) then return false, "wepItemBadCombine" end

		local remaining = source:GetCharge() - moved

		target:SetData("charge", target:GetCharge() + moved)

		if (remaining > 0.005) then
			source:SetData("charge", remaining)
		else
			source:Remove()
		end

		return true, nil, moved
	end

	function ix.wepItems.SplitCell(client, cellItem, amount)
		local charge = cellItem:GetCharge()

		amount = math.Clamp(amount or 0, 0, charge)

		if (amount < 0.01 or charge - amount < 0.01) then return false end

		local character = client.GetCharacter and client:GetCharacter()

		if (!character or character:GetInventory():Add(cellItem.uniqueID, 1, {charge = amount}) == false) then
			client:NotifyLocalized("wepItemNoMagSpace")

			return false
		end

		cellItem:SetData("charge", charge - amount)

		return true
	end

	function ix.wepItems.ApplyMods(swep, mods)
		swep.ixMods = mods

		if (swep.SetRPMMul) then
			swep:SetRPMMul(mods.rpmMul)
			swep:SetSpreadMul(mods.spreadMul)
			swep:SetReloadMul(mods.reloadTimeMul)
		end
	end

	function ix.wepItems.RecountSpare(swep)
		local owner = swep:GetOwner()

		if (!IsValid(owner) or !swep.SetSpareRounds) then return end

		if (swep.GetMagFed and !swep:GetMagFed()) then
			swep:SetSpareRounds(math.Clamp(owner:GetAmmoCount(swep:GetPrimaryAmmoType()), 0, 32767))

			return
		end

		local character = owner.GetCharacter and owner:GetCharacter()

		if (!character) then return end

		local total = 0

		for _, entry in ipairs(ix.wepItems.MagCandidates(character:GetInventory(), swep.magCaliber or "blaster")) do
			total = total + entry.count
		end

		swep:SetSpareRounds(total)
	end

	function ix.wepItems.PersistSWEP(swep)
		local item = swep.ixItem

		if (!item or !item.isGCWeapon) then return end

		if (swep.ixMag) then
			item:SetData("mag", {uid = swep.ixMagUID, comp = ix.magcomp.Copy(swep.ixMag)})
		else
			item:SetData("mag", nil)
		end
	end

	function ix.wepItems.SyncToSWEP(swep)
		local item = swep.ixItem

		if (!item or !item.isGCWeapon) then return end

		if (swep.SetMagFed) then
			swep:SetMagFed(true)
		end

		if (!swep.SetMagCap) then
			ix.wepItems.ApplyMods(swep, ix.wepItems.Fold(item:GetData("attachments"), ix.wepItems.LookupDef))

			return
		end

		local mag = item:GetData("mag")

		if (mag and mag.comp and ix.magcomp.IsValid(mag.comp)) then
			swep.ixMag = ix.magcomp.Copy(mag.comp)
			swep.ixMagUID = mag.uid

			local def = mag.uid and ix.item.list[mag.uid]

			if (def and def.GetCapacityFor and swep.GetMagCapacityFor) then
				ix.wepItems.ReturnRounds(swep:GetOwner(), ix.magcomp.Resize(swep.ixMag, swep:GetMagCapacityFor(def)))
			end

			swep:SetClip1(ix.magcomp.Count(swep.ixMag))
			swep:SetMagCap(swep.ixMag.cap)
		else
			swep.ixMag = nil
			swep.ixMagUID = nil
			swep:SetClip1(0)
			swep:SetMagCap(0)
		end

		ix.wepItems.ApplyMods(swep, ix.wepItems.Fold(item:GetData("attachments"), ix.wepItems.LookupDef))
		ix.wepItems.RecountSpare(swep)
	end

	function ix.wepItems.ResyncMods(weaponItem)
		local owner = weaponItem:GetOwner()

		if (!IsValid(owner)) then return end

		for _, swep in ipairs(owner:GetWeapons()) do
			if (swep.ixItem == weaponItem) then
				ix.wepItems.ApplyMods(swep, ix.wepItems.Fold(weaponItem:GetData("attachments"), ix.wepItems.LookupDef))

				break
			end
		end
	end

	function ix.wepItems.MaterializeMag(client, uid, comp)
		local character = client.GetCharacter and client:GetCharacter()
		local copy = ix.magcomp.Copy(comp)
		local nominal = ix.item.list[uid] and ix.item.list[uid].capacity

		if (nominal) then
			ix.wepItems.ReturnRounds(client, ix.magcomp.Resize(copy, nominal))
		end

		local data = {comp = copy}

		if (character and character:GetInventory():Add(uid, 1, data) != false) then
			return true
		end

		ix.item.Spawn(uid, client:GetPos() + client:GetForward() * 12, nil, angle_zero, data)

		return false
	end

	function ix.wepItems.InstallAttachment(client, weaponItem, attachmentItem)
		if (attachmentItem.base != "base_gcattachment") then return false, "wepItemBadCombine" end

		local attachments = weaponItem:GetData("attachments") or {}

		if (attachments[attachmentItem.slot]) then return false, "wepItemSlotTaken" end

		attachments[attachmentItem.slot] = attachmentItem.uniqueID
		weaponItem:SetData("attachments", attachments)
		attachmentItem:Remove()
		ix.wepItems.ResyncMods(weaponItem)

		return true
	end

	function ix.wepItems.UninstallAttachment(client, weaponItem, slot)
		local attachments = weaponItem:GetData("attachments") or {}
		local uniqueID = attachments[slot]

		if (!uniqueID) then return false, "wepItemSlotEmpty" end

		attachments[slot] = nil
		weaponItem:SetData("attachments", next(attachments) != nil and attachments or nil)

		local character = client.GetCharacter and client:GetCharacter()

		if (!character or character:GetInventory():Add(uniqueID) == false) then
			ix.item.Spawn(uniqueID, client:GetPos() + client:GetForward() * 12)
		end

		ix.wepItems.ResyncMods(weaponItem)

		return true
	end

	function ix.wepItems.FillMag(magItem, cellItem, bSilent)
		if (cellItem.base != "base_gcammo") then return false, "wepItemBadCombine" end

		local comp = magItem:GetComp()
		local moved = ix.magcomp.Fill(comp, cellItem.ammoType, cellItem:GetRoundsFor(comp.cap))

		if (moved < 1) then return false, "wepItemNoMagSpace" end

		magItem:SetData("comp", comp)

		local remaining = cellItem:GetCharge() - moved / math.max(1, comp.cap)

		if (remaining > 0.005) then
			cellItem:SetData("charge", remaining)
		else
			cellItem:Remove()
		end

		local owner = magItem:GetOwner()

		if (IsValid(owner)) then
			if (!bSilent) then
				owner:NotifyLocalized("wepItemLoaded", math.floor(moved / math.max(1, comp.cap) * 100 + 0.5))
			end

			local swep = ix.wepItems.GetEquipped(owner)

			if (swep) then
				ix.wepItems.RecountSpare(swep)
			end
		end

		return true, nil, moved
	end

	function ix.wepItems.FillMagFromKind(magItem, kind)
		local owner = magItem:GetOwner()
		local character = IsValid(owner) and owner.GetCharacter and owner:GetCharacter()

		if (!character) then return 0 end

		local total = 0

		for _, item in pairs(character:GetInventory():GetItems()) do
			if (item.base == "base_gcammo" and item.ammoType == kind) then
				local ok, _, moved = ix.wepItems.FillMag(magItem, item, true)

				if (ok) then
					total = total + moved
				end

				if (ix.magcomp.Space(magItem:GetComp()) < 1) then break end
			end
		end

		if (total > 0 and IsValid(owner)) then
			owner:NotifyLocalized("wepItemLoaded",
				math.floor(total / math.max(1, magItem:GetComp().cap) * 100 + 0.5))
		end

		return total
	end

	function ix.wepItems.InsertMag(client, weaponItem, magItem)
		if (magItem.base != "base_gcmag") then return false, "wepItemBadCombine" end
		if ((magItem.caliber or "blaster") != (weaponItem.magCaliber or "blaster")) then return false, "wepItemBadCaliber" end

		for _, carried in ipairs(IsValid(client) and client:GetWeapons() or {}) do
			if (carried.ixItem == weaponItem) then
				if (!carried.StartMagSwap) then return false, "wepItemBadCombine" end

				return carried:StartMagSwap(magItem:GetID())
			end
		end

		local old = weaponItem:GetData("mag")

		if (old and old.uid and old.comp and ix.magcomp.IsValid(old.comp)) then
			ix.wepItems.MaterializeMag(client, old.uid, old.comp)
		end

		weaponItem:SetData("mag", {uid = magItem.uniqueID, comp = ix.magcomp.Copy(magItem:GetComp())})
		magItem:Remove()

		return true
	end

	function ix.wepItems.EjectMag(client, swep)
		if (!swep.ixMag or !swep.ixMagUID) then return false, "wepItemNoMagIn" end

		ix.wepItems.MaterializeMag(client, swep.ixMagUID, swep.ixMag)
		swep.ixMag = nil
		swep.ixMagUID = nil
		swep:SetClip1(0)
		swep:SetMagCap(0)
		ix.wepItems.PersistSWEP(swep)
		ix.wepItems.RecountSpare(swep)

		if (swep.soundMagout) then
			swep:EmitSound(swep.soundMagout, 70, 100, 0.8, CHAN_AUTO)
		end

		return true
	end

	function ix.wepItems.GrantLoadout(client, class)
		local uniqueID

		if (ix.item.list[class]) then
			uniqueID = class
		elseif (string.sub(class, 1, 3) == "gc_" and ix.item.list[ string.sub(class, 4) ]) then
			uniqueID = string.sub(class, 4)
		else
			client:Give(class)

			return
		end

		local character = client.GetCharacter and client:GetCharacter()

		if (!character) then
			client:Give(ix.item.list[uniqueID].class or class)

			return
		end

		local inventory = character:GetInventory()

		for _, item in pairs(inventory:GetItems()) do
			if (item.uniqueID == uniqueID) then
				if (!item:GetData("equip")) then
					item:Equip(client)
				end

				return
			end
		end

		inventory:Add(uniqueID)

		for _, item in pairs(inventory:GetItems()) do
			if (item.uniqueID == uniqueID and !item:GetData("equip")) then
				item:Equip(client)

				break
			end
		end
	end
end
