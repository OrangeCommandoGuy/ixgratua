function SWEP:StartAttack(move)
	if (move.slam) then
		return self:StartSlam(move)
	end

	local t = CurTime()
	self.attack = {
		move = move,
		phase = "windup",
		windupEnd = t + move.windup,
		activeEnd = t + move.windup + move.active,
		recoveryEnd = t + move.windup + move.active + move.recovery,
		hitSet = {}
	}

	self.comboExpireTime = self.attack.recoveryEnd + self.comboWindow

	self:PlayAttackAnim(move)
	self:BeginCommit(move)
	self:DoSwingFX(move)

	self:PlayMoveSound(move.prewindupSound or move.sound or self.swingSounds)

	if (SERVER) then
		hook.Run("ixMeleeWindup", self:GetOwner(), move.windup, self)
	end
end

function SWEP:AdvanceAttack()
	local a = self.attack
	if (!a) then return end

	local t = CurTime()

	if (a.phase == "windup") then
		if (t >= a.windupEnd) then
			a.phase = "active"
			self:DoLunge(a.move.activeLunge)
			self:PlayMoveSound(a.move.postwindupSound)
		end
	elseif (a.phase == "active") then
		if (SERVER) then
			self:RunHitTick()

			if (self.attack != a) then return end
		end

		if (t >= a.activeEnd) then
			a.phase = "recovery"
			self:EndCommit()
			self:PlayMoveSound(a.move.recoverySound)
		end
	elseif (a.phase == "slam") then
		self:AdvanceSlam()
	elseif (a.phase == "recovery") then
		if (t >= a.recoveryEnd) then
			self.attack = nil
		end
	end
end

function SWEP:IsAttacking()
	return self.attack != nil
end

function SWEP:HasHyperArmor()
	local a = self.attack

	return a != nil and a.move.heavy and (a.phase == "windup" or a.phase == "active")
end

function SWEP:CancelAttack()
	self.attack = nil
	self:EndCommit()
	self:StopAttackAnim()
end
