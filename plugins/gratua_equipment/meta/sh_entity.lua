local ENTITY = FindMetaTable("Entity")

local IMPACT_INTERVAL = 0.12

function ENTITY:GetShield()
	return ix.shield.Get(self)
end

function ENTITY:GetMaxShield()
	return ix.shield.GetMax(self)
end

function ENTITY:GetShieldFraction()
	return ix.shield.GetFraction(self)
end

function ENTITY:HasShield()
	return ix.shield.Has(self)
end

function ENTITY:IsShieldBroken()
	return ix.shield.IsBroken(self)
end

function ENTITY:SetShield(amount)
	if (!SERVER) then return end

	local maximum = self:GetMaxShield()
	local clamped = math.Clamp(math.Round(amount, 2), 0, maximum)

	if (clamped == self:GetShield()) then return end

	self:SetNWFloat(ix.shield.VAR, clamped)

	if (maximum > 0) then
		ix.shield.Track(self)
	end
end

function ENTITY:SetMaxShield(amount)
	if (!SERVER) then return end

	if (isnumber(amount)) then
		self:SetNWFloat(ix.shield.VAR_MAX, math.max(0, amount))
	else
		self:SetNWFloat(ix.shield.VAR_MAX, -1)
	end

	local maximum = self:GetMaxShield()

	if (maximum <= 0) then
		self:SetNWFloat(ix.shield.VAR, 0)
		ix.shield.Untrack(self)

		return
	end

	self:SetShield(math.min(self:GetShield(), maximum))
	ix.shield.Track(self)
end

function ENTITY:AddShield(amount, bSilent)
	if (!SERVER or amount == nil or amount <= 0) then return 0 end

	local before = self:GetShield()

	self:SetShield(before + amount)

	local gained = self:GetShield() - before

	if (gained > 0 and !bSilent) then
		ix.shield.EmitCycle(self, false)
	end

	return gained
end

function ENTITY:RestoreShield(bSilent)
	if (!SERVER) then return 0 end

	return self:AddShield(self:GetMaxShield() - self:GetShield(), bSilent)
end

function ENTITY:BreakShield()
	if (!SERVER or self:GetShield() <= 0) then return end

	self:SetShield(0)
	ix.shield.EmitCycle(self, true)
end

function ENTITY:DelayShieldRegen(delay)
	if (!SERVER) then return end

	self.ixShieldRegenAt = CurTime() + (delay or ix.shield.GetRegenDelay())
end

function ENTITY:CanShieldRegen()
	return (self.ixShieldRegenAt or 0) <= CurTime()
end

function ENTITY:TakeShieldDamage(dmginfo)
	if (!SERVER) then return dmginfo:GetDamage(), false end

	local current = self:GetShield()

	if (current <= 0 or !ix.shield.CanBlock(dmginfo)) then
		return dmginfo:GetDamage(), false
	end

	local incoming = dmginfo:GetDamage()
	local mul = ix.shield.DamageMul(self, dmginfo)
	local absorbed, remaining

	if (mul == 1) then
		absorbed = math.min(current, incoming)
		remaining = incoming - absorbed
	else
		absorbed, remaining = ix.gcammo.SoakLayer(current, incoming, mul)
	end

	self:SetShield(current - absorbed)
	self:DelayShieldRegen()

	local bBroke = self:GetShield() <= 0

	if (bBroke) then
		ix.shield.EmitCycle(self, true)
	elseif ((self.ixShieldImpactAt or 0) <= CurTime()) then
		self.ixShieldImpactAt = CurTime() + IMPACT_INTERVAL
		ix.shield.EmitImpact(self, dmginfo:GetDamagePosition())
	end

	return remaining, bBroke, absorbed
end
