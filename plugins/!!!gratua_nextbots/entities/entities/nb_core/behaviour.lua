BEHAVIOUR_TYPE_CUSTOM = 1

ENT.StuffToRunInCoroutine = {}
ENT.StuffToRunInBehaveUpdate = {}
ENT.runBehaviourTime = 0.5
ENT.alertThinkInterval = 0.1
ENT.behaviourType = BEHAVIOUR_TYPE_CUSTOM

ENT.thinkNearDistSqr = 1500 * 1500
ENT.thinkFarDistSqr = 4000 * 4000
ENT.thinkFarInterval = 2

ENT.proficiencyProfiles = {
	[NEXTBOT_PROFICIENCY_LOW] = {
		reactionTime = 0.55,
		aimErrorMul = 2.0,
		tacticScoreJitter = 18,
		guardChance = 0.2,
		parryChance = 0.1
	},
	[NEXTBOT_PROFICIENCY_AVERAGE] = {
		reactionTime = 0.25,
		aimErrorMul = 1.0,
		tacticScoreJitter = 8,
		guardChance = 0.5,
		parryChance = 0.25
	},
	[NEXTBOT_PROFICIENCY_HIGH] = {
		reactionTime = 0.12,
		aimErrorMul = 0.45,
		tacticScoreJitter = 4,
		guardChance = 0.8,
		parryChance = 0.5
	}
}

function ENT:SetProficiency(proficiency)
	self.proficiency = proficiency

	local p = self.proficiencyProfiles[proficiency]
	if (p) then
		self.reactionTime = p.reactionTime
		self.aimErrorMul = p.aimErrorMul
		self.tacticScoreJitter = p.tacticScoreJitter
		self.guardChance = p.guardChance
		self.parryChance = p.parryChance
	end
end

function ENT:BehaveStart()
	self.BehaveThread = coroutine.create(function() self:RunBehaviour() end)
end

ENT.reflexRespectsBusy = false

function ENT:RefreshBusyDeadline()
	local now, deadline = CurTime(), nil

	for owner, expires in pairs(self.nbBusyOwners or {}) do
		if (expires <= now) then
			self.nbBusyOwners[owner] = nil
		else
			deadline = math.max(deadline or 0, expires)
		end
	end

	self.nbBusyUntil = deadline

	return deadline
end

function ENT:BeginBusy(duration, owner)
	owner = owner or "legacy"
	self.nbBusyOwners = self.nbBusyOwners or {}
	self.nbBusyOwners[owner] = math.max(self.nbBusyOwners[owner] or 0, CurTime() + math.max(duration or 0, 0))
	self:RefreshBusyDeadline()
end

function ENT:EndBusy(owner)
	if (self.nbBusyOwners) then
		self.nbBusyOwners[owner or "legacy"] = nil
	end

	self:RefreshBusyDeadline()
end

function ENT:IsBusy()
	return (self:RefreshBusyDeadline() or 0) > CurTime() or self.nbStunned != nil
end

ENT.defaultActionTimeout = 10

local function FinishActionCallback(token, fn, ...)
	local ok, reason = pcall(fn, ...)
	if (!ok) then
		token.cleanupError = tostring(reason)
		ErrorNoHalt("[gratua_nextbots] action cleanup: "..tostring(reason).."\n")
	end
end

function ENT:BeginAction(name, timeout)
	self:CancelAction("replaced")
	self.nbActionSerial = (self.nbActionSerial or 0) + 1

	local token = {
		serial = self.nbActionSerial,
		name = name,
		startedAt = CurTime(),
		deadline = CurTime() + (timeout or self.defaultActionTimeout),
		cleanup = {},
		cleanupOrder = {}
	}

	self.nbAction = token

	return token
end

