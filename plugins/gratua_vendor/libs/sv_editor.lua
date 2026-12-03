local ix = ix

local MAX_TYPE_JSON = 65536

local function SanitizeText(value, maxLength)
	if (!isstring(value)) then return "" end

	return ix.gratua.TrimText(string.Trim(value), maxLength)
end

local function SanitizeItems(items)
	local out = {}
	local count = 0

	for uniqueID, entry in pairs(istable(items) and items or {}) do
		if (count >= ix.vendor.MAX_ITEMS) then break end

		if (isstring(uniqueID) and ix.item.list[uniqueID] and istable(entry)) then
			local maxStock = tonumber(entry.maxStock)
			maxStock = maxStock and math.Clamp(math.Round(maxStock), 1, 9999) or nil

			out[uniqueID] = {
				mode = math.Clamp(math.Round(tonumber(entry.mode) or ix.vendor.MODE_BOTH), 1, 3),
				price = tonumber(entry.price) and math.Clamp(math.Round(entry.price), 0, 10000000) or nil,
				sellPrice = tonumber(entry.sellPrice) and math.Clamp(math.Round(entry.sellPrice), 0, 10000000) or nil,
				stock = maxStock and math.Clamp(math.Round(tonumber(entry.stock) or maxStock), 0, maxStock) or nil,
				maxStock = maxStock
			}

			count = count + 1
		end
	end

	return out
end

