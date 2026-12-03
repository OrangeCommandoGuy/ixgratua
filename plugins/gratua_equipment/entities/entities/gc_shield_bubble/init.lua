AddCSLuaFile("cl_init.lua")
AddCSLuaFile("shared.lua")

include("shared.lua")

ix.shield = ix.shield or {}
ix.shield.bubbles = ix.shield.bubbles or {}

local IMPACT_INTERVAL = 0.12

local SWEEP_INTERVAL = 0.05

function ENT:Initialize()
	self:SetModel(self.Model)
	self:DrawShadow(false)

	self:SetSolid(SOLID_VPHYSICS)
	self:SetMoveType(MOVETYPE_NONE)
	self:SetCollisionBounds(self.emitterMins, self.emitterMaxs)
	self:PhysicsInitBox(self.emitterMins, self.emitterMaxs)

	local phys = self:GetPhysicsObject()

	if (IsValid(phys)) then
		phys:EnableMotion(false)
	end

	self:SetMaxHealth(self.emitterHealth)
	self:SetHealth(self.emitterHealth)

	self:SetSaveValue("m_takedamage", 2)

	ix.shield.bubbles[self] = true
	self:NextThink(CurTime() + SWEEP_INTERVAL)
end

function ENT:Setup(owner, radius, pool, lifetime)
	self.fieldOwner = owner

	self:DropToFloor()

	if (self:GetFieldTint() == vector_origin) then
		self:SetFieldColor(Color(120, 200, 255))
	end

	self:SetRadius(radius or self.defaultRadius)
	self:SetMaxPool(pool)
	self:SetPool(pool)
	self:SetLifetime(lifetime)
	self:SetExpiry(CurTime() + lifetime)

	self:EmitSound("ambient/energy/whiteflash.wav", 70, 130, 0.5)
end

function ENT:GetFieldOwner()
	return self.fieldOwner
end

function ENT:Think()
	if (CurTime() >= self:GetExpiry()) then
		self:Collapse()

		return
	end

	self:SweepProjectiles()
	self:SweepTouches()
	self:NextThink(CurTime() + SWEEP_INTERVAL)

	return true
end

function ENT:SweepTouches()
	local centre = self:GetPos()
	local radius = self:GetRadius()

	self.touchSides = self.touchSides or {}
	self.touchAt = self.touchAt or {}

	local seen = {}

	for _, ent in ipairs(ents.FindInSphere(centre, radius + 48)) do
		local body = ent != self and
			(ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot() or
			(ent:GetMoveType() == MOVETYPE_VPHYSICS and ent:GetVelocity():LengthSqr() > 900))

		if (body) then
			local delta = ent:WorldSpaceCenter() - centre
			local side = delta:Length() > radius and 1 or -1

			seen[ent] = true

			local last = self.touchSides[ent]
			self.touchSides[ent] = side

			if (last and last != side and (self.touchAt[ent] or 0) < CurTime()) then
				self.touchAt[ent] = CurTime() + 0.4
				self:EmitTouch(centre + delta:GetNormalized() * radius)
			end
		end
	end

	for ent in pairs(self.touchSides) do
		if (!seen[ent]) then
			self.touchSides[ent] = nil
			self.touchAt[ent] = nil
		end
	end
end

function ENT:EmitTouch(pos)
	local effect = EffectData()
	effect:SetOrigin(pos)
	effect:SetEntity(self)

	util.Effect("gc_shield_bubble_touch", effect)
end

function ENT:Drain(amount)
	local left = self:GetPool() - amount

	self:SetPool(math.max(0, left))

	if (left <= 0) then
		self:Collapse()

		return false
	end

	return true
end

function ENT:EmitImpact(pos)
	if ((self.ixImpactAt or 0) > CurTime()) then
		return
	end

	self.ixImpactAt = CurTime() + IMPACT_INTERVAL

	local effect = EffectData()
	effect:SetOrigin(pos or self:WorldSpaceCenter())
	effect:SetEntity(self)

	util.Effect("gc_shield_bubble_impact", effect)
end

