AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")

include("shared.lua")

function ENT:Initialize()
	self:SetModel(self.projModel)
	self:PhysicsDestroy()
	self:SetMoveType(MOVETYPE_NONE)
	self:SetSolid(SOLID_NONE)
	self:DrawShadow(false)
	self:SetCollisionBounds(Vector(-2, -2, -2), Vector(2, 2, 2))

	self.hitEnts = {}
	self.spawnTime = CurTime()
	self.lastThink = CurTime()

	self:NextThink(CurTime())
end

local STYLE = {
	bolt = 0,
	orb = 1,
	rocket = 2,
	arc = 3,
	thrown = 4
}

function ENT:Launch(def)
	self.attacker = def.attacker

	self.speed = def.speed or 2000
	self.damage = def.damage or 10
	self.life = def.life or 3
	self.gravity = def.gravity or 0
	self.damageType = def.damageType or DMG_ENERGYBEAM
	self.ammoKind = def.ammoKind
	self.knockback = def.knockback or 0
	self.headMult = def.headMult

	self.bounces = def.bounces or 0
	self.bounceVelMul = def.bounceVelMul or 0.85
	self.ricochets = def.ricochets or 0
	self.ricochetRange = def.ricochetRange or 1400
	self.pierces = def.pierces or 0
	self.chain = def.chain
	self.homing = def.homing and table.Copy(def.homing) or nil
	self.split = def.split
	self.status = def.status
	self.aoe = def.aoe
	self.aoeOnExpire = def.aoeOnExpire
	self.impactParticle = def.impactParticle
	self.impactSound = def.impactSound
	self.onImpact = def.onImpact
	self.weapon = def.weapon
	self.lifesteal = def.lifesteal
	self.proximity = def.proximity
	self.sticky = def.sticky
	self.returning = def.returning and table.Copy(def.returning) or nil
	self.orbital = def.orbital
	self.deployLife = def.deployLife or 30

	local origin = def.origin or self:GetPos()
	local dir = def.dir:GetNormalized()
	self.velocity = dir * self.speed

	local reach = def.spawnForward or 96
	if (reach > 0) then
		local tr = util.TraceLine({
			start = origin,
			endpos = origin + dir * reach,
			filter = IsValid(def.attacker) and def.attacker or nil,
			mask = MASK_SHOT
		})
		origin = tr.Hit and (tr.HitPos - dir * 4) or tr.HitPos
	end

	self.spawnTime = CurTime()
	self.lastThink = CurTime()

	self:SetPos(origin)
	self:SetAngles(self.velocity:Angle())
	self:SetBoltColor(def.color or ix.projectile.DefaultColor)
	self:SetFXStyle(STYLE[def.fxStyle or "bolt"] or 0)
	self:SetBoltScale(def.scale or 1)

	if ((def.fxStyle == "rocket" or def.fxStyle == "thrown") and def.model) then
		self:SetModel(def.model)
		self:DrawShadow(true)
	end

	if (def.trail) then
		local c = def.color or Vector(255, 70, 40)
		util.SpriteTrail(
			self,
			0,
			def.trailColor or Color(c.x, c.y, c.z),
			false,
			def.trailWidth or 14,
			1,
			def.trailLife or 0.55,
			1 / 16,
			def.trailMaterial or "trails/laser.vmt"
		)
	end

	if (self.homing and !IsValid(self.homing.target) and ix.homing) then
		local locked = ix.homing.Held(self.attacker) or ix.homing.Tick(self.attacker, self.homing)

		if (IsValid(locked) and ix.homing.Reachable(origin, self.velocity:GetNormalized(),
			self.speed, locked, self.homing, self.life)) then
			self.homing.target = locked
		end
	end
end

function ENT:PassFilter(e)
	if (e == self or e == self.attacker or self.hitEnts[e]) then return false end
	if (ix.projectile.AreAllies(self.attacker, e)) then return false end

	return true
end