local function SanitizeIDList(value)
	local out = {}

	for _, id in ipairs(istable(value) and value or {}) do
		if (isstring(id) and id != "") then
			out[#out + 1] = string.sub(id, 1, 64)
		end
	end

	return out
end

function ix.vendor.BuildEditPayload(client, entity)
	if (entity:GetClass() == "gc_vendor_spawn") then
		return {
			kind = "spawnpoint",
			typeID = entity:GetVendorType(),
			bRespawn = entity.bRespawn,
			respawnDelay = entity.respawnDelay,
			radius = entity.radius,
			types = ix.vendor.GetTypeIDs()
		}
	end

	local vendor = entity.ixVendor
	if (!vendor) then return end

	return vendor:BuildEditPayload()
end

function ix.vendor.GetDialogueIDs()
	local out = {}

	if (ix.dialogues) then
		for defID in pairs(ix.dialogues.definitions or {}) do
			out[#out + 1] = defID
		end
	end

	table.sort(out)
	return out
end

function ix.vendor.ApplyEdit(client, entity, data)
	local vendor = entity.ixVendor
	if (!vendor) then return end

	vendor.name = SanitizeText(data.name, ix.vendor.NAME_MAX)
	vendor.description = SanitizeText(data.description, ix.vendor.DESC_MAX)
	vendor.sellScale = ix.vendor.ClampSellScale(data.sellScale)
	vendor.money = tonumber(data.money) and math.Clamp(math.Round(data.money), 0, 100000000) or nil
	vendor.restockTime = math.Clamp(math.Round(tonumber(data.restockTime) or 0), 0, 604800)
	vendor.bDestroyDialogue = data.bDestroyDialogue == true
	vendor.items = SanitizeItems(data.items)
	vendor:ResetRestockTimer()

	vendor.factions = {}
	for _, factionID in ipairs(SanitizeIDList(data.factions)) do
		vendor.factions[factionID] = true
	end

	vendor.classes = {}
	for _, classID in ipairs(SanitizeIDList(data.classes)) do
		vendor.classes[classID] = true
	end

	local dialogueID = SanitizeText(data.dialogueID, ix.vendor.DIALOGUE_ID_MAX)
	if (dialogueID == "" or (ix.dialogues and ix.dialogues:Has(dialogueID))) then
		vendor.dialogueID = dialogueID
	end

	entity:SetNetVar("ixVendorName", vendor.name != "" and vendor.name or nil)

	if (ix.vendor.IsNextbot(entity) and vendor.name != "" and entity.SetNetVar) then
		entity:SetNetVar("ixNextbotName", vendor.name)
	end

	vendor:AssignDialogue()
	vendor:Save()
	vendor:Refresh()

	ix.log.Add(client, "vendorEdit", vendor:GetName())
end

function ix.vendor.ApplySpawnPointEdit(client, entity, data)
	entity:Configure({
		typeID = SanitizeText(data.typeID, 48),
		bRespawn = data.bRespawn == true,
		respawnDelay = math.Clamp(math.Round(tonumber(data.respawnDelay) or 60), 0, 86400),
		radius = math.Clamp(math.Round(tonumber(data.radius) or 512), 64, 4096),
		bSpawned = entity.bSpawned
	})

	ix.vendor.SaveEntity(entity)
	ix.log.Add(client, "vendorEdit", "spawnpoint:"..entity:GetVendorType())
end

function ix.vendor.LoadStoredTypes()
	local stored = ix.data.Get("ixVendorTypes", nil, false, true)
	ix.vendor.stored = istable(stored) and stored or {}

	for typeID, def in pairs(ix.vendor.stored) do
		ix.vendor.RegisterType(typeID, def)
	end
end

function ix.vendor.PersistStoredTypes()
	ix.data.Set("ixVendorTypes", ix.vendor.stored, false, true)
end

netstream.Hook("ixVendorEditRequest", function(client, entIndex)
	if (!ix.vendor.CanManage(client)) then return end

	local entity = Entity(tonumber(entIndex) or 0)
	if (!IsValid(entity)) then return end
	if (entity:GetClass() != "gc_vendor_spawn" and !entity.ixVendor) then return end

	local payload = ix.vendor.BuildEditPayload(client, entity)
	if (!payload) then return end

	netstream.Start(client, "ixVendorEditOpen", entity:EntIndex(), payload)
end)

netstream.Hook("ixVendorEditApply", function(client, entIndex, data, requestID)
	entIndex = tonumber(entIndex) or 0
	requestID = isnumber(requestID) and requestID or nil

	if (!ix.vendor.CanManage(client)) then
		client:NotifyLocalized("vendorNoAccess")
		netstream.Start(client, "ixVendorEditAck", entIndex, false, requestID)
		return
	end

	if (!istable(data)) then
		netstream.Start(client, "ixVendorEditAck", entIndex, false, requestID)
		return
	end

	local entity = Entity(entIndex)
	local bApplied = false

	if (IsValid(entity)) then
		if (entity:GetClass() == "gc_vendor_spawn") then
			ix.vendor.ApplySpawnPointEdit(client, entity, data)
			bApplied = true
		elseif (entity.ixVendor) then
			ix.vendor.ApplyEdit(client, entity, data)
			bApplied = true
		end
	end

	netstream.Start(client, "ixVendorEditAck", entIndex, bApplied, requestID)
end)

netstream.Hook("ixVendorEditAction", function(client, entIndex, action)
	if (!ix.vendor.CanManage(client)) then return end

	local entity = Entity(tonumber(entIndex) or 0)
	if (!IsValid(entity)) then return end
	if (entity:GetClass() != "gc_vendor_spawn" and !entity.ixVendor) then return end

	if (action == "moveHere") then
		local trace = client:GetEyeTrace()
		if (!trace.Hit or trace.HitPos:DistToSqr(client:GetPos()) > 1024 * 1024) then return end

		entity:SetPos(trace.HitPos)
		entity.idleHomePos = trace.HitPos

		ix.vendor.SaveEntity(entity)
	elseif (action == "faceMe") then
		local direction = client:GetPos() - entity:GetPos()
		entity:SetAngles(Angle(0, direction:Angle().yaw, 0))

		ix.vendor.SaveEntity(entity)
	elseif (action == "delete") then
		local vendor = entity.ixVendor

		if (vendor) then
			vendor:Delete()
		else
			entity:Remove()
		end
	elseif (action == "reroll") then
		local vendor = entity.ixVendor
		local typeID = vendor and vendor:GetTypeID() or ""
		if (typeID == "" or !ix.vendor.GetType(typeID)) then return end

		local data = ix.vendor.RollFromType(typeID)
		data.dialogueID = vendor:GetDialogueID()
		data.bDestroyDialogue = vendor:ShouldDestroyDialogue()

		local rerolled = ix.vendor.Attach(entity, data)
		rerolled:Save()
		rerolled:Refresh()

		netstream.Start(client, "ixVendorEditOpen", entity:EntIndex(), rerolled:BuildEditPayload(), true)
	end
end)

netstream.Hook("ixVendorMake", function(client, entIndex, typeID)
	if (!ix.vendor.CanManage(client)) then return end

	local entity = Entity(tonumber(entIndex) or 0)
	if (!IsValid(entity) or entity.ixVendor) then return end
	if (!ix.vendor.IsNextbot(entity)) then return end

	local data = {}

	if (isstring(typeID) and typeID != "") then
		local vendorType = ix.vendor.GetType(typeID)
		if (!vendorType) then return end

		data = ix.vendor.RollFromType(typeID)

		if (vendorType.bCloneDialogue and data.dialogueID != "") then
			local cloneID = ix.vendor.CloneDialogue(data.dialogueID, typeID)

			if (cloneID) then
				data.dialogueID = cloneID
			end
		end
	end

	local vendor = ix.vendor.Attach(entity, data)
	vendor:Save()
	ix.log.Add(client, "vendorSpawn", vendor:GetName())

	netstream.Start(client, "ixVendorEditOpen", entity:EntIndex(), vendor:BuildEditPayload())
end)

function ix.vendor.RemoveVendorComponent(client, entity)
	if (!IsValid(entity) or !entity.ixVendor) then return end
	if (!ix.vendor.IsNextbot(entity)) then return end

	local vendor = entity.ixVendor

	if (vendor:ShouldDestroyDialogue()) then
		ix.vendor.DestroyDialogue(vendor:GetDialogueID())
	end

	if (ix.saveEnts) then
		ix.saveEnts:DeleteEntity(entity)
	end

	ix.vendor.Detach(entity)
	ix.log.Add(client, "vendorEdit", "removed:"..vendor:GetName())
end

function ix.vendor.SpawnAtTrace(client, typeID, bSpawnPoint)
	typeID = isstring(typeID) and SanitizeText(typeID, 48) or ""

	local trace = client:GetEyeTrace()
	if (!trace.Hit or trace.HitPos:DistToSqr(client:GetPos()) > 1024 * 1024) then
		return false, "vendorBadPosition"
	end

	local angles = Angle(0, (client:GetPos() - trace.HitPos):Angle().yaw, 0)

	if (bSpawnPoint) then
		local entity = ents.Create("gc_vendor_spawn")
		if (!IsValid(entity)) then return false end

		entity:SetPos(trace.HitPos)
		entity:SetAngles(angles)
		entity:Spawn()
		entity:Configure({typeID = typeID})

		ix.vendor.SaveEntity(entity)
		ix.log.Add(client, "vendorSpawn", "spawnpoint:"..typeID)
		return true
	end

	if (typeID == "") then
		local entity = ents.Create("gc_vendor")
		if (!IsValid(entity)) then return false end

		entity:SetPos(trace.HitPos)
		entity:SetAngles(angles)
		entity:Spawn()
		entity:Activate()

		local vendor = entity:ConfigureVendor({})
		vendor:Save()
		ix.log.Add(client, "vendorSpawn", "unnamed")

		netstream.Start(client, "ixVendorEditOpen", entity:EntIndex(), vendor:BuildEditPayload())
		return true
	end

	if (!ix.vendor.GetType(typeID)) then
		return false, "vendorBadType"
	end

	local entity = ix.vendor.SpawnFromType(typeID, trace.HitPos, angles)

	if (IsValid(entity)) then
		ix.log.Add(client, "vendorSpawn", entity.ixVendor:GetName())
		return true
	end

	return false, "vendorBadType"
end

function ix.vendor.SendTypes(client)
	local builtin = {}

	ix.vendor.EachType(function(typeID)
		if (ix.vendor.stored[typeID] == nil) then
			builtin[#builtin + 1] = typeID
		end
	end)

	table.sort(builtin)
	netstream.Start(client, "ixVendorTypesOpen", ix.vendor.stored, builtin, ix.vendor.GetDialogueIDs())
end

netstream.Hook("ixVendorRemoveVendor", function(client, entIndex)
	if (!ix.vendor.CanManage(client)) then return end

	ix.vendor.RemoveVendorComponent(client, Entity(tonumber(entIndex) or 0))
end)

netstream.Hook("ixVendorMakeRequest", function(client, entIndex)
	if (!ix.vendor.CanManage(client)) then return end

	local entity = Entity(tonumber(entIndex) or 0)
	if (!IsValid(entity) or entity.ixVendor) then return end
	if (!ix.vendor.IsNextbot(entity)) then return end

	netstream.Start(client, "ixVendorMakeMenu", entity:EntIndex(), ix.vendor.GetTypeIDs())
end)

netstream.Hook("ixVendorSpawn", function(client, typeID, bSpawnPoint)
	if (!ix.vendor.CanManage(client)) then return end

	local bSuccess, fault = ix.vendor.SpawnAtTrace(client, typeID, bSpawnPoint == true)

	if (!bSuccess and fault) then
		client:NotifyLocalized(fault)
	end
end)

netstream.Hook("ixVendorTypesRequest", function(client)
	if (!ix.vendor.CanManage(client)) then return end

	ix.vendor.SendTypes(client)
end)

netstream.Hook("ixVendorTypeSave", function(client, typeID, def)
	if (!ix.vendor.CanManage(client)) then return end
	if (!isstring(typeID) or !typeID:match("^[%w_%-]+$") or #typeID > 48) then return end
	if (!istable(def)) then return end

	local encoded = util.TableToJSON(def)
	if (!encoded or #encoded > MAX_TYPE_JSON) then return end

	ix.vendor.stored[typeID] = def
	ix.vendor.PersistStoredTypes()
	ix.vendor.RegisterType(typeID, def)

	client:NotifyLocalized("vendorTypeSaved", typeID)
end)

netstream.Hook("ixVendorTypeDelete", function(client, typeID)
	if (!ix.vendor.CanManage(client)) then return end
	if (!isstring(typeID) or ix.vendor.stored[typeID] == nil) then return end

	ix.vendor.stored[typeID] = nil
	ix.vendor.types[typeID] = nil
	ix.vendor.PersistStoredTypes()

	client:NotifyLocalized("vendorTypeDeleted", typeID)
end)