function ENT:SweepProjectiles()
	local centre = self:GetPos()
	local radius = self:GetRadius()

	for _, ent in ipairs(ents.FindInSphere(centre, radius)) do
		if (ent:GetClass() == "gc_projectile" and !ent.ixBubbleStopped) then
			local attacker = ent.attacker

			if (!IsValid(attacker) or !self:Covers(attacker:GetPos())) then
				ent.ixBubbleStopped = true

				local dir = ent:GetPos() - centre

				if (dir:LengthSqr() < 1) then
					dir = Vector(0, 0, 1)
				else
					dir:Normalize()
				end

				self:EmitImpact(centre + dir * radius)
				self:Drain(ent.damage or 25)

				if (IsValid(ent)) then
					ent:Remove()
				end

				if (self.ixCollapsed) then return end
			end
		end
	end
end

function ENT:Collapse()
	if (self.ixCollapsed) then return end

	self.ixCollapsed = true
	ix.shield.bubbles[self] = nil

	local effect = EffectData()
	effect:SetOrigin(self:GetPos())
	effect:SetScale(self:GetRadius())
	effect:SetStart(self:GetFieldTint())
	util.Effect("gc_shield_bubble_break", effect)

	self:EmitSound("ambient/energy/zap9.wav", 78, 90, 0.7)
	self:Remove()
end

function ENT:OnTakeDamage(dmginfo)
	if (self.ixCollapsed) then return end

	local damage = dmginfo:GetDamage()

	if (damage <= 0) then return end

	self:SetHealth(self:Health() - damage)

	self:EmitImpact(dmginfo:GetDamagePosition())

	if (self:Health() <= 0) then
		self:Collapse()
	end
end

function ENT:OnRemove()
	ix.shield.bubbles[self] = nil
end

local function EntryPoint(field, dmginfo, target)
	local centre = field:GetPos()
	local radius = field:GetRadius()
	local hit = dmginfo:GetDamagePosition()

	if (!isvector(hit) or hit == vector_origin) then
		hit = target:WorldSpaceCenter()
	end

	local attacker = dmginfo:GetAttacker()

	if (IsValid(attacker) and attacker != target) then
		local from = attacker:WorldSpaceCenter()
		local delta = hit - from

		if (delta:LengthSqr() > 1) then
			local entry = util.IntersectRayWithSphere(from, delta, centre, radius)

			if (entry and entry > 0) then
				return from + delta * entry
			end
		end
	end

	local dir = hit - centre

	if (dir:LengthSqr() < 1) then
		dir = Vector(0, 0, 1)
	else
		dir:Normalize()
	end

	return centre + dir * radius
end

function ix.shield.BubbleIntercept(attacker, data)
	local src, dir = data.Src, data.Dir

	if (!isvector(src) or !isvector(dir)) then return false end

	dir = dir:GetNormalized()

	local reach = data.Distance or 56756
	local nearest, nearestAt, nearestDist

	for field in pairs(ix.shield.bubbles) do
		if (!IsValid(field)) then
			ix.shield.bubbles[field] = nil
		elseif (!field.ixCollapsed and !field:Covers(src)) then
			local entry = util.IntersectRayWithSphere(src, dir * reach,
				field:GetPos(), field:GetRadius())

			if (entry and entry > 0 and entry <= 1) then
				local dist = entry * reach

				if (!nearestDist or dist < nearestDist) then
					nearest, nearestAt, nearestDist = field, src + dir * dist, dist
				end
			end
		end
	end

	if (!nearest) then return false end

	nearest:EmitImpact(nearestAt)
	nearest:Drain((data.Damage or 0) * (data.Num or 1))

	data.Distance = math.max(1, nearestDist)
	data.Damage = 0
	data.Force = 0

	return true
end

function ix.shield.SoakBubble(target, dmginfo)
	if (!IsValid(target) or dmginfo:GetDamage() <= 0) then return false end

	local origin = target:WorldSpaceCenter()

	for field in pairs(ix.shield.bubbles) do
		if (!IsValid(field)) then
			ix.shield.bubbles[field] = nil
		elseif (!field.ixCollapsed and field:Covers(origin)) then
			local soaked = dmginfo:GetDamage() * 0.6

			dmginfo:SetDamage(dmginfo:GetDamage() - soaked)
			field:EmitImpact(EntryPoint(field, dmginfo, target))
			field:Drain(soaked)

			return dmginfo:GetDamage() <= 0
		end
	end

	return false
end
