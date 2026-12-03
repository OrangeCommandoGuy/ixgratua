ENT.Base = "gc_companion"
ENT.Type = "anim"
ENT.PrintName = "Tech Droid"

ENT.isCompanionSelectable = true

ENT.nameKey = "cmpTech"
ENT.descriptionKey = "cmpTechDesc"

ENT.maxHealth = 130
ENT.maxArmor = 30
ENT.maxPower = 120
ENT.powerRegen = 2

ENT.chassisColor = Color(236, 226, 206)
ENT.glowColor = Color(244, 163, 42)

ENT.autoMode = "tech"
ENT.defendAbility = "shock"

ENT.strikeRange = 700

ENT.routines = {
	tech = {
		{ability = "recharge"}
	}
}

ENT.abilities = {
	recharge = {
		method = "PerformRecharge",
		power = 5,
		range = 240,
		tick = 1,
		amount = 8,
		sustained = true,

		OnStart = function(_, target)
			if (!ix.shield or !ix.shield.SetExternalCharge) then return end

			ix.shield.SetExternalCharge(target, true)
		end,

		OnStop = function(_, target)
			if (ix.shield and ix.shield.SetExternalCharge) then
				ix.shield.SetExternalCharge(target, false)
			end
		end
	},
	bubble = {
		method = "PerformBubble",
		module = "bubbleemitter",
		power = 40,
		range = 320,
		lifetime = 25,
		pool = 250
	},
	barrier = {
		method = "PerformBarrier",
		module = "barrierweave",
		power = 35,
		range = 320,
		lifetime = 30,
		pool = 400
	},
	shock = {
		method = "PerformShock",
		module = "arcprojector",
		power = 25,
		range = 200,
		damage = 22,

		statuses = {
			{id = "stun"},
			{id = "electricity", stacks = 2}
		}
	}
}

if (!SERVER) then return end

function ENT:PerformRecharge(target, ability)
	if (!IsValid(target) or !target.GetMaxShield) then
		return false, "cmpNoSubject"
	end

	local maximum = target:GetMaxShield()

	if (maximum <= 0) then
		return false, "cmpNoShield"
	end

	local current = target:GetShield()

	if (current >= maximum) then
		return false, "cmpShieldFull"
	end

	target:AddShield(ability.amount or 8, true)

	if (target:GetShield() >= maximum and ix.shield and ix.shield.EmitCycle) then
		ix.shield.EmitCycle(target, false)
	end

	self:BeamTo(target, "recharge")

	return true
end

function ENT:ArcSweep(ability)
	local owner = self:GetCompanionOwner()
	local origin = self:WorldSpaceCenter()
	local range = ability.range or 200
	local bHit = false

	for _, ent in ipairs(ents.FindInSphere(origin, range)) do
		if (ent != self and ent != owner and self:IsHostile(ent)) then
			local damage = DamageInfo()
			damage:SetAttacker(IsValid(owner) and owner or self)
			damage:SetInflictor(self)
			damage:SetDamage(ability.damage or 22)
			damage:SetDamageType(DMG_SHOCK)
			damage:SetDamagePosition(ent:WorldSpaceCenter())
			ent:TakeDamageInfo(damage)
			self:ApplyStatuses(ent, ability, owner)

			self:BeamTo(ent, "shock")
			bHit = true
		end
	end

	if (!bHit) then
		return false
	end

	self:EmitSound("ambient/energy/zap7.wav", 80, 100)

	return true
end

function ENT:PerformShock(_, ability)
	if (self:ArcSweep(ability)) then
		return true
	end

	local origin = self:WorldSpaceCenter()
	local owner = self:GetCompanionOwner()
	local best, bestDist

	for _, ent in ipairs(ents.FindInSphere(origin, self.strikeRange or 700)) do
		if (ent != self and ent != owner and self:IsLiving(ent) and self:IsHostile(ent)) then
			local distance = origin:DistToSqr(ent:WorldSpaceCenter())

			if (!bestDist or distance < bestDist) then
				best, bestDist = ent, distance
			end
		end
	end

	if (!IsValid(best)) then
		return false, "cmpNoTargets"
	end

	self:BeginStrike(best, (ability.range or 200) * 0.8, function(droid, target)
		if (!droid:ArcSweep(ability)) then
			droid:Chirp("deny")
		end
	end)

	self:Chirp("ability")

	return true
end

function ENT:PerformBubble(_, ability)
	return self:DeployField("bubble", ability)
end

function ENT:PerformBarrier(_, ability)
	return self:DeployField("barrier", ability)
end