function ENT:AddActionCleanup(token, key, fn)
	if (!token or key == nil or self.nbAction != token or token.finished or type(fn) != "function") then return false end
	if (token.cleanup[key]) then return false end

	token.cleanup[key] = fn
	token.cleanupOrder[#token.cleanupOrder + 1] = key

	return true
end

function ENT:FinishAction(token, outcome, reason)
	if (!token or self.nbAction != token or token.finished) then return false end

	self.nbAction = nil
	token.finished = true
	token.outcome, token.reason, token.finishedAt = outcome or "unknown", reason, CurTime()
	self:EndBusy(token)

	for i = 1, #token.cleanupOrder do
		FinishActionCallback(token, token.cleanup[token.cleanupOrder[i]], self, token)
	end

	token.cleanup, token.cleanupOrder = nil, nil

	if (self.OnActionFinished) then
		FinishActionCallback(token, self.OnActionFinished, self, token)
	end

	if (ix.nbLab and ix.nbLab.RecordAction) then
		FinishActionCallback(token, ix.nbLab.RecordAction, self, token)
	end

	return true
end

function ENT:CancelAction(reason)
	return self:FinishAction(self.nbAction, "cancelled", reason)
end

function ENT:IsActionCurrent(token)
	if (!token or self.nbAction != token or token.finished) then return false end
	if (CurTime() >= token.deadline) then
		self:FinishAction(token, "timeout", "deadline")
		return false
	end

	return true
end

function ENT:AddToCoroutine(func, bReset)
	local index = #self.StuffToRunInCoroutine + 1
	self.StuffToRunInCoroutine[index] = func

	if (self.bDebug) then
		print(self:GetCreationID().."NEXTBOT: adding new func to coroutine. Reset is set to: "..tostring(bReset))
	end

	if (bReset and !(self.reflexRespectsBusy and self:IsBusy())) then
		self:ResetBehaviour()
	end

	return index
end

function ENT:AddToBehaviourUpdate(func)
	self.StuffToRunInBehaveUpdate[#self.StuffToRunInBehaveUpdate + 1] = func
end

function ENT:CustomBehaviour() end

function ENT:GetThinkInterval()
	if (self.nbLabRunID) then
		return (self:GetStatement() > 1 or (self.GetEnemy and IsValid(self:GetEnemy()))) and self.alertThinkInterval or self.runBehaviourTime
	end

	local origin = self:GetPos()
	local nearestSqr = math.huge

	for _, client in player.Iterator() do
		if (!client:IsPlayer() or client:GetMoveType() == MOVETYPE_NOCLIP) then continue end

		local d = origin:DistToSqr(client:GetPos())
		if (d < nearestSqr) then
			nearestSqr = d
		end
	end

	if (nearestSqr <= self.thinkNearDistSqr) then
		if (self:GetStatement() > 1 or (self.GetEnemy and IsValid(self:GetEnemy()))) then
			return self.alertThinkInterval
		end

		return self.runBehaviourTime
	elseif (nearestSqr >= self.thinkFarDistSqr) then
		return self.thinkFarInterval
	end

	local frac = (nearestSqr - self.thinkNearDistSqr) / (self.thinkFarDistSqr - self.thinkNearDistSqr)
	return Lerp(frac, self.runBehaviourTime, self.thinkFarInterval)
end

function ENT:RunBehaviour()
	while (true) do
		if (next(self.StuffToRunInCoroutine) != nil) then
			local queue = self.StuffToRunInCoroutine
			self.StuffToRunInCoroutine = {}

			for _, fn in pairs(queue) do
				fn()
			end
		end

		if (self.behaviourType == BEHAVIOUR_TYPE_CUSTOM) then
			self:CustomBehaviour()
		end

		coroutine.wait(self:GetThinkInterval())
	end
end

function ENT:ResetBehaviour()
	self:CancelAction("reset")
	if (self.bDebug) then
		print(tostring(self).." reseted it's behaviour coroutine thread. Initiating a new one..")
	end

	self.BehaveThread = nil
	self:OnBehaviourStopped()

	self:BehaveStart()
end

ENT.nbHoldFaceInterval = 0.3
ENT.nbHoldFaceDeadband = 8

function ENT:NbIsHeld()
	return self.nbHoldReasons != nil and next(self.nbHoldReasons) != nil
end

function ENT:NbSetHold(reason, focus)
	if (!isstring(reason)) then return end

	self.nbHoldReasons = self.nbHoldReasons or {}

	if (IsValid(focus)) then
		self.nbHoldFocus = focus
	end

	if (self.nbDeepAsleep and self.ExitDeepSleep) then
		self:ExitDeepSleep()
	end

	if (self:NbIsHeld()) then
		self.nbHoldReasons[reason] = true
		return
	end

	self.nbHoldReasons[reason] = true

	self:AddToCoroutine(function()
		self:SetBehaviourDisabled(true)

		while (self:NbIsHeld()) do
			local focusEnt = self.nbHoldFocus

			if (IsValid(focusEnt) and self.FacePos) then
				local toFocus = focusEnt:GetPos() - self:GetPos()
				local diff = math.abs(math.AngleDifference(self:GetAngles().y, toFocus:Angle().y))

				if (diff > self.nbHoldFaceDeadband) then
					self:FacePos(focusEnt)
				end
			end

			coroutine.wait(self.nbHoldFaceInterval)
		end

		self:SetBehaviourDisabled(false)
	end, true)
end

function ENT:NbClearHold(reason)
	if (!self.nbHoldReasons) then return end

	self.nbHoldReasons[reason] = nil

	if (next(self.nbHoldReasons) == nil) then
		self.nbHoldFocus = nil
	end
end

function ENT:ReleaseHeldSpot()
	if (IsValid(self.heldSpot)) then
		self.heldSpot:Release()
	end

	self.heldSpot = nil
end

function ENT:OnBehaviourStopped()
	self:CancelAction("stopped")

	if (self.CancelReload) then
		self:CancelReload()
	end

	if (self.CancelMelee) then
		self:CancelMelee()
	end

	if (self.CancelCharge) then
		self:CancelCharge()
	end

	self:ReleaseHeldSpot()
end

ENT.shouldDeactivateWhenNoPlayersSpotted = true
ENT.timeBeforeDeactivation = 30

ENT.nextDeactivation = 0
ENT.nextPVSCheck = 0

ENT.allowDeepSleep = false
ENT.deepWakeInterval = 2

function ENT:CanDeactivate()
	if (self.nbLabRunID) then return false end
	if (self:NbIsHeld()) then return false end
	if (self.HasOrder and self:HasOrder()) then return false end
	if (!self.shouldDeactivateWhenNoPlayersSpotted) then return false end
	if (self:GetStatement() != 1) then return false end

	return (self.nextDeactivation or 0) <= CurTime()
end

function ENT:BehavePVSCheck()
	if (self.nextPVSCheck < CurTime()) then
		self.nextPVSCheck = CurTime() + math.random(1, 4)

		if (self:AnyPlayerInPVS()) then
			if (!self.BehaveThread and !self.nbInDialogue) then
				local governor = ix.nextbotGovernor

				if (!(governor and governor.BlockActivation and governor.BlockActivation(self))) then
					if (self.bDebug) then
						print(self:GetCreationID().."NEXTBOT: Players spotted in PVS. Activating BehaveThread.")
					end

					self:BehaveStart()
					self:SetBehaviourDisabled(false)
					self:ResumeCosmeticTimers()
				end
			end

			self.nextDeactivation = CurTime() + self.timeBeforeDeactivation
		elseif (self:CanDeactivate()) then
			if (self.BehaveThread) then
				if (self.bDebug) then
					print(self:GetCreationID().."NEXTBOT: No players spotted, calm and past grace. Deactivating BehaveThread.")
				end

				self.BehaveThread = nil
				self:SetBehaviourDisabled(true)
				self:OnBehaviourStopped()
				self:PauseCosmeticTimers()
			end

			if (self.allowDeepSleep) then
				self:EnterDeepSleep()
			end
		end
	end
end

function ENT:AnyPlayerInPVS()
	if (self.nbLabRunID) then return true end

	for _, client in player.Iterator() do
		if (client:IsPlayer() and client:GetMoveType() != MOVETYPE_NOCLIP and client:TestPVS(self)) then
			return true
		end
	end

	return false
end

function ENT:PauseCosmeticTimers()
	if (!self.bShouldManipulatePP) then return end

	self:TimerPause("FaceEnemy_PP")
	self:TimerPause("FaceClosestTarget_PP")
end

function ENT:ResumeCosmeticTimers()
	if (!self.bShouldManipulatePP) then return end

	self:TimerUnPause("FaceEnemy_PP")
	self:TimerUnPause("FaceClosestTarget_PP")
end

function ENT:EnterDeepSleep()
	if (self.nbLabRunID) then return end
	self:CancelAction("sleep")
	if (self.nbDeepAsleep) then return end
	self.nbDeepAsleep = true

	self.BehaveThread = nil
	self:SetBehaviourDisabled(true)
	self:PauseCosmeticTimers()

	self:AddEFlags(EFL_NO_THINK_FUNCTION)

	self:TimerCreate("nbDeepWake", self.deepWakeInterval * math.Rand(0.85, 1.15), 0, function(this)
		if (this:AnyPlayerInPVS()) then
			this:ExitDeepSleep()
		end
	end)
end

function ENT:ExitDeepSleep()
	if (!self.nbDeepAsleep) then return end
	self.nbDeepAsleep = false

	self:RemoveEFlags(EFL_NO_THINK_FUNCTION)
	self:TimerRemove("nbDeepWake")

	if (self:AnyPlayerInPVS() and !self.BehaveThread and !self.nbInDialogue) then
		self:BehaveStart()
		self:SetBehaviourDisabled(false)
		self:ResumeCosmeticTimers()
		self.nextDeactivation = CurTime() + self.timeBeforeDeactivation
	end
end

ENT.observerLOD = true
ENT.observeCheckInterval = 0.33

ENT.unobservedCombatStride = 2
ENT.unobservedIdleStride = 4

function ENT:ComputeObserved()
	for _, client in player.Iterator() do
		if (client:IsPlayer() and client:TestPVS(self)) then
			return true
		end
	end

	return false
end

function ENT:IsObserved()
	if (self.nbLabRunID) then return true end

	if (CurTime() < (self.nextObserveCheck or 0)) then
		return self.bObserved
	end

	self.nextObserveCheck = CurTime() + self.observeCheckInterval * math.Rand(0.85, 1.15)
	self.bObserved = self:ComputeObserved()

	return self.bObserved
end

function ENT:BehaveUpdate()
	if (self.nbAction) then
		self:IsActionCurrent(self.nbAction)
	end
	if (self.nbLabFrozen or !self.BehaveThread) then return end
	if (self.ixEventSuspended or self.nbStunned) then return end

	if (self.pendingTransition and self.Transition and !self:IsBusy()) then
		local pending = self.pendingTransition
		self.pendingTransition = nil
		self:Transition(pending.state, true, unpack(pending.args, 1, pending.n))

		return
	end

	if (next(self.StuffToRunInBehaveUpdate) != nil) then
		local queue = self.StuffToRunInBehaveUpdate
		self.StuffToRunInBehaveUpdate = {}

		for _, fn in pairs(queue) do
			fn()
		end
	end

	if (coroutine.status(self.BehaveThread) == "dead") then
		self:CancelAction("terminated")
		self.BehaveThread = nil
		self:OnBehaviourStopped()

		if (self.bDebug) then
			Msg(self, " Warning: ENT:RunBehaviour() has finished executing\n")
		end

		return
	end

	local bReflex = self.nbReflexUntil != nil and self.nbReflexUntil > CurTime()
	local bReact = self.nbReactUntil != nil and self.nbReactUntil > CurTime()

	if (!bReflex and !bReact) then
		local governor = ix.nextbotGovernor

		if (governor and governor.ShouldShed and governor.ShouldShed(self)) then
			self.BehaveThread = nil
			self:SetBehaviourDisabled(true)
			self:OnBehaviourStopped()
			self:PauseCosmeticTimers()

			return
		end

		if (self.observerLOD and !self:IsObserved()) then
			self.nbmThinkSkip = (self.nbmThinkSkip or 0) + 1
			local stride = (self.HaveTargets and self:HaveTargets()) and self.unobservedCombatStride or self.unobservedIdleStride

			if (governor and governor.GetStrideScale) then
				stride = stride * governor.GetStrideScale()
			end

			if (stride > 1 and (self.nbmThinkSkip % stride) != 0) then return end
		end

		if (!ix.nextbotManager.CanBehave(self)) then return end
	end

	local thread = self.BehaveThread
	local t = SysTime()
	local bNoErrors, message = coroutine.resume(thread)
	local dt = SysTime() - t

	ix.nextbotManager.ReportBehave(dt)
	ix.nextbotManager.PhaseAdd("behave", dt)

	if (self.BehaveThread == thread and (!bNoErrors or coroutine.status(thread) == "dead")) then
		self:CancelAction(bNoErrors and "terminated" or "resumeError")
		self.BehaveThread = nil
		self:OnBehaviourStopped()
	end

	if (!bNoErrors) then
		ErrorNoHalt(self, " Error: ", message, "\n")
	end
end
