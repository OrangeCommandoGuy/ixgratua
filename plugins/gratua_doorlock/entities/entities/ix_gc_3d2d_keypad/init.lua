include("shared.lua")

AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")

include("sv_persistence.lua")

local SINE_FEEDBACK_STEP = 0.05

function ENT:SetCode(code)
	if (!isstring(code) or !code:match("^%d%d%d%d$")) then return false end

	self.ixPasscode = code

	if (self.ixDoorlockConfig) then
		self.ixDoorlockConfig.code = code
	end

	return true
end

function ENT:GetCode()
	return self.ixPasscode
end

function ENT:InitializeDoorlock()
	local restored = self.ixDoorlockRestore
	local config = restored and restored.config or {
		name = "",
		code = string.format("%04d", math.random(0, 9999)),
		securityLevel = ix.doorlock.DEFAULT_SECURITY_LEVEL,
		allowHacking = true,
		startLocked = true,
		relockDelay = 10,
		exclusive = true
	}

	self.ixDoorlockID = restored and restored.id or tostring(self:EntIndex())..":"..tostring(SysTime())
	self.ixDoorlockRevision = 0
	self.linkedEntities = {}
	self:ApplyDoorlockConfiguration(config, restored and restored.links or {}, true)
	self.ixDoorlockRestore = nil

	timer.Simple(0, function()
		if (IsValid(self) and !self.ixSaveEntsID) then
			self:SaveDoorlock()
		end
	end)
end

function ENT:GetDoorlockConfig()
	return table.Copy(self.ixDoorlockConfig)
end

function ENT:GetDoorlockLinks()
	return table.Copy(self.ixDoorlockLinks or {})
end

