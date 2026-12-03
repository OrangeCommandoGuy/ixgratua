local ix = ix

ix.vendor.active = ix.vendor.active or {}

ix.log.AddType("vendorBuy", function(client, itemName, price, vendorName)
	return string.format("%s bought %s for %d from vendor '%s'", client:Name(), itemName, price, vendorName)
end)

ix.log.AddType("vendorSell", function(client, itemName, price, vendorName)
	return string.format("%s sold %s for %d to vendor '%s'", client:Name(), itemName, price, vendorName)
end)

ix.log.AddType("vendorEdit", function(client, vendorName)
	return string.format("%s edited vendor '%s'", client:Name(), vendorName)
end)

ix.log.AddType("vendorSpawn", function(client, vendorName)
	return string.format("%s spawned vendor '%s'", client:Name(), vendorName)
end)

function ix.vendor.CanManage(client)
	return IsValid(client) and CAMI.PlayerHasAccess(client, "Helix - Manage Vendors")
end

function ix.vendor.IsNextbot(entity)
	return IsValid(entity) and ix.vendor.IsNextbotClass(entity:GetClass())
end

function ix.vendor.GetUseRangeSqr(bTrade)
	local range = ix.config.Get("vendorUseRange", 128) + (bTrade and 96 or 0)
	return range * range
end

function ix.vendor.SaveEntity(entity)
	if (!ix.saveEnts or !IsValid(entity)) then return end

	ix.saveEnts:SaveEntity(entity)
end

function ix.vendor.GetTakenNames()
	local taken = {}

	for entity in pairs(ix.vendor.active) do
		if (!IsValid(entity)) then
			ix.vendor.active[entity] = nil
			continue
		end

		local vendor = entity.ixVendor

		if (vendor and vendor.name != "") then
			taken[vendor.name] = true
		end
	end

	return taken
end

function ix.vendor.Attach(entity, data)
	if (!IsValid(entity)) then return end

	local vendor = ix.vendor.New(data)
	vendor:SetEntity(entity)

	entity.ixVendor = vendor
	entity.ixVendorReceivers = entity.ixVendorReceivers or {}
	entity:SetNetVar("ixVendor", true)
	entity:SetNetVar("ixVendorName", vendor.name != "" and vendor.name or nil)
	ix.vendor.active[entity] = true

	if (ix.vendor.IsNextbot(entity)) then
		vendor:SetupNextbot()
	end

	vendor:AssignDialogue()

	return vendor
end

function ix.vendor.Detach(entity)
	if (!IsValid(entity)) then return end

	local vendor = entity.ixVendor

	if (vendor) then
		vendor:CloseAll()
		vendor:SetEntity(nil)
	end

	entity.ixVendor = nil
	entity:SetNetVar("ixVendor", nil)
	entity:SetNetVar("ixVendorName", nil)
	ix.vendor.active[entity] = nil

	if (ix.dialogues and entity:GetNetVar("ixDialogue")) then
		ix.dialogues:AssignEntity(entity, nil)
	end
end

function ix.vendor.Open(client, entity)
	local vendor = ix.vendor.GetEntity(entity)
	if (!vendor) then return end

	vendor:OpenFor(client)
end

function ix.vendor.BuildSnapshot(client, entity)
	local vendor = ix.vendor.GetEntity(entity)
	if (!vendor) then return end

	return vendor:BuildSnapshot(client)
end

function ix.vendor.CloneDialogue(templateID, typeID)
	if (!ix.dialogues or !isstring(templateID) or templateID == "") then return end

	local stored = ix.dialogues.stored and ix.dialogues.stored[templateID]
	if (!istable(stored)) then return end

	local cloneID = ix.vendor.CLONE_PREFIX..typeID.."_"..os.time().."_"..math.random(1000, 9999)

	ix.dialogues.stored[cloneID] = table.Copy(stored)
	ix.dialogues:PersistStored()
	ix.dialogues:RegisterStored(cloneID, ix.dialogues.stored[cloneID])

	return cloneID
end

function ix.vendor.DestroyDialogue(defID)
	if (!ix.dialogues or !isstring(defID)) then return end
	if (!string.StartsWith(defID, ix.vendor.CLONE_PREFIX)) then return end

	ix.dialogues.definitions[defID] = nil

	if (istable(ix.dialogues.stored) and ix.dialogues.stored[defID] != nil) then
		ix.dialogues.stored[defID] = nil
		ix.dialogues:PersistStored()
	end
end

function ix.vendor.SpawnFromType(typeID, pos, angles, spawnPoint)
	local vendorType = ix.vendor.GetType(typeID)
	if (!vendorType) then return end

	return vendorType:Spawn(pos, angles, spawnPoint)