function ENT:Think()
	local now = CurTime()
	local dt = now - (self.lastThink or now)
	self.lastThink = now

	if (self.deployed) then return self:DeployedThink(now) end

	if (self.returning) then
		self:UpdateReturning(now)
	end

	if (self.homing and IsValid(self.homing.target)) then
		local want = (self.homing.target:WorldSpaceCenter() - self:GetPos()):GetNormalized()
		local newDir = LerpVector(math.Clamp((self.homing.turnRate or 4) * dt, 0, 1), self.velocity:GetNormalized(), want)
		self.velocity = newDir:GetNormalized() * self.speed
	end

	if (self.gravity != 0) then
		self.velocity = self.velocity - vector_up * (self.gravity * dt)
	end

	local cur = self:GetPos()
	local nextPos = cur + self.velocity * dt

	if (ix.suppress) then
		ix.suppress.ProjectilePass(self, cur, nextPos, self.attacker)
	end

	local tr = util.TraceLine({
		start = cur,
		endpos = nextPos,
		filter = function(e) return self:PassFilter(e) end,
		mask = MASK_SHOT
	})

	if (tr.Hit) then
		if (!self:OnHit(tr)) then return end
	else
		self:SetPos(nextPos)
		self:SetAngles(self.velocity:Angle())
	end

	if (CurTime() - self.spawnTime > self.life) then
		self:Expire()
		return
	end

	self:NextThink(CurTime())

	return true
end

function ENT:OnHit(tr)
	local hit = tr.Entity

	if (!IsValid(hit) or hit:IsWorld()) then
		if (self.bounces > 0) then
			self.bounces = self.bounces - 1
			self:SetPos(tr.HitPos + tr.HitNormal * 2)
			self.velocity = (self.velocity - 2 * self.velocity:Dot(tr.HitNormal) * tr.HitNormal) * self.bounceVelMul
			self:SetAngles(self.velocity:Angle())
			self:BounceFX(tr.HitPos, tr.HitNormal)

			return true
		end

		if (self.ricochets > 0) then
			local target = ix.projectile.FindTarget(self.attacker, tr.HitPos, self.ricochetRange, self.hitEnts)
			if (IsValid(target)) then
				self.ricochets = self.ricochets - 1
				self:SetPos(tr.HitPos + tr.HitNormal * 2)
				self.velocity = (target:WorldSpaceCenter() - self:GetPos()):GetNormalized() * self.speed
				self:SetAngles(self.velocity:Angle())
				self:BounceFX(tr.HitPos, tr.HitNormal)

				return true
			end
		end

		if (self.returning and !self.returningPhase) then
			self.returningPhase = true
			self.hitEnts = {}
			self:SetPos(tr.HitPos + tr.HitNormal * 2)

			return true
		end

		if (self.sticky or self.proximity) then
			self:Deploy(tr.HitPos + tr.HitNormal * 2, nil)

			return true
		end

		self:Detonate(tr.HitPos, tr.HitNormal)

		return false
	end

	self:DamageTarget(hit, tr.HitPos)
	self.hitEnts[hit] = true

	if (self.chain) then
		self:DoChain(tr.HitPos)
	end

	if (self.returning) then
		self:SetPos(tr.HitPos)

		return true
	end

	if (self.sticky) then
		self:Deploy(tr.HitPos, hit)

		return true
	end

	if (self.pierces > 0) then
		self.pierces = self.pierces - 1
		self:SetPos(tr.HitPos)

		return true
	end

	if (self.ricochets > 0) then
		local target = ix.projectile.FindTarget(self.attacker, tr.HitPos, self.ricochetRange, self.hitEnts)
		if (IsValid(target)) then
			self.ricochets = self.ricochets - 1
			self:SetPos(tr.HitPos)
			self.velocity = (target:WorldSpaceCenter() - self:GetPos()):GetNormalized() * self.speed
			self:SetAngles(self.velocity:Angle())

			return true
		end
	end

	self:Detonate(tr.HitPos, hit:WorldSpaceCenter() and (self:GetPos() - hit:WorldSpaceCenter()):GetNormalized() or vector_up)

	return false
end

