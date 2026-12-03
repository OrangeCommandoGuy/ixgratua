function SWEP:GetMuzzleScale()
	local frac = self.chargeFrac
	if (frac and self.charge) then
		return 1 + frac * 1.4
	end

	return 1
end

SWEP.charge = false

function SWEP:BeginCharge()
	if (self.charging) then return end

	self.charging = true
	self.chargeStart = CurTime()

	self:SetChargeStart(CurTime())
	self:SetCharging(true)

	self:SetNextPrimaryFire(CurTime() + 999)
end

function SWEP:ReleaseCharge()
	if (!self.charging) then return end
	self.charging = false
	self:SetCharging(false)

	local held = CurTime() - (self.chargeStart or CurTime())
	local frac = math.Clamp(held / (self.charge.time or 1), self.charge.minFrac or 0.2, 1)
	local burst = math.max(1, self.charge.burst or 1)
	local interval = self.charge.burstInterval or self.burstInterval or 0.06

	self.chargeFrac = frac
	self:FireShot()
	self.chargeFrac = nil

	for i = 1, burst - 1 do
		timer.Simple(i * interval, function()
			if (!IsValid(self) or !IsValid(self:GetOwner()) or self:Clip1() <= 0) then return end

			self.chargeFrac = frac
			self:FireShot()
			self.chargeFrac = nil
		end)
	end

	local tail = self:CalculateNextAttack()

	if (burst > 1) then
		tail = (burst - 1) * interval + (self.charge.burstCooldown or self.burstCooldown or 0.15)
	end

	self:SetNextPrimaryFire(CurTime() + tail + (self.charge.cooldown or 0))
end

function SWEP:ArmChargePress()
	if (self.chargePending or self.charging) then return end

	self.chargePending = CurTime()
	self:SetNextPrimaryFire(CurTime() + 999)
end
