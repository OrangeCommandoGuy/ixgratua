ix.nbDrone = ix.nbDrone or {}

ix.nbDrone.thinkInterval = 0.05
ix.nbDrone.regenInterval = 1
ix.nbDrone.followBack = 55
ix.nbDrone.followSide = 46

function ix.nbDrone.Apply(ENT)
	ENT.isNextbotDrone = true
	ENT.droneThink = ix.nbDrone.thinkInterval
	ENT.droneRegen = ix.nbDrone.regenInterval
	ENT.followBack = ix.nbDrone.followBack
	ENT.followSide = ix.nbDrone.followSide

	if (CLIENT) then return end

	function ENT:GetItem()
		return nil
	end

	function ENT:SaveToItem()
	end

	function ENT:CanUseAbility(item, abilityID)
		local ability = self.abilities and self.abilities[abilityID]

		if (!ability) then
			return false, "cmpUnknownAbility"
		end

		if (ability.power and self:GetPower() < ability.power) then
			return false, "cmpNoPower"
		end

		return true
	end

	function ENT:IsHostile(ent)
		local owner = self:GetCompanionOwner()

		if (!self:IsLiving(ent) or !IsValid(owner) or ent == owner) then return false end
		if (owner.IsAlliesWith and owner:IsAlliesWith(ent)) then return false end
		if (ent.IsEnemyOf) then return ent:IsEnemyOf(owner) == true end

		return ent:IsPlayer() or ent:IsNPC() or ent:IsNextBot()
	end

	function ENT:Think()
		local owner = self:GetCompanionOwner()

		if (!IsValid(owner) or owner:Health() <= 0) then
			self:Fold()

			return
		end

		local leash = ix.config.Get("companionLeashRange", 1400)

		if (self:GetPos():DistToSqr(owner:GetPos()) > leash * leash) then
			self:RecallToOwner()
		end

		self.ixOrderPos = self:GetAnchorPos()

		self:TickStrike()
		self:TickOrders()
		self:UpdateFacing()
		self:UpdateStation(self.droneThink)

		if (self.SetSubject) then
			self:SetSubject(self:ResolveSubject())
		end

		self:DriveTo(self:GetDesiredPos(), self.droneThink)

		if (CurTime() >= (self.nextRegen or 0)) then
			self.nextRegen = CurTime() + self.droneRegen

			local power = self:GetPower()

			if (power < self.maxPower) then
				self:SetPower(math.min(self.maxPower, power + self.powerRegen))
			end
		end

		self:NextThink(CurTime() + self.droneThink)

		return true
	end
end
