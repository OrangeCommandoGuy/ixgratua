local SAVE_POLL_DELAY = 0.1

function ENT:CancelDoorlockPersistenceQueue()
	local name = self.ixDoorlockPersistenceTimer
	self.ixDoorlockPersistenceTimer = nil
	self.ixDoorlockPersistenceDirty = nil
	self.ixDoorlockPersistencePending = nil

	if (name) then
		timer.Remove(name)
	end
end

function ENT:QueueDoorlockPersistence()
	if (self.ixDoorlockPersistenceTimer) then return end

	ix.doorlock.persistenceTimerSerial = (ix.doorlock.persistenceTimerSerial or 0) + 1
	local name = "ixDoorlockSave-"..ix.doorlock.persistenceTimerSerial
	self.ixDoorlockPersistenceTimer = name
	timer.Create(name, SAVE_POLL_DELAY, 0, function()
		if (self.ixDoorlockPersistenceTimer != name) then return end

		if (!IsValid(self)) then
			self:CancelDoorlockPersistenceQueue()

			return
		end

		if (ix.shuttingDown or ix.doorlock.bCleaning) then
			self:WarnDoorlockPersistenceTeardown(ix.shuttingDown and "shutdown" or "map cleanup")
			self:CancelDoorlockPersistenceQueue()

			return
		end

		if (!self:CanSaveDoorlock()) then
			self:CancelDoorlockPersistenceQueue()
			ErrorNoHalt("[Doorlock] Save queue stopped for invalid keypad state; existing row retained.\n")

			return
		end

		if (self.ixSaveEntsBeingCreated) then return end

		self:SaveDoorlock()
	end)
end

function ENT:DoorlockPersistenceSubmitted()
	self.ixDoorlockPersistenceDirty = nil

	if (!self.ixSaveEntsID) then
		self.ixDoorlockPersistencePending = true
		self:QueueDoorlockPersistence()
	else
		self:CancelDoorlockPersistenceQueue()
	end
end

function ENT:GetDoorlockPersistencePayload()
	return ix.doorlock.ValidatePersistencePayload({
		version = 1,
		id = self.ixDoorlockID,
		config = self:GetDoorlockConfig(),
		links = self:GetDoorlockLinks()
	})
end

function ENT:CanSaveDoorlock()
	if (ix.shuttingDown and !self.ixSaveEntsID) then return false end

	if (self.ixDoorlockRestoring or self.ixDoorlockRestoreFailed or self.ixDoorlockRemoved
		or self.ixDoorlockDeleted or ix.doorlock.bCleaning) then return false end

	return self:GetDoorlockPersistencePayload() != nil
end

function ENT:WarnDoorlockPersistenceTeardown(reason)
	if (self.ixSaveEntsID or self.ixDoorlockTeardownWarned) then return end

	self.ixDoorlockTeardownWarned = true

	if (self.ixSaveEntsBeingCreated) then
		ErrorNoHalt("[Doorlock] Pending INSERT at "..reason.." for keypad "..tostring(self.ixDoorlockID)
			..": saveEnts tombstones its row if removal precedes the callback; submission was not durable.\n")
	else
		ErrorNoHalt("[Doorlock] Unsaved keypad at "..reason.."; authoring was not durable.\n")
	end
end

function ENT:PrepareDoorlockPersistenceTeardown(reason)
	if (reason == "map cleanup" and !self.ixSaveEntsID and self:MapCreationID() < 0) then
		if (!self:IsEFlagSet(EFL_KEEP_ON_RECREATE_ENTITIES)) then
			self:AddEFlags(EFL_KEEP_ON_RECREATE_ENTITIES)
			self.ixDoorlockCleanupFlagAdded = true
		end

		self.ixDoorlockCleanupKept = true
		self:CancelDoorlockPersistenceQueue()

		return
	end

	if (self.ixSaveEntsID) then
		self:SaveDoorlock()
	end

	self:WarnDoorlockPersistenceTeardown(reason)
	self:CancelDoorlockPersistenceQueue()
end

function ENT:ResumeDoorlockPersistenceAfterCleanup()
	if (!self.ixDoorlockCleanupKept) then return end

	if (self.ixDoorlockCleanupFlagAdded) then
		self:RemoveEFlags(EFL_KEEP_ON_RECREATE_ENTITIES)
	end

	self.ixDoorlockCleanupFlagAdded = nil
	self.ixDoorlockCleanupKept = nil
	self:SaveDoorlock()
end

function ENT:RemoveDoorlockPersistence()
	self:CancelDoorlockPersistenceQueue()

	if (self.ixDoorlockRemoved) then return end

	self.ixDoorlockRemoved = true

	if (self.ixDoorlockDeleted or self.ixDoorlockRestoreFailed or ix.doorlock.bCleaning
		or ix.shuttingDown) then return end

	local saveEnts = ix.saveEnts

	if (!saveEnts) then
		self.ixSaveEntsBeingCreated = nil

		return
	end

	if (IsValid(self)) then
		saveEnts:DeleteEntity(self)
	elseif (self.ixSaveEntsID) then
		saveEnts:DeleteEntityByID(self.ixSaveEntsID, ix.doorlock.CLASS)
		self.ixSaveEntsID = nil
	end

	self.ixSaveEntsBeingCreated = nil
end

function ENT:RestoreDoorlockPersistence(payload)
	local clean, err = ix.doorlock.ValidatePersistencePayload(payload)
	local success, applied

	if (clean) then
		self.ixDoorlockID = clean.id
		success, applied, err = pcall(self.ApplyDoorlockConfiguration, self, clean.config, clean.links, true)

		if (!success) then
			err = applied
		end

		if (success and applied == true) then
			success, err = pcall(self.Activate, self)
		end
	end

	self.ixDoorlockRestore = nil
	self.ixDoorlockRestoring = nil

	if (!success or applied != true) then
		self.ixDoorlockRestoreFailed = true
		self:CancelDoorlockPersistenceQueue()
		ErrorNoHalt("[Doorlock] Retaining saved keypad after restore failure: "..tostring(err).."\n")
		self:Remove()

		return false, err
	end

	return true
end

function ENT:SaveDoorlock()
	if (!IsValid(self) or !self:CanSaveDoorlock()) then return false, "kpPersistenceUnavailable" end

	local payload, err = self:GetDoorlockPersistencePayload()

	if (!payload) then return false, err end

	local saveEnts = ix.saveEnts

	if (!saveEnts or !saveEnts.dbLoaded or !saveEnts.storedTypes[self:GetClass()]
		or self.ixSaveEntsBeingCreated) then
		self:QueueDoorlockPersistence()

		return true
	end

	saveEnts:SaveEntity(self)

	return true
end
