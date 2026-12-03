ENT.Base = "base_nextbot"
ENT.Type = "nextbot"
ENT.Spawnable = false
ENT.Purpose = "Making NextBots"
ENT.AutomaticFrameAdvance = true
ENT.isGratuaNextbot = true
ENT.bHasHUD = true

function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "BehaviourDisabled")
	self:NetworkVar("String", 2, "UnitClass")
end

function ENT:NotifyLocalized(...)
end

function ENT:Name()
	return self:GetNetVar("ixNextbotName") or self.chatNamePrefix or self.PrintName or "Unit"
end

function ENT:Nick()
	return self:Name()
end

function ENT:GetAimVector()
	local enemy = self.GetEnemy and self:GetEnemy()

	if (IsValid(enemy) and self.GetCombatObservation and self.GetHeadPos) then
		local observation = self:GetCombatObservation(enemy)
		if (observation) then
			return ((observation.eyePosition or observation.position) - self:GetHeadPos()):GetNormalized()
		end
	end

	return self:GetForward()
end

function ENT:GetLaserAimPoint(target)
	if (!IsValid(target)) then return end
	if (target.isGratuaNextbot and target.GetHeadPos) then return target:GetHeadPos() end
	if (target.GetShootPos) then return target:GetShootPos() end

	return target:WorldSpaceCenter()
end

function ENT:GetHeadPos()
	local tick = engine.TickCount()
	if (self.headPosTick == tick) then
		return self.headPosCache
	end

	local bone = self:LookupBone("ValveBiped.Bip01_Head1")
	local pos = (bone and self:GetBonePosition(bone)) or self:GetPos()

	self.headPosTick = tick
	self.headPosCache = pos
	return pos
end
