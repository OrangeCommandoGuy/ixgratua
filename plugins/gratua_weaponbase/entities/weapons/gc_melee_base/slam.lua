ix.melee = ix.melee or {}

function SWEP:CanSlam(move)
	local owner = self:GetOwner()
	if (!IsValid(owner) or owner:IsOnGround()) then return false end

	local minHeight = move.slamMinHeight or 0
	if (minHeight <= 0) then return true end

	local tr = util.QuickTrace(owner:GetPos(), Vector(0, 0, -(minHeight + 1)), owner)

	return !tr.Hit
end

function SWEP:StartSlam(move)
	local owner = self:GetOwner()

	self.attack = {
		move = move,
		phase = "slam",
		slamTimeout = CurTime() + (move.slamTimeout or 2.5),
		hitSet = {}
	}

	if (IsValid(owner)) then
		owner.ixMeleeSlam = true
		owner.ixMeleeSlamSpeed = move.slamSpeed or 1400
		owner.ixMeleeSlamGrace = CurTime() + (move.slamTimeout or 2.5) + 1
	end

	self:PlayAttackAnim(move)
	self:DoSwingFX(move)

	self:PlayMoveSound(move.prewindupSound or move.sound or self.swingSounds)
end

function SWEP:AdvanceSlam()
	local a = self.attack
	if (!a) then return end

	local owner = self:GetOwner()
	if ((IsValid(owner) and owner:IsOnGround()) or CurTime() >= a.slamTimeout) then
		self:DoSlamImpact(a.move)

		if (IsValid(owner)) then
			owner.ixMeleeSlam = nil
		end

		a.phase = "recovery"
		a.recoveryEnd = CurTime() + a.move.recovery
		self:PlayMoveSound(a.move.recoverySound)
	end
end

function SWEP:DoSlamImpact(move)
	if (!SERVER) then return end

	local owner = self:GetOwner()
	if (!IsValid(owner) or !ix.projectile or !ix.projectile.AOE) then return end

	local feet = owner:GetPos()
	local tr = util.TraceLine({
		start = owner:WorldSpaceCenter(),
		endpos = feet - Vector(0, 0, 96),
		filter = owner,
		mask = MASK_SOLID_BRUSHONLY
	})
	local pos = tr.Hit and tr.HitPos or feet

	owner:EmitSound("physics/body/body_medium_impact_hard"..math.random(1, 6)..".wav", 85, 75)

	ix.projectile.AOE(owner, pos, {
		telegraph = move.slamTelegraph or 0.45,
		radius = move.slamRadius or 180,
		damage = move.slamDamage or 45,
		damageType = DMG_CLUB,
		falloff = true,
		knockback = move.slamKnockback or 350,
		knockbackProps = 6000,
		shake = 8,
		ring = true,
		ringColor = move.trailColor or Color(255, 150, 90),
		weapon = self,
		inflictor = owner
	})

	hook.Run("MeleeSlam", owner, self, pos)
end

function ix.melee.SlamMove(client, mv)
	if (!client.ixMeleeSlam) then return end
	if (client:IsOnGround()) then return end

	local vel = mv:GetVelocity()
	mv:SetVelocity(Vector(vel.x * 0.35, vel.y * 0.35, -(client.ixMeleeSlamSpeed or 1400)))
end