function ENT:BuildDoorlockPayload()
	local links = self:GetDoorlockLinks()
	local linked, unresolved, targets = {}, {}, {}

	for _, locator in ipairs(links) do
		linked[locator.mapID] = true

		if (!self:ResolveDoorlockTarget(locator)) then
			unresolved[#unresolved + 1] = locator.mapID
		end
	end

	for class in pairs(ix.doorlock.DOOR_CLASSES) do
		for _, target in ipairs(ents.FindByClass(class)) do
			local mapID = target:MapCreationID()
			if (mapID < 0) then continue end

			targets[#targets + 1] = {
				mapID = mapID,
				class = class,
				name = target:GetName(),
				label = tostring(mapID).." | "..target:GetName().." | "..class,
				distance = math.sqrt(self:GetPos():DistToSqr(target:GetPos())),
				linked = linked[mapID] == true
			}
		end
	end

	table.sort(targets, function(a, b)
		if (a.distance == b.distance) then return a.mapID < b.mapID end

		return a.distance < b.distance
	end)

	for index = #targets, ix.doorlock.MAX_CANDIDATES + 1, -1 do targets[index] = nil end

	return {
		id = self.ixDoorlockID,
		revision = self.ixDoorlockRevision,
		config = self:GetDoorlockConfig(),
		links = links,
		targets = targets,
		locked = self:GetLocked(),
		unresolved = unresolved
	}
end

function ENT:GetDoorlockTimerName(kind)
	return "ixDoorlock"..kind..self:EntIndex()
end

function ENT:ResolveDoorlockTarget(locator)
	local target = ents.GetMapCreatedEntity(locator.mapID)

	if (!IsValid(target) or target:GetClass() != locator.class or target:GetName() != locator.name) then
		return nil
	end

	return target
end

function ENT:UnbindDoorlockTarget(target)
	self.linkedEntities[target] = nil

	if (!IsValid(target) or !target.ixDoorlockControllers) then return end

	target.ixDoorlockControllers[self] = nil

	for controller in pairs(target.ixDoorlockControllers) do
		if (ix.doorlock.IsKeypad(controller)) then return end

		target.ixDoorlockControllers[controller] = nil
	end

	local bLocked = target.ixDoorlockInitialLocked
	target.ixDoorlockControllers = nil
	target.ixDoorlockInitialLocked = nil
	target:Fire(bLocked and "Lock" or "Unlock", "", 0, self, self)
end

function ENT:BindDoorlockLinks()
	local wanted = {}

	for _, locator in ipairs(self.ixDoorlockLinks or {}) do
		local target = self:ResolveDoorlockTarget(locator)

		if (!target) then continue end

		wanted[target] = true

		if (!target.ixDoorlockControllers) then
			local locked = target:GetInternalVariable("m_bLocked")
			target.ixDoorlockInitialLocked = locked == true or locked == 1
			target.ixDoorlockControllers = {}
		end

		target.ixDoorlockControllers[self] = true
	end

	for target in pairs(self.linkedEntities) do
		if (!wanted[target]) then
			self:UnbindDoorlockTarget(target)
		end
	end

	self.linkedEntities = wanted
end

function ENT:ApplyDoorlockConfiguration(config, links, bRestoring)
	local clean, err = ix.doorlock.ValidateConfig(config)
	if (!clean) then return false, err end

	local cleanLinks, linkError = ix.doorlock.ValidateLinks(links)
	if (!cleanLinks) then return false, linkError end

	local previous = self.ixDoorlockConfig
	self.ixDoorlockConfig = clean
	self.ixDoorlockLinks = cleanLinks
	self.ixDoorlockRevision = (self.ixDoorlockRevision or 0) + 1
	self:SetCode(clean.code)
	self:SetSecurityLevel(clean.securityLevel)
	self:SetAllowHacking(clean.allowHacking)

	if (!previous or previous.securityLevel != clean.securityLevel or bRestoring) then
		self:AssignSineCode()
	end

	if (self.ixDoorlockRestoring) then return true end

	self:BindDoorlockLinks()

	local bLocked = self:GetLocked()

	if (bRestoring) then
		bLocked = clean.startLocked
	end

	self:SetDoorlockState(bLocked, true)

	return true
end

function ENT:CanDoorlockInteract(client, bStarting)
	if (!IsValid(client) or !client:IsPlayer() or !client:Alive() or !client:GetCharacter()) then
		return false
	end

	if (client:IsRestricted() or client:IsAFK()) then return false end
	if (!bStarting and (client:Get3D2DInteraction() != self or self:GetUser() != client)) then
		return false
	end

	if (client:GetPos():DistToSqr(self:GetPos()) > self.useRange * self.useRange) then return false end

	local trace = util.TraceLine({
		start = client:EyePos(),
		endpos = self:WorldSpaceCenter(),
		filter = client,
		mask = MASK_SOLID
	})

	return !trace.Hit or trace.Entity == self
end

function ENT:Use(activator)
	if (!self:CanDoorlockInteract(activator, true)) then return end

	local base = scripted_ents.GetStored(self.Base)

	if (base) then
		base.t.Use(self, activator)
	end
end

local function ThrottledKeypadUse(client, ent)
	if (!ix.doorlock.IsKeypad(ent) or !ent:CanDoorlockInteract(client)) then return false end
	if ((client.ixNextKeypadUse or 0) > CurTime() or (ent.ixNextKeypadUse or 0) > CurTime()) then
		return false
	end

	client.ixNextKeypadUse = CurTime() + ix.doorlock.ATTEMPT_DELAY
	ent.ixNextKeypadUse = client.ixNextKeypadUse

	return true
end

netstream.Hook("ixKeypadSinePing", function(client, ent, amp, freq, phase)
	if (!ThrottledKeypadUse(client, ent)) then return end
	if (!ent:GetAllowHacking()) then return end
	if (!ix.doorlock.IsFinite(amp) or !ix.doorlock.IsFinite(freq) or !ix.doorlock.IsFinite(phase)) then
		return
	end

	local data = ix.sinecode.GetComplexity(ent:GetSecurityLevel())

	if (amp < data.amplitude[1] or amp > data.amplitude[2]
		or freq < data.frequency[1] or freq > data.frequency[2]
		or phase < data.phase[1] or phase > data.phase[2]) then return end

	local userSine = ix.sinecode.New(amp, freq, phase)

	ent:EmitSound("gratua/bank/cyberpunk/ui_menu_map_pin_on.wav")

	local ok, diff = ent:TestSineCode(userSine)
	if (ok) then
		ent:Unlock()
		ent:AssignSineCode()
	end

	local feedback = math.ceil(diff / SINE_FEEDBACK_STEP) * SINE_FEEDBACK_STEP
	netstream.Start(client, "ixKeypadSinePing", ent, feedback, ok)
end)

netstream.Hook("ixKeypadTestPasscode", function(client, ent, passcode)
	if (!isstring(passcode) or !passcode:match("^%d%d%d%d$")) then return end
	if (!ThrottledKeypadUse(client, ent) or ent:GetCode() != passcode) then return end

	ent:Unlock()
end)

function ENT:GetLinkedEntities()
	return self.linkedEntities
end

function ENT:LinkEntity(target)
	if (!IsValid(target) or !ix.doorlock.DOOR_CLASSES[target:GetClass()]) then
		return false, "kpInvalidTarget"
	end

	local locator = {mapID = target:MapCreationID(), class = target:GetClass(), name = target:GetName()}
	local links = self:GetDoorlockLinks()
	links[#links + 1] = locator

	local success, err = self:ApplyDoorlockConfiguration(self:GetDoorlockConfig(), links)
	if (!success) then return false, err end

	self:SaveDoorlock()

	return true
end

function ENT:UnlinkEntity(target)
	if (!IsValid(target)) then return false, "kpInvalidTarget" end

	local links = self:GetDoorlockLinks()

	for index, locator in ipairs(links) do
		if (self:ResolveDoorlockTarget(locator) != target) then continue end

		table.remove(links, index)
		self:ApplyDoorlockConfiguration(self:GetDoorlockConfig(), links)
		self:SaveDoorlock()

		return true
	end

	return false, "kpNotLinked"
end

function ENT:LockLinked(target)
	if (!IsValid(target)) then return end

	target:Fire("Close", "", 0, self, self)
	target:Fire("Lock", "", 0, self, self)
end

function ENT:UnlockLinked(target)
	if (!IsValid(target)) then return end

	target:Fire("Unlock", "", 0, self, self)
	target:Fire("Open", "", 0, self, self)
end

function ENT:GetConnectedKeypads()
	local queue, visited = {self}, {[self] = true}
	local index = 1

	while (index <= #queue) do
		for target in pairs(queue[index].linkedEntities or {}) do
			if (!IsValid(target)) then continue end

			for controller in pairs(target.ixDoorlockControllers or {}) do
				if (!ix.doorlock.IsKeypad(controller) or visited[controller]) then continue end

				visited[controller] = true
				queue[#queue + 1] = controller
			end
		end

		index = index + 1
	end

	return queue
end

function ENT:SetDoorlockState(bLocked, bSilent)
	local controllers = self:GetConnectedKeypads()
	local applied = {}

	for _, controller in ipairs(controllers) do
		controller:SetLocked(bLocked)
		timer.Remove(controller:GetDoorlockTimerName("Relock"))
	end

	for _, controller in ipairs(controllers) do
		for target in pairs(controller.linkedEntities) do
			if (!IsValid(target) or applied[target]) then continue end

			applied[target] = true

			if (bLocked) then
				controller:LockLinked(target)
			else
				controller:UnlockLinked(target)
			end
		end
	end

	local delay = self.ixDoorlockConfig.relockDelay

	if (!bLocked and delay > 0) then
		for _, controller in ipairs(controllers) do
			timer.Create(controller:GetDoorlockTimerName("Relock"), delay, 1, function()
				if (IsValid(controller)) then
					controller:Lock()
				end
			end)
		end
	end

	if (bSilent) then return end

	self:EmitSound(bLocked and "gratua/bank/warframe/DuviriAcrithisMaskCloseA.wav"
		or "gratua/bank/warframe/DuviriAcrithisMaskOpenA.wav")
end

function ENT:Lock(bSilent)
	self:SetDoorlockState(true, bSilent)
end

function ENT:Unlock(bSilent)
	self:SetDoorlockState(false, bSilent)
end

function ENT:OnRemove()
	timer.Remove(self:GetDoorlockTimerName("Relock"))
	timer.Remove("ix3D2DUse"..self:EntIndex())
	self:CancelDoorlockPersistenceQueue()

	for target in pairs(self.linkedEntities or {}) do self:UnbindDoorlockTarget(target) end

	local client = self:GetUser()

	if (IsValid(client) and client:Get3D2DInteraction() == self) then
		client:Set3D2DInteraction(nil)
	end

	self:RemoveDoorlockPersistence()
end
