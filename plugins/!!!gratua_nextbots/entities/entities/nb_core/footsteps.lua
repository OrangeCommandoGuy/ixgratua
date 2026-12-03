ENT.footstepSounds = {}

ENT.footstepEvents = {
	[6004] = true,
	[6005] = true
}

ENT.footstepsByEvent = false
ENT.footstepStrideWalk = 52
ENT.footstepStrideRun = 74
ENT.footstepLevelWalk = 62
ENT.footstepLevelRun = 72
ENT.footstepVolume = 0.9
ENT.footstepPitchMin = 92
ENT.footstepPitchMax = 108
ENT.footstepMinSpeed = 25

function ENT:EmitFootstep(level)
	local sounds = self.footstepSounds
	if (#sounds == 0) then return end

	self:EmitSound(
		sounds[math.random(#sounds)],
		level or self.footstepLevelWalk,
		math.random(self.footstepPitchMin, self.footstepPitchMax),
		self.footstepVolume,
		CHAN_BODY
	)
end

ENT.footstepTeleportDelta = 100
ENT.footstepIdleTicks = 12

if (SERVER) then
	function ENT:StrideFootsteps()
		local pos = self:GetPos()
		local last = self.footstepLastPos
		self.footstepLastPos = pos

		if (!last) then return end

		local delta = (pos - last):Length2D()

		if (delta > self.footstepTeleportDelta or !self.loco:IsOnGround()) then
			self.footstepDistance = 0

			return
		end

		if (delta < self.footstepMinSpeed * engine.TickInterval()) then
			self.footstepStill = (self.footstepStill or 0) + 1

			if (self.footstepStill > self.footstepIdleTicks) then
				self.footstepDistance = 0
			end

			return
		end

		self.footstepStill = 0

		local running = self.playingLoco == "run"
		local stride = running and self.footstepStrideRun or self.footstepStrideWalk

		self.footstepDistance = (self.footstepDistance or 0) + delta
		if (self.footstepDistance < stride) then return end

		self.footstepDistance = self.footstepDistance - stride
		self:EmitFootstep(running and self.footstepLevelRun or self.footstepLevelWalk)
	end
end

if (CLIENT) then
	function ENT:Footsteps() end

	function ENT:FireAnimationEvent(pos, ang, event, name)
		if (self.footstepsByEvent and self.footstepEvents[event]) then
			self:EmitFootstep()
		end
	end
end
