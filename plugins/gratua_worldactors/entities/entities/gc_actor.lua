AddCSLuaFile()

ENT.Type = "anim"
ENT.Base = "ix_gc_scenic_character"

ENT.PrintName = "Актёр"
ENT.Author = "Naast"
ENT.Category = "[Gra'tua Cuun] Actors"

ENT.Spawnable = true
ENT.AdminOnly = true
ENT.AutomaticFrameAdvance = true

ENT.RenderGroup = RENDERGROUP_BOTH

ENT.SOLID_OFF = 0
ENT.SOLID_ON = 1
ENT.SOLID_DEBRIS = 2

function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "Active")
	self:NetworkVar("Bool", 1, "Dead")

	self:NetworkVar("Int", 0, "SolidMode")
end

function ENT:OnInit()
	self.ixSpeech = {}
	self.ixSounds = {}
	self.ixConfig = self.ixConfig or ix.actor.Sanitise({})
end

function ENT:Initialize()
	scripted_ents.GetStored("ix_gc_scenic_character").t.Initialize(self)

	if (!SERVER) then return end

	local model = self:GetModel()

	if (!model or model == "" or model == "models/error.mdl") then
		self:SetModel(ix.actor.DEFAULT_MODEL)
	end

	self:SetUseType(SIMPLE_USE)
	self:ApplyCollision(self.ixConfig and self.ixConfig.collision or "solid")
end

