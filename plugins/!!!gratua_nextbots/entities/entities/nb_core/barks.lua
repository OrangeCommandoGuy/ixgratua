ENT.barks = {}
ENT.barkChance = 0.6
ENT.barkSoundLevel = 90
ENT.barkFallbackDuration = 2
ENT.barkGapMin = 2
ENT.barkGapMax = 4
ENT.barkQuietRadius = 1500

local barkScratch = {}

function ENT:BarkBusyNearby()
	if (!ix.nextbotManager) then return false end

	local near = ix.nextbotManager.GetBotsInRadius(self:GetPos(), self.barkQuietRadius, 24, barkScratch)
	local now = CurTime()

	for i = 1, #near do
		local other = near[i]
		if (other != self and IsValid(other) and (other.barkSpeakingUntil or 0) > now) then
			return true
		end
	end

	return false
end

function ENT:Bark(event, force)
	local set = self.barks[event]
	if (!set or #set == 0) then return false end

	local now = CurTime()

	if (!force) then
		if ((self.barkSpeakingUntil or 0) > now) then return false end
		if (math.random() > self.barkChance) then return false end
		if (self:BarkBusyNearby()) then return false end
	end

	local snd = set[math.random(#set)]
	self:EmitSound(snd, self.barkSoundLevel, math.random(95, 105), 1, CHAN_VOICE)

	local dur = SoundDuration(snd)
	if (!dur or dur <= 0) then
		dur = self.barkFallbackDuration
	end

	self.barkSpeakingUntil = now + dur + math.Rand(self.barkGapMin, self.barkGapMax)

	return true
end
