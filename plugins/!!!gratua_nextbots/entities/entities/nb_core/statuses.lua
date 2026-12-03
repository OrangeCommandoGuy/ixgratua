ENT.stunStatusOrder = {"stun", "electricity"}
ENT.stunStatuses = {stun = "knockdown", electricity = "shock"}
ENT.electricStunStacks = 2
ENT.stunPlaybackRate = 1
ENT.stunSequenceEnd = 0.98

ENT.shockSequences = {
	stand = "mgs4_shocked",
	crouch = "mgs4_shocked_crouched"
}

ENT.knockdownSequences = {
	front = "mgs4_knockback_big_front",
	back = "mgs4_knockback_big_back",
	loopFront = "mgs4_knocked_out_loop_faceup",
	loopBack = "mgs4_knocked_out_loop_facedown",
	recoverFront = "mgs4_stun_recover_faceup",
	recoverBack = "mgs4_stun_recover_facedown"
}

ENT.gestureLayerMax = 7

function ENT:IsStunned()
	return self.nbStunned != nil
end

function ENT:WantedStun()
	local applied = self.ixAppliedStatusEffects
	if (!applied) then return end

	for i = 1, #self.stunStatusOrder do
		local id = self.stunStatusOrder[i]
		local status = applied[id]

		if (status) then
			local kind = self.stunStatuses[id]

			if (kind == "shock") then
				if ((status.currentStack or 1) >= self.electricStunStacks) then return kind, status end
			elseif (kind) then
				return kind, status
			end
		end
	end
end

function ENT:StunSequence(name)
	local id = name and self:LookupSequence(name) or -1
	if (!id or id <= 0) then return end

	self:ResetSequence(id)
	self:SetCycle(0)
	self:SetPlaybackRate(self.stunPlaybackRate)
	self.nbStunSequence = id

	return id
end

function ENT:StunSequenceDone()
	return !self.nbStunSequence or self:GetCycle() >= self.stunSequenceEnd
end

function ENT:OnStunned(kind, status) end
function ENT:OnStunEnded(kind) end

function ENT:ClearGestures()
	if (self.RemoveAllGestures) then
		self:RemoveAllGestures()
	end

	for i = 0, self.gestureLayerMax do
		self:SetLayerWeight(i, 0)
	end
end

function ENT:BeginStun(kind, status)
	self:ClearGestures()

	self.nbStunned = kind
	self.nbStunStatus = status
	self.nbStunSequence = nil
	self.loco:SetDesiredSpeed(0)
	self.loco:SetVelocity(vector_origin)

	if (self.SetLaserTarget) then
		self:SetLaserTarget(nil)
	end

	if (kind == "shock") then
		local crouching = self.playingLoco == "crouch" or self.playingLoco == "crouchWalk"

		self.nbStunPhase = "loop"
		self:StunSequence(crouching and self.shockSequences.crouch or self.shockSequences.stand)
	else
		local inflictor = status and status.inflictor
		local fromFront = true

		if (IsValid(inflictor)) then
			local toInflictor = inflictor:GetPos() - self:GetPos()
			toInflictor.z = 0
			fromFront = toInflictor:Dot(self:GetForward()) >= 0
		end

		self.nbStunFront = fromFront
		self.nbStunPhase = "hit"
		self:StunSequence(fromFront and self.knockdownSequences.front or self.knockdownSequences.back)
	end

	self:OnStunned(kind, status)
end

ENT.stunRepositionBone = "ValveBiped.Bip01_Pelvis"
ENT.stunRepositionMaxStep = 160
ENT.stunRepositionDrop = 72
ENT.stunRepositionNoInterp = 0.15

function ENT:StunBodyPos()
	local bone = self.stunRepositionBone and self:LookupBone(self.stunRepositionBone)
	local pos = bone and bone >= 0 and self:GetBonePosition(bone)

	if (pos) then
		return Vector(pos.x, pos.y, self:GetPos().z)
	end

	local ok, delta = self:GetSequenceMovement(self:GetSequence(), 0, 1)
	if (ok and delta) then return self:LocalToWorld(delta) end
