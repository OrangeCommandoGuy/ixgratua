SWEP.adsSpreadMul = 0.5
SWEP.adsFireRateMul = 0.5
SWEP.adsRecoilMul = 0.5

SWEP.bloomPerShot = 0.4
SWEP.bloomMax = 2.5
SWEP.bloomDecay = 4
SWEP.airSpreadMul = 2.2

SWEP.runStanceMul = 1.5
SWEP.walkStanceMul = 1.25
SWEP.crouchStanceMul = 0.75
SWEP.crouchSwayMul = 0.5

local STILL_SPEED = 12
local RUN_FRACTION = 1.05

function SWEP:GetStance()
	local owner = self:GetOwner()

	if (!IsValid(owner)) then return "still" end
	if (owner.Crouching and owner:Crouching()) then return "crouch" end

	local speed = owner:GetVelocity():Length2D()

	if (speed <= STILL_SPEED) then return "still" end

	local walk = (owner.GetWalkSpeed and owner:GetWalkSpeed()) or 200

	return (speed > walk * RUN_FRACTION) and "run" or "walk"
end

function SWEP:GetStanceMul(stance)
	stance = stance or self:GetStance()

	if (stance == "crouch") then return self.crouchStanceMul end
	if (stance == "run") then return self.runStanceMul end
	if (stance == "walk") then return self.walkStanceMul end

	return 1
end

function SWEP:GetStanceSpreadMul()
	return self:GetStanceMul()
end

function SWEP:GetStanceRecoilMul()
	return self:GetStanceMul()
end

function SWEP:GetStanceSwayMul()
	return (self:GetStance() == "crouch") and self.crouchSwayMul or 1
end

function SWEP:GetSpread()
	local base = self.spread or vector_origin
	if (base.x <= 0 and base.y <= 0) then return base end

	local mul = (1 + (self.bloom or 0)) * self:GetStanceSpreadMul()
	local owner = self:GetOwner()

	if (IsValid(owner) and !owner:IsOnGround()) then
		mul = mul * self.airSpreadMul
	end

	if (self:IsAiming()) then
		mul = mul * self.adsSpreadMul
	end

	if (ix.suppress) then
		mul = mul * ix.suppress.SpreadMul(owner)
	end

	return base * mul * self:GetMods().spreadMul
end

function SWEP:IsAiming()
	local owner = self:GetOwner()

	return IsValid(owner) and owner:KeyDown(IN_ATTACK2)
end

function SWEP:GetShootPos()
	local owner = self:GetOwner()

	if (!IsValid(owner)) then return Vector(), Angle() end

	if (SERVER and owner:IsNPC()) then
		return owner:GetShootPos()
	end

	local pos = owner:EyePos()

	local ang = owner:EyeAngles()

	return pos, ang
end

SWEP.aimRange = 16384

function SWEP:GetAimDir()
	local owner = self:GetOwner()

	if (!IsValid(owner)) then return Vector(1, 0, 0) end
	if (!owner:IsPlayer()) then return owner:GetAimVector() end

	return owner:EyeAngles():Forward()
end

function SWEP:GetAimTrace()
	local owner = self:GetOwner()

	if (!IsValid(owner)) then return nil end
	if (owner:IsPlayer() and owner.GetEyeTraceNoCursor) then return owner:GetEyeTraceNoCursor() end

	local src = self:GetShootPos()

	return util.TraceLine({
		start = src,
		endpos = src + owner:GetAimVector() * self.aimRange,
		filter = owner,
		mask = MASK_SHOT
	})
end

function SWEP:GetMuzzlePos()
	local owner = self:GetOwner()
	if (!IsValid(owner)) then return self:GetPos() end

	local aim = self:GetAimDir()

	if (CLIENT) then
		if ((self.activeGunIndex or 1) > 1) then
			local off = ix.wepModel and ix.wepModel.GetOffhandMuzzle and ix.wepModel.GetOffhandMuzzle(self)

			if (off) then return off end
		else
			local mz = self:GetAttachment(self.muzzleAttachment or 1)

			if (mz and isvector(mz.Pos) and mz.Pos != vector_origin) then
				return mz.Pos
			end
		end
	end

	local base
	local handBone = owner:LookupBone(self:GetGunBone())
	if (handBone) then
		local matrix = owner:GetBoneMatrix(handBone)
		if (matrix) then
			base = matrix:GetTranslation()
		end
	end

	if (!base) then
		local hand = owner.LookupAttachment and owner:LookupAttachment("anim_attachment_RH") or 0
		if (hand > 0) then
			local att = owner:GetAttachment(hand)
			if (att and isvector(att.Pos) and att.Pos != vector_origin) then
				base = att.Pos
			end
		end
	end

	base = !base and owner:GetShootPos() or LerpVector(0.95, owner:GetShootPos(), base)

	local reach = self.MuzzleForward or 96
	local tr = util.TraceLine({
		start = base,
		endpos = base + aim * reach,
		filter = owner,
		mask = MASK_SHOT
	})

	return tr.Hit and (tr.HitPos - aim * 6) or tr.HitPos
end
