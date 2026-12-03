local DEFAULT_PLAYBACK_RATE = 1
local MAX_PLAYBACK_RATE = 1.25
local DEFAULT_POSE_SMOOTH = 0.12
local DEFAULT_RATE_SMOOTH = 0.12
local MAX_FRAME_DELTA = 0.1
local ORIENTATION_EPSILON = 0.00001
local REFERENCE_SEQUENCE = 0
local GAITS = {idle = "Idle", walk = "Walk", run = "Run"}
local ACTIVITY_GAITS = {
	[ACT_IDLE] = "idle",
	[ACT_WALK] = "walk",
	[ACT_RUN] = "run",
	[ACT_HL2MP_IDLE] = "idle",
	[ACT_HL2MP_WALK] = "walk",
	[ACT_HL2MP_RUN] = "run",
	ACT_IDLE = "idle",
	ACT_WALK = "walk",
	ACT_RUN = "run",
	ACT_HL2MP_IDLE = "idle",
	ACT_HL2MP_WALK = "walk",
	ACT_HL2MP_RUN = "run"
}

local function IsFiniteNumber(value)
	return isnumber(value) and value == value and math.abs(value) < math.huge
end

local function LookupSaberGait(bot, styleID, loco)
	local catalogue = GratuaJediAcademy and GratuaJediAcademy.Catalogue
	if (!istable(catalogue) or !istable(catalogue.Styles) or !istable(catalogue.Animations)) then return end

	local style = catalogue.Styles[styleID]
	if (!istable(style) or !istable(style.Locomotion)) then return end

	local name = style.Locomotion[ GAITS[loco] ]
	if (!isstring(name)) then return end

	local binding = catalogue.Animations[name]
	if (binding != nil) then
		if (!istable(binding) or binding.Mask != "full_body" or binding.ManualCycle == true
			or binding.Loop == false or !isstring(binding.Sequence)) then return end

		name = binding.Sequence
	end

	local sequence = bot:LookupSequence(name)
	if (!IsFiniteNumber(sequence) or sequence < 0) then return end

	local duration = bot:SequenceDuration(sequence)
	if (!IsFiniteNumber(duration) or duration <= 0) then return end

	return sequence, duration
end

function ENT:GetSaberLocomotionStyle()
	local weapon = self.GetCurrentWeapon and self:GetCurrentWeapon()

	if (!IsValid(weapon) or self.equippedWeapon != weapon
		or weapon.gratuaSaber != true or weapon.melee != true
		or weapon:GetOwner() != self or weapon:GetWepOwner() != self or weapon:GetNoDraw()) then return end

	if (isstring(weapon.saberStyle)) then return weapon.saberStyle end

	local classData = self.GetUCData and self:GetUCData()
	local classStyle = self.saberStyle or (istable(classData) and classData.saberStyle)

	return isstring(classStyle) and classStyle or nil
end

function ENT:GetSaberLocomotionActivity(loco)
	if (!self:GetSaberLocomotionStyle() and !self.nbSaberLocomotion) then return loco end

	return ACTIVITY_GAITS[loco] or loco
end

function ENT:IsSaberLocomotionBlocked()
	if (self.nbStunned != nil or self.nbLabFrozen or self.ixEventSuspended or self.possessed
		or self.InMobilitySequence and self:InMobilitySequence()) then return true end

	local sequence = self:GetSequence()
	local state = self.nbSaberLocomotion
	if (state and state.sequence == sequence
		and (!state.stockActivity or state.model == self:GetModel())) then return false end

	if (sequence == REFERENCE_SEQUENCE and self:GetSequenceName(sequence) == "reference") then
		return self:GetSequence() != sequence
	end

	local activity = self:GetSequenceActivity(sequence)
	if (activity == ACT_IDLE or activity == ACT_WALK or activity == ACT_RUN) then return false end

	if (state and state.stockActivity
		and (activity == ACT_HL2MP_IDLE_CROUCH_MELEE or activity == ACT_HL2MP_WALK_CROUCH_MELEE)) then return false end

	for _, activities in pairs(self:GetLocoSet()) do
		for index = 1, #activities do
			if (activity == activities[index]) then return false end
		end
	end

	return !self:IsSequenceFinished()
end

function ENT:GetSaberCrouchActivity(loco)
	if (!GAITS[loco] and loco != "crouch" and loco != "crouchWalk") then return end
	if (!self.GetCombatObservation) then return end

	local enemy = self.GetEnemy and self:GetEnemy()
	if (!IsValid(enemy) or !enemy:IsPlayer()) then return end

	local observation = self:GetCombatObservation(enemy)
	if (!observation or observation.visible != true or observation.source != "visual") then return end
	if (!enemy:Crouching()) then return end

	local gait = self:PoseForSpeed("crouch", self:GetVelocity():Length2D(), self.playingLoco)
	if (gait == "crouch") then return ACT_HL2MP_IDLE_CROUCH_MELEE, gait end
	if (gait == "crouchWalk") then return ACT_HL2MP_WALK_CROUCH_MELEE, gait end
end

