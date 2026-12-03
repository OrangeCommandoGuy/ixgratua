local ix = ix
local math = math
local Lerp = Lerp
local LerpVector = LerpVector
local LerpAngle = LerpAngle
local Vector = Vector
local Angle = Angle
local FrameTime = FrameTime
local FrameNumber = FrameNumber
local RealTime = RealTime
local Entity = Entity
local IsValid = IsValid
local setmetatable = setmetatable
local getmetatable = getmetatable
local ipairs = ipairs

local RIG = ix.meta.cameraRig or {}
RIG.__index = RIG

local SETTINGS_META = {__index = ix.camera.DEFAULT_SETTINGS}

function RIG:BindSettings()
	local settings = self.settings or {}

	if (getmetatable(settings) != SETTINGS_META) then
		setmetatable(settings, SETTINGS_META)
	end

	self.settings = settings

	return self
end

function RIG:New(stageNames, settings)
	local rig = setmetatable({}, self)
	rig.stages = {}

	rig:BindSettings()

	if (settings) then
		for k, v in pairs(settings) do
			rig.settings[k] = v
		end
	end

	rig:Reset()

	if (stageNames) then
		for _, name in ipairs(stageNames) do
			rig:AddStage(name)
		end
	end

	return rig
end

function RIG:AddStage(nameOrStage)
	local stage = nameOrStage

	if (isstring(nameOrStage)) then
		stage = ix.camera.stages[nameOrStage]
	end

	if (stage) then
		self.stages[#self.stages + 1] = stage
	end

	return self
end

function RIG:SyncStages(names)
	local base = {}

	for i = 1, #names do
		base[ names[i] ] = true
	end

	local extra = {}

	for i = 1, #self.stages do
		local stage = self.stages[i]

		if (stage and stage.name and !base[stage.name]) then
			extra[#extra + 1] = stage.name
		end
	end

	self.stages = {}

	for i = 1, #names do
		self:AddStage(names[i])
	end

	for i = 1, #extra do
		self:AddStage(extra[i])
	end

	return self
end

function RIG:Reset()
	self.smoothTarget = nil
	self.shoulderSide = 0
	self.boomDist     = 0
	self.lerpedOrigin = Vector()
	self.lerpAng      = Angle()
	self.sprintFactor = 0
	self.adsFactor    = 0
	self.fpFactor     = 0
	self.bFirstPerson = false
	self.ragdollFactor = 0

	self.boneLocal       = nil
	self.boneOffset      = nil
	self.boneRestOffset  = nil
	self.boneOffsetAnchor = nil
	self.boneSmoothed    = nil
	self.boneRefAng      = nil
	self.boneSmoothVel   = nil
	self.boneAnchor      = nil
	self.boneRestAng     = nil
	self.boneLean        = nil

	self.baseFOV      = self.settings.baseFOV
	self.bInitialised = false
	self.lastFrame    = -1
	self.lastClient   = nil
	self.lastSolveTime = nil
end

function RIG:Idle(client)
	self.bInitialised = false
	self.fpFactor = 0
	self.bFirstPerson = false

	local state = self.state

	if (state) then
		state.bFirstPerson = false
		state.fpFactor = 0
	end

	if (IsValid(client)) then
		self.lerpedOrigin = client:EyePos()

		local eye = client:EyeAngles()
		local lerpAng = self.lerpAng or Angle()
		lerpAng.p, lerpAng.y, lerpAng.r = eye.p, eye.y, eye.r
		self.lerpAng = lerpAng
	end
end

function RIG:DampNum(cur, goal, settle)
	if (!self.bInitialised) then return goal end
	return ix.camera.Damp(cur, goal, settle, self.state.ft)
end

function RIG:DampVec(cur, goal, settle)
	if (!self.bInitialised) then return goal end
	return ix.camera.DampVector(cur, goal, settle, self.state.ft)
end

function RIG:DampAng(cur, goal, settle)
	if (!self.bInitialised) then return Angle(goal.p, goal.y, goal.r) end
	return ix.camera.DampAngle(cur, goal, settle, self.state.ft)
end

local SPRINT_MOVE_SQR = 1

function RIG:Gather(state)
	local owner = state.client
	local ft = state.ft
	local target, bRagdolled = ix.camera.GetViewTarget(owner)
	state.viewTarget = target
	state.bRagdolled = bRagdolled
	state.eyePos = target:EyePos()

	local velocity = owner:GetVelocity()
	state.velocity = velocity
	state.velLenSqr = velocity:LengthSqr()
	state.scale = owner:GetModelScale()
	state.bNoclip = owner:GetMoveType() == MOVETYPE_NOCLIP
	state.bForceADS = hook.Run("CameraForceADS", owner) == true
	state.bAiming = owner:KeyDown(IN_ATTACK2) or state.bForceADS
	state.bRaised = owner:IsWepRaised()
	state.weapon = owner:GetActiveWeapon()
	state.bCrouching = owner:Crouching()
	state.distOption = ix.option.Get("thirdpersonDistanceG", 55)

	local s = self.settings
	state.bSprintFOV = owner:IsSprinting() and state.bRaised and state.velLenSqr > SPRINT_MOVE_SQR
	self.sprintFactor = ix.camera.Damp(self.sprintFactor, state.bSprintFOV and 1 or 0, s.settleSprint, ft)

	local weapon = state.weapon
	state.bMelee = ix.camera.IsMeleeWeapon(weapon)
	state.bADS = state.bForceADS
		or (state.bAiming and IsValid(weapon) and !weapon.scope and !state.bMelee)
	self.adsFactor = ix.camera.Damp(self.adsFactor, state.bADS and 1 or 0, s.settleADS, ft)
	state.effDist = Lerp(self.adsFactor, state.distOption, s.adsDistance)

	self.ragdollFactor = ix.camera.Damp(self.ragdollFactor, bRagdolled and 1 or 0, s.settleRagdoll, ft)
	state.effDist = Lerp(self.ragdollFactor, state.effDist, s.ragdollDistance)

	local camAng = owner.camAng or owner:EyeAngles()
	local sampled = self.sampledCamAng or Angle()
	sampled.p, sampled.y, sampled.r = camAng.p, camAng.y, camAng.r
	self.sampledCamAng = sampled
	state.camAng = sampled

	state.yawAng = state.yawAng or Angle()
	state.yawAng.p, state.yawAng.y, state.yawAng.r = 0, state.camAng.y, 0
end

function RIG:Solve(client)
	local fn = FrameNumber()

	if (self.lastFrame == fn and self.lastClient == client and self.frame) then
		return self.frame
	end

	self.lastFrame = fn
	self.lastClient = client
	self.lastSolveTime = RealTime()

	local state = self.state
	if (!state) then
		state = {}
		self.state = state
	end

	state.client = client
	state.ft = FrameTime()

	self:Gather(state)

	local frame = self.frame
	if (!frame) then
		frame = {}
		self.frame = frame
	end

	frame.origin = self.lerpedOrigin
	frame.angles = self.lerpAng
	frame.fov = self.baseFOV
	frame.drawviewer = nil

	for i = 1, #self.stages do
		self.stages[i]:Apply(self, state, frame)
	end

	self.bInitialised = true

	return frame
end

ix.meta.cameraRig = RIG
