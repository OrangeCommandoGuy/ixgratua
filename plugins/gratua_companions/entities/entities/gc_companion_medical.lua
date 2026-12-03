ENT.Base = "gc_companion"
ENT.Type = "anim"
ENT.PrintName = "Medical Droid"

ENT.isCompanionSelectable = true

ENT.nameKey = "cmpMedical"
ENT.descriptionKey = "cmpMedicalDesc"

ENT.maxHealth = 110
ENT.maxArmor = 20
ENT.maxPower = 100
ENT.powerRegen = 3

ENT.chassisColor = Color(214, 240, 232)
ENT.glowColor = Color(96, 226, 160)

ENT.autoMode = "medical"

ENT.routines = {
	medical = {
		{ability = "revive", when = function(subject) return subject.downed end},
		{ability = "stabilise", when = function(subject) return subject.bleeding end},
		{ability = "heal"}
	}
}

ENT.abilities = {
	heal = {
		method = "PerformHeal",
		power = 6,
		range = 220,
		tick = 1,
		amount = 6,
		sustained = true
	},
	stabilise = {
		method = "PerformStabilise",
		module = "stabiliser",
		power = 20,
		range = 180
	},
	revive = {
		method = "PerformRevive",
		module = "revivearm",
		power = 45,
		range = 96
	},
	drag = {
		method = "PerformDrag",
		module = "stabiliser",
		power = 8,
		range = 120
	}
}

if (!SERVER) then return end

function ENT:PerformHeal(target, ability)
	if (!self:IsLiving(target)) then
		return false, "cmpNoSubject"
	end

	if (target:Health() >= target:GetMaxHealth()) then
		return false, "cmpSubjectWhole"
	end

	target:SetHealth(math.min(target:GetMaxHealth(), target:Health() + (ability.amount or 6)))
	self:BeamTo(target, "heal")
	self:PulseAura(target, "heal")

	return true
end

function ENT:PerformStabilise(target)
	if (!IsValid(target) or !target:IsPlayer()) then
		return false, "cmpNoSubject"
	end

	local character = target:GetCharacter()

	if (!character or character:GetBleedout() <= 0) then
		return false, "cmpNotBleeding"
	end

	ix.medical.StopBleedout(target)
	self:BeamTo(target, "stabilise")
	self:PulseAura(target, "stabilise", 1.6)

	return true
end

function ENT:PerformRevive(target)
	if (!IsValid(target) or !target:IsPlayer()) then
		return false, "cmpNoSubject"
	end

	if (!ix.companion.IsCarryable(target)) then
		return false, "cmpNotDowned"
	end

	if (!ix.medical.Revive(target, self:GetCompanionOwner()) and IsValid(target.ixRagdoll)) then
		local floor = ix.config.Get("DownReviveHealth", 25)

		target:SetRagdolled(false)

		if (target:Health() < floor) then
			target:SetHealth(math.min(floor, target:GetMaxHealth()))
		end
	end

	self:BeamTo(target, "revive")
	self:PulseAura(target, "revive", 2.2)

	return true
end

function ENT:PerformDrag(target)
	if (!IsValid(target) or !target:IsPlayer()) then
		return false, "cmpNoSubject"
	end

	if (!ix.companion.IsCarryable(target)) then
		return false, "cmpNotDowned"
	end

	self:PulseAura(target, "tow", 1.4)

	return self:StartDrag(target)
end