function ENT:PlaySaberLocomotion(loco)
	local styleID = self:GetSaberLocomotionStyle()
	if (!styleID and !self.nbSaberLocomotion) then return false end

	loco = self:GetSaberLocomotionActivity(loco)
	if ((styleID or self.nbSaberLocomotion) and self:IsSaberLocomotionBlocked()) then return true end

	local activity, crouchGait
	if (styleID) then
		activity, crouchGait = self:GetSaberCrouchActivity(loco)
	end

	if (activity) then
		local state = self.nbSaberLocomotion
		local model = self:GetModel()
		if (!state or state.model != model
			or state.stockActivity != activity or state.sequence != self:GetSequence()) then
			self:StartActivity(activity)
			self.nbSaberLocomotion = {
				stockActivity = activity,
				sequence = self:GetSequence(),
				model = model
			}
		end

		self.playingLoco = crouchGait

		return true, self:GetSequence()
	end

	local sequence, duration = LookupSaberGait(self, styleID, loco)
	if (!sequence) then
		self.nbSaberLocomotion = nil

		return false, nil, loco
	end

	local model = self:GetModel()
	local state = self.nbSaberLocomotion
	local weapon = self.GetCurrentWeapon and self:GetCurrentWeapon()
	local unitClass = self.GetUnitClass and self:GetUnitClass()
	if (!state or state.model != model or state.styleID != styleID
		or state.weapon != weapon or state.unitClass != unitClass or state.sequence != self:GetSequence()) then
		state = {styleID = styleID, model = model, weapon = weapon, unitClass = unitClass}
		self.nbSaberLocomotion = state
	end

	if (self:GetSequence() != sequence) then
		local phase = state.gait and state.gait != "idle" and loco != "idle" and self:GetCycle() or 0
		self:ResetSequence(sequence)
		self:SetCycle(phase)
	end

	state.sequence = sequence
	state.duration = duration
	state.gait = loco
	self.playingLoco = loco

	return true, sequence
end

function ENT:UpdateSaberLocomotion()
	if (!self:GetSaberLocomotionStyle() and !self.nbSaberLocomotion) then return false end

	if (self:IsSaberLocomotionBlocked()) then
		if (!self.nbLabFrozen and !self.ixEventSuspended) then self:FrameAdvance() end

		return true
	end

	local loco = self:PoseForSpeed(self.currentLocoActivity or "idle", self:GetVelocity():Length2D(), self.playingLoco)
	self:PlayLocoActivity(loco)
	if (!self.nbSaberLocomotion or self.nbSaberLocomotion.stockActivity) then return false end

	local velocity = self:GetVelocity()
	local speed = velocity:Length2D()
	local state = self.nbSaberLocomotion
	local sequence = state.sequence
	local moveX, moveY, rate = 0, 0, DEFAULT_PLAYBACK_RATE
	local now = CurTime()
	local elapsed = math.Clamp(state.updatedAt and now - state.updatedAt or FrameTime(), 0, MAX_FRAME_DELTA)
	local poseTime = self.saberPoseSmoothTime or DEFAULT_POSE_SMOOTH
	local poseFraction = poseTime > 0 and 1 - math.exp(-elapsed / poseTime) or 1

	if (loco != "idle") then
		local yaw = math.rad(self:GetAngles().y)
		moveX = (velocity.x * math.cos(yaw) + velocity.y * math.sin(yaw)) / speed
		moveY = (velocity.x * math.sin(yaw) - velocity.y * math.cos(yaw)) / speed
		local angle = math.atan2(moveY, moveX)
		local previous = state.moveAngle or angle
		local turn = (angle - previous + math.pi) % (2 * math.pi) - math.pi
		if (math.abs(turn + math.pi) <= ORIENTATION_EPSILON) then turn = math.pi end

		state.moveAngle = (previous + turn * poseFraction + math.pi) % (2 * math.pi) - math.pi
		moveX, moveY = math.cos(state.moveAngle), math.sin(state.moveAngle)
		self:SetPoseParameter("move_x", moveX)
		self:SetPoseParameter("move_y", moveY)
		local nominal = self:GetSequenceGroundSpeed(sequence)
		local blend = IsFiniteNumber(nominal) and nominal > 0 and math.Clamp(speed / nominal, 0, 1) or 1
		local previousBlend = state.moveBlend or blend
		state.moveBlend = previousBlend + (blend - previousBlend) * poseFraction
		moveX, moveY = moveX * state.moveBlend, moveY * state.moveBlend
	else
		state.moveBlend = 0
	end

	self:SetPoseParameter("move_x", moveX)
	self:SetPoseParameter("move_y", moveY)

	if (loco != "idle") then
		local groundSpeed = self:GetSequenceGroundSpeed(sequence)
		if (IsFiniteNumber(groundSpeed) and groundSpeed > 0) then rate = speed / groundSpeed end
	end

	local rateTime = self.saberRateSmoothTime or DEFAULT_RATE_SMOOTH
	local fraction = rateTime > 0 and 1 - math.exp(-elapsed / rateTime) or 1
	local duration = state.duration
	rate = math.min(rate, MAX_PLAYBACK_RATE)

	if (loco != "idle" and duration > 0) then
		local frequency = state.frequency or rate / duration
		frequency = frequency + (rate / duration - frequency) * fraction
		rate = math.min(frequency * duration, MAX_PLAYBACK_RATE)
		state.frequency = rate / duration
	else
		state.frequency = nil
	end

	state.updatedAt = math.max(state.updatedAt or now, now)
	state.rate = rate
	self:SetPlaybackRate(rate)
	self:FrameAdvance()

	return true
end
