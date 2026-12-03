ix.melee = ix.melee or {}
ix.melee.tracked = ix.melee.tracked or {}

local POSTURE_MAX = 100

function SWEP:AddPosture(victim, amount, attacker)
	if (!SERVER or !IsValid(victim)) then return end
	if (!victim:IsPlayer() and !victim:IsNPC() and !victim:IsNextBot()) then return end
	if (victim.ixStaggered) then return end

	local max = victim.ixPostureMax or self.postureMax or POSTURE_MAX
	victim.ixPostureMax = max
	victim.ixPosture = math.min(max, (victim.ixPosture or 0) + amount)
	victim.ixPostureRegenAt = CurTime() + self.postureRegenDelay
	victim.ixPostureRegenRate = self.postureRegenRate
	victim:SetNetVar("ixPostureFrac", victim.ixPosture / max)

	ix.melee.tracked[victim] = true

	if (victim.ixPosture >= max) then
		self:BreakPosture(victim, attacker)
	end
end

function SWEP:BreakPosture(victim, attacker)
	if (!SERVER or !IsValid(victim)) then return end

	if (ix.trait and ix.trait.QueryAny
		and ix.trait.QueryAny(victim, "ResistsPostureBreak", attacker) == true) then
		victim.ixPosture = 0
		victim:SetNetVar("ixPostureFrac", 0)

		return
	end

	victim.ixPosture = 0
	victim.ixPostureMax = nil
	victim.ixStaggered = true
	victim.ixRiposteReady = true
	ix.melee.tracked[victim] = nil

	victim:SetNetVar("ixPostureFrac", 0)
	victim:SetNetVar("ixStaggered", true)

	if (victim.ApplyStatusEffect) then
		victim:ApplyStatusEffect("stun", IsValid(attacker) and attacker or nil)
	end

	victim:EmitSound(self.critSound, 80, 85, 1, CHAN_AUTO)
	self:DoHitFX(victim:WorldSpaceCenter(), vector_up, victim, true)

	hook.Run("MeleePostureBreak", victim, attacker)
end

function SWEP:IsStaggered(victim)
	return IsValid(victim) and victim.ixRiposteReady == true
end

function SWEP:ConsumeStagger(victim)
	if (IsValid(victim)) then
		victim.ixRiposteReady = nil
	end
end

function SWEP:IsBackstab(attacker, victim)
	if (!IsValid(victim) or !IsValid(attacker)) then return false end
	if (!victim:IsPlayer() and !victim:IsNPC() and !victim:IsNextBot()) then return false end

	local ang = victim:IsPlayer() and victim:EyeAngles() or victim:GetAngles()
	ang.p = 0
	ang.r = 0

	local toAtt = attacker:GetPos() - victim:GetPos()
	toAtt.z = 0
	toAtt:Normalize()

	return ang:Forward():Dot(toAtt) < self.backstabDot
end

if (SERVER) then
	function ix.melee.PostureThink()
		if (table.IsEmpty(ix.melee.tracked)) then return end

		local ft = FrameTime()
		for victim in pairs(ix.melee.tracked) do
			if (!IsValid(victim) or victim.ixStaggered) then
				ix.melee.tracked[victim] = nil
				continue
			end

			if ((victim.ixPostureRegenAt or 0) > CurTime()) then continue end

			local max = victim.ixPostureMax or POSTURE_MAX
			victim.ixPosture = math.max(0, (victim.ixPosture or 0) - (victim.ixPostureRegenRate or 40) * ft)

			if (victim.ixPosture <= 0) then
				victim.ixPostureMax = nil
				ix.melee.tracked[victim] = nil
				victim:SetNetVar("ixPostureFrac", 0)
			elseif ((victim.ixPostureNetAt or 0) <= CurTime()) then
				victim.ixPostureNetAt = CurTime() + 0.1
				victim:SetNetVar("ixPostureFrac", victim.ixPosture / max)
			end
		end
	end
end

function ix.melee.StaggerMove(client, mv)
	if (!client.ixStaggered) then return end

	mv:SetMaxClientSpeed(20)
	mv:SetMaxSpeed(20)
	mv:SetForwardSpeed(0)
	mv:SetSideSpeed(0)
end

if (CLIENT) then
	ix.melee.DrawTargetBar = nil
end
