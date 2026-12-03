local istable = istable
local table = table
local isstring = isstring
local isnumber = isnumber
local print = print
local CurTime = CurTime
local IsValid = IsValid
local Angle = Angle
local coroutine = coroutine
local engine = engine
local pairs = pairs
local FrameTime = FrameTime
local LerpAngle = LerpAngle
local IsEntity = IsEntity
local math = math
local ipairs = ipairs
local type = type
local Lerp = Lerp
local Vector = Vector
local LerpVector = LerpVector
local tostring = tostring
local Msg = Msg
local ErrorNoHalt = ErrorNoHalt
local isvector = isvector
local FindMetaTable = FindMetaTable

ENT.Type       = "anim"
ENT.PrintName  = "Scenic Character"
ENT.Category   = "Gra'tua Cuun: Scenic Test"
ENT.Spawnable  = true
ENT.AutomaticFrameAdvance = true

ENT.baseModel = "models/cuun/female_devuelto.mdl"

function ENT:OnInit()
end

function ENT:Initialize()
	self.ppAnimations = {}
	self.animatedPPs = {}
	self.eyeAnimations = {}
	self.StuffToRunInCoroutine = {}
	self.idleStartTimes = {}
	self.currentPPAnimation = 0
	self.nextPP = 0
	self.nextDefaultPP = 0
	self.nextPPAnimation = 0
	self.currentEyeAnimation = nil
	self.nextEyeAnimTime = 0
	self.nextLookTarget = 0

	self:OnInit()

	self:SetSolid(SOLID_NONE)
	self:SetMoveType(MOVETYPE_NONE)
	self:PhysicsInit(SOLID_NONE)

	self:TimersInit()
	self:GesturesInit()
end

function ENT:InitSpeechPool()
	self.speechBag = self.speechBag or {}
	self.recentSpeeches = self.recentSpeeches or {}
	self.maxRecentSpeeches = self.maxRecentSpeeches or 2
end