function ENT:DamageTarget(ent, pos)
	if (!ix.projectile.CanDamage(ent)) then return end

	local attacker = IsValid(self.attacker) and self.attacker or self
	local dir = self.velocity:GetNormalized()

	local mul = 1
	if (!ent.weakpoints and ix.projectile.ApplyHitGroup and (ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot())) then
		local headMul = (IsValid(self.weapon) and self.weapon.HeadshotMul) or self.headMult
		mul = ix.projectile.ApplyHitGroup(attacker, ent, pos - dir * 24, pos + dir * 56, headMul)
	end

	local dmg = DamageInfo()
	dmg:SetAttacker(attacker)
	dmg:SetInflictor(IsValid(self.attacker) and self.attacker or self)
	dmg:SetDamage(self.damage * mul)
	dmg:SetDamageType(self.damageType)
	dmg:SetDamagePosition(pos)
	dmg:SetDamageForce(dir)
	if (IsValid(self.weapon)) then
		dmg:SetWeapon(self.weapon)
	end

	if (ix.gcammo) then
		ix.gcammo.Mark(ent, self.ammoKind)
	end

	ent:TakeDamageInfo(dmg)

	if (self.lifesteal and self.lifesteal > 0) then
		self:Heal(self.damage * self.lifesteal)
	end

	if (self.knockback > 0 and ent:IsPlayer() and ent:Alive()) then
		local kd = self.velocity:GetNormalized()
		kd.z = 0.2
		kd:Normalize()
		ent:SetVelocity(kd * self.knockback)
	end

	if (self.status and ent.ApplyStatusEffect and math.random() <= (self.status.chance or 1)) then
		ent:ApplyStatusEffect(self.status.id, IsValid(self.attacker) and self.attacker or nil)
	end
end

function ENT:DoChain(fromPos)
	local jumps = self.chain.jumps or 3
	local radius = self.chain.radius or 300
	local falloff = self.chain.falloff or 0.7
	local dmg = self.damage
	local prevPos = fromPos

	for _ = 1, jumps do
		dmg = dmg * falloff

		local target = ix.projectile.FindTarget(self.attacker, prevPos, radius, self.hitEnts)
		if (!IsValid(target)) then break end

		self.hitEnts[target] = true
		self:ChainFX(prevPos, target:WorldSpaceCenter())

		local di = DamageInfo()
		di:SetAttacker(IsValid(self.attacker) and self.attacker or self)
		di:SetInflictor(IsValid(self.attacker) and self.attacker or self)
		di:SetDamage(dmg)
		di:SetDamageType(self.damageType)
		di:SetDamagePosition(target:WorldSpaceCenter())
		di:SetDamageForce((target:WorldSpaceCenter() - prevPos):GetNormalized())
		if (IsValid(self.weapon)) then
			di:SetWeapon(self.weapon)
		end

		if (ix.gcammo) then
			ix.gcammo.Mark(target, self.ammoKind)
		end

		target:TakeDamageInfo(di)

		if (self.chain.status and target.ApplyStatusEffect) then
			target:ApplyStatusEffect(self.chain.status.id, self.attacker)
		end

		prevPos = target:WorldSpaceCenter()
	end
end

function ENT:Detonate(pos, normal)
	if (self.aoe) then
		local a = table.Copy(self.aoe)
		a.inflictor = IsValid(self.attacker) and self.attacker or self
		a.weapon = self.weapon
		a.ammoKind = self.ammoKind
		ix.projectile.AOE(self.attacker, pos, a)
	end

	if (self.orbital) then
		local o = table.Copy(self.orbital)
		o.weapon = self.weapon
		o.ammoKind = self.ammoKind
		ix.projectile.Orbital(self.attacker, pos, o)
	end

	self:ImpactFX(pos, normal)
	self:DoSplit(pos, normal)
	self:Remove()
end

function ENT:Expire()
	if (self.split and self.split.onExpire) then
		self:DoSplit(self:GetPos(), self.velocity:GetNormalized())
	end

	if (self.aoe and self.aoeOnExpire) then
		local a = table.Copy(self.aoe)
		a.inflictor = IsValid(self.attacker) and self.attacker or self
		ix.projectile.AOE(self.attacker, self:GetPos(), a)
	end

	self:Remove()
end

function ENT:DoSplit(pos, normal)
	if (!self.split) then return end

	local count = self.split.count or 4
	local spread = self.split.spreadDeg or 20
	local base = (isvector(normal) and normal != vector_origin) and normal or self.velocity:GetNormalized()

	for _ = 1, count do
		local ang = base:Angle()
		ang:RotateAroundAxis(ang:Right(), math.Rand(-spread, spread))
		ang:RotateAroundAxis(ang:Up(), math.Rand(-spread, spread))

		ix.projectile.Fire(self.attacker, pos + base * 6, ang:Forward(), self.split.type or "blaster")
	end
end

