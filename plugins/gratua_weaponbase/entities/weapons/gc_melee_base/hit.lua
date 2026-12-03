local function HullFor(move)
	return Vector(-move.hullXY, -move.hullXY, -move.hullZ),
		Vector(move.hullXY, move.hullXY, move.hullZ)
end

function SWEP:RunHitTick()
	local a = self.attack
	if (!a) then return end

	local owner = self:GetOwner()
	if (!IsValid(owner)) then return end

	local move = a.move
	local start = owner:EyePos()
	local dir = owner:GetAimVector()
	local mins, maxs = HullFor(move)

	local tr = util.TraceHull({
		start = start,
		endpos = start + dir * move.range,
		filter = owner,
		mask = MASK_SHOT,
		mins = mins,
		maxs = maxs
	})

	local hit = tr.Entity

	if (IsValid(hit) and !a.hitSet[hit] and ix.projectile.CanDamage(hit)
		and !ix.projectile.AreAllies(owner, hit)) then
		self:ApplyHit(hit, tr.HitPos, false)

		if (self.attack != a) then return end

		if (move.cleaveRadius > 0 and !a.cleaved) then
			a.cleaved = true
			self:CleaveAround(owner, tr.HitPos, move)
		end
	elseif (tr.HitWorld and !a.hitWorld) then
		a.hitWorld = true
		self:DoHitFX(tr.HitPos, tr.HitNormal, nil, false)
	end
end

function SWEP:CleaveAround(owner, pos, move)
	local a = self.attack
	if (!a) then return end

	for _, ent in ipairs(ents.FindInSphere(pos, move.cleaveRadius)) do
		if (a.hitSet[ent]) then continue end
		if (!ix.projectile.CanDamage(ent) or ix.projectile.AreAllies(owner, ent)) then continue end
		if (!ent:IsPlayer() and !ent:IsNPC() and !ent:IsNextBot()) then continue end

		local los = util.TraceLine({
			start = pos,
			endpos = ent:WorldSpaceCenter(),
			filter = {owner, ent},
			mask = MASK_SHOT
		})
		if (los.Hit and los.Fraction < 0.9) then continue end

		self:ApplyHit(ent, ent:WorldSpaceCenter(), true)
	end
end

function SWEP:ApplyHit(target, pos, bCleave)
	local a = self.attack
	if (!a) then return end

	a.hitSet[target] = true

	local owner = self:GetOwner()
	local move = a.move

	local bRiposte = self:IsStaggered(target)
	local bCrit = bRiposte or self:IsBackstab(owner, target)
	local mul = bCrit and self.riposteMul or 1

	if (IsValid(owner) and owner.GetCharStat) then
		mul = mul * owner:GetCharStat("meleeDamage", 1)
	end

	local dmg = DamageInfo()
	dmg:SetAttacker(owner)
	dmg:SetInflictor(self)
	dmg:SetDamage(move.damage * mul)
	dmg:SetDamageType(DMG_CLUB)
	dmg:SetDamagePosition(pos)
	dmg:SetDamageForce(owner:GetAimVector() * move.knockback * 80)

	target.ixGuardResult = nil
	target:TakeDamageInfo(dmg)

	local guard = target.ixGuardResult
	target.ixGuardResult = nil

	if (guard) then
		self:ApplyHitstop(0.12)

		return
	end

	if (bRiposte) then
		self:ConsumeStagger(target)
	else
		self:AddPosture(target, move.posture, owner)
	end

	self:RefundOnHit()

	local normal = (owner:EyePos() - pos):GetNormalized()
	self:DoHitFX(pos, normal, target, bCrit)

	self:ApplyHitstop((move.heavy and 0.09 or 0.05) + (bCrit and 0.04 or 0))

	hook.Run("MeleeHit", owner, self, target, bCrit)
end
