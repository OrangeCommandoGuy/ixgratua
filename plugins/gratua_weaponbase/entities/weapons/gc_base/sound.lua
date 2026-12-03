SWEP.sound = "weapons/arccw/malorian_arms/shotsound.wav"
SWEP.soundVol = 100
SWEP.soundLevel = 90
SWEP.soundPitch = 100
SWEP.soundPitchMax = 110
SWEP.soundPitchMin = 90
SWEP.soundMagout = "weapons/ak47/ak47_clipout.wav"
SWEP.soundMagin = "weapons/ak47/ak47_clipin.wav"
SWEP.soundBoltpull = "weapons/ak47/ak47_boltpull.wav"
SWEP.soundDraw = "everfall/weapons/handling/reload_gentle/locknload/023d-00000a92.mp3"
SWEP.soundReloadEnd = "everfall/weapons/handling/reload_gentle/locknload/023d-00000871.mp3"
SWEP.soundHolster = nil
SWEP.soundEmpty = "shared/dryfire.wav"

SWEP.drawSoundDebounce = 0.4

function SWEP:PickShotSound(sound, gunIndex)
	if (!istable(sound)) then return sound end

	local count = #sound

	if (count < 1) then return nil end
	if (count == 1) then return sound[1] end

	local roll = util.SharedRandom(self:GetClass().."ShotSound", 1, count + 1, gunIndex or 1)

	return sound[math.Clamp(math.floor(roll), 1, count)]
end

SWEP.soundChannel = CHAN_STATIC

function SWEP:ShotVolume(gun)
	local base = self.soundVol or 100

	if (base > 1) then
		base = base / 100
	end

	return math.Clamp(base * ((gun and gun.volume) or 1), 0, 1)
end

function SWEP:EmitShot(sound, level, pitch, volume, channel)
	if (!sound) then return end

	channel = channel or self.soundChannel or CHAN_STATIC
	volume = volume or 1

	if (istable(sound)) then
		for i = 1, #sound do
			self:EmitShot(sound[i], level, pitch, volume, channel)
		end

		return
	end

	local owner = self:GetOwner()

	if (CLIENT) then
		if (IsFirstTimePredicted() and IsValid(owner) and owner == LocalPlayer()) then
			self:EmitSound(sound, level, pitch, volume, channel)
		end

		return
	end

	if (!IsValid(owner) or !owner:IsPlayer()) then
		self:EmitSound(sound, level, pitch, volume, channel)

		return
	end

	local filter = RecipientFilter()
	filter:AddPAS(self:GetPos())
	filter:RemovePlayer(owner)

	self:EmitSound(sound, level, pitch, volume, channel, 0, 0, filter)
end

function SWEP:PickShotPitch(gun, gunIndex)
	local low, high = gun and gun.pitchMin, gun and gun.pitchMax

	if (!low or !high) then
		if (gun and gun.pitch) then return gun.pitch end

		low, high = self.soundPitchMin, self.soundPitchMax
	end

	if (low and high and high > low) then
		return util.SharedRandom(self:GetClass().."ShotPitch", low, high, (gunIndex or 1) + 64)
	end

	return low or self.soundPitch
end
