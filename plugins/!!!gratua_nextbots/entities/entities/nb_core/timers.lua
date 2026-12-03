local timer = timer
local isfunction = isfunction

function ENT:TimersInit()
	self.timerNS = self.timerNS or ("ixnbt_"..self:GetCreationID().."_")
	self.activeTimers = self.activeTimers or {}

	self.StuffToRunInCoroutine = {}
	self.StuffToRunInBehaveUpdate = {}
end

function ENT:GetTimerRealID(id)
	if (!self.timerNS) then
		self.timerNS = "ixnbt_"..self:GetCreationID().."_"
		self.activeTimers = self.activeTimers or {}
	end

	return self.timerNS..id
end

function ENT:TimerCreate(id, delay, repetitions, callback)
	if (isfunction(repetitions) and callback == nil) then
		callback = repetitions
		repetitions = 1
	end

	local realID = self:GetTimerRealID(id)
	self.activeTimers[id] = true

	timer.Create(realID, delay, repetitions or 0, function()
		if (!IsValid(self)) then
			timer.Remove(realID)
			return
		end

		callback(self)

		if (!timer.Exists(realID)) then
			self.activeTimers[id] = nil
		end
	end)
end

function ENT:TimerAdjust(id, delay, repetitions, callback)
	local realID = self:GetTimerRealID(id)

	if (callback) then
		self:TimerCreate(id, delay, repetitions or 1, callback)
		return
	end

	if (timer.Exists(realID)) then
		timer.Adjust(realID, delay, repetitions or 0)
		timer.Start(realID)
	end
end

function ENT:TimerRemove(id)
	timer.Remove(self:GetTimerRealID(id))

	if (self.activeTimers) then
		self.activeTimers[id] = nil
	end
end

function ENT:TimerExists(id)
	return timer.Exists(self:GetTimerRealID(id))
end

function ENT:TimerPause(id)
	return timer.Pause(self:GetTimerRealID(id))
end

function ENT:TimerUnPause(id)
	return timer.UnPause(self:GetTimerRealID(id))
end

function ENT:TimerToggle(id)
	return timer.Toggle(self:GetTimerRealID(id))
end

function ENT:TimerTimeLeft(id)
	return timer.TimeLeft(self:GetTimerRealID(id))
end

function ENT:TimerRepsLeft(id)
	return timer.RepsLeft(self:GetTimerRealID(id))
end

function ENT:TimersCleanup()
	if (!self.activeTimers) then return end

	for id in pairs(self.activeTimers) do
		timer.Remove(self.timerNS..id)
	end

	self.activeTimers = {}
end
