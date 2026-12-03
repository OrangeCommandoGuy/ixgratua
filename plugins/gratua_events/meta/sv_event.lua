local EVENT = ix.meta.event

function EVENT:RegionID(zoneId)
	return "event:"..self.id..":"..tostring(zoneId or "zone_1")
end

function EVENT:MarkDirty()
	if (ix.event.MarkDirty) then
		ix.event.MarkDirty(self)
	end
end

function EVENT:UpdateDB()
	if (ix.event.Save) then
		ix.event.Save(self)
	end
end

function EVENT:ApplyEventControl(id, active)
	local target = ix.event:Get(id)
	if (!target or target._stopping or target._controllingEvent) then return end
	if (target.map != "" and target.map != game.GetMap()) then return end
	if (active == target.active) then return end

	local previous = self._controllingEvent
	self._controllingEvent = true
	local ok, err = pcall(ix.event.Toggle, ix.event, id, active)
	self._controllingEvent = previous

	if (!ok) then error(err, 0) end
end

function EVENT:ControlEvent(id, active)
	if (!isstring(id) or id == "" or id == self.id) then return end

	if (!ix.event.restoreControls) then
		self:ApplyEventControl(id, active)
		return
	end

	local vars = self._vars
	local stopping = self._stopping
	ix.event.restoreControls[#ix.event.restoreControls + 1] = function()
		if (!rawequal(ix.event:Get(self.id), self)) then return end
		if (!stopping and (!self.active or self._vars != vars)) then return end

		self:ApplyEventControl(id, active)
	end
end

function EVENT:Track(ent)
	if (IsValid(ent)) then
		ent.ixEvent = self.id
		self.spawned[#self.spawned + 1] = ent
	end

	return ent
end

function EVENT:CreateRegions()
	if (!ix.region) then return end
	for _, z in ipairs(self:GetZones()) do
		if (istable(z.regionVerts) and #z.regionVerts >= 3) then
			ix.region.Create(self:RegionID(z.id), {
				name = z.name or self.name,
				map = self.map,
				shape = z.shape or "poly",
				verts = z.regionVerts,
				zMin = z.zMin or 0,
				zMax = z.zMax or 0
			})
		end
	end
end

function EVENT:RemoveRegions()
	if (!ix.region) then return end
	for _, z in ipairs(self:GetZones()) do
		ix.region.Remove(self:RegionID(z.id))
	end
end

local function NearestActor(def, radius)
	if (!ents or !ents.FindInSphere) then return end

	local origin = ix.event.DefPos(def)
	local best, bestD
	for _, ent in ipairs(ents.FindInSphere(origin, radius) or {}) do
		if (IsValid(ent) and !ent.ixEvent and !ent.ixEventRole
			and ent.GetClass and ent:GetClass() == def.class
			and (!ent.Health or ent:Health() > 0)) then
			local p = ent:GetPos()
			local dx, dy, dz = p.x - origin.x, p.y - origin.y, p.z - origin.z
			local d = dx * dx + dy * dy + dz * dz
			if (!bestD or d < bestD) then
				best, bestD = ent, d
			end
		end
	end
	return best
end

function EVENT:CastRoles()
	self._cast = self._cast or {}

	local byId = {}

	for _, e in ipairs(self.placedEntities or {}) do
		byId[e.id] = e
	end

	for _, role in ipairs(self:GetRoles()) do
		local def = role.ref and byId[role.ref]
		local actor

		if (def and role.fill == "nearest") then
			actor = NearestActor(def, tonumber(role.radius) or 1024)
			if (IsValid(actor)) then
				actor.ixEventRole = self.id
			end
		end

		if (!IsValid(actor)) then
			actor = def and self:SpawnEntity(def)
		end

		if (IsValid(actor)) then
			self._cast[role.id] = actor
		elseif (role.required) then
			return role.name or role.id or "?"
		end
	end
end

function EVENT:Activate()
	if (self.active) then return end
	self.active = true

	if (self.isSuspended) then
		if (self._editorTest) then self._editorTest.run = self._vars end
		self:Resume()
	else
		self.spawned = {}
		self.envEnts = {}
		self.doorState = {}
		self.waitTimers = {}
		self._cast = {}
		self._fx = nil

		local missing = self:CastRoles()
		if (missing) then
			self:Teardown()
			self.active = false
			hook.Run("OnEventCastFailed", self, missing)

			for _, client in ipairs(player.GetAll()) do
				if (ix.event:CanManage(client)) then
					client:NotifyLocalized("eventEventSCouldNotAssign", (self.name or self.id), tostring(missing))
				end
			end

			return
		end

		self:CreateRegions()
		self:RunGraph(self.graph and self.graph.start)
	end

	if (self._editorTest and self._editorTest.failed) then
		self:Deactivate(true)
		return
	end

	for _, client in ipairs(player.GetAll()) do
		if (ix.event:CanManage(client)) then
			client:NotifyLocalized("eventEventSIsActive", (self.name or self.id))
		end
	end

	self:MarkDirty()
	hook.Run("OnEventActivated", self)
end

function EVENT:Deactivate(forceTeardown)
	if (!self.active or self._stopping or self._controllingEvent) then return end
	self._editorTest = nil

	if (self._pendingRestore) then
		self._pendingRestore = nil
		self.active = false
		self:MarkDirty()

		return
	end

	self._stopping = true

	local suspend = self.suspend and !forceTeardown
	local stopID = ix.event.FindStopNode(self.graph)
	if (stopID) then
		local ok, err = xpcall(function()
			if (!suspend) then
				self:RestoreDoors()
			end

			self:Step(stopID, true)
		end, debug.traceback)

		if (!ok) then
			ErrorNoHalt("[ixEvent] On Stop failed for "..self.id..": "..tostring(err).."\n")
		end
	end

	if (suspend) then
		self:Suspend()
	else
		self:Teardown()
	end

	self.active = false
	self._stopping = nil
	self:RemoveRegions()

	if (tonumber(self.cooldown) and self.cooldown > 0) then
		self.cooldownUntil = CurTime() + self.cooldown
	end

	self:MarkDirty()
	hook.Run("OnEventDeactivated", self)
end

function EVENT:Suspend()
	EVENT.ReleaseEscorts(self, true)

	for i = 1, #(self.spawned or {}) do
		local ent = self.spawned[i]
		if (IsValid(ent)) then
			ent.ixEventSuspended = true
			ent.ixSuspendMT = ent:GetMoveType()
			ent:SetNoDraw(true)
			ent:SetNotSolid(true)
			ent:SetMoveType(MOVETYPE_NONE)

			local phys = ent:GetPhysicsObject()
			if (IsValid(phys)) then
				phys:EnableMotion(false)
				phys:Sleep()
			end
		end
	end

	for i = 1, #(self.waitTimers or {}) do
		if (timer.Exists(self.waitTimers[i])) then
			timer.Pause(self.waitTimers[i])
		end
	end

	for i = 1, #(self.envEnts or {}) do
		if (IsValid(self.envEnts[i])) then
			self.envEnts[i]:Remove()
		end
	end
	self.envEnts = {}
	self:SuspendMusic()

	self.isSuspended = true
end

function EVENT:Resume()
	for i = 1, #(self.spawned or {}) do
		local ent = self.spawned[i]
		if (IsValid(ent)) then
			ent.ixEventSuspended = nil
			ent:SetNoDraw(false)
			ent:SetNotSolid(false)
			ent:SetMoveType(ent.ixSuspendMT or MOVETYPE_STEP)

			local phys = ent:GetPhysicsObject()
			if (IsValid(phys)) then
				phys:Wake()
			end
		end
	end

	self:CreateRegions()

	for i = 1, #(self.waitTimers or {}) do
		if (timer.Exists(self.waitTimers[i])) then
			timer.UnPause(self.waitTimers[i])
		end
	end

	self:RestoreParticles()
	self:RestoreMusic()

	self.isSuspended = nil
	EVENT.ResumeEscorts(self)
end

function EVENT:ControlDoor(name, action)
	local inputName, revert = "Open", "Close"

	if (action == "close") then
		inputName, revert = "Close", "Open"
	elseif (action == "lock") then
		inputName, revert = "Lock", "Unlock"
	elseif (action == "unlock") then
		inputName, revert = "Unlock", "Lock"
	end

	for _, ent in ipairs(ix.event.FindTargets(name)) do
		if (IsValid(ent) and ent.Fire) then
			if (!self._stopping and self.doorState[name] == nil) then
				self.doorState[name] = revert
			end

			ent:Fire(inputName)
		end
	end
end

function EVENT:RestoreDoors()
	for name, revertInput in pairs(self.doorState or {}) do
		for _, d in ipairs(ix.event.FindTargets(name)) do
			if (IsValid(d) and d.Fire) then
				d:Fire(revertInput)
			end
		end
	end

	self.doorState = {}
end

function EVENT:Teardown()
	EVENT.ReleaseEscorts(self)

	for i = 1, #(self.spawned or {}) do
		local ent = self.spawned[i]
		if (IsValid(ent)) then
			ent.ixEventTeardown = true
			ent:Remove()
		end
	end
	self.spawned = {}

	self:RestoreDoors()

	for i = 1, #(self.waitTimers or {}) do
		timer.Remove(self.waitTimers[i])
	end
	self.waitTimers = {}
	self._signalWaiters = nil
	self._clearedWaiters = nil
	self._waveN = nil

	for i = 1, #(self.envEnts or {}) do
		if (IsValid(self.envEnts[i])) then
			self.envEnts[i]:Remove()
		end
	end
	self.envEnts = {}
	self._fx = nil

	self:StopMusic()

	for _, actor in pairs(self._cast or {}) do
		if (IsValid(actor)) then
			actor.ixEventRole = nil
		end
	end

	self.isSuspended = nil
	self._cast = nil
end

function EVENT:EvalRuntime(node, vars)
	local conds = node.conditions
	if (!conds or #conds == 0) then return true end

	for i = 1, #conds do
		local c = conds[i]

		if (c.type == "var") then
			if (!ix.event.CmpVar(vars[c.var], c.op, c.value)) then return false end
		elseif (c.type == "flag") then
			if (!vars["flag_"..tostring(c.flag)]) then return false end
		elseif (c.type == "areaCount") then
			local n = 0
			if (ix.region) then
				local seen = {}
				for _, z in ipairs(self:GetZones()) do
					local region = ix.region.Get(self:RegionID(z.id))
					if (region) then
						for _, ply in pairs(region:GetMembers()) do
							if (!seen[ply]) then
								seen[ply] = true
								n = n + 1
							end
						end
					end
				end
			end

			if (!ix.event.CmpVar(n, c.op or ">", c.value or 0)) then return false end
		elseif (c.type == "spawnedAlive") then
			local n = EVENT.CountSpawnedAlive(self, c.selection)
			if (!ix.event.CmpVar(n, c.op or "==", c.value or 0)) then return false end
		elseif (c.type == "playerCount") then
			if (!ix.event.CmpVar(#player.GetAll(), c.op or ">=", c.value or 0)) then return false end
		elseif (c.type == "randomChance") then
			if (math.random(0, 99) >= (tonumber(c.value) or 50)) then return false end
		end
	end

	return true
end

function EVENT:RunGraph(startNode)
	EVENT.ReleaseEscorts(self)

	local vars = {}
	for _, v in ipairs(self.variables or {}) do
		vars[v.key] = v.default
	end

	self._vars = vars

	local test = self._editorTest
	if (test and test.starting and !test.run) then test.run = vars end

	EVENT.Step(self, startNode)
end

function EVENT:IsEscortRunCurrent(wait)
	return self.active and !self._stopping and !self.isSuspended and self._vars == wait.vars
		and rawequal(ix.event:Get(self.id), self) and self:GetNode(wait.id) == wait.node
end

function EVENT:IsEscortWaitCurrent(wait)
	return self._escortWaiters and self._escortWaiters[wait.id] == wait and self:IsEscortRunCurrent(wait)
end

function EVENT:IsEscortDeliveryCurrent(wait)
	local entity = wait.entity
	return wait.delivered and wait.arrivalPos and IsValid(entity) and entity:IsEventEscortCurrent(wait)
		and entity:GetPos():DistToSqr(wait.arrivalPos) == 0
end

function EVENT:QueueEscortMapIO(wait, delay, dispatch)
	self._escortTimerID = (self._escortTimerID or 0) + 1
	local id = "ixEventEscortIO:"..self.id..":"..self._escortTimerID
	wait.mapIOTimers = wait.mapIOTimers or {}
	local pending = wait.mapIOTimers
	pending[id] = true

	timer.Create(id, delay, 1, function()
		if (!pending[id]) then return end
		pending[id] = nil

		if (self:IsEscortDeliveryCurrent(wait)) then dispatch() end
	end)
end

function EVENT:ReleaseEscort(wait)
	local pending = wait.mapIOTimers
	wait.mapIOTimers = nil
	for id in pairs(pending or {}) do
		pending[id] = nil
		timer.Remove(id)
	end

	if (IsValid(wait.entity)) then wait.entity:ReleaseEventEscort(wait) end
end

function EVENT:ReportEscortFailure(id, node, reason)
	local tag = tostring(node.tag or "?")
	ErrorNoHalt("[ixEvent] "..self.id.."/"..id.." ("..tag.."): "..L(reason).."\n")

	local test = self._editorTest
	if (!test or test.run != self._vars) then return end

	if (test.starting) then test.failed = true end

	local client = test.client
	if (ix.event:CanManage(client)) then
		local message = L("eventEscortTestFailed", client, tag, id, L(reason, client))
		netstream.Start(client, "ixEventEditorNotify", message, true)
	end
end

function EVENT:StartEscort(id, node)
	if (!self.active or self._stopping or self.isSuspended
		or !rawequal(ix.event:Get(self.id), self)) then return end

	local waits = self._escortWaiters or {}
	if (waits[id] and !waits[id].delivered) then return end

	local tag = node.tag
	local quest = ix.quest
	local entity = quest and quest.FindTrackedEscortCandidate and quest.FindTrackedEscortCandidate(tag)
	if (!IsValid(entity)
		or !entity.ReserveEventEscort
		or entity:IsMarkedForDeletion()
		or entity.ixEscortTag != tag
		or !entity.ixEscortTrack
		or (self.map != "" and self.map != game.GetMap())) then
		self:ReportEscortFailure(id, node, "eventEscortRouteUnavailable")
		return
	end

	local previous = entity.ixEscortClaim
	if (previous and previous.delivered and rawequal(previous.event, self) and entity:IsEventEscortCurrent(previous)) then
		waits[previous.id] = nil
		self:ReleaseEscort(previous)
	end

	if (waits[id]) then return end

	local wait = {
		id = id,
		node = node,
		vars = self._vars,
		event = self,
		entity = entity,
		track = entity.ixEscortTrack
	}
	self._escortWaiters = waits
	waits[id] = wait

	local reserved, reason = entity:ReserveEventEscort(wait)
	if (!reserved and self._escortWaiters and self._escortWaiters[id] == wait) then
		self._escortWaiters[id] = nil
		self:ReportEscortFailure(id, node, reason)
	end
end

function EVENT:FinishEscort(wait, arrived)
	local waits = self._escortWaiters
	if (!waits or waits[wait.id] != wait) then return end

	local entity = wait.entity
	if (arrived) then
		if (wait.delivered or !wait.arrived or !IsValid(entity) or !entity:IsEscortClaimCurrent(wait)) then return end

		wait.delivered = true
		wait.arrivalPos = entity:GetPos()
		wait.client, wait.character = nil, nil
		self:Step(wait.node.next, nil, wait)
		return
	end

	waits[wait.id] = nil
	self:ReleaseEscort(wait)

	if (!wait.delivered and self:IsEscortRunCurrent(wait)) then
		self:ReportEscortFailure(wait.id, wait.node, "eventEscortRouteLost")
	end
end

function EVENT:ReleaseEscorts(suspend)
	local waits = self._escortWaiters
	self._escortWaiters = nil
	self._escortResume = suspend and {} or nil

	for id, wait in pairs(waits or {}) do
		if (self._escortResume and !wait.delivered) then self._escortResume[id] = wait.node end
		self:ReleaseEscort(wait)
	end
end

function EVENT:ResumeEscorts()
	local pending = self._escortResume
	self._escortResume = nil

	for id, node in pairs(pending or {}) do
		if (self:GetNode(id) == node) then self:StartEscort(id, node) end
	end
end

function EVENT:Step(nodeId, stopping, escort)
	local nodes = self.graph and self.graph.nodes or {}
	local run = self._vars
	local vars = run or {}
	local guard = 0

	while (nodeId != nil and self.active and self._stopping == stopping and self._vars == run) do
		if (escort and !self:IsEscortDeliveryCurrent(escort)) then break end

		guard = guard + 1

		if (guard > 1024) then break end

		local node = nodes[nodeId]
		if (!node) then break end

		local kind = ix.event.NodeKind(node)

		if (kind == "onStop" and (!stopping or guard != 1)) then break end
		if (stopping and ix.event.GetStopActionError(node)) then break end

		hook.Run("OnEventNodeRun", self, nodeId, node)

		if (!self.active or self._stopping != stopping or self._vars != run) then break end
		if (escort and !self:IsEscortDeliveryCurrent(escort)) then break end

		if (kind == "escort") then
			if (self:GetNode(nodeId) == node) then
				self:StartEscort(nodeId, node)
			end
			return
		elseif (node.endNode or kind == "end") then
			local reset = tonumber(self.autoReset)
			if (!stopping and reset and reset > 0 and self.Deactivate) then
				local tid = "ixEventReset:"..tostring(self.id)
				self.waitTimers[#self.waitTimers + 1] = tid
				timer.Create(tid, reset, 1, function()
					if (self.active) then
						self:Deactivate()
					end
				end)
			end
			break
		elseif (kind == "wait") then
			local secs = math.max(0, tonumber(node.seconds) or 1)
			local tid = "ixEventWait:"..self.id..":"..nodeId
			self.waitTimers[#self.waitTimers + 1] = tid
			local nextNode = node.next
			timer.Create(tid, secs, 1, function()
				if (self.active and self._vars == run) then
					EVENT.Step(self, nextNode, nil, escort)
				end
			end)

			return
		elseif (kind == "waitForSignal") then
			local sig = node.signal
			if (sig and sig != "") then
				self._signalWaiters = self._signalWaiters or {}
				local list = self._signalWaiters[sig] or {}
				list[#list + 1] = escort and {next = node.next, escort = escort} or node.next
				self._signalWaiters[sig] = list
			end

			return
		elseif (kind == "waitForCleared") then
			local sel = node.selection
			if (sel == nil or sel == "") then
				sel = node.refs
			end

			if (EVENT.CountSpawnedAlive(self, sel) <= 0) then
				nodeId = node.next
			else
				self._clearedWaiters = self._clearedWaiters or {}
				self._clearedWaiters[#self._clearedWaiters + 1] = {selection = sel, next = node.next, escort = escort}
				return
			end
		elseif (kind == "branch") then
			local branch = node.branch or {}
			if (EVENT.EvalRuntime(self, node, vars)) then
				nodeId = branch.t
			else
				nodeId = branch.f
			end
		elseif (kind == "setVar") then
			ix.event.ApplyVarOp(vars, node.var, node.op, node.value)
			nodeId = node.next
		else
			local nt = ix.event.nodeTypes[kind]
			if (nt and nt.Run) then
				nt.Run(self, node, vars, escort)
			end

			nodeId = node.next
		end
	end
end

function EVENT:EmitSignal(signal)
	if (!self.active or !signal or signal == "") then return end

	hook.Run("OnEventSignal", self, signal)

	if (!self.active or self._stopping) then return end

	local waiters = self._signalWaiters and self._signalWaiters[signal]
	if (!waiters) then return end

	self._signalWaiters[signal] = nil

	for i = 1, #waiters do
		local waiter = waiters[i]
		if (istable(waiter)) then
			EVENT.Step(self, waiter.next, nil, waiter.escort)
		else
			EVENT.Step(self, waiter)
		end
	end
end

function EVENT:CheckCleared()
	local waiters = self._clearedWaiters
	if (!self.active or self._stopping or !waiters) then return end

	for i = #waiters, 1, -1 do
		local w = waiters[i]
		if (EVENT.CountSpawnedAlive(self, w.selection) <= 0) then
			table.remove(waiters, i)
			EVENT.Step(self, w.next, nil, w.escort)
		end
	end
end

function EVENT:ResolveActor(ref)
	if (!ref or ref == "") then return end

	local cast = self._cast
	if (cast and IsValid(cast[ref])) then return cast[ref] end

	local spawned = self.spawned or {}
	for i = 1, #spawned do
		local ent = spawned[i]
		if (IsValid(ent) and ent.ixEventDefId == ref) then return ent end
	end
end

function EVENT:SpawnEntity(def)
	if (!def or !def.kind or !def.class) then return end

	if (!ix.event.IsClassAllowed(def.kind, def.class)) then
		ErrorNoHalt("[ixEvent] blocked disallowed spawn "..tostring(def.kind).."/"..tostring(def.class).."\n")
		return
	end

	local kind = ix.event.entityKinds[def.kind]
	if (!kind or !kind.Spawn) then return end

	local ent = kind.Spawn(def)
	if (IsValid(ent)) then
		ent.ixEventDefId = def.id
		ent.ixEventKind = def.kind
		self:Track(ent)

		if (def.triggers and def.triggers.onSpawn) then
			ix.event.EmitSignal(self, def.triggers.onSpawn)
		end
	end

	return ent
end

function EVENT:CountSpawnedAlive(selection)
	local filter = ix.event.BuildSelectionFilter(selection)

	local n = 0
	for i = 1, #(self.spawned or {}) do
		local ent = self.spawned[i]
		if (IsValid(ent)
			and (!filter or filter[ent.ixEventDefId] or filter[ent.ixEventKind] or (ent.GetClass and filter[ent:GetClass()]))
			and (!ent.Health or ent:Health() > 0)) then
			n = n + 1
		end
	end

	return n
end

function EVENT:DespawnSelection(selection)
	local filter = ix.event.BuildSelectionFilter(selection)

	local kept = {}
	for i = 1, #(self.spawned or {}) do
		local ent = self.spawned[i]
		if (IsValid(ent)) then
			if (!filter or filter[ent.ixEventDefId] or filter[ent.ixEventKind] or filter[ent:GetClass()]) then
				ent.ixEventTeardown = true
				ent:Remove()
			else
				kept[#kept + 1] = ent
			end
		end
	end
	self.spawned = kept
end

local function ParseColor(s)
	local r, g, b = string.match(tostring(s or ""), "(%d+)%s+(%d+)%s+(%d+)")
	return tonumber(r) or 0, tonumber(g) or 0, tonumber(b) or 0
end

local function FacesPoint(client, points, rangeSqr, cone)
	local eye = client:EyePos()
	local fwd = client:GetAimVector()

	for i = 1, #points do
		local to = points[i] - eye
		if (to:LengthSqr() < rangeSqr) then
			to:Normalize()
			if (fwd:Dot(to) > cone) then
				local tr = util.TraceLine({
					start = eye,
					endpos = points[i],
					filter = client,
					mask = MASK_OPAQUE
				})
				if (!tr.Hit or tr.Fraction > 0.95) then return true end
			end
		end
	end

	return false
end

function EVENT:CoverSpawn(candidates)
	local function SpawnAll()
		for i = 1, #candidates do
			EVENT.SpawnEntity(self, candidates[i])
		end
	end

	local lf = self.GetLOS and self:GetLOS()
	if (!istable(lf) or !lf.enabled or #candidates == 0) then return SpawnAll() end

	local players = player.GetAll()
	if (#players == 0) then return SpawnAll() end

	local points = {}
	for i = 1, #candidates do
		local def = candidates[i]
		if (!def.losHidden) then
			local p = ix.event.DefPos(def)
			points[#points + 1] = Vector(p.x, p.y, p.z + 40)
		end
	end

	if (#points == 0) then return SpawnAll() end

	local r, g, b = ParseColor(lf.color)
	local col = Color(r, g, b, lf.alpha or 255)
	local fadeTime = lf.fadeIn or 0.75
	local hold = lf.fadeOut or 1
	local range = lf.range or 2500
	local rangeSqr = range * range
	local cone = lf.cone or 0.4

	local covered = false
	for i = 1, #players do
		local client = players[i]
		if (IsValid(client) and FacesPoint(client, points, rangeSqr, cone)) then
			client:ScreenFade(SCREENFADE.OUT, col, fadeTime, hold)
			covered = true
		end
	end

	if (covered) then
		timer.Simple(fadeTime, function()
			if (self.active) then
				SpawnAll()
			end
		end)
	else
		SpawnAll()
	end
end

function EVENT:SpawnSelection(selection)
	local placed = self.placedEntities or {}
	local filter = ix.event.BuildSelectionFilter(selection)

	local roleRef = {}
	for _, role in ipairs(self.GetRoles and self:GetRoles() or {}) do
		if (role.ref) then
			roleRef[role.ref] = true
		end
	end

	local candidates = {}
	for i = 1, #placed do
		local def = placed[i]
		if (!roleRef[def.id] and (!filter or filter[def.id] or filter[def.kind]) and ix.event.ShouldSpawn(def)) then
			candidates[#candidates + 1] = def
		end
	end

	EVENT.CoverSpawn(self, candidates)
end

function EVENT:FindDef(id)
	if (!self or id == nil) then return end
	for _, d in ipairs(self.placedEntities or {}) do
		if (d.id == id) then return d end
	end
end

local function PointToVector(p)
	if (isvector(p)) then return p end
	if (istable(p)) then return Vector(p.x or p[1] or 0, p.y or p[2] or 0, p.z or p[3] or 0) end
	return Vector(0, 0, 0)
end

local function PointToAngle(a)
	if (isangle(a)) then return a end
	if (istable(a)) then return Angle(a.p or a[1] or 0, a.y or a[2] or 0, a.r or a[3] or 0) end
	return Angle(0, 0, 0)
end

function EVENT:KickPlayer(zone, client)
	zone = zone or self:GetArea()
	if (!zone or !zone.exitPoint or !IsValid(client)) then return end

	local cine = zone.kickCinematic or {}
	local fadeTime = tonumber(cine.fadeTime) or 0.5
	local holdTime = tonumber(cine.holdTime) or 2
	local fc = cine.fadeColor
	local col = Color(
		(istable(fc) and (fc.r or fc[1])) or 0,
		(istable(fc) and (fc.g or fc[2])) or 0,
		(istable(fc) and (fc.b or fc[3])) or 0,
		255
	)

	client:ScreenFade(SCREENFADE.OUT + SCREENFADE.STAYOUT, col, fadeTime, 0)

	if (cine.text and cine.text != "") then
		netstream.Start(client, "ixEventCinematic", cine.text)
	end

	timer.Simple(fadeTime, function()
		if (!IsValid(client)) then return end

		client:SetPos(PointToVector(zone.exitPoint))

		if (zone.exitAng) then
			client:SetEyeAngles(PointToAngle(zone.exitAng))
		end
	end)

	timer.Simple(fadeTime + holdTime, function()
		if (!IsValid(client)) then return end
		client:ScreenFade(SCREENFADE.IN, col, fadeTime, 0)
	end)
end

function EVENT:KickArea()
	if (!ix.region) then return end

	local done = {}
	for _, z in ipairs(self:GetZones()) do
		local region = ix.region.Get(self:RegionID(z.id))
		if (region) then
			for _, client in pairs(region:GetMembers()) do
				if (IsValid(client) and !done[client]) then
					done[client] = true
					EVENT.KickPlayer(self, z, client)
				end
			end
		end
	end
end

local function StopStream(event, fade)
	if (!event._musicOwner) then return end

	event._musicOwner = nil

	local stream = ix.music and ix.music.Soundstream
	if (stream) then
		stream:Stop(fade or event._musicFade or 2)
	end
end

function EVENT:StopMusic(fade)
	StopStream(self, fade)
	self._musicTrack = nil
end

function EVENT:SuspendMusic()
	StopStream(self)
end

function EVENT:RestoreMusic()
	local track = self._musicTrack
	local stream = ix.music and ix.music.Soundstream
	if (!track or !stream) then return end

	stream:Play(track, {fadeIn = self._musicFade or 2})
	self._musicOwner = true
end

function EVENT:EmitterPos(node)
	local ent = EVENT.ResolveActor(self, node.ref)
	if (IsValid(ent)) then return ent:GetPos(), ent end
	return ix.event.DefPos(node)
end

local function StartLoopParticle(event, effect, pos, ent)
	local sys = ents.Create("info_particle_system")
	if (!IsValid(sys)) then return end

	sys:SetKeyValue("effect_name", effect)
	sys:SetPos(pos)
	sys:Spawn()
	sys:Activate()

	if (IsValid(ent)) then
		sys:SetParent(ent)
	end

	sys:Fire("Start")

	event.envEnts = event.envEnts or {}
	event.envEnts[#event.envEnts + 1] = sys

	return sys
end

function EVENT:EmitParticle(node)
	local effect = node.effect
	if (!effect or effect == "") then return end

	local pos, ent = EVENT.EmitterPos(self, node)

	if (!node.loop) then
		ParticleEffect(effect, pos, Angle(0, 0, 0), IsValid(ent) and ent or nil)
		return
	end

	self._fx = self._fx or {}
	self._fx[#self._fx + 1] = {
		effect = effect,
		ref = node.ref,
		pos = {x = pos.x, y = pos.y, z = pos.z}
	}

	StartLoopParticle(self, effect, pos, ent)
end

function EVENT:RestoreParticles()
	for _, fx in ipairs(self._fx or {}) do
		local pos, ent = EVENT.EmitterPos(self, fx)
		StartLoopParticle(self, fx.effect, pos, ent)
	end
end

function EVENT:PlayNodeSound(node)
	local path = node.sound
	if (!path or path == "") then return end

	local level = math.Clamp(tonumber(node.level) or 75, 0, 180)
	local pitch = math.Clamp(tonumber(node.pitch) or 100, 0, 255)
	local volume = math.Clamp(tonumber(node.volume) or 1, 0, 1)
	local pos, ent = EVENT.EmitterPos(self, node)

	if (IsValid(ent)) then
		ent:EmitSound(path, level, pitch, volume)
		return
	end

	sound.Play(path, pos, level, pitch, volume)
end