end

function ix.vendor.RestoreStatic(entity, data)
	if (!istable(data.vendor)) then
		entity:Remove()
		return
	end

	entity:ConfigureVendor(data.vendor, data.actor, data.skin)
end

function ix.vendor.RestoreNextbot(entity, data)
	if (!istable(data.vendor)) then return end

	entity:Activate()

	if (isstring(data.vendorModel) and data.vendorModel != "") then
		entity:SetModel(data.vendorModel)
	end

	if (data.vendorUnitClass and isfunction(entity.SelectClass)
		and istable(entity.unitClasses) and entity.unitClasses[data.vendorUnitClass]) then
		entity:SelectClass(data.vendorUnitClass)
	end

	if (data.vendorNbFaction and isfunction(entity.SetFaction)) then
		entity:SetFaction(data.vendorNbFaction)
	end

	ix.vendor.Attach(entity, data.vendor)
end

local function SaveVendorData(entity, data)
	local vendor = entity.ixVendor
	if (!vendor) then return data end

	return vendor:BuildSaveData(data)
end

function ix.vendor.RegisterPersistence()
	if (!ix.saveEnts) then return end

	ix.saveEnts:RegisterEntity("gc_vendor", true, true, true, {
		OnSave = SaveVendorData,
		OnRestorePreSpawn = function(entity, data)
			local actor = istable(data.actor) and data.actor or {}
			local model = ix.actor.SanitiseModel(actor.model or data.vendorModel)

			if (model) then
				entity:SetModel(model)
			end
		end,
		OnRestore = function(entity, data)
			ix.vendor.RestoreStatic(entity, data)
		end,
		ShouldSave = function(entity)
			return entity.ixVendor != nil
		end,
		ShouldRestore = function(data)
			return istable(data.vendor), true
		end
	})

	ix.saveEnts:RegisterEntity("gc_vendor_spawn", true, true, true, {
		OnSave = function(entity, data)
			data.spawn = {
				typeID = entity:GetVendorType(),
				bRespawn = entity.bRespawn,
				respawnDelay = entity.respawnDelay,
				radius = entity.radius,
				bSpawned = entity.bSpawned
			}

			return data
		end,
		OnRestore = function(entity, data)
			if (istable(data.spawn)) then
				entity:Configure(data.spawn)
			end
		end
	})

	for _, class in ipairs(ix.vendor.GetNextbotClasses()) do
		ix.saveEnts:RegisterEntity(class, true, true, true, {
			ShouldSave = function(entity)
				return entity.ixVendor != nil
			end,
			ShouldRestore = function(data)
				return istable(data.vendor), true
			end,
			OnSave = SaveVendorData,
			OnRestore = function(entity, data)
				ix.vendor.RestoreNextbot(entity, data)
			end
		})
	end
end

netstream.Hook("ixVendorClose", function(client, entIndex)
	local vendor = ix.vendor.GetEntity(Entity(tonumber(entIndex) or 0))
	if (!vendor) then return end

	vendor:CloseFor(client, true)
end)

netstream.Hook("ixVendorTrade", function(client, entIndex, uniqueID, bSelling)
	local vendor = ix.vendor.GetEntity(Entity(tonumber(entIndex) or 0))
	if (!vendor or !isstring(uniqueID)) then return end

	if ((client.ixVendorTradeNext or 0) > CurTime()) then return end
	client.ixVendorTradeNext = CurTime() + 0.2

	vendor:Trade(client, uniqueID, bSelling == true)
end)

timer.Create("ixVendorRange", 2, 0, function()
	local rangeSqr = ix.vendor.GetUseRangeSqr(true)

	for entity in pairs(ix.vendor.active) do
		if (!IsValid(entity)) then
			ix.vendor.active[entity] = nil
			continue
		end

		local vendor = entity.ixVendor
		if (!vendor) then continue end

		for client in pairs(vendor:GetReceivers()) do
			if (!IsValid(client) or !vendor:IsAvailable() or client:GetPos():DistToSqr(entity:GetPos()) > rangeSqr) then
				vendor:CloseFor(client)
			end
		end
	end
end)

timer.Create("ixVendorRestock", 30, 0, function()
	for entity in pairs(ix.vendor.active) do
		if (!IsValid(entity)) then
			ix.vendor.active[entity] = nil
			continue
		end

		local vendor = entity.ixVendor

		if (vendor and vendor:NeedsRestock() and vendor:Restock()) then
			vendor:Save()
			vendor:Refresh()
		end
	end
end)
