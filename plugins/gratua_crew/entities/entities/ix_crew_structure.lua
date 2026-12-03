AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "ix_gc_3d2d_base"

ENT.PrintName = "Crew Structure"
ENT.Author = "Naast"
ENT.Category = "[Gra'tua Cuun] Crews"

ENT.Spawnable		= false
ENT.AdminOnly		= true
ENT.PhysgunDisable = true
ENT.startingShot = 0

function ENT:SetupDataTables()
	scripted_ents.GetStored("ix_gc_3d2d_base").t.SetupDataTables(self)
	self:NetworkVar("String", 0, "StructureID")
	self:NetworkVar("String", 1, "OwnerCrew")
	self:NetworkVar("Bool", 1, "Blueprint")
	self:NetworkVar("Float", 0, "ConstructionProgress")
	self:NetworkVar("Float", 1, "DemolitionProgress")
	self:NetworkVar("Entity", 1, "BuilderWorker")
end

function ENT:IsBlueprint()
	return self:GetBlueprint()
end

function ENT:IsConstructed()
	return !ix.crew.structureLoading and !ix.crew.structureRestoring and !self.ixStructureImport
		and !self:IsBlueprint() and self:GetConstructionProgress() >= 1
end

function ENT:GetStructureDef()
	return ix.crew and ix.crew.GetStructure and ix.crew:GetStructure(self:GetStructureID())
end

function ENT:Initialize()
	if (SERVER and self.CrewStructureID) then
		self:SetStructureID(self.CrewStructureID)
	end

	self.model = self.Model or self:GetModel() or self.model
	scripted_ents.GetStored("ix_gc_3d2d_base").t.Initialize(self)

	if (SERVER) then
		self:SetBlueprint(false)
		self:SetConstructionProgress(1)
		self:SetDemolitionProgress(0)
		self:SetMoveType(MOVETYPE_NONE)

		local physObj = self:GetPhysicsObject()

		if (IsValid(physObj)) then
			physObj:Sleep()
		end
	end
end

function ENT:SetStructure(id)
	self:SetStructureID(id)
end

