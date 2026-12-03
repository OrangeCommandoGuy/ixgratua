ENT.flinchGestures = {}
ENT.shootGestures = {
	normal = ACT_HL2MP_GESTURE_RANGE_ATTACK_AR2,
	ar2 = ACT_HL2MP_GESTURE_RANGE_ATTACK_AR2,
	pistol = ACT_HL2MP_GESTURE_RANGE_ATTACK_PISTOL,
	shotgun = ACT_HL2MP_GESTURE_RANGE_ATTACK_SHOTGUN,
	smg1 = ACT_HL2MP_GESTURE_RANGE_ATTACK_SMG1,
	duel = ACT_HL2MP_GESTURE_RANGE_ATTACK_DUEL
}

ENT.locoAnimations = {
	normal = {
		idle = {
			ACT_HL2MP_IDLE,
			ACT_HL2MP_IDLE,
			ACT_HL2MP_IDLE
		},
		walk = {
			ACT_HL2MP_WALK,
			ACT_HL2MP_WALK,
			ACT_HL2MP_WALK
		},
		run = {
			ACT_HL2MP_RUN,
			ACT_HL2MP_RUN,
			ACT_HL2MP_RUN
		},
		crouch = {
			ACT_HL2MP_IDLE_CROUCH,
			ACT_HL2MP_IDLE_CROUCH,
			ACT_HL2MP_IDLE_CROUCH
		},
		crouchWalk = {
			ACT_HL2MP_WALK_CROUCH,
			ACT_HL2MP_WALK_CROUCH,
			ACT_HL2MP_WALK_CROUCH
		},
		jump = {
			ACT_HL2MP_JUMP_SLAM,
			ACT_HL2MP_JUMP_SLAM,
			ACT_HL2MP_JUMP_SLAM
		}
	}
}

ENT.locoStillSpeed = 20
ENT.locoWalkMax = 110
ENT.locoRunMin = 125
ENT.locoSlideSpeed = 70
ENT.locoStillGrace = 0.05

function ENT:GetLocoSet()
	local weapon = self.GetCurrentWeapon and self:GetCurrentWeapon()
	local holdType = weapon and weapon.holdType

	return (holdType and self.locoAnimations[holdType]) or self.locoAnimations.normal
end

function ENT:PlayLocoActivity(loco, state)
	local saberLocomotion = self.nbSaberLocomotion

	if (self.PlaySaberLocomotion) then
		local handled, sequence, gait = self:PlaySaberLocomotion(loco)
		if (handled) then return sequence end

		loco = gait or loco
	end

	local act = self:GetLocoSet()[loco][state or self:GetStatement()]

	if (act == self:GetActivity() and !saberLocomotion) then return act end

	self.playingLoco = loco

	return self:StartActivity(act)
end

ENT.runAllowed = true

function ENT:SetLocoActivity(loco, state)
	if (self.GetSaberLocomotionActivity) then loco = self:GetSaberLocomotionActivity(loco) end

	if (loco == "run" and !self.runAllowed) then
		loco = "walk"
	end

	self.currentLocoActivity = loco
	self.locoStillSince = nil

	local walkSpeed = self.moveSpeed
	local runSpeed = self.moveSpeed * self.moveSpeedMultiplier

	self.loco:SetDesiredSpeed(loco == "run" and runSpeed or walkSpeed)
	self.loco:SetAcceleration(self.moveAcceleration)
	self.loco:SetDeceleration(self.moveDeceleration)

	return self:PlayLocoActivity(self:PoseForSpeed(loco, self:GetVelocity():Length2D(), self.playingLoco), state)
end

function ENT:PoseForSpeed(intent, speed, playing)
	if (self.loco and !self.loco:IsOnGround() and self:GetLocoSet().jump) then
		return "jump"
	end

	if (intent == "crouch" or intent == "crouchWalk") then
		if (speed > self.locoSlideSpeed) then return "crouchWalk" end
		if (speed < self.locoStillSpeed) then return "crouch" end

		return playing == "crouchWalk" and "crouchWalk" or "crouch"
	end

	if (speed < self.locoStillSpeed) then return "idle" end
	if (speed >= self.locoRunMin) then return "run" end
	if (speed <= self.locoWalkMax) then return "walk" end

	return (playing == "run" or playing == "walk") and playing or "walk"
end

function ENT:ReconcileLocoActivity()
	local intent = self.currentLocoActivity

	if (self.GetSaberLocomotionStyle and (self:GetSaberLocomotionStyle() or self.nbSaberLocomotion)) then
		self:PlayLocoActivity(self:PoseForSpeed(intent or "idle", self:GetVelocity():Length2D(), self.playingLoco))

		return
	end

	if (!intent) then return end

	local playing = self.playingLoco
	local want = self:PoseForSpeed(intent, self:GetVelocity():Length2D(), playing)

	if (want == "idle" and playing != "idle" and intent != "idle") then
		self.locoStillSince = self.locoStillSince or CurTime()

		if (CurTime() - self.locoStillSince < self.locoStillGrace) then return end
	elseif (want != "idle") then
		self.locoStillSince = nil
	end

	if (want != playing) then
		self:PlayLocoActivity(want)
	end
end

function ENT:GesturesLocked()
	return (self.gestureLockUntil or 0) > CurTime()
