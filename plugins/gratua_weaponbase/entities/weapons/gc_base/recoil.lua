SWEP.recoil = 1

SWEP.recoilRise = 0.5
SWEP.recoilSway = 0.5
SWEP.recoilSwayFreq = 0.45
SWEP.recoilJitter = 0.12
SWEP.recoilKick = 0.6
SWEP.recoilReset = 0.3
SWEP.recoilPattern = nil

function SWEP:GetRecoilStep(i)
	local owner = self:GetOwner()
	local scale = IsValid(owner) and owner.GetCharStat and owner:GetCharStat("recoilScale", 1) or 1
	local recoil = self.recoil * self:GetMods().recoilMul * scale
	local pat = self.recoilPattern

	if (pat and pat[1]) then
		local step = pat[math.min(i + 1, #pat)]

		return step[1] * recoil, step[2] * recoil
	end

	local r = recoil
	local pitch = r * self.recoilRise * (0.6 + 0.5 * math.exp(-i * 0.3))
	local yaw = r * self.recoilSway * math.sin(i * self.recoilSwayFreq)

	return pitch, yaw
end

function SWEP:GetRecoilMul()
	return (self:IsAiming() and self.adsRecoilMul or 1) * self:GetStanceRecoilMul()
end

function SWEP:DoRecoil()
	local owner = self:GetOwner()
	if (!IsValid(owner)) then return end

	local mul = self:GetRecoilMul()

	if (owner:IsPlayer()) then
		local k = self.recoil * mul * self.recoilKick
		local seed = self:GetClass()

		owner:SetViewPunchAngles(Angle(-k,
			util.SharedRandom(seed.."PunchYaw", -k, k, 1) * 0.4,
			util.SharedRandom(seed.."PunchRoll", -k, k, 2) * 0.3))
	end

	if (!SERVER) then return end

	local i = self.sprayIndex or 0
	self.sprayIndex = i + 1
	self.lastRecoil = CurTime()

	local pitch, yaw = self:GetRecoilStep(i)
	local jit = self.recoilJitter
	pitch = (pitch + math.Rand(-1, 1) * pitch * jit) * mul
	yaw = (yaw + math.Rand(-1, 1) * (math.abs(yaw) + self.recoil * 0.3) * jit) * mul

	if (!owner:IsPlayer()) then
		owner:SetEyeAngles(owner:EyeAngles() + Angle(-pitch, yaw, 0))
		return
	end

	netstream.Start(owner, "ixGcRecoil", -pitch, yaw)
end
