local PLUGIN = PLUGIN
local ix = ix

function PLUGIN:RegisterSaveEnts()
	ix.vendor.RegisterPersistence()
end

function PLUGIN:InitPostEntity()
	ix.vendor.LoadStoredTypes()

	timer.Create("ixVendorSpawnPoints", ix.config.Get("vendorSpawnInterval", 10), 0, function()
		for _, spawnPoint in ipairs(ents.FindByClass("gc_vendor_spawn")) do
			spawnPoint:CheckSpawn()
		end
	end)
end

function PLUGIN:PlayerUse(client, entity)
	local vendor = entity.ixVendor
	if (!vendor) then return end
	if (entity:GetNetVar("ixDialogue")) then return end
	if ((client.ixVendorUseNext or 0) > CurTime()) then return end

	client.ixVendorUseNext = CurTime() + 1

	vendor:OpenFor(client)
end

function PLUGIN:EntityRemoved(entity)
	if (ix.shuttingDown) then return end

	local vendor = entity.ixVendor
	if (!vendor) then return end

	ix.vendor.active[entity] = nil
	vendor:CloseAll()

	if (vendor:ShouldDestroyDialogue()) then
		ix.vendor.DestroyDialogue(vendor:GetDialogueID())
	end
end

function PLUGIN:PlayerDisconnected(client)
	for entity in pairs(ix.vendor.active) do
		local vendor = IsValid(entity) and entity.ixVendor

		if (vendor) then
			vendor:CloseFor(client, true)
		end
	end
end
