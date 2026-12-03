local VENDORTYPE = ix.meta.vendorType

function VENDORTYPE:Spawn(pos, angles, spawnPoint)
	local data = ix.vendor.RollFromType(self.id)
	if (!data) then return end

	local entity

	if (self.class == "static") then
		entity = ents.Create("gc_vendor")
		if (!IsValid(entity)) then return end

		entity:SetPos(pos)
		entity:SetAngles(Angle(0, angles and angles.yaw or 0, 0))
		entity:SetModel(self:PickModel())
		entity:Spawn()
		entity:Activate()

		if (self.skin) then
			entity:SetSkin(self.skin)
		end
	else
		if (!ix.nbSpawner or !ix.nbSpawner.IsNextbotClass(self.class)) then return end

		entity = ix.nbSpawner.Spawn(self.class, pos, self.nbFaction != "" and self.nbFaction or nil, {
			friendlyToPlayers = true
		})

		if (!IsValid(entity)) then return end

		if (#self.models > 0) then
			entity:SetModel(self:PickModel())
		end

		if (self.skin) then
			entity:SetSkin(self.skin)
		end
	end

	if (self.bCloneDialogue and data.dialogueID != "") then
		local cloneID = ix.vendor.CloneDialogue(data.dialogueID, self.id)

		if (cloneID) then
			data.dialogueID = cloneID
			data.bDestroyDialogue = self.bDestroyDialogue
		end
	end

	local vendor = self.class == "static" and entity:ConfigureVendor(data) or ix.vendor.Attach(entity, data)
	entity.ixVendorSpawn = spawnPoint
	vendor:Save()

	return entity
end
