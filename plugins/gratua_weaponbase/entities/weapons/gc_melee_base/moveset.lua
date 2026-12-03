SWEP.moveDefaults = {
	anim = "",
	damage = 18,
	posture = 12,
	windup = 0.16,
	active = 0.12,
	recovery = 0.30,
	stamina = 16,
	range = 72,
	hullXY = 22,
	hullZ = 20,
	cleaveRadius = 0,
	knockback = 110,
	heavy = false,
	lunge = 80,
	activeLunge = 0,
	trailColor = Color(180, 210, 255),
	sound = nil,

	prewindupSound = nil,
	postwindupSound = nil,
	recoverySound = nil,

	slam = false,
	slamSpeed = 1400,
	slamTelegraph = 0.45,
	slamRadius = 180,
	slamDamage = 45,
	slamKnockback = 350,
	slamTimeout = 2.5,
	slamMinHeight = 128
}

SWEP.lights = {
	{ anim = "b_c4_t1" },
	{ anim = "wos_judge_h_right_t2" },
	{ anim = "b_c1_t3", recovery = 0.4, posture = 16 }
}

SWEP.heavies = {
	{
		anim = "b_c4_t2", damage = 38, posture = 30,
		windup = 0.32, active = 0.14, recovery = 0.5, stamina = 32,
		range = 80, hullXY = 26, hullZ = 24, cleaveRadius = 90,
		knockback = 240, heavy = true, lunge = 150,
		trailColor = Color(255, 150, 90)
	}
}

SWEP.runAttack = nil
SWEP.dodgeAttack = nil
SWEP.airAttack = nil

function SWEP:ResolveMove(raw)
	local move = table.Copy(self.moveDefaults)
	table.Merge(move, raw or {})

	return move
end

function SWEP:SelectMove(bHeavy)
	local owner = self:GetOwner()

	if (self.airAttack) then
		local slam = self:ResolveMove(self.airAttack)

		if (self:CanSlam(slam)) then
			self.comboIndex = 0
			self.heavyIndex = 0

			return slam
		end
	end

	if (!bHeavy and self.runAttack and IsValid(owner)
		and owner:KeyDown(IN_SPEED) and owner:GetVelocity():Length2D() > 200) then
		self.comboIndex = 0

		return self:ResolveMove(self.runAttack)
	end

	if (self.dodgeAttack and IsValid(owner) and isvector(owner.ixDodge)) then
		self.comboIndex = 0

		return self:ResolveMove(self.dodgeAttack)
	end

	local list = bHeavy and self.heavies or self.lights
	if (!list or #list == 0) then return end

	if (CurTime() > (self.comboExpireTime or 0)) then
		self.comboIndex = 0
		self.heavyIndex = 0
	end

	if (bHeavy) then
		self.heavyIndex = (self.heavyIndex or 0) % #list + 1

		return self:ResolveMove(list[self.heavyIndex])
	end

	self.comboIndex = (self.comboIndex or 0) % #list + 1

	return self:ResolveMove(list[self.comboIndex])
end
