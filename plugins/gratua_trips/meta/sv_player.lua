local PLAYER = FindMetaTable("Player")

function PLAYER:StartTrip(id, duration)
	local def = ix.trip.Get(id)

	if (!def) then
		ErrorNoHalt("[trips] StartTrip called with unknown trip '"..tostring(id).."'\n")
		return false
	end

	self.ixTrips = self.ixTrips or {}

	if (self.ixTrips[id]) then
		self:StopTrip(id)
	end

	if (duration == nil) then
		duration = def.duration
	end

	local bTimed = isnumber(duration) and duration > 0
	local info = {
		id = id,
		startTime = CurTime(),
		endTime = bTimed and (CurTime() + duration) or false,
		data = {}
	}

	self.ixTrips[id] = info

	ix.log.Add(self, "tripStarted", id)

	def:OnStart(self, info)

	if (def.thinkRate and def.thinkRate > 0) then
		timer.Create(ix.trip.TimerID(self, id), def.thinkRate, 0, function()
			if (!IsValid(self) or !self.ixTrips or !self.ixTrips[id]) then
				timer.Remove(ix.trip.TimerID(self, id))
				return
			end

			def:OnThink(self, self.ixTrips[id])
		end)
	end

	if (bTimed) then
		timer.Create(ix.trip.EndTimerID(self, id), duration, 1, function()
			if (IsValid(self)) then
				self:StopTrip(id)
			end
		end)
	end

	netstream.Start(self, "ixTripStart", id, bTimed and duration or 0)

	return true
end

function PLAYER:StopTrip(id)
	if (!self.ixTrips or !self.ixTrips[id]) then return false end

	local info = self.ixTrips[id]
	self.ixTrips[id] = nil

	timer.Remove(ix.trip.TimerID(self, id))
	timer.Remove(ix.trip.EndTimerID(self, id))

	local def = ix.trip.Get(id)

	if (def) then
		def:OnEnd(self, info)
	end

	ix.log.Add(self, "tripEnded", id)

	if (IsValid(self)) then
		netstream.Start(self, "ixTripStop", id)
	end

	if (table.IsEmpty(self.ixTrips)) then
		self.ixTrips = nil
	end

	return true
end

function PLAYER:StopAllTrips()
	if (!self.ixTrips) then return end

	for id in pairs(table.Copy(self.ixTrips)) do
		self:StopTrip(id)
	end
end
