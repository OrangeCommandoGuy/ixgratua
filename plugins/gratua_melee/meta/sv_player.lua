local client = FindMetaTable("Player")

local oneHanded = {
	["pistol"] = true,
	["melee"] = true,
	["revolver"] = true,
	["slam"] = true,
	["normal"] = true,
	["fist"] = true,
	["knife"] = true,
	["duel"] = true
}

function client:DoMelee()
	if (self.ixNextMelee and self.ixNextMelee > CurTime()) then return end
	if (hook.Run("CanPlayerMelee", self) == false) then return end

	local holdtype = self:GetActiveWeapon():GetHoldType()
	local isOneH = oneHanded[holdtype]
	local anim = isOneH and "melee_1h_left" or "melee_buttstock"

	self:EmitSound("npc/zombie/claw_miss"..math.random(1, 2)..".wav")
	self:PlayGestureAnimation(self:LookupSequence(anim))

	self:ViewPunch(Angle(-10, 10, 0))

	local target = self:GetEyeTrace().Entity

	if (!target or target == Entity(0)) then
		local tr = util.TraceHull({
			start = self:EyePos(),
			endpos = self:EyePos() + (self:GetAimVector() * 128),
			filter = self,
			mins = Vector(-30, -30, -30),
			maxs = Vector(30, 30, 30)
		})

		target = tr.Entity
	end

	local hitPos = self:GetEyeTrace().HitPos

	if (hitPos:DistToSqr(self:EyePos()) <= 10000) then
		EmitSound("physics/body/body_medium_impact_soft"..math.random(1, 7)..".wav", hitPos, game.GetWorld():EntIndex())
	end

	if (target and target != Entity(0) and IsValid(target) and target:GetPos():DistToSqr(self:GetPos()) < 22500) then
		local d = DamageInfo()
		d:SetDamage(25)
		d:SetAttacker(self)
		d:SetInflictor(self)
		d:SetDamageType(DMG_CLUB)

		target:TakeDamageInfo(d)

		local isProp = target:GetClass() == "prop_physics"
		if (isProp) then
			local physObj = target:GetPhysicsObject()

			if (IsValid(physObj)) then
				physObj:ApplyForceCenter((target:GetPos() - self:GetPos()) * 140)
			end
		else
			target:SetVelocity((target:GetPos() - self:GetPos()) * 2)
		end

		target:EmitSound("physics/body/body_medium_impact_hard4.wav")
	end

	self.ixNextMelee = CurTime() + 1
end