function ENT:Heal(amount)
	local a = self.attacker
	if (!IsValid(a) or !a.Health or a:Health() <= 0) then return end

	a:SetHealth(math.min(a:GetMaxHealth(), a:Health() + amount))
end

function ENT:Deploy(pos, ent)
	self.deployed = true
	self.velocity = vector_origin
	self:SetPos(pos)

	if (ix.nbDangers) then
		ix.nbDangers.Add(self)
	end

	if (self.sticky) then
		self.fuseAt = CurTime() + (self.sticky.fuse or 1.5)

		if (IsValid(ent)) then
			self.stickTo = ent
			self:SetParent(ent)
		end
	end

	if (self.proximity) then
		self.armAt = CurTime() + (self.proximity.armTime or 0.5)
	end

	self:DeployFX(pos)
	self:NextThink(CurTime() + 0.1)
end

function ENT:DeployedThink(now)
	if (self.fuseAt and now >= self.fuseAt) then
		self:Detonate(self:GetPos(), vector_up)

		return
	end

	if (self.proximity and now >= (self.armAt or 0)
		and IsValid(ix.projectile.FindTarget(self.attacker, self:GetPos(), self.proximity.radius or 160))) then
		self:Detonate(self:GetPos(), vector_up)

		return
	end

	if (now - self.spawnTime > self.deployLife) then
		self:Detonate(self:GetPos(), vector_up)

		return
	end

	self:NextThink(now + 0.1)

	return true
end

function ENT:DeployFX(pos)
	local ef = EffectData()
	ef:SetOrigin(pos)
	ef:SetNormal(vector_up)
	ef:SetStart(self:GetBoltColor())
	ef:SetScale(self:GetBoltScale() * 0.5)
	util.Effect("gc_proj_impact", ef)
end

function ENT:UpdateReturning(now)
	if (!self.returningPhase) then
		if (now - self.spawnTime > (self.returning.outTime or (self.life * 0.45))) then
			self.returningPhase = true
			self.hitEnts = {}
			self.homing = {
				target = self.attacker,
				turnRate = self.returning.turnRate or 7,
				radius = math.huge
			}
		end

		return
	end

	if (!IsValid(self.attacker)) then return end

	local center = self.attacker:WorldSpaceCenter()
	local dist = center:Distance(self:GetPos())

	if (self.homing and dist < (self.returning.lockRange or 340)) then
		self.homing.turnRate = math.max(self.homing.turnRate, self.returning.lockTurnRate or 15)
	end

	if (self.returning.damageThrower != false and dist < (self.returning.catchRange or 80)
		and !self.hitEnts[self.attacker]) then
		local los = util.TraceLine({
			start = self:GetPos(),
			endpos = center,
			mask = MASK_SOLID_BRUSHONLY
		})
		if (los.Hit) then return end

		self.hitEnts[self.attacker] = true
		self:DamageTarget(self.attacker, center)
		self:ImpactFX(center, -self.velocity:GetNormalized())
		if (self.chain) then
			self:DoChain(center)
		end
		self.homing = nil
	end
end

function ENT:ImpactFX(pos, normal)
	normal = isvector(normal) and normal or Vector(0, 0, 1)

	if (isfunction(self.onImpact)) then
		self.onImpact(self, {
			HitPos = pos,
			HitNormal = normal,
			StartPos = self:GetPos(),
			Hit = true,
			HitSky = false
		})
	end

	if (self.impactParticle) then
		ParticleEffect(self.impactParticle, pos, normal:Angle())
	end

	local ef = EffectData()
	ef:SetOrigin(pos)
	ef:SetNormal(normal)
	ef:SetStart(self:GetBoltColor())
	ef:SetScale(self:GetBoltScale())
	util.Effect("gc_proj_impact", ef)

	if (self.impactSound) then
		sound.Play(self.impactSound, pos, 70, math.random(95, 105))
	end
end

function ENT:BounceFX(pos, normal)
	local ef = EffectData()
	ef:SetOrigin(pos)
	ef:SetNormal(normal or Vector(0, 0, 1))
	ef:SetStart(self:GetBoltColor())
	ef:SetScale(self:GetBoltScale() * 0.6)
	util.Effect("gc_proj_impact", ef)
end

function ENT:ChainFX(from, to)
	local ef = EffectData()
	ef:SetStart(from)
	ef:SetOrigin(to)
	util.Effect("gc_proj_arc", ef)
end