end

function ENT:StunReposition()
	local want = self:StunBodyPos()
	if (!want) then return false end

	local origin = self:GetPos()
	local step = want - origin
	step.z = 0

	local length = step:Length()
	if (length < 2) then return false end

	if (length > self.stunRepositionMaxStep) then
		step = step * (self.stunRepositionMaxStep / length)
	end

	local mins, maxs = self:GetCollisionBounds()
	local lift = Vector(0, 0, 4)
	local sweep = util.TraceHull({
		start = origin + lift,
		endpos = origin + step + lift,
		mins = mins,
		maxs = maxs,
		filter = self,
		mask = MASK_NPCSOLID_BRUSHONLY
	})
	if (sweep.StartSolid) then return false end

	local target = sweep.HitPos - lift
	local ground = util.TraceHull({
		start = target + Vector(0, 0, 16),
		endpos = target - Vector(0, 0, self.stunRepositionDrop),
		mins = mins,
		maxs = maxs,
		filter = self,
		mask = MASK_NPCSOLID_BRUSHONLY
	})
	if (ground.StartSolid) then return false end

	if (ground.Hit) then
		target = ground.HitPos
	end

	if (!util.IsInWorld(target)) then return false end
	if (util.TraceHull({
		start = target,
		endpos = target,
		mins = mins,
		maxs = maxs,
		filter = self,
		mask = MASK_NPCSOLID_BRUSHONLY
	}).StartSolid) then return false end

	self:SetPos(target)
	self:AddEffects(EF_NOINTERP)
	self:TimerCreate("nbStunInterp", self.stunRepositionNoInterp, 1, function(this)
		this:RemoveEffects(EF_NOINTERP)
	end)
	self.lastGroundPos = target

	return true
end

function ENT:StunThink()
	local phase = self.nbStunPhase
	local seqs = self.knockdownSequences

	if (phase == "loop") then
		if (self.nbStunSequence and self:GetCycle() >= self.stunSequenceEnd) then
			self:ResetSequence(self.nbStunSequence)
			self:SetCycle(0)
		end
	elseif (phase == "hit") then
		if (self:StunSequenceDone()) then
			self:StunReposition()
			self.nbStunPhase = "loop"
			self:StunSequence(self.nbStunFront and seqs.loopFront or seqs.loopBack)
		end
	elseif (phase == "recover") then
		if (self:StunSequenceDone()) then
			self:StunReposition()
			self:EndStun()
		end
	end
end

function ENT:ReleaseStun()
	if (self.nbStunned == "knockdown" and self.nbStunPhase != "recover") then
		local seqs = self.knockdownSequences

		self.nbStunPhase = "recover"

		if (self:StunSequence(self.nbStunFront and seqs.recoverFront or seqs.recoverBack)) then return end
	end

	self:EndStun()
end

function ENT:EndStun()
	local kind = self.nbStunned

	self.nbStunned, self.nbStunPhase, self.nbStunStatus, self.nbStunSequence = nil, nil, nil, nil

	local intent = self.currentLocoActivity or "idle"
	local pose = self:PoseForSpeed(intent, 0, nil)
	local set = self:GetLocoSet()

	self.playingLoco = pose
	self:StartActivity(set[pose][self:GetStatement()])
	self:SetLocoActivity(intent)
	self:OnStunEnded(kind)
end

function ENT:StatusStunCheck()
	local want, status = self:WantedStun()

	if (self.nbStunned) then
		if (self.nbStunPhase == "recover") then
			self:StunThink()
		elseif (!want) then
			self:ReleaseStun()
		elseif (want != self.nbStunned) then
			if (want == "knockdown") then
				self:BeginStun(want, status)
			else
				self:ReleaseStun()
			end
		else
			self.nbStunStatus = status
			self:StunThink()
		end

		return
	end

	if (want) then
		self:BeginStun(want, status)
	end
end