if (SERVER) then
	function ENT:ConfigureActor(cfg, defaults)
		if (!istable(cfg)) then
			cfg = ix.actor.ReadAppearance(self)
			cfg.model = self:GetModel()
			cfg.scale = self:GetModelScale()

			for key, value in pairs(defaults or {}) do
				cfg[key] = value
			end
		end

		return ix.actor.Apply(self, cfg)
	end

	function ENT:ReviveActor()
		return ix.actor.Revive(self)
	end

	function ENT:PublishActorItems(items)
		local previous = self:GetNetVar("ixActorItems")
		if (#items == 0) then
			if (previous) then
				self:SetNetVar("ixActorItems", nil)
			end

			return
		end

		if (!previous or !ix.actor.SameItems(previous, items)) then
			self:SetNetVar("ixActorItems", table.Copy(items))
		end
	end

	function ENT:CanActorInteract()
		return self:GetActive() and !self:GetDead()
	end

	function ENT:ActorPhysicsFromModel()
		self:PhysicsInit(SOLID_VPHYSICS)

		local physics = self:GetPhysicsObject()

		if (!IsValid(physics)) then return false end

		local physMins, physMaxs = physics:GetAABB()
		local modelMins, modelMaxs = self:GetModelBounds()

		if ((self:GetPhysicsObjectCount() or 1) > 1
			or !ix.actor.PhysicsFits(physMins, physMaxs, modelMins, modelMaxs)) then
			self:PhysicsDestroy()

			return false
		end

		return true
	end

	function ENT:ApplyCollision(mode)
		self:SetSolidMode(mode == "none" and self.SOLID_OFF
			or mode == "debris" and self.SOLID_DEBRIS or self.SOLID_ON)

		if (mode == "none") then
			self:PhysicsDestroy()
			self:SetSolid(SOLID_NONE)
			self:SetMoveType(MOVETYPE_NONE)

			return
		end

		local cfg = self.ixConfig or {}
		local modelMins, modelMaxs = self:GetModelBounds()
		local mins, maxs = ix.actor.ResolveHull(modelMins, modelMaxs,
			cfg.hullWide, cfg.hullTall, self:GetModelScale())

		self:SetCollisionBounds(mins, maxs)

		if (!ix.actor.HasAuthoredHull(cfg) and self:ActorPhysicsFromModel()) then
			self:SetSolid(SOLID_VPHYSICS)
		else
			self:PhysicsInitBox(mins, maxs)
			self:SetCollisionBounds(mins, maxs)
			self:SetSolid(SOLID_BBOX)
		end

		self:SetMoveType(MOVETYPE_NONE)
		self:SetCollisionGroup(mode == "debris" and COLLISION_GROUP_DEBRIS or COLLISION_GROUP_NONE)

		local physics = self:GetPhysicsObject()

		if (IsValid(physics)) then
			physics:EnableMotion(false)
			physics:Sleep()
		end
	end

	function ENT:OnTakeDamage(dmginfo)
		local cfg = self.ixConfig

		if (!cfg or !cfg.mortal or self:GetDead()) then return 0 end
		if (hook.Run("CanActorTakeDamage", self, dmginfo) == false) then return 0 end

		local health = self:Health() - math.max(0, dmginfo:GetDamage())

		self:SetHealth(math.max(0, health))
		hook.Run("OnActorTakeDamage", self, dmginfo)

		if (health <= 0) then
			ix.actor.Kill(self, dmginfo:GetAttacker(), dmginfo)
		end

		return 0
	end

	function ENT:PrecacheLookPoses()
		local params = {}

		for index = 0, (self:GetNumPoseParameters() or 0) - 1 do
			local min, max = self:GetPoseParameterRange(index)

			params[#params + 1] = {name = self:GetPoseParameterName(index), min = min, max = max}
		end

		self.lookPoseRange = ix.actor.LookPlan(params, self.ixConfig)
		self.lookPoseValue = {}

		for name in pairs(self.lookPoseRange) do
			self.lookPoseValue[name] = 0
		end
	end

	function ENT:LookEyeOrigin()
		if (!self.lookLocalEye) then
			local index

			for bone = 0, (self:GetBoneCount() or 0) - 1 do
				local name = self:GetBoneName(bone)

				if (name and string.find(string.lower(name), "head", 1, true)) then
					index = bone

					break
				end
			end

			local pos = index and self:GetBonePosition(index) or nil

			if (pos and pos != self:GetPos()) then
				self.lookLocalEye = self:WorldToLocal(pos)
			else
				local _, maxs = self:GetModelBounds()

				self.lookLocalEye = Vector(0, 0, maxs.z * self:GetModelScale() * 0.92)
			end
		end

		return self:LocalToWorld(self.lookLocalEye)
	end

	function ENT:GetLookAngles(target)
		if (!IsValid(target)) then return 0, 0 end

		local angles = self:WorldToLocalAngles((target:EyePos() - self:LookEyeOrigin()):Angle())

		return math.NormalizeAngle(angles.y), math.NormalizeAngle(angles.p)
	end

	function ENT:LookPoseThink(target)
		if (!self.lookPoseRange) then
			self:PrecacheLookPoses()
		end

		local cfg = self.ixConfig or {}
		local yaw, pitch, bLook = 0, 0, false

		if (IsValid(target)) then
			local rawYaw, rawPitch = self:GetLookAngles(target)

			yaw, pitch, bLook = ix.actor.LookAim(rawYaw, rawPitch, cfg, self.lookEngaged)
		end

		self.lookEngaged = bLook

		if (bLook) then
			yaw, pitch = ix.actor.LookSettle(self.lookAim, yaw, pitch, cfg.lookDeadband)
			self.lookAim = {yaw, pitch}
		else
			self.lookAim = nil
		end

		local delta = FrameTime()
		local rate = cfg.lookRate or self.lookPoseRate

		for name, pose in pairs(self.lookPoseRange) do
			local desired = 0

			if (bLook) then
				desired = math.Clamp((pose.axis == "yaw" and yaw or pitch) * pose.weight,
					pose.min, pose.max)
			end

			local value = ix.actor.LookEase(self.lookPoseValue[name], desired, delta, rate)

			self.lookPoseValue[name] = value
			self:SetPoseParameter(name, value)
		end
	end

	function ENT:LookThink()
		if (!self.lookAtPlayers) then return end

		local cfg = self.ixConfig or {}
		local now = CurTime()

		if (now >= self.nextLookTarget) then
			self.nextLookTarget = now + (cfg.lookInterval or self.lookInterval)
			self.lookTarget = self:GetLookTarget()
		end

		local target = self.lookTarget

		if (IsValid(target) and cfg.lookEyes != false and !self.currentEyeAnimation) then
			local goal = target:EyePos()

			self.lookEyeAt = self.lookEyeAt
				and LerpVector(math.Clamp(FrameTime() * 8, 0, 1), self.lookEyeAt, goal) or goal

			self:SetEyeTarget(self.lookEyeAt)
		end

		self:LookPoseThink(target)
	end

	function ENT:ActorLoopThink()
		if (!ix.actor.ShouldReloop(self.ixIdleLoops, self:GetDead(), self:GetSequence(),
			self.ixIdleSequence, self:GetCycle())) then return end

		local rate = self:GetPlaybackRate()

		self:ResetSequence(self.ixIdleSequence)
		self:SetPlaybackRate(rate)
	end

	function ENT:OnThink()
		self:ActorLoopThink()

		local now = CurTime()

		if ((self.ixNextBeat or 0) > now) then return end
		self.ixNextBeat = now + ix.actor.BEAT

		ix.actor.AbsorbAppearance(self)

		if (self:GetDead() or !self:GetActive()) then return end

		ix.actor.SpeechThink(self)
		ix.actor.SoundThink(self)
	end

	function ENT:OnRemove()
		ix.actor.Forget(self)
	end

	return
end

local NAME_RANGE_SQR = 512 * 512
local ITEM_RETRY_DELAY = 1
local ERROR_MODEL = "models/error.mdl"
local WEAK_KEYS = {__mode = "k"}

function ENT:ActorSolidThink()
	local mode = self:GetSolidMode()

	if (self.ixSolidMode == mode) then return end

	self.ixSolidMode = mode

	if (mode == self.SOLID_OFF) then
		self:SetSolid(SOLID_NONE)

		return
	end

	self:SetSolid(SOLID_BBOX)
	self:SetCollisionGroup(mode == self.SOLID_DEBRIS and COLLISION_GROUP_DEBRIS or COLLISION_GROUP_NONE)
end

function ENT:Think()
	self:ActorSolidThink()

	return scripted_ents.GetStored("ix_gc_scenic_character").t.Think(self)
end

function ENT:Draw()
	if (self:GetNoDraw()) then return end

	self:DrawModel()
	self:DrawActorItems()
end

function ENT:GetActorItemTransform(item, preview)
	local bone = self:LookupBone(item.bone or ix.actor.DEFAULT_ITEM_BONE)
	local matrix = bone and self:GetBoneMatrix(bone)
	if (!matrix) then return end

	local cache = self.ixItemTransforms
	if (!cache) then
		cache = setmetatable({}, WEAK_KEYS)
		self.ixItemTransforms = cache
	end

	local key = preview or item
	local transform = cache[key]
	if (!transform) then
		transform = {}
		cache[key] = transform
	end

	local offset = preview and preview.pos or item.pos
	local angles = preview and preview.ang or item.ang
	local x, y, z = offset[1], offset[2], offset[3]
	local pitch, yaw, roll = angles[1], angles[2], angles[3]

	if (transform.x != x or transform.y != y or transform.z != z) then
		transform.x, transform.y, transform.z = x, y, z
		transform.pos = Vector(x, y, z)
	end

	if (transform.pitch != pitch or transform.yaw != yaw or transform.roll != roll) then
		transform.pitch, transform.yaw, transform.roll = pitch, yaw, roll
		transform.ang = Angle(pitch, yaw, roll)
	end

	local origin, basis = matrix:GetTranslation(), matrix:GetAngles()
	local pos, ang = LocalToWorld(transform.pos, transform.ang, origin, basis)

	return pos, ang, basis
end

local function RemoveItemModel(entry)
	if (IsValid(entry.model)) then
		entry.model:Remove()
	end
end

local function GetItemModel(entry)
	if (IsValid(entry.model)) then return entry.model end

	local now = CurTime()
	if (now < (entry.retryAt or 0)) then return end

	local model = ClientsideModel(entry.path)
	if (!IsValid(model) or model:GetModel() == ERROR_MODEL) then
		if (IsValid(model)) then model:Remove() end
		entry.retryAt = now + ITEM_RETRY_DELAY

		return
	end

	model:SetNoDraw(true)
	entry.model = model
	entry.retryAt = nil
	entry.scale = nil

	return model
end

function ENT:DrawActorItems()
	local preview = self.ixItemPreview
	if (preview and !IsValid(preview.owner)) then
		self.ixItemPreview = nil
		preview = nil
	end

	local items = preview and preview.items or self:GetNetVar("ixActorItems")
	local cache = self.ixItemModels
	local count = items and #items or 0
	if (count == 0 and !cache) then return end

	if (!cache) then
		cache = {}
		self.ixItemModels = cache
	end

	for index = #cache, count + 1, -1 do
		RemoveItemModel(cache[index])
		cache[index] = nil
	end

	local draft = preview and preview.draft

	for index = 1, count do
		local item = items[index]
		local entry = cache[index]

		if (!entry or entry.source != item.model) then
			if (entry) then RemoveItemModel(entry) end

			entry = {source = item.model, path = ix.actor.SanitiseModel(item.model)}
			cache[index] = entry
		end

		if (!entry.path or entry.path == ERROR_MODEL) then continue end

		local bDraft = draft and draft.item == item and draft.model == item.model and draft.bone == item.bone
		local pos, angles = self:GetActorItemTransform(item, bDraft and draft)
		if (!pos) then continue end

		local model = GetItemModel(entry)
		if (!model) then continue end

		if (entry.scale != item.scale) then
			model:SetModelScale(item.scale, 0)
			entry.scale = item.scale
		end

		model:SetPos(pos)
		model:SetAngles(angles)
		model:SetupBones()
		model:DrawModel()
	end
end

function ENT:OnRemove()
	for _, entry in ipairs(self.ixItemModels or {}) do
		RemoveItemModel(entry)
	end

	self.ixItemModels = nil
	self.ixItemTransforms = nil
end

function ENT:GetActorDisplayLabel()
	return self:GetNetVar("ixActorLabel", "")
end

function ENT:DrawTranslucent()
	if (!self:GetActive() or self:GetDead() or !self:GetNetVar("ixActorNameplate", false)) then return end

	local client = LocalPlayer()
	if (self:GetPos():DistToSqr(client:GetPos()) > NAME_RANGE_SQR) then return end

	local label = self:GetActorDisplayLabel()
	if (label == "") then return end

	local GC = ix.gratua
	if (!GC) then return end

	local pos = self:GetPos() + self:OBBMaxs().z * self:GetUp() + Vector(0, 0, 8)
	local angles = (client:GetPos() - pos):Angle()

	local tone = GC.Accent(ix.actor.ACCENT)

	cam.Start3D2D(pos, Angle(0, angles.yaw - 90, 90), 0.06)
		GC.DrawText(label:utf8upper(), GC.GetFont("disp", 42), 0, 0, tone.main,
			TEXT_ALIGN_CENTER, TEXT_ALIGN_BOTTOM)
	cam.End3D2D()
end