end

function ENT:DoGesture(sequence, autostop, speed, cycle, weight)
	if (self.DoingMelee and !self.meleeGesturePlaying) then return -1 end
	if (self:GesturesLocked() and !self.gestureLockOwner) then return -1 end

	cycle = cycle or 0
	speed = speed or 1
	if (autostop == nil) then
		autostop = true
	end

	local activity = sequence
	local gesture = isstring(sequence) and self:AddGestureSequence(self:LookupSequence(sequence), autostop)
		or self:AddGesture(activity, autostop)
	self:SetLayerPriority(gesture, 1)
	self:SetLayerCycle(gesture, cycle)
	self:SetLayerPlaybackRate(gesture, speed)
	self:SetLayerWeight(gesture, weight or 1)

	return gesture
end

function ENT:DoGestureAndWait(sequence, autostop, speed, cycle, weight)
	local sequenceID, _ = self:LookupSequence(sequence)
	local duration = self:SequenceDuration(sequenceID)

	self:AddToBehaviourUpdate(function()
		self:DoGesture(sequence, autostop, speed, cycle, weight)
	end)

	coroutine.wait(duration)
end

function ENT:PlayGestureAndMove(name, autostop, speed, dir, locoSpeed, cycle, weight, approachWeight, accel, decel)
	if (isstring(name)) then
		name = self:LookupSequence(name)
	end

	local duration = self:SequenceDuration(name) / speed

	local stop = false
	self:TimerCreate("ApproachStop", duration, 1, function(this)
		stop = true
	end)

	cycle = cycle or 0
	speed = speed or 1
	if (autostop == nil) then
		autostop = true
	end

	self.loco:SetDesiredSpeed(locoSpeed)
	self.loco:SetDeceleration(decel or 0)
	self.loco:SetAcceleration(accel or 0)

	local gesture = self:AddGestureSequence(name, autostop)
	self:SetLayerPriority(gesture, 1)
	self:SetLayerPlaybackRate(gesture, speed)
	self:SetLayerWeight(gesture, weight or 1)

	while (!stop) do
		if (self:GetCycle() < cycle) then
			self.loco:Approach(self:GetPos() + dir, approachWeight or 1)
		end

		coroutine.yield()
	end
end

function ENT:PlaySequenceAndMove(name, speed, direction, locoSpeed, cycle, weight)
	if (isstring(name)) then
		name = self:LookupSequence(name)
	end

	local duration = self:SequenceDuration(name)

	local stop = false
	self:TimerCreate("ApproachStop", duration, 1, function(this)
		stop = true
	end)

	self:ResetSequence(name)
	self:SetCycle(0)
	self:SetPlaybackRate(speed)
	self.loco:SetDesiredSpeed(locoSpeed)
	self.loco:SetDeceleration(0)
	self.loco:SetAcceleration(0)

	while (!stop) do
		if (self:GetCycle() < cycle) then
			self.loco:Approach(self:GetPos() + direction, weight or 1)
		end

		coroutine.wait(0.01)
	end
end

function ENT:PlaySequenceAndPWait(name, speed, pos, cycle, secondmode)
	pos = pos or self:GetPos()
	local angles = self:GetAngles()
	local saved = name

	if (isstring(name)) then
		name = self:LookupSequence(name)
	end

	if ((!name) or name <= 0) then
		print(saved, "wasn't detected!")
	end

	local duration = self:SetSequence(name)
	speed = speed or 1

	self:ResetSequenceInfo()
	self:SetCycle(0)
	self:SetPlaybackRate(speed)
	local time = CurTime() + duration
	self.loco:SetDesiredSpeed(self:GetSequenceGroundSpeed(name))

	if (secondmode) then
		local locoHeight = self.loco:GetStepHeight()
		self.loco:SetStepHeight(0)

		self:TimerCreate("StepHeight", duration, 1, function(this)
			this.loco:SetStepHeight(locoHeight)
		end)

		for i = 0, 100 * duration do
			self:TimerCreate("RotateAndMove", i * 0.01, 1, function(this)
				if (!IsValid(this)) then return end

				local _, pos2, angles2 = this:GetSequenceMovement(name, 0, this:GetCycle())
				local rotateAngle = Angle(angles2.p + angles.p, angles2.y + angles.y, angles2.r + angles.r)
				pos2:Rotate(rotateAngle)

				local position = pos2 + pos

				if (cycle) then
					if (this:GetCycle() < cycle) then
					this:SetPos(position, 1)
					end
				else
				this:SetPos(position, 1)
				end

				this:SetAngles(angles2 + angles)
			end)
		end

		coroutine.wait(duration)
	else
		while (CurTime() < time) do
			local _, pos2, angles2 = self:GetSequenceMovement(name, 0, self:GetCycle())
			local rotateAngle = Angle(angles2.p + angles.p, angles2.y + angles.y, angles2.r + angles.r)
			pos2:Rotate(rotateAngle)

			local position = pos2 + pos
			if (cycle) then
				if (self:GetCycle() < cycle) then
					self.loco:Approach(position, 1)
				end
			else
				self.loco:Approach(position, 1)
			end

			self:SetAngles(angles2 + angles)
			coroutine.yield()
		end
	end
end