if (SERVER) then
	function ENT:GetCrewStructurePayload()
		local crew = ix.crew.list[self.ixCrewID]
		local placed = crew and crew.structures and crew.structures[self.ixStructureUID]

		local placedAt = self.ixStructurePlacedAt or (placed and placed.placedAt)

		if (!crew or !placedAt) then return end

		return {
			version = 1,
			uid = self.ixStructureUID,
			crewID = self.ixCrewID,
			structureID = self.ixStructureID,
			placedAt = placedAt,
			blueprint = self:IsBlueprint(),
			constructionProgress = self:GetConstructionProgress(),
			demolitionProgress = self:GetDemolitionProgress()
		}
	end

	function ENT:CanSaveCrewStructure()
		if ((self.ixStructureImport and self.ixStructureImport.conflict)
			or (ix.crew.structureLoading and !self.ixStructureImport)) then return false end

		if (self.ixStructureRestoring or self.ixStructureRemoving or self.ixStructureRemoved
			or ix.crew.bStructureCleanup or ((ix.shuttingDown or ix.crew.bShuttingDown)
			and !self.ixSaveEntsID)) then return false end

		if (!rawequal(ix.crew.structureEntities[self.ixStructureUID], self)
			or self:GetOwnerCrew() != self.ixCrewID or self:GetStructureID() != self.ixStructureID) then
			return false
		end

		return ix.crew.ValidateStructureSnapshot({
			crewStructure = self:GetCrewStructurePayload(),
			pos = self:GetPos(),
			angles = self:GetAngles()
		}, self:GetClass()) != nil
	end

	function ENT:BindCrewStructure(data)
		local payload, crew, def = ix.crew.ValidateStructureSnapshot(data, self:GetClass())

		if (!payload) then return false end

		self.ixCrewID = payload.crewID
		self.ixStructureUID = payload.uid
		self.ixStructureID = payload.structureID
		self.ixStructurePlacedAt = payload.placedAt
		self:SetStructure(payload.structureID)
		self:SetOwnerCrew(payload.crewID)
		self:SetBlueprint(payload.blueprint)
		self:SetConstructionProgress(payload.constructionProgress)
		self:SetDemolitionProgress(payload.demolitionProgress)
		crew.structures = crew.structures or {}
		crew.structures[payload.uid] = {
			id = payload.structureID,
			pos = self:GetPos(),
			ang = self:GetAngles(),
			placedAt = payload.placedAt,
			blueprint = payload.blueprint,
			constructionProgress = payload.constructionProgress,
			demolitionProgress = payload.demolitionProgress
		}
		ix.crew.structureEntities[payload.uid] = self
		ix.crew:SyncStructures(crew)
		hook.Run("OnCrewStructureSpawned", crew, self, def)

		return true
	end

	function ENT:CancelStructurePersistenceQueue()
		local name = self.ixStructureSaveTimer
		self.ixStructureSaveTimer = nil

		if (name) then
			timer.Remove(name)
		end
	end

	function ENT:QueueStructurePersistence()
		if (self.ixStructureSaveTimer) then return end

		ix.crew.structureSaveSerial = (ix.crew.structureSaveSerial or 0) + 1
		local name = "ixCrewStructureSave-"..ix.crew.structureSaveSerial
		self.ixStructureSaveTimer = name
		timer.Create(name, ix.crew.BUILDER_STEP, 0, function()
			if (self.ixStructureSaveTimer != name) then return end

			if (IsValid(self) and ix.crew.structureLoading and !self.ixStructureImport
				and !ix.crew.bShuttingDown and !ix.shuttingDown and !ix.crew.bStructureCleanup) then return end

			if (!IsValid(self) or !self:CanSaveCrewStructure()) then
				self:CancelStructurePersistenceQueue()

				return
			end

			if (self.ixSaveEntsBeingCreated) then return end

			self:SaveCrewStructure()
		end)
	end

	function ENT:StructurePersistenceSubmitted()
		if (self.ixSaveEntsID and !self.ixStructureImport) then
			self:CancelStructurePersistenceQueue()
		else
			self:QueueStructurePersistence()
		end
	end

	function ENT:SaveCrewStructure()
		if (!IsValid(self) or !self:CanSaveCrewStructure()) then return false end

		local saveEnts = ix.saveEnts

		if (!saveEnts or !saveEnts.dbLoaded or !saveEnts.storedTypes[self:GetClass()]
			or self.ixSaveEntsBeingCreated) then
			self:QueueStructurePersistence()

			return true
		end

		saveEnts:SaveEntity(self)

		if (self.ixStructureImport and self.ixSaveEntsID) then
			self:VerifyStructureImport()
		end

		return true
	end

	function ENT:VerifyStructureImport()
		local state = self.ixStructureImport

		if (!state or !self.ixSaveEntsID) then return end

		if (state.verifying and CurTime() - state.verifying < ix.crew.STRUCTURE_QUERY_TIMEOUT) then return end

		local token = {}
		state.verifying = CurTime()
		state.verifyToken = token

		local function IsCurrent()
			return IsValid(self) and self.ixStructureImport == state and state.verifyToken == token
				and state.loadSerial == ix.crew.loadSerial and ix.crew.persistenceReady
				and ix.crew.mobInventoriesReady and !ix.crew.bShuttingDown
				and !ix.shuttingDown and !ix.crew.bStructureCleanup
		end

		local query = mysql:Select("ix_saveents")
		query:Where("id", self.ixSaveEntsID)
		query:Where("class", self:GetClass())
		query:Where("map", game.GetMap())
		query:Where("deleted", 0)
		query:Callback(function(result, status)
			if (!IsCurrent()) then return end

			result = ix.crew.StructureQueryRows(result, status)

			if (!result) then
				state.verifying = nil

				return
			end

			local row = result[1]

			if (!row or !ix.crew.StructureSnapshotsMatch(
				util.JSONToTable(row.data),
				state.snapshot,
				self:GetClass()
			)) then
				state.verifying = nil
				local data = row and util.JSONToTable(row.data)
				local payload = istable(data) and data.crewStructure

				if (istable(payload) and payload.uid == self.ixStructureUID and !state.targetID) then
					self.ixSaveEntsCRC = nil
				end

				return
			end

			state.targetID = row.id
			local cleanup = mysql:Delete("ix_crew_structures")

			for key, value in pairs(state.source) do
				cleanup:Where(key, value)
			end

			cleanup:Callback(function()
				if (!IsCurrent()) then return end

				local verify = mysql:Select("ix_crew_structures")
				verify:Where("uid", state.source.uid)
				verify:Where("map", state.source.map)
				verify:Callback(function(rows, status)
					if (!IsCurrent()) then return end

					state.verifying = nil

					rows = ix.crew.StructureQueryRows(rows, status)

					if (!rows or #rows > 0) then return end

					self.ixStructureImport = nil
					ix.crew.structureImports[self.ixStructureUID] = nil
					self:CancelStructurePersistenceQueue()
				end)
				verify:Execute()
			end)
			cleanup:Execute()
		end)
		query:Execute()
	end

	function ENT:PrepareStructurePersistenceCleanup()
		if (!self.ixSaveEntsID and self:MapCreationID() < 0) then
			if (!self:IsEFlagSet(EFL_KEEP_ON_RECREATE_ENTITIES)) then
				self:AddEFlags(EFL_KEEP_ON_RECREATE_ENTITIES)
				self.ixStructureCleanupFlagAdded = true
			end

			self.ixStructureCleanupKept = true
		elseif (self.ixSaveEntsID) then
			self:SaveCrewStructure()
		end

		self:CancelStructurePersistenceQueue()
	end

	function ENT:ResumeStructurePersistenceCleanup()
		if (self.ixStructureCleanupFlagAdded) then
			self:RemoveEFlags(EFL_KEEP_ON_RECREATE_ENTITIES)
		end

		self.ixStructureCleanupFlagAdded = nil
		self.ixStructureCleanupKept = nil
		self:SaveCrewStructure()
	end

	function ENT:RemoveStructurePersistence()
		self:CancelStructurePersistenceQueue()

		if (self.ixStructureRemoved) then return end

		self.ixStructureRemoved = true

		if (self.ixStructureKeepRow or self.ixStructureImport or ix.crew.bStructureCleanup
			or ix.crew.bShuttingDown or ix.shuttingDown) then return end

		local uid = self.ixStructureUID

		if (uid) then
			ix.crew.removedStructureUIDs = ix.crew.removedStructureUIDs or {}
			ix.crew.removedStructureUIDs[uid] = true
			local restoring = ix.crew.structureRestoring

			if (restoring) then
				restoring.targets[uid] = nil
				ix.crew:TryFinishStructureRestore()
			end
		end

		if (ix.saveEnts) then
			if (self.ixSaveEntsID) then
				ix.saveEnts:DeleteEntityByID(self.ixSaveEntsID, self:GetClass())
				self.ixSaveEntsID = nil
			elseif (IsValid(self)) then
				ix.saveEnts:DeleteEntity(self)
			end
		end

		self.ixSaveEntsBeingCreated = nil
	end

	local BUILDER_IMPACT_LIFT = 0.5
	local BUILDER_IMPACT_PADDING = 1.3
	local BUILDER_IMPACT_MIN_SIZE = 24
	local BUILDER_IMPACT_MAX_SIZE = 256

	local function IsFiniteImpactVector(value)
		return isvector(value) and ix.crew.IsFiniteBuilderNumber(value.x)
			and ix.crew.IsFiniteBuilderNumber(value.y) and ix.crew.IsFiniteBuilderNumber(value.z)
	end

	function ENT:BroadcastBuilderImpact(bDeconstruct)
		if (!IsValid(self) or !isbool(bDeconstruct) or ix.crew.bShuttingDown
			or ix.crew.bBuilderImpactCleanup or self.ixStructureRemoving) then
			return false
		end

		local uid = self.ixStructureUID
		local crew = ix.crew.list[self.ixCrewID]
		local placed = crew and crew.structures and crew.structures[uid]

		if (!placed or !rawequal(ix.crew.structureEntities[uid], self)
			or placed.id != self.ixStructureID or self:GetStructureID() != placed.id
			or self:GetOwnerCrew() != crew:GetID()) then
			return false
		end

		if (bDeconstruct) then
			local progress = self:GetDemolitionProgress()

			if (!ix.crew.IsFiniteBuilderNumber(progress) or progress < 1) then
				return false
			end
		end

		local mins, maxs = self:OBBMins(), self:OBBMaxs()
		local normal = self:GetUp()

		if (!IsFiniteImpactVector(mins) or !IsFiniteImpactVector(maxs)
			or !IsFiniteImpactVector(normal) or normal:LengthSqr() <= 0
			or maxs.x < mins.x or maxs.y < mins.y or maxs.z < mins.z) then
			return false
		end

		local centre = Vector((mins.x + maxs.x) * 0.5, (mins.y + maxs.y) * 0.5, mins.z)
		local position = self:LocalToWorld(centre) + normal * BUILDER_IMPACT_LIFT

		if (!IsFiniteImpactVector(position)) then
			return false
		end

		local size = math.Clamp(
			math.max(maxs.x - mins.x, maxs.y - mins.y) * BUILDER_IMPACT_PADDING,
			BUILDER_IMPACT_MIN_SIZE,
			BUILDER_IMPACT_MAX_SIZE
		)
		netstream.Start(nil, "ixCrewBuilderImpact", position, normal, size, bDeconstruct)

		return true
	end

	function ENT:CanBuilderWork(client, weapon)
		if (self.ixStructureImport or ix.crew.structureLoading or ix.crew.structureRestoring) then
			return false, "crewBuilderUnavailable"
		end

		local bAllowed, reason, crew, character = ix.crew:CanUseBuilder(client, weapon)
		if (!bAllowed) then
			return false, reason
		end

		local uid = self.ixStructureUID
		local placed = uid and crew.structures and crew.structures[uid]
		local def = self:GetStructureDef()

		if (!placed or !def or !rawequal(ix.crew.structureEntities[uid], self)
			or self.ixCrewID != crew:GetID() or self:GetOwnerCrew() != crew:GetID()
			or self.ixStructureID != placed.id or self:GetStructureID() != placed.id
			or self:GetClass() != def.class) then
			return false, "crewBuilderInvalidTarget"
		end

		if (!crew:MemberHasPermission(character:GetID(), def.permission)) then
			return false, "crewNoPermission"
		end

		if (client.ixPlacement or !client:KeyDown(IN_ATTACK) or client:KeyDown(IN_ATTACK2)) then
			return false, "crewBuilderUnavailable"
		end

		if (self:GetBuilderWorker() == client
			and (!rawequal(self.ixBuilderCharacter, character) or self.ixBuilderWeapon != weapon)) then
			return false, "crewBuilderUnavailable"
		end

		local trace = client:GetEyeTrace()
		local range = ix.config.Get("crewBuilderRange", 200)

		if (!istable(trace) or trace.Entity != self or !trace.Hit or trace.StartSolid
			or trace.AllSolid or !isvector(trace.HitPos)) then
			return false, "crewBuilderAimTarget"
		end

		if (!ix.crew.IsFiniteBuilderNumber(range) or range <= 0
			or !ix.crew.IsFiniteBuilderNumber(trace.HitPos.x)
			or !ix.crew.IsFiniteBuilderNumber(trace.HitPos.y)
			or !ix.crew.IsFiniteBuilderNumber(trace.HitPos.z)) then
			return false, "crewBuilderTooFar"
		end

		local distance = client:GetShootPos():DistToSqr(trace.HitPos)
		if (!ix.crew.IsFiniteBuilderNumber(distance) or distance > range * range) then
			return false, "crewBuilderTooFar"
		end

		if (IsValid(self:GetUser())) then
			return false, "crewBuilderBusy"
		end

		if (!weapon:GetDeconstructMode()) then
			if (!self:IsBlueprint() and self:GetDemolitionProgress() <= 0) then
				return false, "crewBuilderAlreadyConstructed"
			end

			local bInside, why = crew:CanPlaceStructureAt(placed.id, self:GetPos())
			if (!bInside) then
				return false, why
			end
		end

		return true, nil, crew, def
	end

	function ENT:SaveBuilderProgress(bForce)
		local crew = ix.crew.list[self.ixCrewID]

		return crew and crew:SaveStructureProgress(self.ixStructureUID, bForce) or false
	end

	function ENT:ChangeBuilderWorkMode(bDeconstruct)
		local construction = self:IsBlueprint() and self:GetConstructionProgress() or 1
		local demolition = self:GetDemolitionProgress()
		local remaining = math.Clamp(construction, 0, 1) * (1 - math.Clamp(demolition, 0, 1))

		if (bDeconstruct and self:IsBlueprint()) then
			self:SetConstructionProgress(1)
			self:SetDemolitionProgress(1 - remaining)
			self:SetBlueprint(false)
		elseif (!bDeconstruct and demolition > 0) then
			self:SetConstructionProgress(remaining)
			self:SetDemolitionProgress(0)
			self:SetBlueprint(remaining < 1)
		else
			return false
		end

		self.ixBuilderDirty = true
		self:SaveBuilderProgress(true)

		return true
	end

	function ENT:StopBuilderWork(client)
		local worker = self:GetBuilderWorker()
		if (client and worker != client) then
			return false
		end

		local weapon = self.ixBuilderWeapon

		if (IsValid(weapon) and weapon:GetWorkTarget() == self) then
			weapon:SetWorkTarget(NULL)
		end

		self:SetBuilderWorker(NULL)
		self.ixBuilderWeapon = nil
		self.ixBuilderCharacter = nil
		self:SaveBuilderProgress(true)

		return true
	end

	function ENT:AdvanceBuilderWork(client, weapon, delta)
		if (!ix.crew.IsFiniteBuilderNumber(delta) or delta <= 0) then
			self:StopBuilderWork(client)

			return false, "crewBuilderInvalidDelta"
		end

		local bAllowed, reason, crew, def = self:CanBuilderWork(client, weapon)
		if (!bAllowed) then
			self:StopBuilderWork(client)

			return false, reason
		end

		local now = CurTime()
		local worker = self:GetBuilderWorker()

		if (IsValid(worker) and worker != client) then
			if (now - (self.ixBuilderLastWork or 0) <= ix.crew.BUILDER_WORK_TIMEOUT
				and self:CanBuilderWork(worker, self.ixBuilderWeapon)) then
				return false, "crewBuilderBusy"
			end

			self:StopBuilderWork()
			worker = NULL
		end

		self:ChangeBuilderWorkMode(weapon:GetDeconstructMode())

		if (!IsValid(worker)) then
			self:SetBuilderWorker(client)
			self.ixBuilderWeapon = weapon
			self.ixBuilderCharacter = client:GetCharacter()
			self.ixBuilderLastWork = now
			client.ixCrewBuilderWorkAt = now
			weapon:SetWorkTarget(self)

			return true
		end

		local elapsed = math.min(
			delta,
			ix.crew.BUILDER_STEP,
			now - self.ixBuilderLastWork,
			now - (client.ixCrewBuilderWorkAt or now)
		)
		self.ixBuilderLastWork = now
		client.ixCrewBuilderWorkAt = now

		if (elapsed <= 0) then
			return true
		end

		local bDeconstruct = weapon:GetDeconstructMode()
		local duration = bDeconstruct and (def.demolishTime or ix.config.Get("crewDemolishTime", 4))
			or (def.buildTime or ix.config.Get("crewBuildTime", 8))
		local progress = bDeconstruct and self:GetDemolitionProgress() or self:GetConstructionProgress()
		progress = math.min(1, progress + elapsed / duration)

		if (bDeconstruct) then
			self:SetDemolitionProgress(progress)
		else
			self:SetConstructionProgress(progress)
		end

		self.ixBuilderDirty = true

		if (progress >= 1) then
			if (bDeconstruct) then
				self:BroadcastBuilderImpact(true)
				self:StopBuilderWork(client)
				ix.crew:RemoveStructure(crew, self.ixStructureUID, false, client)
			else
				self:SetBlueprint(false)
				self:StopBuilderWork(client)
				hook.Run("OnCrewStructureConstructed", crew, self, def, client)
			end
		else
			self:SaveBuilderProgress(false)
		end

		return true
	end

	function ENT:Use(activator)
		if (!self.GetUser or !self.GetCurrentShot) then
			return
		end

		if (!self:IsConstructed() or self:GetDemolitionProgress() > 0 or IsValid(self:GetBuilderWorker())) then
			return
		end

		if (!IsValid(activator) or !activator:IsPlayer()) then
			return
		end

		if (IsValid(self:GetUser())) then
			return
		end

		local def = self:GetStructureDef()

		if (def and isfunction(def.OnUse)) then
			return def.OnUse(self, activator)
		end

		if (hook.Run("CrewStructureUsed", self, activator, def) == false) then
			return
		end

		if (self:GetCurrentShot() > 0) then
			scripted_ents.GetStored("ix_gc_3d2d_base").t.Use(self, activator)
		end
	end

	function ENT:OnRemove()
		self:RemoveStructurePersistence()

		if (self.GetBuilderWorker) then
			self:StopBuilderWork()
		end

		timer.Remove("ix3D2DUse"..self:EntIndex())
		local user = self.GetUser and self:GetUser()

		if (IsValid(user) and user:Get3D2DInteraction() == self) then
			user:Set3D2DInteraction(nil)
		end

		if (ix.crew.bShuttingDown or ix.shuttingDown or ix.crew.bStructureCleanup
			or self.ixStructureRemoving or self.ixStructureImport) then
			if (rawequal(ix.crew.structureEntities[self.ixStructureUID], self)) then
				ix.crew.structureEntities[self.ixStructureUID] = nil
			end

			return
		end

		local uid = self.ixStructureUID
		local crew = uid and ix.crew.list[self.ixCrewID]

		if (!uid or !crew) then
			return
		end

		timer.Simple(0, function()
			if (!ix.crew.bShuttingDown and rawequal(ix.crew.structureEntities[uid], self)) then
				ix.crew:RemoveStructure(crew, uid)
			end
		end)
	end
end

if (CLIENT) then
	ENT.PopulateEntityInfo = true
	ENT.shots = {}
	ENT.storedPanels = {}

	local BUILDER_VISUAL_LERP_SPEED = 12
	local BUILDER_VISUAL_ENDPOINT_EPSILON = 0.0005

	function ENT:GetBuilderVisualProgress()
		local frame = FrameNumber()

		if (self.ixBuilderVisualFrame == frame) then
			return self.ixBuilderVisualConstruction, self.ixBuilderVisualDemolition
		end

		self.ixBuilderVisualFrame = frame
		local construction = math.Clamp(self:GetConstructionProgress(), 0, 1)
		local demolition = math.Clamp(self:GetDemolitionProgress(), 0, 1)

		if (!self:GetBlueprint()) then
			construction = 1
		end

		local demolishing = construction == 1 and demolition > 0

		if (self.ixBuilderVisualConstruction == nil) then
			self.ixBuilderVisualConstruction = construction
			self.ixBuilderVisualDemolition = demolition
			self.ixBuilderVisualDemolishing = demolishing

			return construction, demolition
		end

		local delta = FrameTime()

		if (delta <= 0) then
			return self.ixBuilderVisualConstruction, self.ixBuilderVisualDemolition
		end

		if (self.ixBuilderVisualDemolishing != demolishing) then
			local remaining = self.ixBuilderVisualConstruction * (1 - self.ixBuilderVisualDemolition)
			self.ixBuilderVisualConstruction = demolishing and 1 or remaining
			self.ixBuilderVisualDemolition = demolishing and 1 - remaining or 0
		end

		self.ixBuilderVisualDemolishing = demolishing
		local fraction = 1 - math.exp(-BUILDER_VISUAL_LERP_SPEED * delta)
		self.ixBuilderVisualConstruction = self.ixBuilderVisualConstruction
			+ (construction - self.ixBuilderVisualConstruction) * fraction
		self.ixBuilderVisualDemolition = self.ixBuilderVisualDemolition
			+ (demolition - self.ixBuilderVisualDemolition) * fraction

		if (math.abs(construction - self.ixBuilderVisualConstruction) <= BUILDER_VISUAL_ENDPOINT_EPSILON) then
			self.ixBuilderVisualConstruction = construction
		end

		if (math.abs(demolition - self.ixBuilderVisualDemolition) <= BUILDER_VISUAL_ENDPOINT_EPSILON) then
			self.ixBuilderVisualDemolition = demolition
		end

		return self.ixBuilderVisualConstruction, self.ixBuilderVisualDemolition
	end

	function ENT:DrawBuilderState(flags)
		return ix.crew and ix.crew.DrawBuilderState and ix.crew.DrawBuilderState(self, flags) or false
	end

	function ENT:DrawPanels()
		if (self.GetBlueprint and self:GetBlueprint()
			or self.GetDemolitionProgress and self:GetDemolitionProgress() > 0) then
			return
		end

		if (self.GetConstructionProgress and self.GetDemolitionProgress) then
			local construction, demolition = self:GetBuilderVisualProgress()
			if (construction < 1 or demolition > 0) then return end
		end

		scripted_ents.GetStored("ix_gc_3d2d_base").t.DrawPanels(self)
	end

	function ENT:Draw(flags)
		if (self:DrawBuilderState(flags)) then
			return
		end

		self:DrawModel()
		self:DrawPanels()
	end

	function ENT:Think()
		if (self.GetCurrentShot) then
			scripted_ents.GetStored("ix_gc_3d2d_base").t.Think(self)
		end
	end

	function ENT:OnPopulateEntityInfo(container)
		local def = self:GetStructureDef()

		local name = container:AddRow("name")
		name:SetImportant()
		name:SetText(L((def and def.name) or self.NameKey or "structureUnknown"))
		name:SizeToContents()

		local descriptionKey = (def and def.description) or self.DescriptionKey

		if (descriptionKey) then
			local description = container:AddRow("description")
			description:SetText(L(descriptionKey))
			description:SizeToContents()
		end

		local crewID = self:GetOwnerCrew()
		local crew = crewID != "" and ix.crew.list[crewID]

		if (crew) then
			local owner = container:AddRow("crew")
			owner:SetText(L("structureOwnedBy", crew.name or crewID))
			owner:SizeToContents()
		end
	end
end
