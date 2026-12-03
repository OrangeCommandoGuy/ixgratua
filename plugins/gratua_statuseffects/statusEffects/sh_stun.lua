STATUS.name = "sfxStun"
STATUS.icon = "gratua/statuseffects/Blast_w.png"
STATUS.maxStacks = 1
STATUS.defaultDuration = 3
STATUS.coroutineResumeStep = 0.05

STATUS.gestureSlot = GESTURE_SLOT_FLINCH
STATUS.gestureFade = 0.35

STATUS.knockbackSequences = {
	hitFront = "mgs4_knockback_big_front",
	hitBack = "mgs4_knockback_big_back",
	loopFront = "mgs4_knocked_out_loop_faceup",
	loopBack = "mgs4_knocked_out_loop_facedown",
	recoverFront = "mgs4_stun_recover_faceup",
	recoverBack = "mgs4_stun_recover_facedown"
}

function STATUS:StunFacesInflictor()
	local inflictor = self.inflictor
	if (!IsValid(inflictor)) then return true end

	local angles = self.victim:EyeAngles()
	angles.p = 0
	angles.r = 0

	local toInflictor = inflictor:GetPos() - self.victim:GetPos()
	toInflictor.z = 0

	return toInflictor:Dot(angles:Forward()) >= 0
end

function STATUS:StunSequence(phase)
	local name = self.knockbackSequences[phase..(self.stunFront and "Front" or "Back")]
	local sequence = name and self.victim:LookupSequence(name) or -1

	if (sequence <= 0) then return end

	return name, self.victim:SequenceDuration(sequence)
end

function STATUS:StunPhase(phase)
	local name, duration = self:StunSequence(phase)

	self.stunPhase = phase
	self.stunPhaseEnd = CurTime() + (duration or 0)

	if (name) then
		self.victim:PlayGestureAnimationEx(name, phase == "recover", self.gestureSlot, 1)
	end
end

STATUS.repositionBone = "ValveBiped.Bip01_Pelvis"
STATUS.repositionMaxStep = 160
STATUS.repositionDrop = 72
STATUS.repositionNoInterp = 0.15

function STATUS:StunBodyPos()
	local bone = self.victim:LookupBone(self.repositionBone)
	local pos = bone and bone >= 0 and self.victim:GetBonePosition(bone)

	if (!pos) then return end

	return Vector(pos.x, pos.y, self.victim:GetPos().z)
end

function STATUS:StunReposition()
	local victim = self.victim
	if (!victim:Alive() or IsValid(victim.ixRagdoll)) then return end

	local want = self:StunBodyPos()
	if (!want) then return end

	local origin = victim:GetPos()
	local step = want - origin
	step.z = 0

	local length = step:Length()
	if (length < 2) then return end
	if (length > self.repositionMaxStep) then
		step = step * (self.repositionMaxStep / length)
	end

	local mins, maxs = victim:GetCollisionBounds()
	local lift = Vector(0, 0, 4)

	local sweep = util.TraceHull({
		start = origin + lift,
		endpos = origin + step + lift,
		mins = mins,
		maxs = maxs,
		filter = victim,
		mask = MASK_PLAYERSOLID_BRUSHONLY
	})

	if (sweep.StartSolid) then return end

	local target = sweep.HitPos - lift
	local ground = util.TraceHull({
		start = target + Vector(0, 0, 16),
		endpos = target - Vector(0, 0, self.repositionDrop),
		mins = mins,
		maxs = maxs,
		filter = victim,
		mask = MASK_PLAYERSOLID_BRUSHONLY
	})

	if (ground.StartSolid) then return end
	if (ground.Hit) then
		target = ground.HitPos
	end

	if (!util.IsInWorld(target)) then return end

	local settled = util.TraceHull({
		start = target,
		endpos = target,
		mins = mins,
		maxs = maxs,
		filter = victim,
		mask = MASK_PLAYERSOLID_BRUSHONLY
	})

	if (settled.StartSolid) then return end

	victim:SetPos(target)
	victim:AddEffects(EF_NOINTERP)

	timer.Simple(self.repositionNoInterp, function()
		if (IsValid(victim)) then
			victim:RemoveEffects(EF_NOINTERP)
		end
	end)
end

function STATUS:BeginStun()
	self.stunFront = self:StunFacesInflictor()

	local _, recover = self:StunSequence("recover")
	self.stunRecover = recover or 0

	self:StunPhase("hit")
end

function STATUS:Effect(client, inflictor)
	if (!self.stunPhase) then return end

	local finish = self.taskObj and self.taskObj.finishTime or 0

	if (self.stunPhase != "recover" and CurTime() + self.stunRecover >= finish) then
		self:StunReposition()
		self:StunPhase("recover")
	elseif (self.stunPhase == "hit" and CurTime() >= self.stunPhaseEnd) then
		self:StunReposition()
		self:StunPhase("loop")
	end
end

function STATUS:OnStart(client, inflictor)
	if (!IsValid(client)) then return end

	client.ixStaggered = true

	if (SERVER) then
		client:SetNetVar("ixStaggered", true)
		client:EmitSound("physics/body/body_medium_impact_soft"..math.random(1, 7)..".wav", 70, 80)

		if (client:IsPlayer()) then
			self:BeginStun()
		end
	end

	if (ix.vfx and SERVER) then
		ix.vfx:ToggleVFX("stun_status", client, true)
	end
end

function STATUS:OnEnd(client, inflictor)
	if (!IsValid(client)) then return end

	client.ixStaggered = nil
	client.ixRiposteReady = nil

	if (SERVER) then
		client:SetNetVar("ixStaggered", false)
		client:SetNetVar("ixPostureFrac", 0)

		if (self.stunPhase) then
			self.stunPhase = nil
			client:AddGestureWeightTween(0, self.gestureSlot, self.gestureFade, "inOutSine")
		end
	end

	if (ix.vfx and SERVER) then
		ix.vfx:ToggleVFX("stun_status", client, false)
	end
end