function ENT:GetRandomSpeech()
	local speeches = self.speeches or {}
	if (#speeches == 0) then return nil end

	self:InitSpeechPool()

	if (#self.speechBag == 0) then
		self.speechBag = table.Copy(speeches)
		table.Shuffle(self.speechBag)

		if (self.lastSpeech and #self.speechBag > 1 and self.speechBag[#self.speechBag] == self.lastSpeech) then
			self.speechBag[1], self.speechBag[#self.speechBag] = self.speechBag[#self.speechBag], self.speechBag[1]
		end
	end

	local speech = table.remove(self.speechBag)

	table.insert(self.recentSpeeches, speech)

	while (#self.recentSpeeches > self.maxRecentSpeeches) do
		table.remove(self.recentSpeeches, 1)
	end

	self.lastSpeech = speech

	return speech
end

function ENT:PlaySequenceAndPWait(name, speed, pos, cycle)
	name = !istable(name) and name or table.Random(name)
	pos = pos or self:GetPos()
	local angles = self:GetAngles()
	local saved = name

	if (isstring(name)) then
		name = self:LookupSequence(name)
	end
	if ((!name) or name < 0) then
		ErrorNoHalt("[scenic] PlaySequenceAndPWait: sequence '"..tostring(saved).."' not found\n")
		return
	end

	local duration = self:SetSequence(name)
	speed = speed or 1

	self:ResetSequenceInfo()
	self:SetCycle(0)
	self:SetPlaybackRate(speed)
	local time = CurTime() + duration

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
end

ENT.turnFactor = 1.1 * (66.666668156783 / (1 / engine.TickInterval()))
ENT.turnCoroutineFactor = 5 * (66.666668156783 / (1 / engine.TickInterval()))
ENT.turningAround = false
ENT.turnLeftGesture = "gesture_turn_left_"
ENT.turnRightGesture = "gesture_turn_right_"
ENT.turnGesturesAngs = {
	[1] = {
		min = 45,
		max = 90,
		gestureAng = "45"
	},
	[2] = {
		min = 90,
		max = 160,
		gestureAng = "90"
	}
}

function ENT:TimersInit()
	self.timers = {}
	self.pTimers = {}
end

function ENT:TimersThink()
	for k, v in pairs(self.timers) do
		if (self.pTimers[k]) then
			continue
		end

		if (v[2] <= 0) then
			if (v[4](self)) then
				continue
			end

			if (v[3] == 1) then
				self.timers[k] = nil
			elseif (v[3] == 0) then
				self.timers[k][2] = v[1]
			else
				self.timers[k][2] = v[1]
				self.timers[k][3] = v[3] - 1
			end
		else
			self.timers[k][2] = v[2] - FrameTime()
		end
	end
end

function ENT:TimerCreate(id, delay, repetitions, callback)
	self.timers[id] = {delay, delay, repetitions, callback}
end

function ENT:TimerAdjust(id, delay, repetitions, callback)
	local eTimer = self.timers[id]
	self.timers[id] = {
		delay or eTimer[1],
		delay or eTimer[1],
		repetitions or eTimer[2],
		callback or eTimer[3]
	}
end

function ENT:TimerRemove(id)
	self.timers[id] = nil
end

function ENT:TimerExists(id)
	return self.timers[id] != nil
end

function ENT:TimerPause(id)
	self.pTimers[id] = true
end

function ENT:TimerUnPuase(id)
	self.pTimers[id] = nil
end

function ENT:TimerToggle(id)
	if (self.pTimers[id]) then
		self.pTimers[id] = nil
	else
		self.pTimers[id] = true
	end
end

function ENT:TimerTimeLeft(id)
	return self.timers[id][2]
end

function ENT:TimerRepsLeft(id)
	return self.timers[id][3]
end

function ENT:TurnToAngle(gesture, oldAngle, newYaw, bYield)
	if (gesture) then
		self:DoGesture(gesture)
	end

	self.turningAround = true

	local newAngle = Angle(0, newYaw, 0)
	local fraction = 0
	local lerpedAngle

	if (bYield) then
		self:TimerRemove("Turn")
		self:TimerRemove("Look")

		while (fraction < 1) do
			fraction = fraction + FrameTime() * self.turnCoroutineFactor
			lerpedAngle = LerpAngle(fraction, oldAngle, newAngle)

			self:SetAngles(lerpedAngle)

			coroutine.yield()
		end

		self.turningAround = false
	else
		self:TimerRemove("Look")
		self:TimerCreate("Turn", 0, 0, function(this)
			if (fraction >= 1) then
				this:TimerRemove("Turn")
				this.turningAround = false

				return true
			end

			fraction = fraction + FrameTime() * this.turnFactor
			lerpedAngle = LerpAngle(fraction, oldAngle, newAngle)

			this:SetAngles(lerpedAngle)
		end)
	end
end

ENT.ppChangeLimit = 10
function ENT:FacePos(pos, bYield)
	if (IsEntity(pos)) then
		pos = pos:GetPos()
	end

	local newAngle = (pos - self:GetPos()):Angle()
	newAngle.y = math.ceil(newAngle.y)

	local oldAngle = self:GetAngles()
	oldAngle.y = math.ceil(oldAngle.y)

	local difference = math.AngleDifference(oldAngle.y, newAngle.y)
	local differenceA = math.abs(difference)

	if (differenceA > self.ppChangeLimit) then
		local gesture = difference >= 0 and self.turnLeftGesture or self.turnRightGesture

		for _, v in ipairs(self.turnGesturesAngs) do
			if (differenceA > v.min and differenceA < v.max) then
				gesture = gesture..v.gestureAng

				break
			end
		end

		self:TurnToAngle(gesture, oldAngle, newAngle.y, bYield)
	end
end

ENT.gestureBlendIn = 0.15
ENT.gestureBlendOut = 0.25
ENT.gestureWeight = 1
ENT.gestureLayers = {}
ENT.gestureSlots = {}

ENT.randomIdleAnimations = {}
ENT.idleGestureWeight = 0.75
ENT.idleGestureBlendIn = 0.3
ENT.idleGestureBlendOut = 0.45
ENT.idleGestureDelay = {8, 16}

local function Smoothstep(fraction)
	return fraction * fraction * (3 - 2 * fraction)
end

function ENT:GesturesInit()
	self.gestureLayers = {}
	self.gestureSlots = {}
	self.randomIdleAnimations = table.Copy(self.randomIdleAnimations)
	self.nextIdleGesture = CurTime() + math.Rand(self.idleGestureDelay[1], self.idleGestureDelay[2])
	self.gesturesReady = true
end

function ENT:ResolveGestureSequence(sequence)
	if (isnumber(sequence)) then
		return sequence >= 0 and sequence or nil
	end

	if (!isstring(sequence)) then
		return nil
	end

	local sequenceID = self:LookupSequence(sequence)

	if (!sequenceID or sequenceID < 0) then
		return nil
	end

	return sequenceID
end

function ENT:PlayGesture(sequence, options)
	options = options or {}

	if (!self.gesturesReady) then
		self:GesturesInit()
	end

	local sequenceID = self:ResolveGestureSequence(sequence)

	if (!sequenceID) then
		return nil
	end

	local slot = options.slot

	if (slot) then
		self:FadeGesture(self.gestureSlots[slot], options.replaceBlendOut)
	end

	local layer = self:AddGestureSequence(sequenceID, false)

	if (!layer or layer < 0) then
		return nil
	end

	local speed = math.max(options.speed or 1, 0.01)
	local blendIn = math.max(options.blendIn or self.gestureBlendIn, 0)
	local blendOut = math.max(options.blendOut or self.gestureBlendOut, 0)
	local duration = self:SequenceDuration(sequenceID) / speed
	local hold = options.hold

	if (!hold and options.autostop != false) then
		hold = math.max(duration - blendIn - blendOut, 0)
	end

	self:SetLayerPriority(layer, options.priority or 1)
	self:SetLayerCycle(layer, options.cycle or 0)
	self:SetLayerPlaybackRate(layer, speed)
	self:SetLayerLooping(layer, options.loop == true)
	self:SetLayerWeight(layer, 0)

	local envelope = {
		layer = layer,
		slot = slot,
		weight = options.weight or self.gestureWeight,
		blendIn = blendIn,
		blendOut = blendOut,
		hold = hold,
		duration = duration,
		phase = "in",
		phaseStart = CurTime(),
		current = 0,
		onFinish = options.onFinish
	}

	self.gestureLayers[layer] = envelope

	if (slot) then
		self.gestureSlots[slot] = envelope
	end

	return layer, blendIn + (hold or duration) + blendOut
end

function ENT:PlayGestureAndWait(sequence, options)
	local layer, total = self:PlayGesture(sequence, options)

	if (!layer) then
		return nil
	end

	coroutine.wait(total)

	return layer
end

function ENT:DoGesture(sequence, autostop, speed, cycle, weight)
	return self:PlayGesture(sequence, {
		autostop = autostop,
		speed = speed,
		cycle = cycle,
		weight = weight,
		loop = autostop == false
	})
end

function ENT:IsGesturePlaying(slot)
	local envelope = self.gestureSlots[slot]

	return envelope != nil and envelope.phase != "out"
end

function ENT:FadeGesture(envelope, blendOut)
	if (!envelope or envelope.phase == "out") then
		return false
	end

	if (envelope.slot and self.gestureSlots[envelope.slot] == envelope) then
		self.gestureSlots[envelope.slot] = nil
	end

	envelope.fadeFrom = envelope.current
	envelope.blendOut = math.max(blendOut or envelope.blendOut, 0)
	envelope.phase = "out"
	envelope.phaseStart = CurTime()

	return true
end

function ENT:StopGesture(handle, blendOut)
	local envelope = isnumber(handle) and self.gestureLayers[handle] or self.gestureSlots[handle]

	return self:FadeGesture(envelope, blendOut)
end

function ENT:StopAllGestures(blendOut)
	for _, envelope in pairs(self.gestureLayers) do
		self:FadeGesture(envelope, blendOut)
	end
end

function ENT:DropGesture(envelope)
	self.gestureLayers[envelope.layer] = nil

	if (envelope.slot and self.gestureSlots[envelope.slot] == envelope) then
		self.gestureSlots[envelope.slot] = nil
	end
end

function ENT:FinishGesture(envelope)
	self:DropGesture(envelope)

	if (self:IsValidLayer(envelope.layer)) then
		self:SetLayerWeight(envelope.layer, 0)
		self:RemoveLayer(envelope.layer)
	end

	if (envelope.onFinish) then
		envelope.onFinish(self, envelope)
	end
end

function ENT:UpdateGesture(envelope, now)
	local elapsed = now - envelope.phaseStart

	if (envelope.phase == "in") then
		local fraction = envelope.blendIn > 0 and math.Clamp(elapsed / envelope.blendIn, 0, 1) or 1
		envelope.current = envelope.weight * Smoothstep(fraction)

		if (fraction >= 1) then
			envelope.phase = "hold"
			envelope.phaseStart = now
		end
	elseif (envelope.phase == "hold") then
		envelope.current = envelope.weight

		if (envelope.hold and elapsed >= envelope.hold) then
			self:FadeGesture(envelope)
		end
	else
		local fraction = envelope.blendOut > 0 and math.Clamp(elapsed / envelope.blendOut, 0, 1) or 1
		envelope.current = (envelope.fadeFrom or envelope.weight) * (1 - Smoothstep(fraction))

		if (fraction >= 1) then
			self:FinishGesture(envelope)

			return
		end
	end

	self:SetLayerWeight(envelope.layer, envelope.current)
end

function ENT:GestureThink()
	local now = CurTime()

	for layer, envelope in pairs(self.gestureLayers) do
		if (!self:IsValidLayer(layer)) then
			self:DropGesture(envelope)
			continue
		end

		self:UpdateGesture(envelope, now)
	end

	self:IdleGestureThink(now)
end

function ENT:CanPlayIdleGesture()
	return !self.ixCineDriven and !self.turningAround and !self.moveGoal
		and !self:IsGesturePlaying("speech")
end

function ENT:IdleGestureThink(now)
	local animations = self.randomIdleAnimations

	if (#animations == 0 or now < (self.nextIdleGesture or 0)) then
		return
	end

	if (!self:CanPlayIdleGesture()) then
		self.nextIdleGesture = now + 1

		return
	end

	local delay = self.idleGestureDelay
	self.nextIdleGesture = now + math.Rand(delay[1], delay[2])

	local index = math.random(#animations)

	if (!self:PlayGesture(animations[index], {
		slot = "idle",
		weight = self.idleGestureWeight,
		blendIn = self.idleGestureBlendIn,
		blendOut = self.idleGestureBlendOut
	})) then
		table.remove(animations, index)
	end
end

ENT.animatedPPs = {}
ENT.ppAnimations = {}
ENT.currentPPAnimation = 0
function ENT:RegisterPPAnimation(poseParameter, target, easing, time, hold, cooldown, callback)
	if (type(poseParameter) != "table") then
		poseParameter = {poseParameter}
	end

	if (type(target) != "table") then
		local newTarget = {}
		for i = 1, #poseParameter do
			newTarget[i] = target
		end
		target = newTarget
	end

	self.ppAnimations[#self.ppAnimations + 1] = {
		poseParameter = poseParameter,
		target = target,
		easing = easing,
		time = time,
		hold = hold,
		cooldown = cooldown,
		startTime = 0,
		startValue = {},
		callback = callback
	}

	table.insert(self.animatedPPs, poseParameter)
end

function ENT:StartPPAnimation(index)
	local animation = self.ppAnimations[index]
	if (!animation) then
		self.currentPPAnimation = 0
		return
	end

	animation.startTime = CurTime()
	for _, pp in ipairs(animation.poseParameter) do
		animation.startValue[pp] = self:GetPoseParameter(pp)
	end

	self.currentPPAnimation = index
end

function ENT:HandlePPAnimation(animation)
	if (!animation) then
		return false
	end

	local start = animation.startTime
	local duration = animation.time
	local fraction = math.Clamp((CurTime() - start) / duration, 0, 1)
	local easing = animation.easing
	local easingFunc = easing and math.ease[easing] or false
	local fractionProgress = easingFunc and easingFunc(fraction) or fraction

	for i, pp in ipairs(animation.poseParameter) do
		local startVal = animation.startValue[pp] or 0
		local targetVal = animation.target[i]
		local newVal = Lerp(fractionProgress, startVal, targetVal)
		self:SetPoseParameter(pp, newVal)
	end

	if (fraction >= 1) then
		self:EndPPAnimation(animation)
	end
end

ENT.nextPP = 0
ENT.nextDefaultPP = 0
ENT.nextPPAnimation = 0

function ENT:EndPPAnimation(animation)
	if (!animation) then
		return false
	end

	self.nextPP = self.currentPPAnimation + 1
	self.currentPPAnimation = 0

	if (animation.hold) then
		self.nextDefaultPP = CurTime() + animation.hold
	end

	if (animation.cooldown) then
		self.nextPPAnimation = CurTime() + (animation.hold or 0) + animation.cooldown
	end

	if (animation.callback) then
		animation.callback()
	end
end

ENT.idleStartTimes = {}
function ENT:PPThink()
	local animation = self.ppAnimations[self.currentPPAnimation]

	if (CurTime() > self.nextPPAnimation and !animation) then
		local newAnimation = self.ppAnimations[self.nextPP] and self.nextPP or 1
		self:StartPPAnimation(newAnimation)
	end

	animation = self.ppAnimations[self.currentPPAnimation]

	if (!animation) then
		if (self.nextDefaultPP > CurTime()) then
			return
		end

		for _, pose in ipairs(self.animatedPPs) do
			if (type(pose) == "table") then
				for _, p in ipairs(pose) do
					self:SetPoseParameter(p, Lerp(FrameTime(), self:GetPoseParameter(p), 0))
				end
			else
				self:SetPoseParameter(pose, Lerp(FrameTime(), self:GetPoseParameter(pose), 0))
			end
		end

		return
	end

	self.idleStartTimes = {}
	self:HandlePPAnimation(animation)
end

ENT.eyeAnimations = {}
ENT.currentEyeAnimation = nil
ENT.nextEyeAnimTime = 0

function ENT:RegisterEyeAnimation(target, easing, duration, hold, cooldown, callback)
	table.insert(self.eyeAnimations, {
		target = target,
		easing = easing,
		duration = duration,
		hold = hold or 0,
		cooldown = cooldown or 0,
		startTime = 0,
		startValue = nil,
		callback = callback
	})
end

function ENT:StartEyeAnimation(index)
	local animation = self.eyeAnimations[index]
	if (!animation) then
		self.currentEyeAnimation = nil
		return
	end

	animation.startTime = CurTime()
	animation.startValue = self.eyeTarget or (self:EyePos() + self:GetForward() * 128)
	self.currentEyeAnimation = index
end

function ENT:UpdateEyeAnimation(animation)
	if (!animation) then return end

	local progress = math.Clamp((CurTime() - animation.startTime) / math.max(0.01, animation.duration), 0, 1)
	local eased = (animation.easing and math.ease and math.ease[animation.easing]) and math.ease[animation.easing](progress) or progress

	self:SetEyeTarget(LerpVector(eased, animation.startValue, animation.target))

	if (progress >= 1) then
		self:FinishEyeAnimation(animation)
	end
end

function ENT:FinishEyeAnimation(animation)
	for i, a in ipairs(self.eyeAnimations) do
		if (a == animation) then
			table.remove(self.eyeAnimations, i)

			break
		end
	end

	self.currentEyeAnimation = nil
	self.nextEyeAnimTime = CurTime() + (animation.hold or 0) + (animation.cooldown or 0)

	if (animation.callback) then
		animation.callback()
	end
end

function ENT:EyeThink()
	local animation = self.currentEyeAnimation and self.eyeAnimations[self.currentEyeAnimation]

	if (animation) then
		self:UpdateEyeAnimation(animation)
	elseif (#self.eyeAnimations > 0 and CurTime() >= self.nextEyeAnimTime) then
		self:StartEyeAnimation(1)
	end
end

local ENTITY_META = FindMetaTable("Entity")

function ENT:SetEyeTarget(vec)
	self.eyeTarget = vec

	if (ENTITY_META.SetEyeTarget) then
		ENTITY_META.SetEyeTarget(self, vec)
	end
end

ENT.lookAtPlayers = false
ENT.lookRadius = 400
ENT.lookInterval = 0.25
ENT.lookPoseRate = 180
ENT.lookDeadband = 2
ENT.nextLookTarget = 0

ENT.lookPoses = {
	["head_yaw"] = "yaw",
	["head_pitch"] = "pitch"
}

function ENT:GetLookTarget()
	local origin = self:GetPos()
	local radiusSqr = self.lookRadius * self.lookRadius
	local closest, closestDistance

	for _, client in player.Iterator() do
		if (!client:Alive()) then
			continue
		end

		local distance = client:GetPos():DistToSqr(origin)

		if (distance <= radiusSqr and (!closestDistance or distance < closestDistance)) then
			closest = client
			closestDistance = distance
		end
	end

	return closest
end

function ENT:PrecacheLookPoses()
	self.lookPoseRange = {}
	self.lookPoseValue = {}

	for i = 0, self:GetNumPoseParameters() - 1 do
		local name = self:GetPoseParameterName(i)
		local axis = self.lookPoses[name]

		if (axis) then
			local min, max = self:GetPoseParameterRange(i)

			self.lookPoseRange[name] = {min = min, max = max, axis = axis}
			self.lookPoseValue[name] = 0
		end
	end
end

function ENT:GetLookAngles(target)
	if (!IsValid(target)) then
		return 0, 0
	end

	local angles = self:WorldToLocalAngles((target:EyePos() - self:EyePos()):Angle())

	return math.NormalizeAngle(angles.y), math.NormalizeAngle(angles.p)
end

function ENT:LookPoseThink(target)
	if (!self.lookPoseRange) then
		self:PrecacheLookPoses()
	end

	local yaw, pitch = self:GetLookAngles(target)
	local step = self.lookPoseRate * FrameTime()

	for name, pose in pairs(self.lookPoseRange) do
		local desired = math.Clamp(pose.axis == "yaw" and yaw or pitch, pose.min, pose.max)
		local current = self.lookPoseValue[name]

		if (math.abs(desired - current) > self.lookDeadband) then
			current = math.Approach(current, desired, step)
			self.lookPoseValue[name] = current
		end

		self:SetPoseParameter(name, current)
	end
end

function ENT:LookThink()
	if (!self.lookAtPlayers) then
		return
	end

	local now = CurTime()

	if (now >= self.nextLookTarget) then
		self.nextLookTarget = now + self.lookInterval
		self.lookTarget = self:GetLookTarget()
	end

	local target = self.lookTarget

	if (IsValid(target) and !self.currentEyeAnimation) then
		self:SetEyeTarget(target:EyePos())
	end

	self:LookPoseThink(target)
end

ENT.StuffToRunInCoroutine = {}
ENT.runBehaviourTime = 0.1

function ENT:BehaveStart()
	self.BehaveThread = coroutine.create(function() self:RunBehaviour() end)
end

function ENT:AddToCoroutine(func, bReset)
	if (!self.BehaveThread) then
		self:BehaveStart()
	end

	local index = #self.StuffToRunInCoroutine + 1
	self.StuffToRunInCoroutine[index] = func

	if (self.bDebug) then
		print(self:GetCreationID().."NEXTBOT: adding new func to coroutine. Reset is set to: "..tostring(bReset))
	end

	if (bReset) then
		self:ResetBehaviour()
	end

	return index
end

function ENT:RunBehaviour()
	while (true) do
		for i = #self.StuffToRunInCoroutine, 1, -1 do
			self.StuffToRunInCoroutine[i]()
			self.StuffToRunInCoroutine[i] = nil
		end

		coroutine.wait(self.runBehaviourTime)
	end
end

function ENT:ResetBehaviour()
	self.BehaveThread = nil

	self:BehaveStart()
end

function ENT:BehaveUpdate()
	if (!self.BehaveThread) then return end

	if (coroutine.status(self.BehaveThread) == "dead") then
		self.BehaveThread = nil

		if (self.bDebug) then
			Msg(self, " Warning: ENT:RunBehaviour() has finished executing\n")
		end

		return
	end

	local bNoErrors, message = coroutine.resume(self.BehaveThread)

	if (!bNoErrors) then
		self.BehaveThread = nil

		ErrorNoHalt(self, " Error: ", message, "\n")
	end
end

local function LerpBySpeed(startValue, endValue, speed, elapsedTime)
	local distance = startValue:Distance(endValue)
	if (distance == 0) then return endValue end

	local totalTime = distance / speed

	local t = elapsedTime / totalTime

	t = math.Clamp(t, 0, 1)

	return LerpVector(t, startValue, endValue)
end

ENT.moveStartTime = 0
ENT.startPos = false
ENT.speed = 50
ENT.previousPos = nil
ENT.previousTime = 0
ENT.currentVelocity = Vector(0, 0, 0)

function ENT:MoveToPos(pos, speed, animation, bWait, bNoAngChange)
	self.bNoAngChange = bNoAngChange or false
	self.startPos = self:GetPos()
	self.speed = speed or self.speed
	self.previousPos = self.startPos
	self.previousTime = self.moveStartTime

	self.moveStartTime = CurTime()
	if (animation) then
		if (!self.oldAnim) then
			self.oldAnim = self:GetSequence()
		end

		self:ResetSequence(self:LookupSequence(animation))
	end

	self.moveGoal = pos

	if (bWait) then
		while (self.moveGoal) do
			coroutine.yield()
		end
	end
end

function ENT:ResetOldAnimation()
	if (self.oldAnim) then
		self:ResetSequence(self.oldAnim)
		self.oldAnim = nil
	end
end

function ENT:FinishMovement()
	self.moveGoal = false
	self.oldAngle = false
	self.startPos = false
	self.moveStartTime = 0
	self.speed = 50
	self.currentVelocity = Vector(0, 0, 0)
end

function ENT:MoveThink()
	if (self.moveGoal and self.startPos) then
		if (!isvector(self.moveGoal) or !isvector(self.startPos)) then return end

		local currentTime = CurTime()
		local elapsedTime = currentTime - self.moveStartTime

		self.prevPos = self:GetPos()
		local lerpedPos = LerpBySpeed(self.startPos, self.moveGoal, self.speed, elapsedTime)
		self:SetPos(lerpedPos)

		if (!self.bNoAngChange) then
			if (!self.oldAngle) then
				self.oldAngle = self:GetAngles()
			end
			local newAng = LerpAngle(FrameTime() * 5, self.oldAngle, Angle(0, (lerpedPos - self.prevPos):Angle().y, 0))
			self:SetAngles(newAng)
			self.oldAngle = newAng
		end

		local deltaTime = currentTime - self.previousTime
		if (deltaTime > 0) then
			self.currentVelocity = (lerpedPos - self.previousPos) / deltaTime
		else
			self.currentVelocity = Vector(0, 0, 0)
		end

		self.previousPos = lerpedPos
		self.previousTime = currentTime

		self:BodyUpdate()

		if (lerpedPos:DistToSqr(self.moveGoal) <= 1) then
			self:SetPos(self.moveGoal)
			self:FinishMovement()
		end
	end
end

local vectorAngle = FindMetaTable("Vector").Angle
local normalizeAngle = math.NormalizeAngle

ENT.playerAnimations = false
function ENT:BodyUpdate()
	local velocity = self.currentVelocity

	if (!self.playerAnimations) then
		self:SetPoseParameter("move_yaw", normalizeAngle(vectorAngle(velocity)[2] - self:GetAngles()[2]))
	else
		local speed = velocity:Length()

		local moveDir = Vector(0, 0, 0)
		if (speed > 0) then
			moveDir = velocity:GetNormalized()
		end

		local forward = self:GetForward()
		local right = self:GetRight()

		local moveX = forward:Dot(moveDir) * speed
		local moveY = right:Dot(moveDir) * speed

		self:SetPoseParameter("move_x", moveX)
		self:SetPoseParameter("move_y", moveY)
	end

	self:FrameAdvance()
end

function ENT:OnThink()

end

function ENT:Think()
	if (engine.TickCount() % 15 == 0) then
		self:TimersThink()
	end

	if (!self.ixCineDriven) then
		self:EyeThink()
		self:PPThink()
		self:LookThink()
	end

	self:GestureThink()
	self:BehaveUpdate()
	self:MoveThink()
	self:OnThink()
	self:NextThink(CurTime())

	return true
end

if (!CLIENT) then return end

function ENT:Think()
	self:SetNextClientThink(CurTime())

	return true
end

function ENT:GetHeadPos()
	return self:LookupBone("ValveBiped.Bip01_Head1") and self:GetBonePosition(self:LookupBone("ValveBiped.Bip01_Head1")) or self:GetPos()
end
